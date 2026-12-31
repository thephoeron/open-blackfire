;;;; src/system/system.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The class of virtual quantum systems, and the operations that a function would do to one.
;;;;
;;;; A functor of PROTOCOL-PHI gets a function and no system, and has to return a function. So what it
;;;; returns asks for the operations later, when it is called with a system. FUNCTION-QUANTUM-CIRCUIT
;;;; finds them: it calls the function with the system, which then only writes down what it is asked
;;;; to do.

(in-package #:blackfire/system)

(defgeneric system-angle-tolerance (system)
  (:documentation "How far off, in radians, the turn may be that stands for an angle without a tolerance of its own
in SYSTEM, or NIL. With NIL the value of *ANGLE-TOLERANCE* holds, as for any quantum register."))

(defgeneric function-quantum-circuit (system function &rest arguments)
  (:documentation "The operations that FUNCTION would do to SYSTEM when it is called with SYSTEM and ARGUMENTS, as a
fresh list that RUN-QUANTUM-CIRCUIT takes. FUNCTION is called, but SYSTEM stays as it was. So FUNCTION can't look at
the state on the way, and an OPERATION-ERROR is signalled when it tries, or when it measures."))

(defclass virtual-quantum-system (phi:quantum-system quantum-register)
  ((angle-tolerance :initarg :angle-tolerance :initform nil :reader system-angle-tolerance
                    :documentation "The tolerance of an angle that brings none, in radians, or NIL.")
   (noise :initarg :noise :initform nil
          :documentation "The NOISE-MODEL that QUANTUM-CHAOTIC applies, or NIL.")
   (written :initform :nothing :accessor %written
            :documentation "The operations that were written down so far, the last one first, or :NOTHING while
operations are done."))
  (:metaclass phi:blackfire-class)
  (:documentation "A quantum register of qubits that programs for PROTOCOL-PHI run on. Make
instances with MAKE-VIRTUAL-QUANTUM-SYSTEM, and those of a subclass with MAKE-INSTANCE and the same
keywords, and :START for the number of qubits or the quantum register to start from."))

(defgeneric %starting-quantum-register (start &rest options)
  (:documentation "A quantum register in the state that a system begins with, for START and the
OPTIONS of MAKE-QUANTUM-REGISTER."))

(defmethod %starting-quantum-register (start &rest options)
  "A new quantum register of START qubits. MAKE-QUANTUM-REGISTER refuses what is no number of
qubits."
  (apply #'make-quantum-register start options))

(defmethod %starting-quantum-register ((start quantum-register) &rest options)
  "START itself, whose qubits have their order and encoding."
  (when options
    (%refuse options "a system that starts from a quantum register keeps its order and its encoding"))
  start)

(defmethod initialize-instance :after ((system virtual-quantum-system)
                                       &key start seed (order nil order-p) (encoding nil encoding-p))
  "Begin with the state of START, a number of qubits or a quantum register, which stays as it is."
  (let ((tolerance (system-angle-tolerance system)))
    (unless (or (null tolerance)
                (and (realp tolerance) (plusp tolerance) (%rational-of tolerance)))
      (%refuse tolerance "an angle tolerance is a positive number of radians, or NIL")))
  (with-slots (noise) system
    (unless (typep noise '(or null noise-model))
      (%refuse noise "the noise of a system is what MAKE-NOISE-MODEL of BLACKFIRE/NOISE returns, or NIL")))
  (when seed
    (%check-seed seed))
  (%take-state system (apply #'%starting-quantum-register start
                             (append (when order-p (list :order order))
                                     (when encoding-p (list :encoding encoding))))
               seed)
  (with-slots (noise) system
    (when noise
      ;; This refuses a part on a qubit that SYSTEM has not.
      (noise-model-parts noise (quantum-register-qubits system)))))

(defun make-virtual-quantum-system (start &rest options &key seed order encoding angle-tolerance noise)
  "A virtual quantum system. START is a number of qubits, which are then all in the state |0>, or a quantum
register, whose state and bounds the new system takes and which stays as it is. SEED, ORDER and ENCODING are
those of MAKE-QUANTUM-REGISTER, and only a number of qubits takes the last two. ANGLE-TOLERANCE is how far off,
in radians, a turn may be that stands for an angle without a tolerance of its own. Without it such an
angle is refused unless it is exact, or *ANGLE-TOLERANCE* has a value. NOISE is a NOISE-MODEL of BLACKFIRE/NOISE. It acts
only where QUANTUM-CHAOTIC puts it: the gates of the system stay exact."
  (declare (ignore seed order encoding angle-tolerance noise))
  (apply #'make-instance 'virtual-quantum-system :start start options))

(defmethod system-noise ((system virtual-quantum-system))
  "The one that SYSTEM was made with."
  (or (slot-value system 'noise)
      (%refuse system "it has no noise: make it with :NOISE and a model of MAKE-NOISE-MODEL")))

;;; Doing operations, or writing them down

(defun %writing-p (system)
  "True while the operations that SYSTEM is asked for are written down and not done."
  (listp (%written system)))

(defun %write-down (system quantum-circuit)
  "Add the operations of the list QUANTUM-CIRCUIT to those that SYSTEM has written down, and return
SYSTEM."
  (unless (%proper-list-p quantum-circuit)
    (%refuse quantum-circuit "a quantum circuit is a list of operations"))
  (setf (%written system) (revappend quantum-circuit (%written system)))
  system)

(defun %with-tolerance (system function)
  "Call FUNCTION, of no arguments, with the angle tolerance of SYSTEM, if it has one of its own."
  (let ((*angle-tolerance* (or (system-angle-tolerance system) *angle-tolerance*)))
    (funcall function)))

(defmethod run-quantum-circuit ((system virtual-quantum-system) quantum-circuit)
  "Do the operations with the tolerance of SYSTEM, or write them down for FUNCTION-QUANTUM-CIRCUIT."
  (if (%writing-p system)
      (%write-down system quantum-circuit)
      (%with-tolerance system #'call-next-method)))

(defmethod sample-quantum-circuit ((system virtual-quantum-system) quantum-circuit)
  "Do the operations with the tolerance of SYSTEM, or write them down for FUNCTION-QUANTUM-CIRCUIT."
  (if (%writing-p system)
      (%write-down system quantum-circuit)
      (%with-tolerance system #'call-next-method)))

(defmethod sample-runs ((system virtual-quantum-system) quantum-circuit qubits number)
  "Runs with the tolerance of SYSTEM."
  (declare (ignorable quantum-circuit qubits number))
  (%with-tolerance system #'call-next-method))

(defmethod operation-outcomes ((system virtual-quantum-system) operation)
  "The outcomes with the tolerance of SYSTEM."
  (declare (ignorable operation))
  (%with-tolerance system #'call-next-method))

(defmethod quantum-register-hyperlattice :before ((system virtual-quantum-system))
  "Refuse to show a state that is not the one a function would find. Measurements and samples ask for it too."
  (when (%writing-p system)
    (%refuse 'quantum-register-hyperlattice "a function whose operations are written down, as a functor does, can't measure or look at the state, since nothing has been done to it yet")))

(defmethod function-quantum-circuit ((system virtual-quantum-system) function &rest arguments)
  "Call FUNCTION while SYSTEM writes down what it is asked for."
  (let ((outer (%written system)))
    (setf (%written system) '())
    (unwind-protect
         (progn (apply function system arguments)
                (reverse (%written system)))
      (setf (%written system) outer))))
