;;;; src/measured-noise/model.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The noise of a whole system. Its qubits have it after each step of a quantum circuit, those that wait included, and a
;;;; step is a set of gates that share no qubit. The noise is a list of parts, each a noise map on one qubit or a few, since the
;;;; matrix of all of it would have 16^N entries for N qubits. Parts can overlap, and are done in their order.
;;;;
;;;; The same model says what a noisy gate does by itself: see %OWN-NOISE.

(in-package #:blackfire/noise)

;;; The steps of a quantum circuit

(defun %gate-places (operation qubits)
  "The list of the qubits that OPERATION on QUBITS qubits names, and whether it takes a step, as a gate or a QUANTUM-PROCESS that is no noise does."
  (multiple-value-bind (found places) (%quantum-operation operation qubits)
    (values places (%takes-step-p found))))

(defun quantum-circuit-steps (quantum-circuit qubits)
  "The operations of the list QUANTUM-CIRCUIT on QUBITS qubits as a list of steps, each a list of operations whose gates
share no qubit. Each gate is in the first step after all that its qubits had before, so there are as few steps as the longest
chain of gates that share qubits. A QUANTUM-PROCESS that is no NOISE-MAP counts as a gate. Noise takes no step: it goes with the last gate before it on its qubits. Signals an OPERATION-ERROR when an
operation is malformed."
  (%check-count qubits)
  (unless (%proper-list-p quantum-circuit)
    (%refuse quantum-circuit "a quantum circuit is a list of operations"))
  (let ((last (make-array qubits :initial-element 0)) ; the step of the last operation on each qubit, from 1
        (steps (make-array 0 :adjustable t :fill-pointer 0)))
    (dolist (operation quantum-circuit)
      (multiple-value-bind (places gate-p) (%gate-places operation qubits)
        (let* ((before (loop for qubit in places maximize (svref last qubit)))
               (step (if gate-p (1+ before) before))
               (place (max 0 (1- step))))
          (loop until (< place (fill-pointer steps))
                do (vector-push-extend '() steps))
          (push operation (aref steps place))
          (dolist (qubit places)
            (setf (svref last qubit) step)))))
    (map 'list #'reverse steps)))

(defun %one-by-one (quantum-circuit qubits)
  "QUANTUM-CIRCUIT on QUBITS qubits with one gate in each step, and the noise after a gate in its step."
  (let ((steps '())
        (gate-seen-p nil))
    (dolist (operation quantum-circuit (reverse (mapcar #'reverse steps)))
      (let ((gate-p (nth-value 1 (%gate-places operation qubits))))
        (if (or (null steps) (and gate-p gate-seen-p))
            (push (list operation) steps)
            (push operation (first steps)))
        (setf gate-seen-p (or gate-seen-p gate-p))))))

(defun %check-steps (steps quantum-circuit qubits)
  "Return STEPS, what a function made of QUANTUM-CIRCUIT on QUBITS qubits, unless they have other operations, another order on some qubit, or
two gates on one qubit in a step."
  (unless (and (%proper-list-p steps) (every #'%proper-list-p steps))
    (%refuse steps "steps are a list of lists of operations"))
  (let ((flat (reduce #'append steps :from-end t)))
    (flet ((on-qubit (qubit operations)
             (loop for operation in operations
                   when (member qubit (%gate-places operation qubits)) collect operation)))
      (unless (and (= (length flat) (length quantum-circuit))
                   (loop for qubit below qubits
                         always (equal (on-qubit qubit flat) (on-qubit qubit quantum-circuit))))
        (%refuse steps "steps have the operations of the quantum circuit, in the same order on each qubit")))
    (dolist (step steps steps)
      (let ((busy (loop for operation in step
                        append (multiple-value-bind (places gate-p) (%gate-places operation qubits)
                                 (when gate-p (copy-list places))))))
        (unless (= (length busy) (length (remove-duplicates busy)))
          (%refuse step "a step has one gate on a qubit at most"))))))

;;; The model

(defclass noise-model ()
  ((each :initarg :each :reader %model-each
         :documentation "The noise map that every qubit has after a step, or NIL.")
   (parts :initarg :parts :reader %model-parts
          :documentation "The other parts, as a list of lists (NOISE-MAP QUBIT...).")
   (gates :initarg :gates :reader %model-gates
          :documentation "What a gate adds on its own qubits, as a list of conses (KEY . NOISE-MAP).")
   (steps :initarg :steps :reader %model-steps
          :documentation "How a quantum circuit is cut into steps: :EARLIEST, :ONE-BY-ONE or a function."))
  (:documentation "The noise of a whole system, in parts. Make instances with MAKE-NOISE-MODEL."))

(defmethod print-object ((model noise-model) stream)
  "Print what MODEL has."
  (print-unreadable-object (model stream :type t)
    (format stream "with noise on ~:[no~;each~] qubit, ~D other part~:P, ~D rule~:P for gates"
            (%model-each model) (length (%model-parts model)) (length (%model-gates model)))))

(defun %checked-part (part)
  "PART, an operation (NOISE QUBIT...), as a list (NOISE-MAP QUBIT...)."
  (multiple-value-bind (found places)
      ;; How many qubits there are is checked when a system gets the model.
      (%quantum-operation part (1+ (reduce #'max (remove-if-not #'integerp (if (%proper-list-p part) part '()))
                                           :initial-value 0)))
    (cons (make-noise-map found) places)))

(defun %checked-rule (rule)
  "RULE, a cons (KEY . NOISE), with a noise map."
  (unless (and (consp rule)
               (or (typep (car rule) '(integer 1))
                   (and (car rule) (symbolp (car rule)))
                   (%takes-step-p (car rule))
                   (and (%proper-list-p (car rule)) (rest (car rule)) (every #'integerp (rest (car rule))))))
    (%refuse rule "a rule is a cons of a gate's name, such as :CNOT, a name with qubits, such as (:CNOT 2 3), or a number of qubits, and of noise"))
  (cons (car rule) (make-noise-map (cdr rule))))

(defun make-noise-model (&key each parts gates (steps :earliest))
  "The noise of a system after each step of a quantum circuit. EACH is noise on one qubit, as MAKE-NOISE-MAP takes it, for every qubit, or
NIL. PARTS is a list of operations with noise, such as (:BIT-FLIP 0 1/100) or (NOISE-MAP 1 2), that are done after that in
their order, and can share qubits. GATES is a list of conses (KEY . NOISE), what a gate adds on its own qubits before all that: KEY is a
gate's name with its qubits, such as (:CNOT 2 3), its name, or a number of qubits, and the first of
these three kinds that fits counts. NOISE has as many qubits as the gate, or one, and is then on each of them. STEPS is :EARLIEST, as
QUANTUM-CIRCUIT-STEPS has it, :ONE-BY-ONE for one gate in a step, or a function of a quantum circuit and a number of qubits that returns the
steps. Signals an OPERATION-ERROR when something is malformed."
  (unless (and (%proper-list-p parts) (%proper-list-p gates))
    (%refuse (list parts gates) "the parts and the rules for gates are lists"))
  (unless (or (member steps '(:earliest :one-by-one)) (functionp steps))
    (%refuse steps "the steps are :EARLIEST, :ONE-BY-ONE or a function"))
  (let ((each (and each (make-noise-map each))))
    (unless (or (null each) (= 1 (quantum-operation-qubits each)))
      (%refuse each "the noise on each qubit is noise on one"))
    (make-instance 'noise-model
                   :each each
                   :parts (mapcar #'%checked-part parts)
                   :gates (mapcar #'%checked-rule gates)
                   :steps steps)))

(defgeneric noise-model-parts (model qubits)
  (:documentation "What MODEL does to a system of QUBITS qubits after a step, but for what gates add, as a fresh list of operations in the order
that they are done in. Signals an OPERATION-ERROR when a part of MODEL has a qubit that isn't there."))

(defmethod noise-model-parts ((model noise-model) qubits)
  "The noise on each qubit, and then the other parts."
  (%check-count qubits)
  (dolist (part (%model-parts model))
    (unless (every (lambda (qubit) (< qubit qubits)) (rest part))
      (%refuse part "a system of ~D qubit~:P does not have each qubit of this noise" qubits)))
  (append (when (%model-each model)
            (loop for qubit below qubits collect (list (%model-each model) qubit)))
          (mapcar #'copy-list (%model-parts model))))

(defgeneric move-noise-model (model qubits)
  (:documentation "MODEL on other qubits: the one at K in the list QUBITS stands for the qubit K. So a program and its noise can move to another
machine, or to other qubits of the same one, when its layout goes along. Signals an OPERATION-ERROR when a qubit of MODEL has none in QUBITS, or
one is there twice."))

(defmethod move-noise-model ((model noise-model) qubits)
  "Rename the qubits of the parts, and of the rules that name some."
  (unless (and (%proper-list-p qubits)
               (every (lambda (qubit) (typep qubit '(integer 0))) qubits)
               (= (length qubits) (length (remove-duplicates qubits))))
    (%refuse qubits "the new qubits are a list of different integers from 0"))
  (flet ((moved (places)
           (loop for place in places
                 collect (or (nth place qubits)
                             (%refuse qubits "the qubit ~D of the noise has none there" place)))))
    (make-instance 'noise-model
                   :each (%model-each model)
                   :parts (loop for (noise . places) in (%model-parts model) collect (cons noise (moved places)))
                   :gates (loop for (key . noise) in (%model-gates model)
                                collect (cons (if (consp key) (cons (first key) (moved (rest key))) key) noise))
                   :steps (%model-steps model))))

;;; What a system has

(defgeneric system-noise (system)
  (:documentation "The NOISE-MODEL of SYSTEM. QUANTUM-CHAOTIC asks for it when what it returned is called. A method for a class of your own
gives all its systems the same noise. Signals an OPERATION-ERROR when SYSTEM has none."))

(defun %gate-name (operation)
  "The name that a rule has for OPERATION, a gate: that of the gate inside for (:ADJOINT GATE) and (:CONJUGATE GATE)."
  (if (member (first operation) '(:adjoint :conjugate))
      (%gate-name (second operation))
      (first operation)))

(defun %added-noise (model operation places)
  "What the rules of MODEL add to OPERATION, a gate on the list PLACES, as a list of operations."
  (let* ((rules (%model-gates model))
         (name (%gate-name operation))
         (rule (or (assoc (cons name places) rules :test #'equal)
                   (assoc name rules)
                   (assoc (length places) rules)))
         (noise (cdr rule)))
    (cond ((null rule) '())
          ((= (length places) (quantum-operation-qubits noise)) (list (cons noise places)))
          ((= 1 (quantum-operation-qubits noise)) (loop for qubit in places collect (list noise qubit)))
          (t (%refuse operation "the rule ~S has noise for ~D qubits, and the gate has ~D"
                      (car rule) (quantum-operation-qubits noise) (length places))))))

(defun %own-part (part places)
  "What PART, a list (NOISE-MAP QUBIT...), does to those of its qubits that are in the list PLACES, as an operation, or NIL if there is none.
The others are taken to be in the even mixture."
  (destructuring-bind (noise . qubits) part
    (let ((kept (loop for qubit in qubits for k from 0 when (member qubit places) collect k)))
      (cond ((null kept) nil)
            ((= (length kept) (length qubits)) part)
            (t (cons (%noise-on-places noise kept) (loop for k in kept collect (nth k qubits))))))))

(defun %noisy-operators (quantum-circuit model qubits)
  "QUANTUM-CIRCUIT on QUBITS qubits with the noise of MODEL on the qubits of each gate, after it."
  (let ((parts (noise-model-parts model qubits))
        (found (make-hash-table :test 'equal)))     ; the parts for a list of qubits, worked out once
    (loop for operation in quantum-circuit
          append (multiple-value-bind (places gate-p) (%gate-places operation qubits)
                   (cons operation
                         (when gate-p
                           (append (%added-noise model operation places)
                                   (or (gethash places found)
                                       (setf (gethash places found)
                                             (loop for part in parts
                                                   for own = (%own-part part places)
                                                   when own collect own))))))))))

(defun %noisy-system (quantum-circuit model qubits)
  "QUANTUM-CIRCUIT on a system of QUBITS qubits with the noise of MODEL on all of them after each step."
  (let* ((parts (noise-model-parts model qubits))
         (rule (%model-steps model))
         (steps (case rule
                  (:earliest (quantum-circuit-steps quantum-circuit qubits))
                  (:one-by-one (%one-by-one quantum-circuit qubits))
                  (t (%check-steps (funcall rule (copy-list quantum-circuit) qubits) quantum-circuit qubits)))))
    (loop for step in steps
          for gates = (loop for operation in step
                            when (nth-value 1 (%gate-places operation qubits)) collect operation)
          append step
          ;; A step without a gate is noise that was there before, and takes no time.
          when gates
            append (append (loop for gate in gates append (%added-noise model gate (%gate-places gate qubits)))
                           parts))))
