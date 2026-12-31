;;;; src/system/functors.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The functors of PROTOCOL-PHI, on any function that does operations to a system. Each returns an object
;;;; that is a function and knows which one it came from. It works on every system that has methods on
;;;; FUNCTION-QUANTUM-CIRCUIT and RUN-QUANTUM-CIRCUIT.
;;;;
;;;; Why it is enough to change one operation after another: (A B)* = B* A*, the conjugate of A B is that of A
;;;; times that of B, and with the event P that all controls are 1, on qubits that A and B leave alone,
;;;; (1 - P + P A) (1 - P + P B) = 1 - P + P A B, since P P = P and P (1 - P) = 0.

(in-package #:blackfire/system)

(defclass derived-function (c2mop:funcallable-standard-object)
  ((base :initarg :base :reader derived-function-base
         :documentation "The function that this one comes from."))
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "What a functor returns: a function of a system and more arguments, which returns the system."))

(defclass adjoint-function (derived-function)
  ()
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "What undoes its base."))

(defclass controlled-function (derived-function)
  ((number :initarg :number :reader controlled-function-number
           :documentation "The number of controls, or NIL when nobody gave one."))
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "Its base with controls, which come before the arguments of the base."))

(defclass hermitian-function (derived-function)
  ()
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "Its base made Hermitian with one more qubit, which comes before the arguments of the base."))

(defclass doubled-function (derived-function)
  ()
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "Its base and the complex conjugate of its base on as many other qubits. A list of the pairs of
qubits comes before the arguments of the base."))

(defgeneric derived-quantum-circuit (function system arguments)
  (:documentation "The operations of FUNCTION, a DERIVED-FUNCTION, on SYSTEM and the list ARGUMENTS."))

(defmethod initialize-instance :after ((function derived-function) &key)
  "Make FUNCTION one that can be called."
  (c2mop:set-funcallable-instance-function
   function
   ;; CMUCL looks for what a closure closed over in the wrong place when the closure belongs to such an object,
   ;; unless it is made with its own INSTANCE-LAMBDA.
   #'(#-cmu lambda #+cmu kernel:instance-lambda (system &rest arguments)
      (run-quantum-circuit system (derived-quantum-circuit function system arguments)))))

(defmethod print-object ((function derived-function) stream)
  "Print the function that FUNCTION comes from."
  (print-unreadable-object (function stream :type t)
    (format stream "of ~S" (derived-function-base function))))

;;; Quantum circuits from quantum circuits

(defun %adjoint-quantum-circuit (quantum-circuit)
  "The operations that undo the list QUANTUM-CIRCUIT, the last one first."
  (loop for operation in (reverse quantum-circuit) collect (list :adjoint operation)))

(defun %controlled-quantum-circuit (controls quantum-circuit)
  "The list QUANTUM-CIRCUIT with the list CONTROLS on each operation. No controls change nothing."
  (if controls
      (loop for operation in quantum-circuit collect (list :controlled controls operation))
      quantum-circuit))

(defun %conjugate-quantum-circuit (quantum-circuit)
  "The list QUANTUM-CIRCUIT with the complex conjugate of each operation."
  (loop for operation in quantum-circuit collect (list :conjugate operation)))

(defun %base-quantum-circuit (function system arguments)
  "The operations of the base of FUNCTION on SYSTEM and the list ARGUMENTS."
  (apply #'function-quantum-circuit system (derived-function-base function) arguments))

(defun %check-no-more (arguments functor)
  "Signal an error if ARGUMENTS, what the FUNCTOR got after the function, has members."
  (when arguments
    (%refuse arguments "~A takes a function and nothing else" functor)))

;;; ADJOINT

(defmethod phi:adjoint ((quantum-function function) &rest args)
  "A function that undoes QUANTUM-FUNCTION, called with the same arguments."
  (%check-no-more args 'phi:adjoint)
  (make-instance 'adjoint-function :base quantum-function))

(defmethod phi:adjoint ((quantum-function adjoint-function) &rest args)
  "The function that QUANTUM-FUNCTION came from."
  (%check-no-more args 'phi:adjoint)
  (derived-function-base quantum-function))

(defmethod phi:adjoint ((quantum-function hermitian-function) &rest args)
  "QUANTUM-FUNCTION itself, which is its own adjoint."
  (%check-no-more args 'phi:adjoint)
  quantum-function)

(defmethod derived-quantum-circuit ((function adjoint-function) system arguments)
  "Undo the operations of the base."
  (%adjoint-quantum-circuit (%base-quantum-circuit function system arguments)))

;;; CONTROLLED

(defmethod phi:controlled ((quantum-function function) &rest args)
  "A function that does QUANTUM-FUNCTION when all controls are 1. The controls come before its other arguments, as a
list of any length, or one by one. ARGS can have one member, the number of controls. Without it a control that is no
list is the only one."
  (destructuring-bind (&optional number &rest more) args
    (unless (and (null more) (typep number '(or null (integer 1))))
      (%refuse args "~A takes a function and a number of controls, 1 or more" 'phi:controlled))
    (make-instance 'controlled-function :base quantum-function :number number)))

(defmethod phi:double-controlled ((quantum-function function) &rest args)
  "What CONTROLLED returns for two controls."
  (%check-no-more args 'phi:double-controlled)
  (phi:controlled quantum-function 2))

(defmethod phi:controlled-adjoint ((quantum-function function) &rest args)
  "What CONTROLLED returns for what undoes QUANTUM-FUNCTION, and for ARGS, which can have the number
of controls."
  (apply #'phi:controlled (phi:adjoint quantum-function) args))

(defun %split-controls (function arguments)
  "The list of the controls of FUNCTION, a CONTROLLED-FUNCTION, in the list ARGUMENTS, and what is left of those."
  ;; A control by itself is a number, so a list in its place can only be all of them.
  (let ((number (controlled-function-number function)))
    (cond ((null arguments)
           (%refuse arguments "~S needs its controls first" function))
          ((not (listp (first arguments)))
           (let ((count (or number 1)))
             (unless (<= count (length arguments))
               (%refuse arguments "~S needs its ~D controls first" function count))
             (values (subseq arguments 0 count) (nthcdr count arguments))))
          ((and (%proper-list-p (first arguments))
                (or (null number) (= number (length (first arguments)))))
           (values (first arguments) (rest arguments)))
          (t (%refuse arguments "~S needs a list of ~:[~;~:*~D ~]controls first" function number)))))

(defmethod derived-quantum-circuit ((function controlled-function) system arguments)
  "Put the controls on each operation of the base."
  (multiple-value-bind (controls others) (%split-controls function arguments)
    (%controlled-quantum-circuit controls (%base-quantum-circuit function system others))))

;;; HERMITIAN
;;;
;;; With a qubit more, the matrix [[0, U], [U*, 0]] is Hermitian for every unitary U, and unitary itself. It takes
;;; |1>|v> to |0> U|v> and |0>|v> to |1> U*|v>: U when the first qubit is 1, then X on it, then U* when it is 1.

(defmethod phi:hermitian ((quantum-function function) &rest args)
  "A function that does a Hermitian gate made from QUANTUM-FUNCTION with one more qubit, which comes
before its other arguments: the matrix [[0, U], [U*, 0]], if U is that of QUANTUM-FUNCTION and the
qubit is the leftmost bit. It is its own adjoint, and doing it twice changes nothing."
  (%check-no-more args 'phi:hermitian)
  (make-instance 'hermitian-function :base quantum-function))

(defmethod derived-quantum-circuit ((function hermitian-function) system arguments)
  "The base with a control, X on the control, and what undoes the base with the control."
  (when (null arguments)
    (%refuse arguments "~S needs one more qubit first" function))
  (destructuring-bind (qubit . others) arguments
    (let ((quantum-circuit (%base-quantum-circuit function system others))
          (controls (list qubit)))
      (append (%controlled-quantum-circuit controls quantum-circuit)
              (list (list :x qubit))
              (%controlled-quantum-circuit controls (%adjoint-quantum-circuit quantum-circuit))))))

;;; DOUBLED

(defmethod phi:doubled ((quantum-function function) &rest args)
  "A function that does QUANTUM-FUNCTION, and its complex conjugate on as many other qubits. Before
its other arguments comes a list of pairs (QUBIT PARTNER), one for each qubit of QUANTUM-FUNCTION at
least: what it does to a qubit is done to the partner with the complex conjugate of each number."
  (%check-no-more args 'phi:doubled)
  (make-instance 'doubled-function :base quantum-function))

(defun %check-pairs (function pairs)
  "Signal an error unless PAIRS is a list of pairs of qubits, all of them different, for FUNCTION."
  (flet ((pair-p (pair)
           (and (%proper-list-p pair) (= 2 (length pair)) (every #'integerp pair))))
    (unless (and (%proper-list-p pairs) (every #'pair-p pairs))
      (%refuse pairs "~S needs a list of pairs (QUBIT PARTNER) first" function))
    (let ((qubits (reduce #'append pairs :from-end t)))
      (unless (= (length qubits) (length (remove-duplicates qubits)))
        (%refuse pairs "a qubit of the pairs is there twice")))))

(defmethod derived-quantum-circuit ((function doubled-function) system arguments)
  "The operations of the base, and then the conjugate of each on the partners."
  (when (null arguments)
    (%refuse arguments "~S needs a list of pairs (QUBIT PARTNER) first" function))
  (destructuring-bind (pairs . others) arguments
    (%check-pairs function pairs)
    (let ((quantum-circuit (%base-quantum-circuit function system others)))
      (flet ((partner (qubit)
               (or (second (assoc qubit pairs))
                   (%refuse pairs "the qubit ~S has no partner in the pairs" qubit))))
        (append quantum-circuit
                (%conjugate-quantum-circuit (loop for operation in quantum-circuit
                                                  collect (%move-operation operation #'partner))))))))

;;; QUANTUM-CHAOTIC
;;;
;;; The functor adds measured noise, and its name makes no claim that a system is chaotic. The noise is that of the system, which
;;; BLACKFIRE/NOISE has as an object, and is asked for when the result is called.

(defclass noisy-function (derived-function)
  ()
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "Its base as noisy operators: each gate, and then the noise of the system on the qubits of that gate."))

(defclass noisy-system-function (noisy-function)
  ((signature :initarg :signature :reader noisy-system-function-signature
              :documentation "The list of the classes of its arguments that were given, that of the system first."))
  (:metaclass c2mop:funcallable-standard-class)
  (:documentation "Its base on a noisy system: after each step of gates all qubits have the noise of the system."))

(defun %signature-class (designator)
  "The class with DESIGNATOR, a class or its name."
  (cond ((typep designator 'class) designator)
        ((and designator (symbolp designator) (find-class designator nil)))
        (t (%refuse designator "a signature is a class of quantum systems, or a list of classes that begins with one"))))

(defun %signature-classes (signature)
  "The list of the classes in SIGNATURE, a class of quantum systems or its name, or a list of classes that begins with one."
  (unless (or (atom signature) (%proper-list-p signature))
    (%refuse signature "a signature that is a list ends in NIL"))
  (let ((classes (mapcar #'%signature-class (if (consp signature) signature (list signature)))))
    (unless (subtypep (first classes) 'phi:quantum-system)
      (%refuse signature "a signature begins with a class of quantum systems, and ~S is none" (first classes)))
    classes))

(defun %method-for-p (function classes)
  "True if a method of the generic FUNCTION takes instances of the list CLASSES as its first arguments."
  (flet ((covers-p (specializers)
           (and (<= (length classes) (length specializers))
                (loop for class in classes
                      for specializer in specializers
                      always (and (typep specializer 'class) (subtypep class specializer))))))
    (some (lambda (method) (covers-p (c2mop:method-specializers method)))
          (c2mop:generic-function-methods function))))

(defmethod phi:quantum-chaotic ((quantum-function function) &rest args)
  "A function that does QUANTUM-FUNCTION with the noise of the system that it is called with, as SYSTEM-NOISE returns it. Without ARGS
the result is a noisy operator: each gate is followed by the noise on its own qubits, and the others stay as they are. ARGS can have one member, a
signature: the class of the system or its name, or a list of classes for the first arguments, the system's being the first. Then the result is an
operator on a noisy system: after each step of gates every qubit has the noise, those that wait included. An OPERATION-ERROR is signalled when
the signature has no such class, or QUANTUM-FUNCTION is generic and has no method for it, and later when the system is no
instance of the class, or has no noise."
  (destructuring-bind (&optional (signature nil signature-p) &rest more) args
    (when more
      (%refuse args "~A takes a function and one signature" 'phi:quantum-chaotic))
    (if signature-p
        (let ((classes (%signature-classes signature)))
          ;; Dispatch finds the method when the result is called. This is only to find a wrong signature early.
          (when (and (typep quantum-function 'generic-function)
                     (not (%method-for-p quantum-function classes)))
            (%refuse signature "~S has no method for this signature" quantum-function))
          (make-instance 'noisy-system-function :base quantum-function :signature classes))
        (make-instance 'noisy-function :base quantum-function))))

(defmethod phi:quantum-chaotic ((quantum-function noisy-function) &rest args)
  "Refuse QUANTUM-FUNCTION, which has the noise already."
  (declare (ignore args))
  (%refuse quantum-function "it has the noise of its system already"))

(defmethod derived-quantum-circuit ((function noisy-function) system arguments)
  "Put the noise of SYSTEM after each gate, on its qubits."
  (let ((quantum-circuit (%base-quantum-circuit function system arguments)))
    (%with-tolerance system
      (lambda ()
        (%noisy-operators quantum-circuit (system-noise system) (quantum-register-qubits system))))))

(defmethod derived-quantum-circuit ((function noisy-system-function) system arguments)
  "Put the noise of SYSTEM after each step, on all qubits."
  (let ((class (first (noisy-system-function-signature function))))
    (unless (typep system class)
      (%refuse system "~S is for systems of ~S" function class))
    (let ((quantum-circuit (%base-quantum-circuit function system arguments)))
      (%with-tolerance system
        (lambda ()
          (%noisy-system quantum-circuit (system-noise system) (quantum-register-qubits system)))))))
