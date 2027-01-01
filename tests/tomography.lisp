;;;; tests/tomography.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the tomography of states and processes: the forms of a process, fidelities, and what is found from samples. All samples are simulated, most of them drawn with fixed
;;; seeds. The references are written here: products of Pauli matrices as matrices, density matrices of Bell pairs from the quantum register, and the estimate of the
;;; release before this one.

(defsuite tomography-checks :parent all
  :documentation "Fidelities, processes as objects, and processes from samples.")

(defun exact-trace-of-product (first second)
  "The trace of the product of the exact matrices FIRST and SECOND."
  (let ((sum 0))
    (dotimes (i (array-dimension first 0) sum)
      (dotimes (j (array-dimension first 0))
        (setf sum (exact-sum sum (exact-product (aref first i j) (aref second j i))))))))

(defun same-exactly-p (first second)
  "True when the matrices FIRST and SECOND have the same exact numbers."
  (and (equal (array-dimensions first) (array-dimensions second))
       (loop for k below (array-total-size first)
             always (exact-equal-p (row-major-aref first k) (row-major-aref second k)))))

(defun with-losses (count prng)
  "Drawn operations on COUNT qubits, some of which lose runs."
  (append (draw-noisy-operations count 3 prng)
          (when (zerop (draw (integers 0 1) prng))
            (list (list :lose (draw (integers 0 (1- count)) prng) (draw (one-of '(1/2 1/10)) prng))))
          (when (zerop (draw (integers 0 1) prng))
            ;; A filter that lets |1> through in 1 of 4 runs.
            (list (list (make-noise-map '((1 . #2A((1 0) (0 1/2))))) 0)))))

;;; ------------------------------------------------------------------
;;; Processes as objects

(deftest forms-of-a-process-give-each-other-back
    (:suite tomography-checks :trials 40 :evidence (:max-failure-rate 1/12)
     :claim "For drawn operations on 1 or 2 qubits, some with the root of 2 and some that lose runs, the Choi matrix over the dimension is the density matrix that the process leaves of Bell pairs times the chance that a run gets through, exactly. The process that MAKE-QUANTUM-PROCESS makes of any of its three matrices is equal to the first")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)))
    (let* ((process (make-quantum-process (quantum-circuit-noise-map (with-losses count (make-prng seed)) count)))
           (choi (quantum-process-choi-matrix process))
           (pairs (bell-pairs-after process))
           (through 0))
      (dotimes (i (array-dimension choi 0))
        (setf through (exact-sum through (aref choi i i))))
      (expect (same-exactly-p choi (table (array-dimension choi 0) (array-dimension choi 1)
                                          (lambda (i j) (exact-product through (aref pairs i j))))))
      (expect (noise-maps-equal-p process (make-quantum-process choi :form :choi)))
      (expect (noise-maps-equal-p process (make-quantum-process (quantum-process-pauli-matrix process) :form :pauli)))
      (expect (noise-maps-equal-p process (make-quantum-process (noise-map-matrix process)))))))

(deftest pauli-matrices-of-known-gates
    (:suite tomography-checks
     :claim "The Pauli transfer matrices of H, S, T and CNOT are those of the textbooks, in the order 1, X, Y, Z with the first qubit first, and those of damping and of a drawn noisy quantum circuit are the means of a sum over whole matrices")
  (let ((half (make-root-two-number 0 1/2)))
    (loop for (gate matrix) in (list '((:h 0) #2A((1 0 0 0) (0 0 0 1) (0 0 -1 0) (0 1 0 0)))
                                     '((:s 0) #2A((1 0 0 0) (0 0 -1 0) (0 1 0 0) (0 0 0 1)))
                                     (list '(:t 0) (table 4 4 (lambda (i j)
                                                                (cond ((member (list i j) '((1 1) (2 1) (2 2)) :test #'equal) half)
                                                                      ((equal (list i j) '(1 2)) (exact-product -1 half))
                                                                      ((= i j) 1)
                                                                      (t 0)))))
                                     '((:damp 0 9/25) #2A((1 0 0 0) (0 4/5 0 0) (0 0 4/5 0) (9/25 0 0 16/25))))
          do (expect (same-exactly-p matrix (quantum-process-pauli-matrix (make-quantum-process (list gate)))) (format nil "~S" gate))))
  ;; CNOT takes the products 1 to 15 to these, with a minus for XZ and YY, whose numbers are 7 and 10.
  (let ((images '(0 1 14 15 5 4 11 10 9 8 7 6 12 13 2 3)))
    (expect (same-exactly-p (table 16 16 (lambda (a b)
                                           (if (= a (nth b images)) (if (member b '(7 10)) -1 1) 0)))
                            (quantum-process-pauli-matrix (make-quantum-process '(:cnot 0 1))))
            "CNOT"))
  (let ((process (make-quantum-process '((:t 0) (:ising 0 1 (:half-tangent 1/3)) (:damp 1 9/25)))))
    ;; LETTER-LISTS has the first qubit as the lowest digit.
    (flet ((turned (number) (+ (* 4 (mod number 4)) (floor number 4))))
      (let ((means (mean-table (noise-map-matrix process))))
        (expect (< (table-gap (table 16 16 (lambda (a b) (aref means (turned a) (turned b)))) (as-floats (quantum-process-pauli-matrix process))) 1d-12))))))

(deftest fidelities-are-overlaps-of-bell-pairs
    (:suite tomography-checks :trials 40 :evidence (:max-failure-rate 1/12)
     :claim "FIDELITY of a drawn process on 1 or 2 qubits, one that may lose runs, and of drawn gates is the trace of the product of the two states of Bell pairs, and the trace of the first one, exactly. AVERAGE-GATE-FIDELITY is the mean probability of the right state over the eigenstates of X, Y and Z for one qubit, which is that over all states")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (process (make-quantum-process (quantum-circuit-noise-map (with-losses count prng) count)))
           (gates (loop repeat (draw (integers 1 3) prng)
                        collect (if (zerop (draw (integers 0 1) prng)) (list :t 0) (first (draw-operation count prng)))))
           (goal (bell-pairs-after (make-noise-map (quantum-circuit-noise-map gates count))))
           (choi (quantum-process-choi-matrix process))
           (trace 0))
      (dotimes (i (array-dimension choi 0))
        (setf trace (exact-sum trace (aref choi i i))))
      (multiple-value-bind (fidelity through) (fidelity process gates)
        (expect-equal (exact-trace-of-product choi goal) fidelity :test #'exact-equal-p)
        (expect-equal trace through :test #'exact-equal-p))
      (when (= 1 count)
        (let ((sum 0))
          (dolist (axis '(:x :y :z))
            (dolist (bit '(0 1))
              (let* ((before (prepared-quantum-circuit (list axis) (list bit)))
                     (start (state-of (run-quantum-circuit (make-quantum-register 1) before)))
                     (matrix (noise-map-matrix process))
                     (right (state-of (run-quantum-circuit (make-quantum-register 1) (append before gates))))
                     (after (table 2 2 (lambda (i j)
                                         (let ((entry 0))
                                           (dotimes (k 4 entry)
                                             (setf entry (exact-sum entry (exact-product (aref matrix (+ (* 2 i) j) k) (row-major-aref start k))))))))))
                (setf sum (exact-sum sum (exact-trace-of-product after right))))))
          (expect-equal (exact-quotient sum 6) (average-gate-fidelity process gates) :test #'exact-equal-p))))))

(deftest measured-gates-take-a-step
    (:suite tomography-checks
     :claim "A QUANTUM-PROCESS in place of a CNOT takes a step, so that the qubit that waits has its noise meanwhile, and the state is the one of the CNOT with its noise by name. The same as a NOISE-MAP takes none. A noise model takes a process as noise, and as the key of a rule for it")
  (let* ((operations '((:cnot 0 1) (:damp 0 9/25)))
         (process (make-quantum-process operations))
         (model (list nil nil nil (make-noise-model :each '(:phase-flip 1/20)))))
    (flet ((program (step) (lambda (system) (run-quantum-circuit system (append '((:h 0) (:h 2)) step '((:h 0))))))
           (steps (step) (length (quantum-circuit-steps (append '((:h 0) (:h 2)) step '((:h 0))) 3))))
      (expect-equal 3 (steps (list (list process 0 1))))
      (expect-equal 3 (steps '((:cnot 0 1))))
      (expect-equal 2 (steps (list (list (make-noise-map process) 0 1))))
      (expect (same-exactly-p (state-with (phi:quantum-chaotic (program operations) *class*) 3 model)
                              (state-with (phi:quantum-chaotic (program (list (list process 0 1))) *class*) 3 model)))
      (expect (not (same-exactly-p (state-with (phi:quantum-chaotic (program operations) *class*) 3 model)
                                   (state-with (phi:quantum-chaotic (program (list (list (make-noise-map process) 0 1))) *class*) 3 model)))))
    (let ((rule (list nil nil nil (make-noise-model :gates (list (cons process '(:bit-flip 1/10)))))))
      (expect (same-exactly-p (state-of (run-quantum-circuit (make-quantum-register 2) (append '((:h 0)) operations '((:bit-flip 0 1/10) (:bit-flip 1 1/10)))))
                              (state-with (phi:quantum-chaotic (lambda (system) (run-quantum-circuit system (list '(:h 0) (list process 0 1)))) *class*) 2 rule))))
    (expect (typep (first (first (noise-model-parts (make-noise-model :parts (list (list process 0 1))) 2))) 'noise-map))))

(deftest processes-are-made-and-refused
    (:suite tomography-checks
     :claim "MAKE-QUANTUM-PROCESS takes gates, quantum circuits, names of noise, outcomes, operations and matrices, and returns a process that is no gate and no noise map. It keeps the bound of a process from samples unless another is given, and so does MAKE-NOISE-MAP. What is none of these, or is no process, is an OPERATION-ERROR, and a process can have no control and no inverse")
  (let ((half (make-quantum-process '(:damp 9/25) :bound 1/10 :chance 1/1000)))
    (dolist (process (list half (make-quantum-process '(:cnot 1 0)) (make-quantum-process '((:h 0) (:depolarize 1 1/10)))
                           (make-quantum-process '(:depolarize 1/50 2)) (make-quantum-process '((1/2 . #2A((1 0) (0 1))) (1/2 . #2A((0 1) (1 0)))))
                           (make-quantum-process (find-gate :h)) (make-quantum-process '(:controlled (1) (:x 0)))
                           (make-quantum-process (unit-matrix 4))))
      (expect (typep process 'quantum-process))
      (expect (not (typep process '(or gate noise-map))))
      (expect (eq process (make-quantum-process process)))
      (expect-signals operation-error (run-quantum-circuit (make-quantum-register 4) (list (list :adjoint (list* process (if (= 1 (quantum-operation-qubits process)) '(0) '(0 1)))))))
      (expect-signals operation-error (run-quantum-circuit (make-quantum-register 4) (list (list :controlled '(3) (list* process (if (= 1 (quantum-operation-qubits process)) '(0) '(0 1))))))))
    (expect-values '(1/10 1/1000) (noise-map-bound (make-noise-map half)))
    (expect-values '(1/10 1/1000) (noise-map-bound (make-quantum-process (make-noise-map half))))
    (expect-values '(1/5 1/1000) (noise-map-bound (make-quantum-process half :bound 1/5 :chance 1/1000)))
    (expect (noise-maps-equal-p half (make-noise-map half)))
    (let ((composed (compose-noise-maps (make-noise-map '(:bit-flip 1/10)) half)))
      (expect (not (typep composed 'noise-map)))
      (expect-equal 1/1000 (nth-value 1 (noise-map-bound composed)))
      (expect (typep (compose-noise-maps (make-noise-map '(:bit-flip 1/10)) (make-noise-map half)) 'noise-map)))
    (expect-equal (quantum-register-sampling-bound (run-quantum-circuit (make-quantum-register 1) (list (list half 0)))) 1/5)
    (expect-signals operation-error (average-gate-fidelity half '(:damp 0 9/25)))
    (expect-signals operation-error (fidelity half '(:cnot 0 1))))
  (loop for arguments in '((7) (()) ((:cnot 0 3)) ((:rx 0 (:cos 1/3))) ((:h 0) :form :choi) (#2A((1 0) (0 1)) :form :chi) (#2A((1 0) (0 1)))
                           (#2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 -1)) :form :pauli) (#2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1)) :form :choi)
                           (#2A((1.0 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1))))
        do (expect-signals operation-error (apply #'make-quantum-process arguments) :description (format nil "~S" arguments))))

;;; ------------------------------------------------------------------
;;; Two given states

(deftest fidelities-of-quantum-registers
    (:suite tomography-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "FIDELITY of a drawn state, pure or mixed, and a drawn pure one of 1 to 3 qubits, with the root of 2 or without, is the trace of the product of their density matrices, exactly, in both directions and whatever the orders of the qubits are. QUANTUM-REGISTER-DISTANCE is their trace distance, rounded up by a millionth at most")
  (with-factors ((count (integers 1 3)) (seed (integers 0 1000000)) (order-p (booleans)))
    (let* ((prng (make-prng seed))
           (noisy (draw-noisy-operations count 5 prng))
           (gates (loop repeat (draw (integers 0 5) prng)
                        collect (if (zerop (draw (integers 0 2) prng))
                                    (list (draw (one-of '(:h :t)) prng) (draw (integers 0 (1- count)) prng))
                                    (first (draw-operation count prng)))))
           (first (run-quantum-circuit (make-quantum-register count) noisy))
           (pure (run-quantum-circuit (make-quantum-register count) gates))
           (turned (run-quantum-circuit (make-quantum-register count :order (when order-p (reverse (all-qubits count)))) gates))
           (expected (exact-trace-of-product (state-of first) (state-of pure)))
           (distance (trace-distance (as-floats (state-of first)) (as-floats (state-of pure)))))
      (expect-equal expected (fidelity first turned) :test #'exact-equal-p)
      (expect-equal expected (fidelity turned first) :test #'exact-equal-p)
      (expect-equal 1 (fidelity turned turned) :test #'exact-equal-p)
      (expect (<= -1d-9 (- (quantum-register-distance first turned) distance) 1.1d-6) (format nil "~F" distance))
      (expect-equal 0 (quantum-register-distance pure pure)))))

(deftest large-and-wrong-pairs-of-states
    (:suite tomography-checks
     :claim "The fidelity of GHZ states of 40 qubits, one with a turned phase, is exact, and so is their distance. Two mixed states, quantum registers of different sizes, and mixed states of too many qubits for a distance are an OPERATION-ERROR, and equal mixed states are at the distance 0")
  (let ((ghz (run-quantum-circuit (make-quantum-register 40) (chain 40)))
        (turned (run-quantum-circuit (make-quantum-register 40) (append (chain 40) '((:t 7))))))
    (expect-equal (make-root-two-number 1/2 1/4) (fidelity ghz turned) :test #'exact-equal-p)
    (expect (<= 0 (- (quantum-register-distance ghz turned) (sqrt (- 1/2 (/ (sqrt 2d0) 4)))) 1.1d-6))
    (expect-equal 0 (quantum-register-distance ghz ghz)))
  (let ((mixed (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:depolarize 0 1/10))))
        (many (run-quantum-circuit (make-quantum-register 9) '((:depolarize 0 1/10)))))
    (expect-equal 0 (quantum-register-distance mixed mixed))
    (expect-signals operation-error (fidelity mixed mixed))
    (expect-signals operation-error (fidelity mixed (make-quantum-register 3)))
    (expect-signals operation-error (quantum-register-distance mixed (make-quantum-register 3)))
    (expect-signals operation-error (quantum-register-distance many many))))

;;; ------------------------------------------------------------------
;;; The fidelity from counts

(defun gates-of (target)
  "The list of the gates of TARGET, one gate or a list of them."
  (if (consp (first target)) target (list target)))

(defparameter *known-states*
  '((2 ((:h 0) (:cnot 0 1)) 3) (3 ((:h 0) (:cnot 0 1) (:cnot 1 2)) 5) (1 ((:h 0) (:t 0)) 2)
    (2 ((:h 0) (:t 0) (:cnot 0 1) (:h 1) (:t 1) (:h 1)) 8))
  "Lists of a number of qubits, a quantum circuit, and how many settings its state needs.")

(deftest settings-for-a-fidelity-are-few
    (:suite tomography-checks
     :claim "FIDELITY-AXES has 3 settings for a Bell state, 5 for a GHZ state of 3 qubits, 2 for a T state, 5 for a T gate, 3 for H and 9 for a CNOT, in place of 9, 27, 3, 9, 9 and 81. They show every product whose mean isn't 0, as whole matrices say")
  (loop for (count gates number) in *known-states*
        for axes = (fidelity-axes (run-quantum-circuit (make-quantum-register count) gates))
        for state = (as-floats (state-of (run-quantum-circuit (make-quantum-register count) gates)))
        do (expect-equal number (length axes))
           (dolist (letters (letter-lists count))
             (when (> (abs (trace-of (times (pauli-product letters) state))) 1d-9)
               (expect (some (lambda (setting) (every (lambda (letter axis) (member letter (list :i axis))) letters setting)) axes)
                       (format nil "~S" letters)))))
  (loop for (target number) in '(((:t 0) 5) ((:h 0) 3) ((:cnot 0 1) 9) (((:cnot 1 0)) 9))
        do (expect-equal number (length (fidelity-axes target)) :description (format nil "~S" target)))
  (expect-equal 4 (length (first (fidelity-axes '(:h 0) 2))))
  (expect-signals operation-error (fidelity-axes '(:damp 0 9/25)))
  (expect-signals operation-error (fidelity-axes (make-quantum-register 2) 3))
  (expect-signals operation-error (fidelity-axes (run-quantum-circuit (make-quantum-register 1) '((:depolarize 0 1/10))))))

(deftest fidelities-from-exact-samples
    (:suite tomography-checks
     :claim "From samples whose shares are the probabilities, along all settings or those of FIDELITY-AXES alone, and with a different number of runs for each prepared state, SAMPLED-FIDELITY is that of FIDELITY to a hundred-thousandth, for noisy S, H and CNOT gates, for T after H, and for noisy states. With errors before and after, and the samples of an empty quantum circuit, it is as near")
  (loop for (count gate noise) in '((1 ((:h 0) (:t 0)) ((:damp 0 9/25))) (1 (:s 0) ((:bit-flip 0 1/20))) (1 (:h 0) ((:depolarize 0 1/5))) (2 (:cnot 0 1) ((:depolarize 0 1 1/50))))
        for operations = (append (gates-of gate) noise)
        for true = (exact-float (fidelity (make-quantum-process operations) gate))
        do (dolist (settings (if (= 1 count) (list (all-axes 2) (fidelity-axes gate)) (list (fidelity-axes gate))))
             (let ((found (sampled-fidelity (noise-samples count operations :settings settings :runs (lambda (number) (* 10000000 (+ 7 number)))) gate)))
               (expect (< (abs (- found true)) 1d-5) (format nil "~S: ~F for ~F" gate found true)))))
  (loop for (count gates) in (cons '(2 ((:h 0) (:cnot 0 1) (:ry 1 (:half-tangent 1/3)))) *known-states*)
        for noisy = (append gates '((:depolarize 0 1/5)))
        for target = (run-quantum-circuit (make-quantum-register count :order (reverse (all-qubits count))) gates)
        do (unless (find :t gates :key #'first)
             (let ((samples (exact-samples count noisy :settings (fidelity-axes target) :least 100000000)))
               (expect (< (abs (- (sampled-fidelity samples target) (fidelity (run-quantum-circuit (make-quantum-register count) noisy) (run-quantum-circuit (make-quantum-register count) gates)))) 1/1000000)))))
  (let* ((errors '(:before (:bit-flip 1/200) :after (:reset 1/50)))
         (operations '((:h 0) (:depolarize 0 1/20)))
         (samples (apply #'noise-samples 1 operations errors))
         (empty (apply #'noise-samples 1 '() errors))
         (true (fidelity (make-quantum-process operations) '(:h 0))))
    (expect (> (abs (- true (sampled-fidelity samples '(:h 0)))) 1/100))
    (expect (< (abs (- true (sampled-fidelity samples '(:h 0) :empty empty))) 1/2000))))

(deftest fidelities-from-samples-are-within-their-bound
    (:suite tomography-checks
     :claim "Of 200 fidelities of noisy states and gates from drawn samples, with a chance of 1/2 to be wrong, no more are farther off than their bound than chance allows, 1 time in a billion excepted, and all are within a tenth. With 20 times as many runs the bound is less than a third. They are nearer to the truth on average than the fidelity of the process that is found")
  (let ((failures 0) (total 0) (from-counts 0) (from-process 0))
    (flet ((judge (found bound true)
             (incf total)
             (expect (< (abs (- found true)) 1/10))
             (when (> (abs (- found true)) bound) (incf failures))
             (abs (- found true))))
      (loop for seed from 1 to 40
            do (loop for (count gates) in (subseq *known-states* 0 3)
                     for noisy = (append gates '((:depolarize 0 1/20)))
                     for target = (run-quantum-circuit (make-quantum-register count) gates)
                     for true = (exact-float (fidelity (run-quantum-circuit (make-quantum-register count) noisy) target))
                     do (multiple-value-call #'judge
                          (sampled-fidelity (samples-after count noisy 300 (* 10000 seed) :settings (fidelity-axes target)) target :chance 1/2)
                          true))
               (loop for (gate noise) in '((((:h 0) (:t 0)) (:damp 0 1/50)) ((:h 0) (:depolarize 0 1/20)))
                     for operations = (append (gates-of gate) (list noise))
                     for true = (exact-float (fidelity (make-quantum-process operations) gate))
                     for samples = (drawn-noise-samples 1 operations 300 (* 1000 seed))
                     do (multiple-value-bind (found bound) (sampled-fidelity samples gate :chance 1/2)
                          (incf from-counts (judge found bound true))
                          (incf from-process (abs (- true (exact-float (fidelity (sampled-quantum-process samples) gate)))))))))
    (expect-equal 200 total)
    (expect (or (<= failures (/ total 2)) (agrees-p failures total 1/2)) (format nil "~D failures" failures))
    (expect (< (* 3/2 from-counts) from-process) (format nil "~F and ~F" from-counts from-process)))
  (flet ((bound (number) (nth-value 1 (sampled-fidelity (drawn-noise-samples 1 '((:h 0) (:depolarize 0 1/20)) number 5) '(:h 0)))))
    (expect (< (* 3 (bound 6000)) (bound 300)))))

(deftest wrong-samples-for-a-fidelity
    (:suite tomography-checks
     :claim "A setting that is missing and needed is an UNDETERMINED-STATE error that names FIDELITY-AXES. A mixed target, one of another size, noise as a target, samples of an empty quantum circuit for a state, and a prepared state without a run are an OPERATION-ERROR")
  (let* ((bell (run-quantum-circuit (make-quantum-register 2) *bell-pair*))
         (samples (samples-after 2 *bell-pair* 100 1 :settings '((:x :x) (:z :z))))
         (mixed (run-quantum-circuit (make-quantum-register 2) '((:depolarize 0 1/10)))))
    (handler-case (progn (sampled-fidelity samples bell) (expect nil "an error"))
      (undetermined-state (condition)
        (expect (search "1 of the 3 products" (operation-error-reason condition)))
        (expect (search "FIDELITY-AXES" (operation-error-reason condition)))))
    (expect-signals undetermined-state (sampled-fidelity (noise-samples 1 '() :settings '((:x :x))) '(:id 0)))
    (expect-signals operation-error (sampled-fidelity samples mixed))
    (expect-signals operation-error (sampled-fidelity samples (make-quantum-register 3)))
    (expect-signals operation-error (sampled-fidelity samples bell :empty samples))
    (expect-signals operation-error (sampled-fidelity samples bell :chance 0))
    (expect-signals operation-error (sampled-fidelity samples '(:damp 0 9/25)))
    (expect-signals operation-error (sampled-fidelity (noise-samples 1 '() :runs (lambda (number) (* 1000 number))) '(:id 0)))))

;;; ------------------------------------------------------------------
;;; One estimate for states and processes

(defun counted-samples (count function)
  "Samples of COUNT qubits along all settings, with the count that FUNCTION has for the axes, the number of the setting and that of the result."
  (make-state-samples
   (loop for axes in (all-axes count)
         for setting from 0
         collect (make-sample-context axes (loop for result below (expt 2 count)
                                                 collect (cons (coerce (bits-at result (all-qubits count) count) 'simple-bit-vector)
                                                               (funcall function axes setting result)))))))

(deftest estimates-of-states-are-those-of-before
    (:suite tomography-checks
     :claim "SAMPLED-QUANTUM-REGISTER without :ESTIMATE returns the density matrix and the bound of the releases 0.10.0 to 0.12.0, number for number, for counts that are written here")
  (let ((one (sampled-quantum-register (counted-samples 1 (lambda (axes setting result)
                                                            (declare (ignore axes))
                                                            (nth result (nth setting '((7000 3000) (5500 4500) (6000 4000))))))))
        (two (sampled-quantum-register (counted-samples 2 (lambda (axes setting result)
                                                            (if (eq (first axes) (second axes))
                                                                (nth result (if (eq :y (first axes)) '(15 480 490 15) '(470 20 10 500)))
                                                                (+ 240 (mod (+ (* 7 setting) (* 13 result)) 23))))))))
    (expect-equal 42431/1000000 (quantum-register-sampling-bound one))
    (expect (equalp #2A((172938096030157177/288230211253698560 #C(14411515142550301/72057552813424640 -180144606484125/3602877640671232))
                        (#C(14411515142550301/72057552813424640 180144606484125/3602877640671232) 115292115223541383/288230211253698560))
                    (state-of one)))
    (expect-equal 10013/50000 (quantum-register-sampling-bound two))
    (expect (equalp #2A((546653217169/1099511147627 #C(-1554244862/1099511147627 935846886/1099511147627)
                         #C(-1566592567/1099511147627 -945825793/1099511147627) #C(549740776960/1099511147627 64687632/1099511147627))
                        (#C(-1554244862/1099511147627 -935846886/1099511147627) 6021160/1099511147627
                         #C(2834924/1099511147627 5371112/1099511147627) #C(-1562912672/1099511147627 -941316576/1099511147627))
                        (#C(-1566592567/1099511147627 945825793/1099511147627) #C(2834924/1099511147627 -5371112/1099511147627)
                         6126002/1099511147627 #C(-1575552784/1099511147627 950982544/1099511147627))
                        (#C(549740776960/1099511147627 -64687632/1099511147627) #C(-1562912672/1099511147627 941316576/1099511147627)
                         #C(-1575552784/1099511147627 -950982544/1099511147627) 552845783296/1099511147627))
                    (state-of two)))))

(defun hermitian-matrix (size prng &optional (spread 1))
  "A drawn Hermitian matrix of SIZE rows with the trace 1 in units of 2^-48, whose entries differ from the even mixture by up to SPREAD over SIZE."
  (let ((matrix (make-array (list size size) :initial-element 0))
        (unit (expt 2 48)))
    (flet ((number () (round (* spread unit (draw (integers -1000 1000) prng)) (* 1000 size))))
      (dotimes (i size)
        (setf (aref matrix i i) (+ (round unit size) (number)))
        (loop for j from (1+ i) below size
              for entry = (complex (number) (number))
              do (setf (aref matrix i j) entry
                       (aref matrix j i) (conjugate entry))))
      (let ((excess (- (trace-of matrix) unit)))
        (decf (aref matrix 0 0) excess))
      matrix)))

(defun sum-of-parts (parts size)
  "The matrix of SIZE rows of PARTS, conses (WEIGHT . VECTOR) with vectors in units of 2^-48, in floats."
  (table size size
         (lambda (i j)
           (loop for (weight . vector) in parts
                 sum (coerce (/ (* weight (aref vector i) (conjugate (aref vector j))) (expt 2 96)) '(complex double-float))))))

(deftest states-are-processes-with-nothing-before
    (:suite tomography-checks :trials 20 :evidence (:max-failure-rate 1/6)
     :claim "For a drawn Hermitian matrix the nearest process with nothing before it is the nearest state, part by part and exactly. With a qubit before it, what comes out has an even part there, no negative weight, and is nearest: for 20 drawn processes Z the sum of the products of the entries of L - Y and Z - Y is not above 0, as for no other point of a convex set")
  (with-factors ((seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (matrix (hermitian-matrix 4 prng 2))
           (floats (as-floats (table 4 4 (lambda (i j) (/ (aref matrix i j) (expt 2 48))))))
           (state (blackfire/samples::%nearest-parts (make-instance 'blackfire/samples::shown-state :matrix matrix)))
           (same (blackfire/samples::%nearest-parts (make-instance 'blackfire/samples::shown-process :matrix matrix :before 1)))
           (process (blackfire/samples::%nearest-parts (make-instance 'blackfire/samples::shown-process :matrix matrix :before 2)))
           (nearest (sum-of-parts process 4)))
      (expect (equalp state same))
      (expect (every #'plusp (mapcar #'car process)))
      (dotimes (k 2)
        (dotimes (l 2)
          (expect (< (abs (- (+ (aref nearest (* 2 k) (* 2 l)) (aref nearest (1+ (* 2 k)) (1+ (* 2 l)))) (if (= k l) 1/2 0))) 1d-5))))
      (loop repeat 20
            do (let ((other (as-floats (quantum-process-choi-matrix (quantum-circuit-noise-map (draw-noisy-operations 1 4 prng) 1)))))
                 (expect (< (loop for k below 16
                                  sum (realpart (* (conjugate (- (row-major-aref floats k) (row-major-aref nearest k)))
                                                   (- (row-major-aref other k) (row-major-aref nearest k)))))
                            1d-4)))))))

(defun estimate-of-before (samples count)
  "The process on COUNT qubits that the release 0.12.0 found from SAMPLES: the nearest density matrix of Bell pairs, scaled until no prepared state has a sum of probabilities above 1, and then filled up."
  (let* ((state (blackfire/noise::%state-of-table (blackfire/noise::%seen-table samples count)))
         (pairs (loop for (weight . vector) in (blackfire/samples::%nearest-parts (make-instance 'blackfire/samples::shown-state :matrix state))
                      collect (cons (* (expt 2 count) weight) vector))))
    (make-quantum-process (loop for (weight . matrix) in (blackfire/noise::%short-noise pairs (expt 2 count) 20) collect (cons weight matrix)))))

(deftest nearest-processes-are-nearer
    (:suite tomography-checks
     :claim "From drawn samples of 40 H gates with little noise and 300 runs of each prepared state, and of 4 CNOT gates with 500, SAMPLED-QUANTUM-PROCESS, and SAMPLED-NOISE without the gate, are nearer to the true process on average than the estimate of 0.12.0, by a tenth and by a quarter at least. Every result keeps the trace exactly")
  (loop for (count gate number runs ratio) in '((1 (:h 0) 40 300 11/10) (2 (:cnot 0 1) 4 500 5/4))
        do (let ((new 0) (noise 0) (old 0))
             (loop for seed from 1 to number
                   for operations = (list gate (list :phase-flip 0 (/ (mod seed 4) 500)))
                   for true = (as-floats (bell-pairs-after (quantum-circuit-noise-map operations count)))
                   for samples = (drawn-noise-samples count operations runs (* 1000 seed))
                   for process = (sampled-quantum-process samples)
                   do (flet ((gap (process) (trace-distance true (as-floats (quantum-process-choi-matrix process)))))
                        (expect (keeps-the-trace-p (noise-map-matrix process)))
                        (expect (typep process 'quantum-process))
                        (incf new (gap process))
                        (incf noise (gap (sampled-noise samples)))
                        (incf old (gap (estimate-of-before samples count)))))
             (expect (< (* ratio new) old) (format nil "~S: ~F and ~F" gate (/ new number) (/ old number)))
             (expect (< (* ratio noise) old) (format nil "~S: ~F and ~F" gate (/ noise number) (/ old number))))))

(deftest nearest-states-keep-their-parts
    (:suite tomography-checks
     :claim "For a mixed state of 2 qubits with few runs, :ESTIMATE :NEAREST is nearer to the true one on average than the default, and its bound holds and is larger. For groups that are apart it keeps all parts of each, and for others, which are found as pure states, it is an OPERATION-ERROR")
  (let* ((quantum-circuit '((:h 0) (:cnot 0 1) (:depolarize 0 1/5)))
         (true (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit))))
         (nearest 0)
         (default 0))
    (loop for seed from 1 to 20
          for samples = (samples-after 2 quantum-circuit 300 (* 100 seed))
          for whole = (sampled-quantum-register samples :estimate :nearest)
          for part = (sampled-quantum-register samples :estimate :smallest-bound)
          do (expect (<= (quantum-register-sampling-bound part) (quantum-register-sampling-bound whole)))
             (expect (<= (trace-distance true (as-floats (state-of whole))) (quantum-register-sampling-bound whole)))
             (incf nearest (trace-distance true (as-floats (state-of whole))))
             (incf default (trace-distance true (as-floats (state-of part)))))
    (expect (< (* 5/4 nearest) default) (format nil "~F and ~F" (/ nearest 20) (/ default 20))))
  (let ((samples (samples-after 2 '((:depolarize 0 1/2) (:depolarize 1 1/2)) 20 3)))
    (expect-equal 4 (projection-rank (state-support (quantum-register-hyperlattice
                                                     (sampled-quantum-register samples :groups '((1) (0)) :apart t :estimate :nearest)))))
    (expect-signals operation-error (sampled-quantum-register samples :groups '((1) (0)) :estimate :nearest))
    (expect-signals operation-error (sampled-quantum-register samples :estimate :likeliest))))

;;; ------------------------------------------------------------------
;;; Bounds

(deftest any-state-can-be-bounded
    (:suite tomography-checks :trials 40 :evidence (:max-failure-rate 1/12)
     :claim "STATE-SAMPLES-BOUND is not below the trace distance between a drawn state of 1 or 2 qubits and the one that drawn samples come from, whether the first has anything to do with the samples or not, and with the true one itself it goes to 0 as the runs grow. It takes a hyperlattice, and a quantum register with its qubits in any order, and says the same")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)) (number (one-of '(20 500 20000))))
    (let* ((prng (make-prng seed))
           (source (draw-noisy-operations count 4 prng))
           (other (draw-noisy-operations count 4 prng))
           (samples (samples-after count source number seed))
           (true (run-quantum-circuit (make-quantum-register count) source))
           (given (run-quantum-circuit (make-quantum-register count) other))
           (turned (run-quantum-circuit (make-quantum-register count :order (reverse (all-qubits count))) other))
           (bound (state-samples-bound samples given)))
      (expect (<= (trace-distance (as-floats (state-of true)) (as-floats (state-of given))) (+ bound 1d-9)))
      (expect-equal bound (state-samples-bound samples (quantum-register-hyperlattice given)))
      (expect (< (abs (- bound (state-samples-bound samples turned))) 1/100000))
      (when (= 20000 number)
        (expect (< (state-samples-bound samples true) 1/10)))))
  (expect-signals undetermined-state (state-samples-bound (samples-after 1 '() 10 1 :settings '((:z))) (make-quantum-register 1)))
  (expect-signals operation-error (state-samples-bound (samples-after 1 '() 10 1) (make-quantum-register 2))))

(deftest bounds-of-processes-hold
    (:suite tomography-checks
     :claim "Of 120 processes from drawn samples with 30 to 3,000 runs of each prepared state, with a chance of 1/2 to be wrong, no more are farther from the true one than their bound than chance allows, 1 time in a billion excepted, with the second bound and without. For a CNOT with 500 runs the second one is less than half of the first")
  (let ((failures (list 0 0)))
    (loop for seed from 1 to 60
          for operations = (list (nth (mod seed 3) '((:h 0) (:t 0) (:id 0))) (list :damp 0 (nth (mod seed 2) '(1/50 9/25))))
          for true = (as-floats (bell-pairs-after (quantum-circuit-noise-map operations 1)))
          for samples = (drawn-noise-samples 1 operations (nth (mod seed 3) '(30 300 3000)) (* 1000 seed))
          do (loop for faithful in '(nil t)
                   for place on failures
                   for process = (sampled-quantum-process samples :chance 1/2 :faithful faithful)
                   do (expect-equal 1/2 (nth-value 1 (noise-map-bound process)))
                      (when (> (trace-distance true (as-floats (quantum-process-choi-matrix process))) (noise-map-bound process))
                        (incf (first place)))))
    (dolist (number failures)
      (expect (or (<= number 30) (agrees-p number 60 1/2)) (format nil "~D failures" number))))
  (let* ((operations '((:cnot 0 1) (:depolarize 0 1 1/50)))
         (samples (drawn-noise-samples 2 operations 500 7))
         (first (sampled-quantum-process samples))
         (second (sampled-quantum-process samples :faithful t))
         (true (as-floats (bell-pairs-after (quantum-circuit-noise-map operations 2)))))
    (expect (< (* 2 (noise-map-bound second)) (noise-map-bound first)) (format nil "~F and ~F" (noise-map-bound second) (noise-map-bound first)))
    (expect (<= (trace-distance true (as-floats (quantum-process-choi-matrix second))) (noise-map-bound second)))))

(defun logarithm-of-share (number chance)
  "The natural logarithm of NUMBER over CHANCE, as a double-float."
  (log (float (/ number chance) 1d0)))

(defun fidelity-bound-by-hand (groups chance)
  "The lesser of the two bounds of SAMPLED-FIDELITY for the CHANCE, by steps 2 and 3 of docs/tomography.md, and which one it is, :RANGE or :VARIANCE. GROUPS is a list of lists (RANGE RUNS ONES): a run of the group
adds one of two numbers, which are RANGE apart, and adds the one of them in ONES of its RUNS."
  (let* (;; Each bound has half of the chance, and each is for both directions.
         (range (sqrt (* (logarithm-of-share 4 chance)
                         (loop for (range runs) in groups sum (/ (float (* range range) 1d0) (* 2 runs))))))
         (logarithm (logarithm-of-share 8 chance))
         (spread (loop for (range runs ones) in groups
                       sum (/ (float (* range range ones (- runs ones)) 1d0) (* runs runs (1- runs)))))
         (step (loop for (range runs) in groups maximize (/ (float range 1d0) runs)))
         (least (loop for (nil runs) in groups minimize runs))
         (variance (+ (sqrt (* 2 logarithm spread))
                      (* logarithm step (+ 1/3 (* 2 (sqrt (/ least (- least 1d0)))))))))
    (if (< range variance) (values range :range) (values variance :variance))))

(defun by-little-above-p (bound number)
  "True when the rational BOUND is the float NUMBER, rounded up by some millionths at most."
  (<= -1d-9 (- bound number) 5d-6))

(deftest bounds-of-a-fidelity-are-those-of-the-proofs
    (:suite tomography-checks
     :claim "For counts that are written down here, the bound of SAMPLED-FIDELITY is that of the formulas in docs/tomography.md, worked out apart from the library, to some millionths: for one setting of a qubit, for three settings of two with different numbers of runs, and for H, where each prepared state is a group. With few runs it is the one from the range, and with many near the target the one from the variance that is seen")
  (flet ((context (axes &rest counts)
           (make-sample-context axes (loop for (bits number) in counts collect (cons bits number))))
         (check (samples target groups expected)
           (multiple-value-bind (by-hand kind) (fidelity-bound-by-hand groups 1/1000)
             (let ((bound (nth-value 1 (sampled-fidelity samples target))))
               (expect-equal expected kind)
               (expect (by-little-above-p bound by-hand) (format nil "~S: ~F, by hand ~F" expected (float bound 1d0) by-hand))))))
    ;; The fidelity to |0> + |1> is (1 + X)/2, so a run adds 1/2 or -1/2.
    (let ((target (run-quantum-circuit (make-quantum-register 1) '((:h 0)))))
      (loop for (right wrong expected) in '((90 10 :range) (99000 1000 :variance))
            do (check (make-state-samples (list (context '(:x) (list #*0 right) (list #*1 wrong)))) target (list (list 1 (+ right wrong) right)) expected)))
    ;; That to a Bell pair is (1 + XX - YY + ZZ)/4, so a run of each setting adds 1/4 or -1/4.
    (let ((target (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1)))))
      (loop for (scale x y z expected) in '((1 70 100 130 :range) (1000 99 147 196 :variance))
            do (check (make-state-samples (list (context '(:x :x) (list #*00 (* x scale)) (list #*01 (* (- 100 x) scale)))
                                                (context '(:y :y) (list #*01 (* y scale)) (list #*11 (* (- 150 y) scale)))
                                                (context '(:z :z) (list #*11 (* z scale)) (list #*10 (* (- 200 z) scale)))))
                      target
                      (loop for runs in '(100 150 200) for right in (list x y z) collect (list 1/2 (* scale runs) (* scale right)))
                      expected)))
    ;; For H three means of the table count, each of them half the difference of the means for two prepared states, and over 4. So a run of each of these six groups adds 1/8 or -1/8.
    (loop for (scale first second expected) in '((1 70 130 :range) (1000 98 194 :variance))
          do (check (make-state-samples (loop for axes in '((:x :z) (:y :y) (:z :x))
                                              collect (context axes (list #*00 (* first scale)) (list #*01 (* (- 100 first) scale))
                                                               (list #*10 (* (- 200 second) scale)) (list #*11 (* second scale)))))
                    '(:h 0)
                    (loop repeat 3 append (list (list 1/4 (* 100 scale) (* first scale)) (list 1/4 (* 200 scale) (* second scale))))
                    expected))))

(defun idle-samples (first second wrong)
  "Samples of doing nothing to one qubit, with FIRST runs of each state that is prepared with the bit 0 and SECOND of each with the bit 1. The share WRONG of the results along the axis of preparing are the other ones, and along others half of them are. So
the table of means is the diagonal matrix 1, Q, Q, Q with Q = 1 - 2 WRONG, exactly."
  (make-state-samples
   (loop for (before after) in (all-axes 2)
         collect (make-sample-context
                  (list before after)
                  (loop for (bit runs) in (list (list 0 first) (list 1 second))
                        append (loop for found below 2
                                     ;; Along y the state that is prepared with a bit is the one with the other bit.
                                     for right = (if (eq :y before) (- 1 bit) bit)
                                     for share = (cond ((not (eq before after)) 1/2) ((= found right) (- 1 wrong)) (t wrong))
                                     unless (zerop share) collect (cons (coerce (list bit found) 'simple-bit-vector) (* share runs))))))))

(deftest bounds-of-a-process-are-those-of-the-proofs
    (:suite tomography-checks
     :claim "For counts that are written down here, the bound of SAMPLED-QUANTUM-PROCESS is that of the formulas in docs/tomography.md and docs/measured-noise.md, worked out apart from the library, to some millionths. The process is what the samples show, so there is no way to it. Without :FAITHFUL it is the first bound with the whole chance, and with it the lesser of two that have half of it each, the first one for a process with much noise, and the second one near the identity")
  (loop with chance = 1/1000
        for (first second wrong expected) in '((1000 1000 1/10 :first) (1000 1000 1/100 :second) (600 2000 1/100 :second) (1000 1000 0 :second) (600 2000 1/10 :first))
        for samples = (idle-samples first second wrong)
        ;; One setting adds (1/FIRST + 1/SECOND)/4 to the spread of its own product. A product that leaves out what was prepared is the mean of three settings. There are nine settings and three such products, so that makes ten times as much.
        for spread = (* 10/4 (+ (/ first) (/ second)))
        for one = (lambda (share) (/ (* (sqrt (float spread 1d0)) (+ 1 (sqrt (* 2 (logarithm-of-share 1 share))))) 2))
        ;; The state of the Bell pair has the parts (1 + 3 Q)/4 and three times (1 - Q)/4. With the R largest of them, what is missing to 1 counts twice: on the way to the process, and in the largest eigenvalue.
        for parts = (let ((q (- 1 (* 2 wrong)))) (list (/ (+ 1 (* 3 q)) 4) (/ (- 1 q) 4) (/ (- 1 q) 4) (/ (- 1 q) 4)))
        for other = (lambda (share)
                      (let ((threshold (sqrt (/ (* 8 (logarithm-of-share 4 share)) (* 3 2 (min first second))))))
                        (loop for rank from 1 to 4
                              minimize (+ (* rank threshold) (* 2 (- 1 (reduce #'+ (subseq parts 0 rank))))))))
        do (flet ((bound (&rest options) (noise-map-bound (apply #'sampled-quantum-process samples :digits 30 options))))
             (let ((first-bound (funcall one (/ chance 2)))
                   (second-bound (funcall other (/ chance 2))))
               (expect (by-little-above-p (bound) (funcall one chance)) (format nil "~F, by hand ~F" (float (bound) 1d0) (funcall one chance)))
               (expect-equal expected (if (< first-bound second-bound) :first :second))
               (expect (by-little-above-p (bound :faithful t) (min first-bound second-bound))
                       (format nil "~S: ~F, by hand ~F" expected (float (bound :faithful t) 1d0) (min first-bound second-bound)))))))

(deftest the-spread-of-a-table-is-what-chance-makes-it
    (:suite tomography-checks
     :claim "For a process that ends in the even mixture, where the bound on the variance of each mean is the variance itself, the mean of |F - F0|^2 over 400 drawn samples, with 20 runs of one prepared state and 60 of the other, is between 0.9 and 1.1 of the bound")
  (let ((prng (make-prng 2027))
        (sum 0)
        (bound nil))
    (loop repeat 400
          do (multiple-value-bind (found spread)
                 (blackfire/noise::%seen-table
                  (make-state-samples
                   (loop for axes in (all-axes 2)
                         collect (make-sample-context axes
                                                      (loop for (state runs) in '((0 20) (1 60))
                                                            append (let ((ones (loop repeat runs sum (draw (integers 0 1) prng))))
                                                                     (list (cons (coerce (list state 0) 'simple-bit-vector) (- runs ones))
                                                                           (cons (coerce (list state 1) 'simple-bit-vector) ones)))))))
                  1)
               (setf bound spread)
               (incf sum (loop for k from 1 below 16 sum (expt (/ (row-major-aref found k) (expt 2 48)) 2)))))
    (expect (< 9/10 (/ sum 400 bound) 11/10) (format nil "~F" (/ sum 400 bound)))))

(deftest samples-that-fit-no-process
    (:suite tomography-checks
     :claim "With noise after each gate that prepares or turns a qubit, the samples fit no process. The bound of SAMPLED-QUANTUM-PROCESS covers the way to the nearest one, which is its second value, however many runs there are. Options that don't go together, missing settings and a prepared state without a run are an error")
  (let ((samples (noise-samples 1 '() :gate-noise '(:damp 9/25))))
    (multiple-value-bind (process way) (sampled-quantum-process samples)
      (let ((length (sqrt (loop with seen = (blackfire/noise::%state-of-table (blackfire/noise::%seen-table samples 1))
                                with found = (as-floats (quantum-process-choi-matrix process))
                                for k below 16
                                sum (expt (abs (- (coerce (/ (row-major-aref seen k) (expt 2 48)) '(complex double-float)) (row-major-aref found k))) 2)))))
        (expect (> way 1/40))
        ;; The trace norm is at most the root of the number of rows, 4, times the length.
        (expect (< (abs (- way length)) 1d-4) (format nil "~F and ~F" way length))
        (expect (>= (noise-map-bound process) way))))
    (expect (sampled-quantum-process samples :empty (noise-samples 1 '()) :digits 12))
    (expect-signals operation-error (sampled-quantum-process samples :empty samples :faithful t))
    (expect-signals operation-error (sampled-quantum-process samples :digits 0))
    (expect-signals operation-error (sampled-quantum-process (samples-after 1 '() 10 1)))
    (expect-signals undetermined-state (sampled-quantum-process (noise-samples 1 '() :settings (rest (all-axes 2)))))
    (expect-signals operation-error (sampled-quantum-process (noise-samples 1 '() :runs (lambda (number) (* 1000 number)))))))

(deftest eigenvectors-keep-their-length
    (:suite tomography-checks :trials 100 :evidence (:max-failure-rate 1/20)
     :claim "The vectors that %EIGENPAIRS finds have the length 1 and are at right angles, to 2^-36, also when the matrix is a multiple of 1 but for a few units of 2^-48. There a phase that is divided by a length of so few digits made them longer or shorter")
  (with-factors ((size (integers 2 8)) (seed (integers 0 1000000)) (most (one-of '(3 20 100 1000000))))
    (let* ((prng (make-prng seed))
           (unit blackfire/samples::+unit+)
           (matrix (make-array (list size size))))
      (flet ((units () (draw (integers (- most) most) prng)))
        (dotimes (i size)
          (setf (aref matrix i i) (+ unit (units)))
          (dotimes (j i)
            (let ((entry (complex (units) (units))))
              (setf (aref matrix i j) entry
                    (aref matrix j i) (conjugate entry))))))
      (expect (loop for ((nil . first) . others) on (blackfire/samples::%eigenpairs matrix)
                    always (and (< (abs (- (blackfire/samples::%inner first first) (* unit unit))) (/ (* unit unit) (expt 2 36)))
                                (loop for (nil . other) in others
                                      always (< (blackfire/samples::%squared-size (blackfire/samples::%inner first other))
                                                (expt (/ (* unit unit) (expt 2 36)) 2)))))))))

(deftest more-runs-bring-noise-nearer
    (:suite tomography-checks
     :claim "When the samples of some noise show noise already, SAMPLED-NOISE goes less than 1/2000 away from them. Of 50,000 runs of each prepared state that is so for damping with two flips, and the distance to the true noise is below 1/150")
  (let ((operations '((:damp 0 19/100) (:bit-flip 0 1/50) (:phase-flip 0 1/20))))
    (loop for seed in '(99 20270311)
          do (multiple-value-bind (noise way) (sampled-noise (drawn-noise-samples 1 operations 50000 seed))
               (expect (< way 1/2000))
               (expect (< (noise-map-distance noise (quantum-circuit-noise-map operations 1)) 1/150))))))
