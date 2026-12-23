;;;; src/register.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A register of qubits. It holds a projection hyperlattice with a state, on one
;;;; factor of dimension 2 for each qubit, and is none itself: a gate gives a new
;;;; hyperlattice, with the new state in its encoding, and leaves the old one as it
;;;; was, while the register stays the same object. Events, probabilities and the
;;;; hyperjoin are those of HYPERLATTICES.

(in-package #:blackfire/register)

(defgeneric register-qubits (register)
  (:documentation "The number of qubits of REGISTER."))

(defgeneric register-hyperlattice (register)
  (:documentation "The PROJECTION-QUANTUM-HYPERLATTICE of HYPERLATTICES that holds the events and the
present state of REGISTER. No later operation changes it."))

(defgeneric apply-operation (register operation)
  (:documentation "Change the state of REGISTER by OPERATION, and return REGISTER. Signals an
OPERATION-ERROR, and changes nothing, when OPERATION is malformed or not exact."))

(defgeneric run-circuit (register circuit)
  (:documentation "Change the state of REGISTER by each operation of the list CIRCUIT, from the
first to the last, and return REGISTER. All are checked before the first is applied, so an
OPERATION-ERROR leaves REGISTER as it was."))

(defclass register ()
  ((qubits :initarg :qubits :reader register-qubits
           :documentation "The number of qubits.")
   (hyperlattice :initarg :hyperlattice :reader register-hyperlattice
                 :documentation "The projection hyperlattice with the present state."))
  (:documentation "A register of qubits, numbered from 0. Make instances with
MAKE-REGISTER."))

(defmethod print-object ((register register) stream)
  "Print the number of qubits."
  (print-unreadable-object (register stream :type t :identity t)
    (format stream "of ~D qubit~:P" (register-qubits register))))

(defun make-register (qubits)
  "A register of QUBITS qubits, all in the state |0>."
  (%check-count qubits)
  (let ((space (make-projection-hyperlattice (make-list qubits :initial-element 2))))
    (make-instance 'register
                   :qubits qubits
                   :hyperlattice (make-projection-quantum-hyperlattice
                                  space
                                  (product-vector space (make-list qubits
                                                                   :initial-element '(1 0)))))))

(defun %transformed (hyperlattice map)
  "HYPERLATTICE with its state moved by MAP, without the trace."
  (values (transform map hyperlattice)))

(defmethod run-circuit ((register register) circuit)
  "Make every linear map first, and set the state once."
  (unless (%proper-list-p circuit)
    (%refuse circuit "a circuit is a list of operations"))
  (let ((maps (loop with count = (register-qubits register)
                    for operation in circuit
                    collect (%operation-map operation count))))
    (setf (slot-value register 'hyperlattice)
          (reduce #'%transformed maps :initial-value (register-hyperlattice register)))
    register))

(defmethod apply-operation ((register register) operation)
  "A circuit of one operation."
  (run-circuit register (list operation)))
