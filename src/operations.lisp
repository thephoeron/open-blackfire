;;;; src/operations.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; An operation is a list (NAME QUBIT... ANGLE...), as the photonic back end takes them,
;;;; or (:CONTROLLED (QUBIT...) OPERATION), or noise, as (NAME QUBIT... CHANCE). Its linear
;;;; maps are those of a QUANTUM-OPERATION, put on the qubits that it names.

(in-package #:blackfire/register)

(defun %check-qubits (qubits operation count)
  "Signal an error unless QUBITS are different numbers of the COUNT qubits."
  (dolist (qubit qubits)
    (unless (and (integerp qubit) (< -1 qubit count))
      (%refuse operation "~S is no qubit: the qubits are the integers from 0 below ~D"
               qubit count)))
  (unless (= (length qubits) (length (remove-duplicates qubits)))
    (%refuse operation "it names one qubit twice")))

(defun %made-for (operation function &rest arguments)
  "The object that FUNCTION returns for ARGUMENTS. An OPERATION-ERROR is signalled again, about
OPERATION."
  (handler-case (apply function arguments)
    (operation-error (condition)
      (error (class-name (class-of condition))
             :operation operation
             :reason (operation-error-reason condition)))))

(defun %controlled-operation (operation count)
  "The gate and the qubits of OPERATION, (:CONTROLLED CONTROLS OPERATION)."
  (unless (and (= 3 (length operation))
               (%proper-list-p (second operation))
               (second operation))
    (%refuse operation "a controlled operation is (:controlled (QUBIT...) OPERATION)"))
  (destructuring-bind (controls inner) (rest operation)
    (multiple-value-bind (gate qubits)
        (let ((*controlled-p* t))
          (%quantum-operation inner count))
      ;; Z half of the time and -Z half of the time do the same, but not with a control.
      (unless (typep gate 'gate)
        (%refuse operation "only a gate can have a control: what noise does to a state does not say what it does with one"))
      (let ((all (append controls qubits)))
        (%check-qubits all operation count)
        (values (%made-for operation #'controlled-gate gate (length controls)) all)))))

(defun %parameters (name)
  "The number of parameters that the operation NAME takes, with their kind, in words."
  (let ((number (operation-parameter-count name)))
    (format nil "~D ~:[parameter~;angle~]~:*~:P" number (= number (gate-angle-count name)))))

(defun %quantum-operation (operation count)
  "The QUANTUM-OPERATION of OPERATION on COUNT qubits, and as a second value the list of the
qubits it names. Signals an OPERATION-ERROR when it is malformed or not exact."
  (unless (and (consp operation) (%proper-list-p operation))
    (%refuse operation "an operation is a list (NAME QUBIT... ANGLE...)"))
  (when (eq :controlled (first operation))
    (return-from %quantum-operation (%controlled-operation operation count)))
  (destructuring-bind (name . arguments) operation
    (let ((number (- (length arguments) (operation-parameter-count name))))
      (unless (plusp number)
        (%refuse operation "~S takes one qubit or more and ~A" name (%parameters name)))
      (let ((found (%made-for operation #'%find-operation-on name number (nthcdr number arguments)))
            (qubits (subseq arguments 0 number)))
        (unless (= number (quantum-operation-qubits found))
          (%refuse operation "~S takes ~D qubit~:P and ~A"
                   name (quantum-operation-qubits found) (%parameters name)))
        (%check-qubits qubits operation count)
        (values found qubits)))))

(defun %check-count (count)
  "Signal an error unless COUNT is a number of qubits."
  (unless (typep count '(integer 1))
    (%refuse count "a number of qubits is a positive integer")))

(defun %placed-maps (maps qubits count)
  "MAPS, a list of conses (WEIGHT . MAP), with each map on QUBITS among COUNT."
  (loop with factors = (make-list count :initial-element 2)
        for (weight . map) in maps
        collect (cons weight (place-linear-map map qubits factors))))

(defun %operation-maps (operation count)
  "The outcomes of OPERATION on COUNT qubits, as a list of conses (WEIGHT . MAP)."
  (multiple-value-bind (found qubits) (%quantum-operation operation count)
    (%placed-maps (quantum-operation-maps found) qubits count)))

(defun operation-maps (operation qubits)
  "The linear maps of OPERATION on a register of QUBITS qubits, as a fresh list of
conses (WEIGHT . MAP), one for each outcome. The state R goes to the sum of the
WEIGHT K R K*, over the maps K. A gate has one map, and its weight is 1 over the
UNITARY-FACTOR of the map."
  (%check-count qubits)
  (%operation-maps operation qubits))
