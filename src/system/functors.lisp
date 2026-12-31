;;;; src/system/functors.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The functors of PROTOCOL-PHI, on any function that does operations to a system. Each returns an object
;;;; that is a function and knows which one it came from. It works on every system that has methods on
;;;; FUNCTION-CIRCUIT and RUN-CIRCUIT.

(in-package #:blackfire/system)

(defclass derived-function (c2mop:funcallable-standard-object)
  ((base :initarg :base :reader derived-function-base
         :documentation "The function that this one comes from."))
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "What a functor returns: a function of a system and more arguments."))

(defgeneric derived-circuit (function system arguments)
  (:documentation "The operations of FUNCTION, a DERIVED-FUNCTION, on SYSTEM and the list ARGUMENTS."))

(defmethod initialize-instance :after ((function derived-function) &key)
  "Make FUNCTION one that can be called, and returns the system."
  (c2mop:set-funcallable-instance-function
   function
   (lambda (system &rest arguments)
     (run-circuit system (derived-circuit function system arguments)))))

(defmethod print-object ((function derived-function) stream)
  "Print the function that FUNCTION comes from."
  (print-unreadable-object (function stream :type t)
    (format stream "of ~S" (derived-function-base function))))
