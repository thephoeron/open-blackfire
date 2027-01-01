;;;; tests/measured-noise.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of noise as an object, and of QUANTUM-CHAOTIC, which applies it. As in noise.lisp the reference is what noise does
;;; to a density matrix, by whole matrices and partial traces. The steps of a quantum circuit are found a second time from the
;;; longest chains of gates.

(defsuite measured-noise-checks :parent all
  :documentation "Noise as an object, the noise of a whole system, and the functor that applies it.")

;;; ------------------------------------------------------------------
;;; The reference
;;;
;;; A drawn model is a list of four: noise on each qubit as (NAME NUMBER) or NIL, parts and rules for gates, each noise in
;;; them as (NAME NUMBER), and the NOISE-MODEL made of them.

(defun after-gate (state drawn count)
  "STATE on COUNT qubits after DRAWN, a gate as DRAW-OPERATION returns it."
  (destructuring-bind (operation places matrix) drawn
    (declare (ignore operation))
    (let ((new (conjugated-by (embedded matrix places count) state)))
      (scaled (/ (trace-of state) (trace-of new)) new))))

(defun after-noise (state noise places count)
  "STATE on COUNT qubits after NOISE, a list (NAME NUMBER), on PLACES."
  (destructuring-bind (name number) noise
    (textbook-noise name places number state count)))

(defun after-each-noise (state noise places count)
  "STATE on COUNT qubits after NOISE on one qubit, a list (NAME NUMBER), on each of PLACES."
  (reduce (lambda (state place) (after-noise state noise (list place) count)) places :initial-value state))

(defun rule-for (drawn rules)
  "The noise that RULES add to the gate DRAWN, a list (NAME NUMBER), or NIL. The rules that name its qubits come first, then those with its name."
  (destructuring-bind ((name . arguments) places matrix) drawn
    (declare (ignore arguments matrix))
    (loop for key in (list (cons name places) name (length places))
          do (let ((rule (find key rules :key #'first :test #'equal)))
               (when rule (return (second rule)))))))

(defun after-rule (state drawn rules count)
  "STATE on COUNT qubits after what RULES add to the gate DRAWN."
  (let ((noise (rule-for drawn rules)))
    (if noise (after-each-noise state noise (second drawn) count) state)))

(defun chain-lengths (drawn)
  "For each gate of the list DRAWN, how many gates the longest chain has that ends with it, where neighbors in a chain share a qubit."
  (let ((lengths '()))
    (loop for (nil places) in drawn
          for k from 0
          do (push (1+ (reduce #'max (loop for (nil others) in (subseq drawn 0 k)
                                           for length in (reverse lengths)
                                           when (intersection places others) collect length)
                               :initial-value 0))
                   lengths))
    (reverse lengths)))

(defun by-operators (drawn model count)
  "The density matrix of the gates DRAWN on COUNT qubits, each followed by the noise of the drawn MODEL on its own qubits."
  (destructuring-bind (each parts rules noise-model) model
    (declare (ignore noise-model))
    (let ((state (reference-state count '())))
      (dolist (gate drawn state)
        (let ((places (second gate)))
          (setf state (after-rule (after-gate state gate count) gate rules count))
          (when each (setf state (after-each-noise state each places count)))
          (loop for ((name number) others) in parts
                for own = (remove-if-not (lambda (place) (member place places)) others)
                when own
                  ;; Two qubits are replaced with the chance 16/15 P, so each of them is, which is depolarizing by 3/4 of that.
                  do (setf state (after-noise state (list name (if (= (length own) (length others)) number (* 4/5 number)))
                                              own count))))))))

(defun by-system (drawn model count &optional (steps (chain-lengths drawn)))
  "The density matrix of the gates DRAWN on COUNT qubits with the noise of the drawn MODEL on all of them after each step. STEPS has the step of
each gate, from 1."
  (destructuring-bind (each parts rules noise-model) model
    (declare (ignore noise-model))
    (let ((state (reference-state count '())))
      (loop for step from 1 to (reduce #'max steps :initial-value 0)
            for gates = (loop for gate in drawn for number in steps when (= number step) collect gate)
            do (dolist (gate gates) (setf state (after-gate state gate count)))
               (dolist (gate gates) (setf state (after-rule state gate rules count)))
               (when each (setf state (after-each-noise state each (all-qubits count) count)))
               (loop for (noise places) in parts
                     do (setf state (after-noise state noise places count))))
      state)))

(defun draw-named-noise (arity prng)
  "Drawn noise on ARITY qubits as a list (NAME NUMBER), which loses no run."
  (loop for (nil name places number) = (draw-noise arity prng)
        when (and (= arity (length places)) (not (eq :lose name))) return (list name number)))

(defun model-of (each parts rules &rest options)
  "The drawn model with EACH, PARTS and RULES, whose noise model is made with OPTIONS."
  (flet ((named (noise arity)
           (append noise (when (= 2 arity) '(2)))))
    (list each parts rules
          (apply #'make-noise-model :each each
                                    :parts (loop for (noise places) in parts
                                                 collect (cons (make-noise-map (named noise (length places))) places))
                                    :gates (loop for (key noise) in rules collect (cons key noise))
                                    options))))

(defun draw-model (drawn count prng &rest options)
  "A drawn model for COUNT qubits, some of whose rules are for the gates DRAWN."
  (apply #'model-of
         (when (zerop (draw (integers 0 1) prng)) (draw-named-noise 1 prng))
         (loop repeat (draw (integers 0 2) prng)
               collect (let ((arity (draw (integers 1 (min 2 count)) prng)))
                         (list (draw-named-noise arity prng) (draw-qubits arity count prng))))
         (loop repeat (if drawn (draw (integers 0 3) prng) 0)
               collect (destructuring-bind ((name . arguments) places matrix) (draw (one-of drawn) prng)
                         (declare (ignore arguments matrix))
                         (list (draw (one-of (list (cons name places) name (length places))) prng)
                               (draw-named-noise 1 prng))))
         options))

(defun gates-and-model (count length)
  "A generator of up to LENGTH drawn gates on COUNT qubits with a drawn model."
  (make-generator (lambda (prng)
                    (let ((drawn (loop repeat (draw (integers 0 length) prng) collect (draw-operation count prng))))
                      (list drawn (draw-model drawn count prng))))
                  "drawn gates and noise"))

(defun program-of (drawn)
  "A program that does the gates DRAWN to a system."
  (lambda (system) (run-quantum-circuit system (mapcar #'first drawn))))

(defun state-with (function count model &rest arguments)
  "The density matrix of a new system of COUNT qubits with the drawn MODEL after FUNCTION of it and ARGUMENTS."
  (let ((system (make-virtual-quantum-system count :noise (fourth model))))
    (apply function system arguments)
    (state-of system)))

(defparameter *class* 'virtual-quantum-system
  "The signature that most of these tests give.")

(defun flips-at-once (chance)
  "Outcomes of noise that flips two qubits together with CHANCE, and leaves them otherwise."
  (list (cons (- 1 chance) (unit-matrix 4)) (cons chance (moves 3 2 1 0))))

;;; ------------------------------------------------------------------
;;; Both forms

(deftest noise-package-api
    (:suite measured-noise-checks
     :claim "BLACKFIRE/NOISE exports the names that its documentation lists, each with a docstring, and shares none with the other packages")
  (let ((names '()))
    (do-external-symbols (symbol "BLACKFIRE/NOISE") (push symbol names))
    (expect-equal '("AVERAGE-GATE-FIDELITY" "COMPOSE-NOISE-MAPS" "MAKE-NOISE-MAP" "MAKE-NOISE-MODEL" "MAKE-QUANTUM-PROCESS" "MOVE-NOISE-MODEL" "NOISE-MAP" "NOISE-MAP-BOUND"
                    "NOISE-MAP-DISTANCE" "NOISE-MAP-MATRIX" "NOISE-MAPS-EQUAL-P" "NOISE-MODEL" "NOISE-MODEL-EXCESS" "NOISE-MODEL-PARTS"
                    "PREPARED-QUANTUM-CIRCUIT" "QUANTUM-CIRCUIT-NOISE-MAP" "QUANTUM-CIRCUIT-STEPS" "QUANTUM-PROCESS"
                    "QUANTUM-PROCESS-CHOI-MATRIX" "QUANTUM-PROCESS-PAULI-MATRIX" "SAMPLED-NOISE" "SAMPLED-NOISE-MODEL" "SAMPLED-QUANTUM-PROCESS" "SYSTEM-NOISE" "SYSTEM-SETTINGS")
                  (sort (mapcar #'symbol-name names) #'string<))
    (dolist (name names)
      (expect (documentation name (if (fboundp name) 'function 'type)) (format nil "~S has a docstring" name))
      (dolist (package '("PROTOCOL-PHI" "BLACKFIRE/QUANTUM-REGISTER" "BLACKFIRE/SAMPLES" "BLACKFIRE/SYSTEM"))
        (expect (not (eq :external (nth-value 1 (find-symbol (symbol-name name) package))))
                (format nil "~S is no name of ~A" name package))))
    (expect (documentation (find-package "BLACKFIRE/NOISE") t) "the package has a docstring")))

(deftest both-forms-do-the-noise-of-the-model
    (:suite measured-noise-checks :trials 80 :evidence (:max-failure-rate 1/25)
     :claim "For up to 5 drawn gates on up to 3 qubits and a drawn model, QUANTUM-CHAOTIC without a signature gives the density matrix with noise on the qubits of each gate after it, and with one the density matrix with noise on every qubit after each step, both by whole matrices and exactly")
  (with-factors ((count (integers 1 3))
                 (seed (integers 0 1000000)))
    (destructuring-bind (drawn model) (draw (gates-and-model count 5) (make-prng seed))
      (let ((program (program-of drawn)))
        (observe :steps (reduce #'max (chain-lengths drawn) :initial-value 0))
        (expect (equalp (by-operators drawn model count)
                        (state-with (phi:quantum-chaotic program) count model))
                "noisy operators")
        (expect (equalp (by-system drawn model count)
                        (state-with (phi:quantum-chaotic program *class*) count model))
                "operators on a noisy system")
        (expect (equalp (by-system drawn model count (loop for nil in drawn for k from 1 collect k))
                        (state-with (phi:quantum-chaotic program *class*) count
                                    (model-of (first model) (second model) (third model) :steps :one-by-one)))
                "with one gate in a step")))))

(deftest forms-agree-when-no-qubit-waits
    (:suite measured-noise-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "When each step has a gate on every qubit, and each part of the noise is on the qubits of one gate of the step, both forms give the same state, exactly. Here a pair of qubits has gates of its own on both, and a third qubit has others")
  (with-factors ((seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (places (draw-qubits 3 3 prng))
           (pair (subseq places 0 2)))
      (flet ((moved (drawn on)
               (destructuring-bind ((name . arguments) old matrix) drawn
                 (let ((new (mapcar (lambda (qubit) (nth qubit on)) old)))
                   (list (list* name (append new (nthcdr (length old) arguments))) new matrix)))))
        (let* ((drawn (loop repeat (draw (integers 1 2) prng)
                            collect (moved (loop for gate = (draw-operation 2 prng)
                                                 when (= 2 (length (second gate))) return gate)
                                           pair)
                            collect (moved (draw-operation 1 prng) (last places))))
               (model (model-of (draw-named-noise 1 prng)
                                (list (list (draw-named-noise 2 prng) pair)
                                      (list (draw-named-noise 1 prng) (last pair))
                                      (list (draw-named-noise 1 prng) (last places)))
                                (list (list 2 (draw-named-noise 1 prng)))))
               (program (program-of drawn)))
          (expect (equalp (state-with (phi:quantum-chaotic program) 3 model)
                          (state-with (phi:quantum-chaotic program *class*) 3 model))))))))

(deftest forms-differ-as-the-note-says
    (:suite measured-noise-checks
     :claim "The numbers of the note on operators and systems. A Bell pair stays as it is beside a noisy X, with the chance 1, and beside an X on a noisy system with 181/200, for phase flips by 1/20. Flips by 1/10 of both qubits at once never break it, and flips of each do with the chance 9/50, though each qubit by itself has the same noise. A CNOT on two qubits is the same in both forms")
  (flet ((bell-state (system)
           (phi:h system 0)
           (phi:cnot system 0 1))
         (stays (system)
           ;; The mean of the projection onto (|00> + |11>)/root 2 on the qubits 0 and 1.
           (phi:cnot system 0 1)
           (phi:h system 0)
           (marginal (state-of system) '(0 1) '(0 0) 3)))
    (loop for (form chance) in `((() 1) ((,*class*) 181/200))
          do (let ((system (make-virtual-quantum-system 3 :noise (make-noise-model :each '(:phase-flip 1/20)))))
               (bell-state system)
               (funcall (apply #'phi:quantum-chaotic #'phi:x form) system 2)
               (expect-equal chance (stays system) :test #'exact-equal-p)))
    (loop for (options broken) in `(((:parts ((,(make-noise-map (flips-at-once 1/10)) 0 1))) 0)
                                    ((:each (:bit-flip 1/10)) 9/50))
          do (let ((states (loop for form in (list '() (list *class*))
                                 collect (let ((system (make-virtual-quantum-system
                                                        2 :noise (apply #'make-noise-model options))))
                                           (phi:h system 0)
                                           (funcall (apply #'phi:quantum-chaotic #'phi:cnot form) system 0 1)
                                           (state-of system)))))
               (expect (equalp (first states) (second states)) "no qubit waits")
               (expect-equal broken (exact-sum (aref (first states) 1 1) (aref (first states) 2 2))
                             :test #'exact-equal-p)))
    ;; Alone, each qubit has the same noise in both models.
    (let ((states (loop for options in `((:each (:bit-flip 1/10))
                                         (:parts ((,(make-noise-map (flips-at-once 1/10)) 0 1))))
                        collect (let ((system (make-virtual-quantum-system
                                               2 :noise (apply #'make-noise-model options))))
                                  ;; Flips show in |0>, and not after H.
                                  (funcall (phi:quantum-chaotic #'phi:z) system 0)
                                  (state-of system)))))
      (expect (equalp (first states) (second states))))))

(deftest long-programs-differ-more
    (:suite measured-noise-checks
     :claim "In a GHZ state made with one CNOT after another, with damping by 79/1600 on each qubit, all bits are equal with chances of 0.955 and 0.955 on 2 qubits, 0.914 and 0.896 on 3, and 0.843 and 0.764 on 5, in the two forms, to 3 places")
  (loop for (count alone whole) in '((2 955 955) (3 914 896) (5 843 764))
        do (flet ((program (system)
                    (phi:h system 0)
                    (loop for qubit from 1 below count do (phi:cnot system (1- qubit) qubit))))
             (loop for form in (list '() (list *class*))
                   for thousandths in (list alone whole)
                   do (let* ((state (state-with (apply #'phi:quantum-chaotic #'program form) count
                                                (list nil nil nil (make-noise-model :each '(:damp 79/1600)))))
                             (last (1- (expt 2 count))))
                        (expect-equal thousandths
                                      (round (* 1000 (exact-float (exact-sum (aref state 0 0) (aref state last last)))))))))))

(deftest moved-noise-is-the-same-noise
    (:suite measured-noise-checks :trials 40 :evidence (:max-failure-rate 1/12)
     :claim "A program on other qubits, with its noise model moved along by MOVE-NOISE-MODEL, gives the same state with its qubits renamed, in both forms, when noise is on every qubit there")
  (with-factors ((seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (new (draw-qubits 3 3 prng)))
      (destructuring-bind (drawn (each parts rules noise-model)) (draw (gates-and-model 3 4) prng)
        (let ((moved (loop for ((name . arguments) places) in drawn
                           collect (list* name (append (mapcar (lambda (qubit) (nth qubit new)) places)
                                                       (nthcdr (length places) arguments))))))
          (dolist (form (list '() (list *class*)))
            (let ((before (state-with (apply #'phi:quantum-chaotic (program-of drawn) form) 3
                                      (list each parts rules noise-model)))
                  (after (state-with (apply #'phi:quantum-chaotic (lambda (system) (run-quantum-circuit system moved)) form)
                                     3 (list nil nil nil (move-noise-model noise-model new)))))
              (flet ((renamed (index)
                       (with-bits 0 new (bits-at index '(0 1 2) 3) 3)))
                (expect (equalp before (table 8 8 (lambda (i j) (aref after (renamed i) (renamed j))))))))))))))

;;; ------------------------------------------------------------------
;;; Steps

(deftest steps-are-as-few-as-the-longest-chain
    (:suite measured-noise-checks :trials 200 :evidence (:max-failure-rate 1/60)
     :claim "QUANTUM-CIRCUIT-STEPS puts each drawn gate in the step that is the length of the longest chain of gates that ends with it, so gates of a step share no qubit and there are as few steps as the longest chain has gates, and noise goes with the last gate before it on its qubits")
  (with-factors ((count (integers 1 4))
                 (seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (drawn (loop repeat (draw (integers 0 10) prng) collect (draw-operation count prng)))
           (steps (quantum-circuit-steps (mapcar #'first drawn) count))
           (lengths (chain-lengths drawn)))
      (expect-equal (loop for step from 1 to (reduce #'max lengths :initial-value 0)
                          collect (loop for (operation) in drawn for length in lengths
                                        when (= length step) collect operation))
                    steps)))
  (expect-equal '() (quantum-circuit-steps '() 2))
  (expect-equal '(((:bit-flip 1 1/5) (:h 0) (:damp 0 9/25) (:h 1)) ((:cnot 0 1) (:reset 1 1/2)))
                (quantum-circuit-steps '((:bit-flip 1 1/5) (:h 0) (:damp 0 9/25) (:h 1) (:cnot 0 1) (:reset 1 1/2)) 2))
  (expect-equal '(((:x 0) (:x 1)) ((:controlled (0) (:x 2))))
                (quantum-circuit-steps '((:x 0) (:controlled (0) (:x 2)) (:x 1)) 3))
  (dolist (arguments '((((:h 2)) 2) (((:h 0) . 1) 2) (7 2) (((:h 0)) 0)))
    (expect-signals operation-error (apply #'quantum-circuit-steps arguments))))

(deftest a-program-is-its-pieces-when-no-gate-moves-up
    (:suite measured-noise-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "Two programs wrapped by themselves with a signature, one after the other, give the state of both wrapped at once when no gate of the second goes into a step of the first, and always with one gate in a step, and without a signature. Some that move up give another state")
  (with-factors ((seed (integers 0 1000000)))
    (let ((prng (make-prng seed)))
      (destructuring-bind (first model) (draw (gates-and-model 3 2) prng)
        (let* ((second (first (draw (gates-and-model 3 2) prng)))
               (both (append first second))
               (steps (reduce #'max (chain-lengths first) :initial-value 0))
               (stays-p (every (lambda (length) (> length steps)) (nthcdr (length first) (chain-lengths both)))))
          (flet ((same-p (model &rest form)
                   (flet ((wrapped (drawn) (apply #'phi:quantum-chaotic (program-of drawn) form)))
                     (equalp (state-with (wrapped both) 3 model)
                             (state-with (lambda (system)
                                           (funcall (wrapped first) system)
                                           (funcall (wrapped second) system))
                                         3 model)))))
            (observe :stays stays-p)
            (expect (or (not stays-p) (same-p model *class*)) "nothing moves up")
            (expect (same-p (model-of (first model) (second model) (third model) :steps :one-by-one) *class*)
                    "one gate in a step")
            (expect (same-p model) "noisy operators"))))))
  (let ((model (list nil nil nil (make-noise-model :each '(:damp 9/25)))))
    (flet ((state (&rest programs)
             (state-with (lambda (system)
                           (dolist (program programs)
                             (funcall (phi:quantum-chaotic (lambda (system) (run-quantum-circuit system program)) *class*)
                                      system)))
                         2 model)))
      (expect (not (equalp (state '((:x 0) (:x 1))) (state '((:x 0)) '((:x 1))))) "a gate that moves up"))))

(deftest steps-can-be-given
    (:suite measured-noise-checks
     :claim "A noise model takes a function for the steps, which gets the operations and the number of qubits, and refuses steps that leave out, add or reorder operations on a qubit, or have two gates on one, with the state as it was")
  (let ((quantum-circuit '((:x 0) (:x 1) (:cnot 0 1))))
    (flet ((state (steps)
             (let ((system (make-virtual-quantum-system
                            2 :noise (make-noise-model :each '(:damp 9/25)
                                                       :steps (lambda (given qubits)
                                                                (and (equal given quantum-circuit) (= 2 qubits) steps))))))
               (handler-case (funcall (phi:quantum-chaotic (lambda (system) (run-quantum-circuit system quantum-circuit))
                                                           *class*)
                                      system)
                 (operation-error () (values :refused (state-of system)))
                 (:no-error (result) (declare (ignore result)) (state-of system)))))
           (by-hand (&rest quantum-circuit)
             (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit))))
      (expect (equalp (state '(((:x 1)) () ((:x 0)) ((:cnot 0 1))))
                      (by-hand '(:x 1) '(:damp 0 9/25) '(:damp 1 9/25) '(:x 0) '(:damp 0 9/25) '(:damp 1 9/25)
                               '(:cnot 0 1) '(:damp 0 9/25) '(:damp 1 9/25)))
              "gates that don't share a qubit can go in another order, and an empty step takes no time")
      (dolist (wrong '(() (((:x 0) (:x 1))) (((:x 0) (:x 1)) ((:cnot 0 1)) ((:x 0))) (((:cnot 0 1)) ((:x 0) (:x 1)))
                       (((:x 0) (:x 1) (:cnot 0 1))) (((:x 0) (:x 1) . 1)) 7))
        (multiple-value-bind (answer state) (state wrong)
          (expect-equal :refused answer :description (format nil "~S" wrong))
          (expect (equalp (by-hand) state) "the state stays"))))))

;;; ------------------------------------------------------------------
;;; The functor

(defclass damped-system (virtual-quantum-system)
  ()
  (:metaclass phi:blackfire-class)
  (:documentation "A system whose class has the noise."))

(defmethod system-noise ((system damped-system))
  "Damping of every qubit."
  (make-noise-model :each '(:damp 9/25)))

(defclass flipped-system (virtual-quantum-system)
  ()
  (:metaclass phi:blackfire-class)
  (:default-initargs :noise (make-noise-model :each '(:bit-flip 1/7)))
  (:documentation "A system whose noise comes with its class, and which has an X of its own."))

(defmethod phi:pauli-x ((system flipped-system) qubit)
  "A Y, so that a test can see that this method was taken."
  (apply-operation system (list :y qubit)))

(deftest classes-have-their-noise
    (:suite measured-noise-checks
     :claim "A system of a subclass has the noise of its class, by a method of SYSTEM-NOISE or by :DEFAULT-INITARGS, and its own methods, also when the signature names the class above. A signature of the subclass refuses systems of the class above, with the state as it was")
  (flet ((by-hand (&rest quantum-circuit)
           (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit))))
    (loop for (class . expected) in `((damped-system (:h 0) (:damp 0 9/25) (:damp 1 9/25))
                                      (flipped-system (:h 0) (:bit-flip 0 1/7) (:bit-flip 1 1/7)))
          do (dolist (signature (list class (find-class class) *class* (list class) (list *class* t) 'phi:quantum-system))
               (let ((system (make-instance class :start 2)))
                 (funcall (phi:quantum-chaotic #'phi:h signature) system 0)
                 (expect (equalp (apply #'by-hand expected) (state-of system)) (format nil "~S ~S" class signature)))))
    (let ((system (make-instance 'flipped-system :start 2)))
      (funcall (phi:quantum-chaotic #'phi:h) system 1)
      (funcall (phi:quantum-chaotic #'phi:x *class*) system 1)
      (expect (equalp (by-hand '(:h 1) '(:bit-flip 1 1/7) '(:y 1) '(:bit-flip 0 1/7) '(:bit-flip 1 1/7)) (state-of system))
              "the X of the subclass"))
    (let ((system (make-virtual-quantum-system 2 :noise (make-noise-model :each '(:damp 9/25)))))
      (expect-signals operation-error (funcall (phi:quantum-chaotic #'phi:h 'damped-system) system 0))
      (expect (equalp (by-hand) (state-of system)) "the state stays"))))

(defgeneric two-gates (system first second)
  (:documentation "A program of two arguments after the system, for signatures of more than one class."))

(defmethod two-gates ((system virtual-quantum-system) (first integer) (second integer))
  "H on FIRST and X on SECOND."
  (phi:h system first)
  (phi:x system second))

(deftest signatures-choose-a-method
    (:suite measured-noise-checks
     :claim "Every gate of PROTOCOL-PHI and every other name takes the class of a system as its signature, and gives the state that noise written in by hand gives. A signature without a method, that is no class, or that begins with no class of quantum systems, is refused when the functor is called")
  (let ((model (make-noise-model :each '(:bit-flip 1/7))))
    (loop for (name arity number) in *phi-gates*
          for arguments = (append (loop for qubit below arity collect qubit) (loop repeat number collect '(:pi 1/2)))
          do (let* ((system (make-virtual-quantum-system (1+ arity) :noise model))
                    (plain (make-virtual-quantum-system (1+ arity))))
               (apply (phi:quantum-chaotic (fdefinition name) *class*) system arguments)
               (apply (fdefinition name) plain arguments)
               (loop for qubit to arity do (apply-operation plain (list :bit-flip qubit 1/7)))
               (expect (equalp (state-of plain) (state-of system)) (format nil "~S is one step" name))))
    (loop for (name) in *phi-other-names*
          unless (member name '(phi:m phi:ndm))
            do (expect (typep (phi:quantum-chaotic (fdefinition name) *class*) 'function) (format nil "~S" name)))
    (let ((system (make-virtual-quantum-system 3 :noise model))
          (plain (run-quantum-circuit (make-quantum-register 3) '((:h 0) (:x 1) (:bit-flip 0 1/7) (:bit-flip 1 1/7) (:bit-flip 2 1/7)))))
      (funcall (phi:quantum-chaotic #'two-gates (list *class* 'integer 'integer)) system 0 1)
      (expect (equalp (state-of plain) (state-of system)) "a signature of three classes")))
  (dolist (arguments (list (list #'phi:hadamard 'phi:quantum-system) (list #'phi:h 'integer) (list #'phi:h t)
                           (list #'phi:h "VIRTUAL-QUANTUM-SYSTEM") (list #'phi:h 'no-such-class) (list #'phi:h nil)
                           (list #'phi:h 7) (list #'phi:h (list* *class* t)) (list #'phi:h (list *class* t t))
                           (list #'two-gates (list *class* 'symbol)) (list #'two-gates (list *class* t))
                           (list #'print *class* *class*) (list #'phi:h *class* 1)))
    (expect-signals operation-error (apply #'phi:quantum-chaotic arguments)
                    :description (format nil "~S" arguments)))
  (expect (typep (phi:quantum-chaotic #'print *class*) 'function) "a plain function has no methods to look for"))

(deftest noisy-functions-are-refused-or-done
    (:suite measured-noise-checks
     :claim "QUANTUM-CHAOTIC takes what the other functors return, a gate with its controls being one gate. The other functors refuse a noisy function, and QUANTUM-CHAOTIC does, and so does a system without noise, with the state as it was")
  (let ((model (make-noise-model :each '(:damp 9/25) :gates '((2 :phase-flip 1/3)))))
    (flet ((fresh () (make-virtual-quantum-system 4 :noise model))
           (by-hand (&rest quantum-circuit)
             (state-of (run-quantum-circuit (make-quantum-register 4) quantum-circuit)))
           (program (system) (phi:h system 0) (phi:s-gate system 0)))
      (let ((damped (loop for qubit below 4 collect (list :damp qubit 9/25))))
        (let ((system (fresh)))
          (funcall (phi:quantum-chaotic (phi:adjoint #'program) *class*) system)
          (expect (equalp (apply #'by-hand (append '((:sdg 0)) damped '((:h 0)) damped)) (state-of system)) "ADJOINT"))
        (let ((system (fresh)))
          (phi:h system 1)
          (funcall (phi:quantum-chaotic (phi:controlled #'phi:x) *class*) system 1 0)
          (expect (equalp (apply #'by-hand (append '((:h 1) (:cnot 1 0) (:phase-flip 0 1/3) (:phase-flip 1 1/3)) damped))
                          (state-of system))
                  "CONTROLLED"))
        (let ((system (fresh)))
          (funcall (phi:quantum-chaotic (phi:doubled #'phi:h) *class*) system '((0 2)) 0)
          (expect (equalp (apply #'by-hand (append '((:h 0) (:h 2)) damped)) (state-of system)) "DOUBLED"))
        (let ((system (fresh)))
          (funcall (phi:quantum-chaotic (phi:doubled #'phi:h)) system '((0 2)) 0)
          (expect (equalp (by-hand '(:h 0) '(:damp 0 9/25) '(:h 2) '(:damp 2 9/25)) (state-of system))
                  "DOUBLED without a signature")))
      (dolist (form (list '() (list *class*)))
        (let ((noisy (apply #'phi:quantum-chaotic #'phi:x form)))
          (loop for (name function . arguments) in `(("ADJOINT" ,(phi:adjoint noisy) 0)
                                                     ("CONTROLLED" ,(phi:controlled noisy) 1 0)
                                                     ("HERMITIAN" ,(phi:hermitian noisy) 1 0)
                                                     ("DOUBLED" ,(phi:doubled noisy) ((0 1)) 0))
                do (let ((system (fresh)))
                     (expect-signals operation-error (apply function system arguments) :description name)
                     (expect (equalp (by-hand) (state-of system)) "the state stays")))
          (expect-signals operation-error (phi:quantum-chaotic noisy))
          (expect-signals operation-error (phi:quantum-chaotic noisy *class*))
          (let ((system (make-virtual-quantum-system 4)))
            (expect-signals operation-error (system-noise system))
            (expect-signals operation-error (funcall noisy system 0))
            (expect (equalp (by-hand) (state-of system)) "without noise the state stays"))))
      ;; Noise of the program's own stays, and gets no more.
      (flet ((damping (system) (apply-operation system '(:reset 0 1/2))))
        (expect-equal '((:reset 0 1/2)) (function-quantum-circuit (fresh) (phi:quantum-chaotic #'damping *class*)))
        (expect-equal '((:reset 0 1/2)) (function-quantum-circuit (fresh) (phi:quantum-chaotic #'damping)))))))

(deftest noisy-programs-in-radians
    (:suite measured-noise-checks
     :claim "A noisy function takes angles in radians on a system with a tolerance, and U, U[2] and U[3] have the noise once, as one gate does")
  (let ((model (make-noise-model :each '(:damp 9/25))))
    (multiple-value-bind (turn bound) (nearest-turn 0.3d0 1/1000)
      (dolist (form (list '() (list *class*)))
        (let ((system (make-virtual-quantum-system 1 :noise model :angle-tolerance 1/1000)))
          (funcall (apply #'phi:quantum-chaotic #'phi:r[x] form) system 0 0.3d0)
          (expect (equalp (state-of (run-quantum-circuit (make-quantum-register 1) (list (list :rx 0 turn) '(:damp 0 9/25))))
                          (state-of system)))
          (expect-equal bound (quantum-register-error-bound system)))
        (loop for (name . angles) in '((phi:u 1/3 1/2 1/4) (phi:u[2] 1/2 1/4) (phi:u[3] 1/3 1/2 1/4))
              do (expect-equal 2 (length (apply #'function-quantum-circuit
                                                (make-virtual-quantum-system 1 :noise model)
                                                (apply #'phi:quantum-chaotic (fdefinition name) form)
                                                0 (loop for angle in angles collect (list :half-tangent angle))))
                               :description (format nil "~S and its noise" name)))))))

(deftest runs-of-noisy-programs-agree
    (:suite measured-noise-checks
     :claim "The quantum circuit of a noisy program goes into SAMPLE-RUNS: of 20,000 runs of a GHZ program on 3 qubits as many have equal bits as its exact chance allows, 1 time in a million excepted")
  (let ((system (make-virtual-quantum-system 3 :noise (make-noise-model :each '(:damp 9/25)) :seed 7))
        (program (phi:quantum-chaotic (lambda (system) (run-quantum-circuit system *ghz*)) *class*)))
    (let* ((quantum-circuit (function-quantum-circuit system program))
           (state (state-of (run-quantum-circuit (make-quantum-register 3) quantum-circuit)))
           (counts (sample-runs system quantum-circuit '(0 1 2) 20000)))
      (expect (agrees-p (loop for (bits . number) in counts
                              when (= 1 (length (remove-duplicates bits))) sum number)
                        20000
                        (exact-sum (aref state 0 0) (aref state 7 7)))))))

;;; ------------------------------------------------------------------
;;; Noise as an object, and what is refused

(deftest noise-maps-are-noise
    (:suite measured-noise-checks
     :claim "A noise map is made of a name with its parameters, outcomes, a quantum operation, or a gate, and does what these do. It is never a gate, so it takes no step. What does no more than part of the noise to one qubit is that part with the others in the even mixture")
  (loop for (noise . operations) in `(((:damp 9/25) (:damp 0 9/25)) ((:depolarize 1/50 2) (:depolarize 0 1 1/50))
                                      (,(find-gate :x) (:x 0)) (,(find-operation :reset 1/3) (:reset 0 1/3))
                                      (,(flips-at-once 1/10) (,(make-quantum-operation (flips-at-once 1/10)) 0 1)))
        for map = (make-noise-map noise)
        for places = (all-qubits (quantum-operation-qubits map))
        do (flet ((state (operations)
                    (state-of (run-quantum-circuit (make-quantum-register 2) (append '((:ry 0 (:half-tangent 1/3)) (:cnot 0 1))
                                                                                    operations)))))
             (expect (typep map 'noise-map))
             (expect (not (typep map 'gate)))
             (expect (eq map (make-noise-map map)))
             (expect (equalp (state operations) (state (list (cons map places)))))
             (expect-equal 1 (length (quantum-circuit-steps `((:h 0) (,map ,@places)) 2)))))
  ;; A CNOT as noise of two qubits: its target alone is flipped half of the time, and its control alone loses its phase.
  (loop for (qubit expected) in '((1 (:bit-flip 1 1/2)) (0 (:phase-flip 0 1/2)))
        do (let ((system (make-virtual-quantum-system 2 :noise (make-noise-model :parts '((:cnot 0 1))))))
             (funcall (phi:quantum-chaotic #'phi:r[y]) system qubit '(:half-tangent 1/3))
             (expect (equalp (state-of (run-quantum-circuit (make-quantum-register 2)
                                                            (list (list :ry qubit '(:half-tangent 1/3)) expected)))
                             (state-of system))))))

(deftest wrong-noise-models-are-refused
    (:suite measured-noise-checks
     :claim "Malformed noise, parts, rules, steps and qubits signal an OPERATION-ERROR, and so does a system without a qubit that a part has")
  (dolist (noise (list 7 nil "damp" '(:damp) '(:no-such-noise 1/2) '(:damp . 1/2) '((1/2 . 7)) (find-gate :rx '(:radians 1 1/100))
                       (list (cons 2 (unit-matrix 2)))))
    (expect-signals operation-error (make-noise-map noise) :description (format nil "~S" noise)))
  (dolist (options (list '(:each (:depolarize 1/2 2)) '(:each 7) '(:parts 7) '(:parts ((:damp 0))) '(:parts (((:damp 1/2) 0)))
                         '(:parts ((:cnot 0 0))) '(:gates ((:cnot))) '(:gates (((:cnot) :damp 9/25))) '(:gates ((0 :damp 9/25)))
                         '(:gates ((nil :damp 9/25))) '(:gates (7)) '(:gates ((:cnot :damp 9/25) . 7))
                         '(:steps :latest) '(:steps nil)))
    (expect-signals operation-error (apply #'make-noise-model options) :description (format nil "~S" options)))
  (let ((model (make-noise-model :parts '((:damp 2 9/25)) :gates '(((:cnot 0 1) :damp 9/25) (:h :depolarize 1/9 2)))))
    (expect-signals operation-error (make-virtual-quantum-system 2 :noise model))
    (expect-signals operation-error (make-virtual-quantum-system 2 :noise '(:damp 9/25)))
    (expect-signals operation-error (noise-model-parts model 2))
    (expect-signals operation-error (noise-model-parts model 0))
    (expect-equal 1 (length (noise-model-parts model 3)))
    (dolist (qubits '((0 1) (0 0 1) (0 1 -1) 7 (0 1 a)))
      (expect-signals operation-error (move-noise-model model qubits) :description (format nil "~S" qubits)))
    (expect-equal '(5) (rest (first (noise-model-parts (move-noise-model model '(3 4 5)) 6))))
    (let ((system (make-virtual-quantum-system 3 :noise model)))
      (expect-signals operation-error (funcall (phi:quantum-chaotic #'phi:h) system 0)
                      :description "a rule for two qubits and a gate on one")
      (expect (search "1 other part, 2 rules" (prin1-to-string (system-noise system))) "it prints what it has"))))
