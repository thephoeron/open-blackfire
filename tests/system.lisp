;;;; tests/system.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the virtual quantum system, which answers to the names of PROTOCOL-PHI. Those are written with
;;; their package here, PHI.

(defsuite system-checks :parent all
  :documentation "The virtual quantum system as a register and as a quantum system of PROTOCOL-PHI.")

(deftest one-class-is-a-register-and-a-quantum-system
    (:suite system-checks
     :claim "A virtual quantum system is an instance of REGISTER and of PROTOCOL-PHI's QUANTUM-SYSTEM, its class has the metaclass of PROTOCOL-PHI, and what works on a register works on it")
  (let ((system (make-virtual-quantum-system 2 :seed 1)))
    (expect (typep system 'register) "it is a register")
    (expect (typep system 'phi:quantum-system) "it is a quantum system")
    (expect (typep (class-of system) 'phi:blackfire-class) "its class is a BLACKFIRE-CLASS")
    (expect (eq system (run-circuit system '((:h 0) (:cnot 0 1)))) "RUN-CIRCUIT returns it")
    (expect (equalp #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
                    (density-matrix (register-hyperlattice system)))
            "and it is in a Bell state")))

(deftest a-derived-function-is-a-function
    (:suite system-checks
     :claim "An instance of DERIVED-FUNCTION is a function that can be called")
  (let ((function (make-instance 'blackfire/system::derived-function :base #'phi:hadamard)))
    (expect (functionp function) "it is a function")
    (expect (eq #'phi:hadamard (blackfire/system::derived-function-base function)) "it knows its base")))
