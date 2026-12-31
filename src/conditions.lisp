;;;; src/conditions.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; What the quantum register and its gates signal when they refuse an argument.

(in-package #:blackfire/quantum-register)

(define-condition operation-error (error)
  ((operation :initarg :operation :reader operation-error-operation
              :documentation "The operation, or other argument, that was refused.")
   (reason :initarg :reason :reader operation-error-reason
           :documentation "Why, as a string."))
  (:report (lambda (condition stream)
             (format stream "The quantum register refused ~S: ~A"
                     (operation-error-operation condition)
                     (operation-error-reason condition))))
  (:documentation "Signalled for an operation, a quantum circuit or a number of qubits that a
quantum register can't use."))

(define-condition inexact-operation (operation-error)
  ()
  (:documentation "Signalled for a gate that has no multiple with exact entries, which are
complex rationals and their multiples of the root of 2, such as a turn by an angle in radians without
a tolerance."))

(defun %refuse (operation control &rest arguments)
  "Signal an OPERATION-ERROR about OPERATION."
  (error 'operation-error :operation operation
                          :reason (apply #'format nil control arguments)))

(defun %refuse-inexact (operation control &rest arguments)
  "Signal an INEXACT-OPERATION about OPERATION."
  (error 'inexact-operation :operation operation
                            :reason (apply #'format nil control arguments)))

(defun %proper-list-p (object)
  "True if OBJECT is a list that ends in NIL."
  (and (listp object)
       (handler-case (list-length object) (type-error () nil))
       t))
