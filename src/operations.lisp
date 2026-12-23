;;;; src/operations.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; An operation is a list (NAME QUBIT... ANGLE...), as the photonic back end takes them,
;;;; or (:CONTROLLED (QUBIT...) OPERATION). Its linear map is that of a gate, put on the
;;;; qubits that it names.

(in-package #:blackfire/register)

(defun %check-qubits (qubits operation count)
  "Signal an error unless QUBITS are different numbers of the COUNT qubits."
  (dolist (qubit qubits)
    (unless (typep qubit `(integer 0 (,count)))
      (%refuse operation "~S is no qubit: the qubits are the integers from 0 below ~D"
               qubit count)))
  (unless (= (length qubits) (length (remove-duplicates qubits)))
    (%refuse operation "it names one qubit twice")))

(defun %gate-for (operation function &rest arguments)
  "The gate that FUNCTION returns for ARGUMENTS. An OPERATION-ERROR is signalled again, about
OPERATION."
  (handler-case (apply function arguments)
    (operation-error (condition)
      (error (class-name (class-of condition))
             :operation operation
             :reason (operation-error-reason condition)))))

(defun %controlled-operation-gate (operation count)
  "The gate and the qubits of OPERATION, (:CONTROLLED CONTROLS OPERATION)."
  (unless (and (= 3 (length operation))
               (%proper-list-p (second operation))
               (second operation))
    (%refuse operation "a controlled operation is (:controlled (QUBIT...) OPERATION)"))
  (destructuring-bind (controls inner) (rest operation)
    (multiple-value-bind (gate qubits) (%operation-gate inner count)
      (let ((all (append controls qubits)))
        (%check-qubits all operation count)
        (values (%gate-for operation #'controlled-gate gate (length controls)) all)))))

(defun %operation-gate (operation count)
  "The gate of OPERATION on COUNT qubits, and as a second value the list of the qubits it
names. Signals an OPERATION-ERROR when it is malformed or not exact."
  (unless (and (consp operation) (%proper-list-p operation))
    (%refuse operation "an operation is a list (NAME QUBIT... ANGLE...)"))
  (when (eq :controlled (first operation))
    (return-from %operation-gate (%controlled-operation-gate operation count)))
  (destructuring-bind (name . arguments) operation
    (let* ((angles (gate-angle-count name))
           (number (- (length arguments) angles)))
      (unless (plusp number)
        (%refuse operation "~S takes one qubit or more and ~D angle~:P" name angles))
      (let ((gate (%gate-for operation #'apply #'find-gate name (nthcdr number arguments)))
            (qubits (subseq arguments 0 number)))
        (unless (= number (gate-qubits gate))
          (%refuse operation "~S takes ~D qubit~:P and ~D angle~:P" name (gate-qubits gate) angles))
        (%check-qubits qubits operation count)
        (values gate qubits)))))

(defun %check-count (count)
  "Signal an error unless COUNT is a number of qubits."
  (unless (typep count '(integer 1))
    (%refuse count "a number of qubits is a positive integer")))

(defun %operation-map (operation count)
  "The linear map of OPERATION, a gate, on COUNT qubits."
  (multiple-value-bind (gate qubits) (%operation-gate operation count)
    (place-linear-map (gate-map gate) qubits (make-list count :initial-element 2))))

(defun operation-maps (operation qubits)
  "The linear maps of OPERATION on a register of QUBITS qubits, as a fresh list of
conses (WEIGHT . MAP). The state R goes to the sum of the WEIGHT K R K*, over the maps
K. A gate has one map, and its weight is 1 over the UNITARY-FACTOR of the map."
  (%check-count qubits)
  (let ((map (%operation-map operation qubits)))
    (list (cons (/ (unitary-factor map)) map))))
