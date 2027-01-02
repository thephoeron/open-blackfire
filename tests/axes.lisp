;;;; tests/axes.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of samples along any axes, and of any prepared states. The bounds are compared with their formulas, worked out here by hand for counts that are written down. That takes axes whose weights are easy to
;;; find: with x, y and V = (3/5 0 4/5) the mean of Z is 5/4 of that along V less 3/4 of that along x.

(defsuite axes-checks :parent all
  :documentation "Axes other than x, y and z, and fewer prepared states.")

(defun rational-axis (p q)
  "The axis that the rationals P and Q stand for, seen from -z."
  (let ((n (+ 1 (* p p) (* q q))))
    (list (/ (* 2 p) n) (/ (* 2 q) n) (/ (- 2 n) n))))

(defun numbers-of (axis)
  "The three numbers of AXIS."
  (or (cdr (assoc axis '((:x 1 0 0) (:y 0 1 0) (:z 0 0 1)))) axis))

(defun combinations (lists)
  "Every list of one member of each of LISTS."
  (if lists
      (loop for first in (first lists) append (loop for rest in (combinations (rest lists)) collect (cons first rest)))
      (list '())))

(defparameter *some-axes* '(:x :y (3/5 0 4/5))
  "Axes that are in no plane, with weights that are found by hand.")

(defparameter *four-states* '((:z . 0) (:z . 1) (:x . 0) (:y . 0))
  "The fewest states that tell everything: 0, 1, + and the one with the bit 0 along y. Of the means for these, A is half of the sum of the first two, Z half of their difference, and X and Y are the other two less A.")

(defun grid-samples (states axes operations number &key after lost-p seed)
  "Samples of what OPERATIONS do to qubits that were prepared in each combination of STATES, a list of conses (AXIS . BIT) for each of them, and measured along each of AXES, a list for each qubit. NUMBER runs of each have shares
that are nearly the probabilities, or are drawn from SEED. AFTER comes before the bits are read. Lost runs are counted when LOST-P is true. STATES can be () for samples of a state."
  (let ((count (length axes)))
    (make-state-samples
     (loop for prepared in (combinations states)
           for before = (mapcar #'car prepared)
           for bits = (mapcar #'cdr prepared)
           append (loop for behind in (combinations axes)
                        for quantum-circuit = (append (when states (prepared-quantum-circuit before bits)) operations (axes-quantum-circuit behind) after)
                        collect (multiple-value-bind (found missing)
                                    (if seed
                                        (let ((found (sample-runs (make-quantum-register count :seed (incf seed)) quantum-circuit (all-qubits count) number)))
                                          (values found (- number (reduce #'+ found :key #'cdr))))
                                        (found-and-lost count quantum-circuit number))
                                  (let ((counts (loop for (own . times) in found collect (cons (concatenate 'simple-bit-vector bits own) times))))
                                    (cond ((null states) (make-sample-context behind counts :lost (and lost-p missing)))
                                          (lost-p (make-process-context before behind counts :lost (list (cons (coerce bits 'simple-bit-vector) missing))))
                                          (t (make-sample-context (append before behind) counts))))))))))

;;; ------------------------------------------------------------------
;;; The gates

(deftest axes-have-exact-gates
    (:suite axes-checks
     :claim "For x, y, z, their opposites and 60 drawn axes of three rationals, a qubit that PREPARED-QUANTUM-CIRCUIT prepares along (A B C) is found along (A -B C) by AXES-QUANTUM-CIRCUIT with its own bit, always and exactly, and along any other one of them with the probability (1 + V . W)/2, exactly. So no gate has an error bound")
  (let ((prng (make-prng 20270201))
        (axes (list :x :y :z '(-1 0 0) '(0 -1 0) '(0 0 -1) '(0 0 1) '(3/5 0 4/5))))
    (loop repeat 60
          do (push (rational-axis (/ (draw (integers -40 40) prng) (draw (integers 1 15) prng)) (/ (draw (integers -40 40) prng) (draw (integers 1 15) prng))) axes))
    (loop for axis in axes
          for other in (append (last axes) axes)
          for (x y z) = (numbers-of axis)
          do (dolist (bit '(0 1))
               (dolist (along (list (list x (- y) z) other))
                 (let* ((quantum-register (run-quantum-circuit (make-quantum-register 1)
                                                               (append (prepared-quantum-circuit (list axis) (list bit)) (axes-quantum-circuit (list along)))))
                        (cosine (reduce #'+ (mapcar #'* (list x (- y) z) (numbers-of along)))))
                   (expect (exact-equal-p (/ (+ 1 (if (zerop bit) cosine (- cosine))) 2)
                                          (aref (state-of quantum-register) 0 0))
                           (format nil "~S ~D along ~S" axis bit along))
                   (expect-equal 0 (quantum-register-error-bound quantum-register))))))))

(deftest axes-are-kept-and-refused
    (:suite axes-checks
     :claim "A context has the axes that it was made with, as a fresh list, and the three numbers of x, y and z stand for these names, so their counts are added up. ALL-AXES takes other axes. Numbers that are no axis, or no rationals, are refused")
  (let* ((axis (list 3/5 0 4/5))
         (context (make-sample-context (list axis '(0 1 0)) '((#*00 . 3) (#*11 . 2)))))
    (expect-equal '((3/5 0 4/5) :y) (context-axes context))
    (setf (first axis) 7
          (first (first (context-axes context))) 8)
    (expect-equal '((3/5 0 4/5) :y) (context-axes context))
    (let ((samples (make-state-samples (list (make-sample-context '((1 0 0)) '((#*0 . 3))) (make-sample-context '(:x) '((#*0 . 4))) (make-sample-context '((-1 0 0)) '((#*1 . 5)))))))
      (expect-equal '(((:x) 7) (((-1 0 0)) 5))
                    (loop for context in (blackfire/samples::%samples-contexts samples) collect (list (context-axes context) (context-size context)))))
    (expect-equal '((:z :z) (:z (4/5 3/5 0)) ((4/5 3/5 0) :z) ((4/5 3/5 0) (4/5 3/5 0))) (all-axes 2 '((0 0 1) (4/5 3/5 0))))
    (dolist (wrong '((3/5 4/5) (3/5 0 3/5) (0.6 0 0.8) (1 0 0 0) (1 0 . 0) :w nil 1))
      (dolist (call (list (lambda () (make-sample-context (list wrong) '((#*0 . 1))))
                          (lambda () (make-process-context (list wrong) '(:x) '((#*00 . 1)) :lost '()))
                          (lambda () (make-process-context '(:x) (list wrong) '((#*00 . 1)) :lost '()))
                          (lambda () (axes-quantum-circuit (list wrong)))
                          (lambda () (prepared-quantum-circuit (list wrong) '(0)))
                          (lambda () (all-axes 1 (list wrong)))))
        (expect-signals operation-error (funcall call))))))

;;; ------------------------------------------------------------------
;;; What is found

(deftest states-are-found-along-any-axes
    (:suite axes-checks
     :claim "From shares that are nearly the probabilities the states of 1 and 2 qubits are found to 1/1000 along three axes, four axes, and other ones for each qubit, in samples that are read right and in those that are corrected for errors of reading. Taken for x, y and z the same counts are off by more than 1/50. The fidelity from the counts is right to 1/1000 as well")
  (let ((slanted (list (rational-axis 1 1/20) (rational-axis -1/20 1) (rational-axis 1/20 1/20)))
        (four (list (rational-axis 1/2 1/3) (rational-axis -2 1) (rational-axis 1/2 -3) (rational-axis -1/3 -2/3)))
        (number 10000000))
    (loop for (axes quantum-circuit) in (list (list (list slanted) '((:h 0) (:t 0) (:depolarize 0 1/20)))
                                              (list (list four) '((:h 0) (:t 0) (:depolarize 0 1/20)))
                                              (list (list slanted slanted) '((:h 0) (:cnot 0 1) (:depolarize 0 1/50)))
                                              (list (list *some-axes* four) '((:h 0) (:cnot 0 1) (:t 1) (:depolarize 1 1/10)))
                                              (list (list '(:x :y :z) *some-axes*) '((:h 0) (:cnot 0 1) (:depolarize 0 1/50))))
          for count = (length axes)
          for true = (run-quantum-circuit (make-quantum-register count) quantum-circuit)
          for target = (run-quantum-circuit (make-quantum-register count) (butlast quantum-circuit))
          do (dolist (after (list '() (on-each count (detector 1/50 1/5))))
               (let* ((samples (grid-samples '() axes quantum-circuit number :after after))
                      (readout (when after (sampled-readout (readings count number after)))))
                 (expect (< (trace-distance (as-floats (state-of true)) (as-floats (state-of (sampled-quantum-register samples :estimate :nearest :readout readout)))) 1/1000)
                         (format nil "~S" axes))
                 (expect-within (sampled-fidelity samples target :readout readout) (exact-float (fidelity true target)) :absolute 1/1000)
                 (when (and (null after) (equal slanted (first axes)))
                   (let ((taken (make-state-samples (loop for context in (blackfire/samples::%samples-contexts samples)
                                                          collect (make-sample-context (loop for axis in (context-axes context) collect (nth (position axis slanted :test #'equal) '(:x :y :z)))
                                                                                       (context-counts context))))))
                     (expect (< 1/50 (trace-distance (as-floats (state-of true)) (as-floats (state-of (sampled-quantum-register taken :estimate :nearest)))))))))))))

(deftest processes-are-found-from-any-states
    (:suite axes-checks
     :claim "From shares that are nearly the probabilities processes on 1 and 2 qubits are found to 1/1000 from four prepared states in place of six, along x, y and z or any axes, with errors of reading and without, and with runs that get lost. So are their fidelity and how often a run gets through, and noise with its gate taken out. An empty quantum circuit with the same states and axes divides the errors out, and one with others is refused")
  (let ((tetrahedron (loop for (p q) in '((0 0) (4/3 0) (-2/3 1) (-2/3 -1)) collect (cons (rational-axis p q) 0)))
        (slanted (list (rational-axis 1 1/20) (rational-axis -1/20 1) (rational-axis 1/20 1/20)))
        (xyz '(:x :y :z))
        (number 10000000)
        (detector (detector 1/50 1/10)))
    (loop for (states axes operations gate lost-p) in (list (list (list *four-states*) (list xyz) '((:h 0) (:damp 0 9/25)) '(:h 0) nil)
                                                            (list (list *four-states*) (list *some-axes*) (list '(:h 0) (list *filter* 0)) '(:h 0) t)
                                                            (list (list tetrahedron) (list slanted) '((:t 0) (:damp 0 9/25)) '(:t 0) nil)
                                                            (list (list tetrahedron) (list xyz) (list '(:t 0) (list *filter* 0)) '(:t 0) t)
                                                            (list (list tetrahedron *four-states*) (list xyz *some-axes*) '((:cnot 0 1) (:depolarize 0 1/10)) '(:cnot 0 1) nil))
          for count = (length axes)
          for true = (process-of operations count)
          do (dolist (after (if (= 1 count) (list '() (on-each 1 detector)) (list '())))
               (let* ((samples (grid-samples states axes operations number :after after :lost-p lost-p))
                      (readout (when after (sampled-readout (readings 1 number after)))))
                 (flet ((near (found) (expect (< (worst-event (choi-floats true) (choi-floats found)) 1/1000) (format nil "~S ~S" states axes))))
                   (near (sampled-quantum-process samples :readout readout))
                   (near (compose-noise-maps (quantum-circuit-noise-map (list gate) count) (sampled-noise samples :readout readout :gate gate)))
                   (unless lost-p
                     (near (sampled-quantum-process samples :empty (grid-samples states axes '() number :after after))))
                   (expect-signals operation-error (sampled-quantum-process samples :empty (process-samples count '() 100 :lost-p lost-p)))
                   (expect-signals operation-error (sampled-quantum-process (process-samples count '() 100 :lost-p lost-p) :empty samples))
                   (multiple-value-bind (fidelity through) (fidelity true gate)
                     (multiple-value-bind (own bound own-through) (sampled-fidelity samples gate :readout readout)
                       (expect (plusp bound))
                       (expect-within own (exact-float fidelity) :absolute 1/1000)
                       (when lost-p
                         (expect-within own-through (exact-float through) :absolute 1/1000))))))))))

(deftest what-is-missing-along-any-axes
    (:suite axes-checks
     :claim "UNSEEN-AXES counts the combinations of a qubit's own axes that are missing, and as many of x, y and z as it takes that no state is left open. Axes in a plane, three states or four in a plane, and a combination of a state and a setting without a run are an UNDETERMINED-STATE error, for states, processes and fidelities. What takes x, y and z alone refuses others")
  (flet ((counted (&rest settings)
           (make-state-samples (loop for axes in settings collect (make-sample-context axes (list (cons (make-array (length axes) :element-type 'bit :initial-element 0) 10)))))))
    (let ((v '(3/5 0 4/5)))
      (expect-equal (list '((:y)) 1) (multiple-value-list (unseen-axes (counted '(:x) (list v)))))
      (expect-equal (list '((:x) (:y)) 2) (multiple-value-list (unseen-axes (counted (list v)))))
      (expect-equal (list '() 0) (multiple-value-list (unseen-axes (counted '(:y) '(:x) (list v)))))
      ;; The first qubit needs x, y and v, and the second x, y and z.
      (expect-equal (list (list (list v :y) (list v :z)) 7) (multiple-value-list (unseen-axes (counted (list v :x) '(:x :z)) :limit 2)))
      (expect-signals undetermined-state (sampled-quantum-register (counted '(:x) '(:z) (list v))))
      (expect-signals undetermined-state (sampled-fidelity (counted '(:x) '(:z) (list v)) (make-quantum-register 1)))
      (expect-signals operation-error (confirm-quantum-register (make-quantum-register 1) (counted (list v))))
      (expect-signals operation-error (sampled-order (counted (list v :x :x))))
      (expect-signals operation-error (sampled-groups (counted (list v :x :x))))
      (expect-signals operation-error (sampled-noise-model (counted (list v :x))))))
  (let ((axes '((:x :y :z))))
    (dolist (states (list (rest *four-states*)
                          '((:x . 0) (:x . 1) (:z . 0) (:z . 1))))
      (let ((samples (grid-samples (list states) axes '() 100)))
        (expect-signals undetermined-state (sampled-quantum-process samples))
        (expect-signals undetermined-state (sampled-fidelity samples '(:h 0)))))
    (let ((all (blackfire/samples::%samples-contexts (grid-samples (list *four-states*) axes '() 100))))
      (expect (sampled-quantum-process (make-state-samples all)))
      ;; Along x only the other state of y was prepared.
      (let ((wrong (make-state-samples (cons (make-sample-context '(:y :x) '((#*10 . 50) (#*11 . 50))) (remove '(:y :x) all :key #'context-axes :test #'equal)))))
        (expect-signals undetermined-state (sampled-quantum-process wrong))
        (expect-signals undetermined-state (sampled-fidelity wrong '(:h 0)))))))

(deftest states-agree-along-any-axes
    (:suite axes-checks
     :claim "AGREES-P takes some settings of any axes: its sum is that of the squared differences of the means along them, each product once, and its bound that of the formula. The state that the samples come from agrees, one with the opposite along them is refuted, and one that differs at right angles to them agrees too")
  (let* ((v '(3/5 0 4/5))
         (samples (make-state-samples (list (make-sample-context (list v) '((#*0 . 900) (#*1 . 100))))))
         (along (run-quantum-circuit (make-quantum-register 1) (append (prepared-quantum-circuit (list v) '(0)) '((:depolarize 0 3/20)))))
         (by-hand (/ (expt (1+ (sqrt (* 2 (logarithm-of-share 1 1/1000)))) 2) 1000)))
    (multiple-value-bind (true-p sum bound) (blackfire/samples:agrees-p along samples 1/1000)
      (expect true-p)
      (expect (exact-equal-p 0 sum) "a depolarized state keeps 4/5 of its means")
      (expect (by-little-above-p bound by-hand)))
    (multiple-value-bind (true-p sum) (blackfire/samples:agrees-p (make-quantum-register 1) samples 1/1000)
      (expect true-p "(0 0 1) has the mean 4/5 along V")
      (expect (exact-equal-p 0 sum)))
    (multiple-value-bind (true-p sum) (blackfire/samples:agrees-p (run-quantum-circuit (make-quantum-register 1) '((:x 0))) samples 1/1000)
      (expect (not true-p))
      (expect (exact-equal-p 64/25 sum)))
    ;; A Bell pair: the mean along V of both is 1, and each qubit alone has the mean 0. Two settings show the mean of V on qubit 0.
    (let ((pair (make-state-samples (list (make-sample-context (list v v) '((#*00 . 300) (#*11 . 100)))
                                          (make-sample-context (list v :x) '((#*00 . 100) (#*01 . 100) (#*10 . 100) (#*11 . 100)))))))
      (multiple-value-bind (true-p sum bound) (blackfire/samples:agrees-p (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))) pair 1/1000)
        (declare (ignore true-p))
        ;; 1/4 for V on the first, 1/2 for it on the second, V V is right, and V X has the mean 0 and not 3/5.
        (expect (exact-equal-p (+ 1/16 1/4 9/25) sum))
        (expect (by-little-above-p bound (* 9/2 (/ 1000 400) by-hand)))))))

;;; ------------------------------------------------------------------
;;; The bounds

(defun lesser-fidelity-bound (groups chance)
  "The lesser of the two bounds of SAMPLED-FIDELITY for the CHANCE, by steps 2 and 3 of docs/tomography.md. GROUPS is a list of lists, the number of runs of a group and then lists (VALUE SHARE): that share of them adds VALUE."
  (let* ((ranges (loop for (nil . values) in groups collect (- (loop for (value) in values maximize value) (loop for (value) in values minimize value))))
         (range-bound (sqrt (* (logarithm-of-share 4 chance)
                               (loop for (runs) in groups for range in ranges sum (/ (float (* range range) 1d0) (* 2 runs))))))
         (logarithm (logarithm-of-share 8 chance))
         (variance (loop for (runs . values) in groups
                         for mean = (loop for (value share) in values sum (* value share))
                         sum (/ (loop for (value share) in values sum (* share (expt (- value mean) 2))) (1- runs))))
         (least (loop for (runs) in groups for range in ranges unless (zerop range) minimize runs)))
    (min range-bound
         (+ (sqrt (* 2d0 logarithm variance))
            (* logarithm (loop for (runs) in groups for range in ranges maximize (/ range runs)) (+ 1/3 (* 2 (sqrt (/ least (- least 1d0))))))))))

(defun means-context (axes prepared mean runs &optional (share 1))
  "The context of one qubit, or of one with a PREPARED bit unless it is NIL, whose found bit has the MEAN among those of RUNS runs that got through, the SHARE of them, by a detector that is right."
  (flet ((bits (found) (coerce (if prepared (list prepared found) (list found)) 'simple-bit-vector)))
    (let ((counts (list (cons (bits 0) (* runs share (/ (+ 1 mean) 2))) (cons (bits 1) (* runs share (/ (- 1 mean) 2))))))
      (if (= 1 share)
          (make-sample-context axes counts)
          (make-process-context (list (first axes)) (list (second axes)) counts
                                :lost (list (cons (coerce (list prepared) 'simple-bit-vector) (* runs (- 1 share)))))))))

(defun idle-means (runs &optional (share 1))
  "Samples of a process that leaves 4/5 of each mean, from *FOUR-STATES* and along *SOME-AXES*. The SHARE of the RUNS gets through."
  (make-state-samples
   (loop for (before prepared . means) in '((:z 0 0 0 16/25) (:z 1 0 0 -16/25) (:x 0 4/5 0 12/25) (:y 0 0 -4/5 0))
         append (loop for axis in *some-axes*
                      for mean in means
                      collect (means-context (list before axis) prepared mean runs share)))))

(deftest bounds-along-any-axes-are-those-of-the-proofs
    (:suite axes-checks
     :claim "For counts that are written down here, along x, y and (3/5 0 4/5) and from four states, the bounds of states, processes and fidelities, with a readout model and without, and with lost runs, are those of docs/tomography.md, worked out apart from the library, to some millionths. FAITHFUL changes nothing, since its bound is proved for x, y and z alone")
  (let* ((chance 1/1000)
         (runs 1000)
         ;; The weights along x, y and V are (1 0 -3/4), (0 1 0) and (0 0 5/4).
         (state-spread (/ 33/8 runs))
         ;; The matrix W takes the chances of the four states to A, X, Y and Z, and the squares of its entries add up to 1 for each of these.
         (process-spread (* 4 state-spread))
         (readout (sampled-readout (list (make-sample-context '(:z :z) '((#*00 . 9000) (#*01 . 1000) (#*10 . 2000) (#*11 . 8000))))))
         (range (/ 20d0 7))
         (wider (expt (/ range 2) 2))
         (bias (lambda (share) (* range (sqrt (/ (logarithm-of-share 4 share) (* 2 10000)))))))
    (flet ((deviation (spread share) (* (sqrt spread) (+ 1 (sqrt (* 2 (logarithm-of-share 1 share))))))
           (close-p (bound by-hand) (expect (by-little-above-p bound by-hand) (format nil "~F, by hand ~F" (exact-float bound) by-hand)))
           (blurred (samples)
             ;; What the detector of READOUT makes of them: it takes 0 for 1 in 1 of 10 runs, and 1 for 0 in 1 of 5.
             (make-state-samples
              (loop for context in (blackfire/samples::%samples-contexts samples)
                    collect (make-sample-context (context-axes context)
                                                 (loop for (bits . count) in (context-counts context)
                                                       for last = (1- (length bits))
                                                       for wrong = (if (zerop (sbit bits last)) 1/10 1/5)
                                                       for other = (let ((other (copy-seq bits))) (setf (sbit other last) (- 1 (sbit bits last))) other)
                                                       collect (cons bits (* count (- 1 wrong)))
                                                       collect (cons other (* count wrong))))))))
      ;; A state with the means 3/5, 0 and 0. It is what the samples show, and has both parts, so the bound is half of what the three means can be off by.
      (let* ((samples (make-state-samples (loop for axis in *some-axes* for mean in '(3/5 0 9/25) collect (means-context (list axis) nil mean runs))))
             (blurred (blurred samples))
             (target (make-quantum-register 1)))
        (dolist (estimate '(:nearest :smallest-bound))
          (close-p (quantum-register-sampling-bound (sampled-quantum-register samples :estimate estimate)) (/ (deviation state-spread chance) 2)))
        (expect-within (probability-of-plus (sampled-quantum-register samples :estimate :nearest)) 4/5 :absolute 1d-5)
        ;; The state |0> has one part. The bound by the largest eigenvalue would be smaller for it, and is proved for x, y and z alone.
        (let ((pure (make-state-samples (loop for axis in *some-axes* for mean in '(0 0 4/5) collect (means-context (list axis) nil mean runs)))))
          (expect (< (sqrt (/ (* 8 (logarithm-of-share 4 chance)) 3 runs)) (- (/ (deviation state-spread chance) 2) 1/1000)))
          (close-p (quantum-register-sampling-bound (sampled-quantum-register pure)) (/ (deviation state-spread chance) 2)))
        ;; The errors along x and V come together in the mean of Z, and are 3/4 + 5/4 of one at most.
        (close-p (quantum-register-sampling-bound (sampled-quantum-register blurred :estimate :nearest :readout readout))
                 (/ (+ (deviation (* wider state-spread) (/ chance 2)) (* (sqrt (+ 1 1 4d0)) (funcall bias (/ chance 2)))) 2))
        ;; The fidelity to |0> is (1 + Z)/2. A run along x adds -3/8 or 3/8, and one along V adds 5/8 or -5/8.
        (multiple-value-bind (fidelity bound) (sampled-fidelity samples target)
          (expect-within fidelity 1/2 :absolute 2d-6)
          (close-p bound (lesser-fidelity-bound (list (list runs '(-3/8 4/5) '(3/8 1/5)) (list runs '(5/8 17/25) '(-5/8 8/25))) chance)))
        (multiple-value-bind (fidelity bound) (sampled-fidelity blurred target :readout readout)
          (expect-within fidelity 1/2 :absolute 2d-6)
          ;; By the inverse of the detector a found 0 counts 9/7, and a found 1 counts -11/7.
          (close-p bound (+ (lesser-fidelity-bound (loop for (weight zero) in '((-3/8 19/25) (5/8 169/250)) ; (9/10) P + (1/5) (1 - P)
                                                         collect (list runs (list (* weight 9/7) zero) (list (* weight -11/7) (- 1 zero))))
                                                   (/ chance 2))
                            (funcall bias (/ chance 2))))))
      ;; A process that leaves 4/5 of each mean is what the samples show.
      (let ((samples (idle-means runs)))
        (dolist (faithful '(nil t))
          (let ((found (sampled-quantum-process samples :digits 30 :faithful faithful)))
            (expect-within (fidelity found '(:id 0)) 17/20 :absolute 1d-5)
            (close-p (noise-map-bound found) (/ (deviation process-spread chance) 2))))
        (close-p (noise-map-bound (sampled-quantum-process (blurred samples) :digits 30 :readout readout))
                 (/ (+ (deviation (* wider process-spread) (/ chance 2)) (* (sqrt 6d0) (funcall bias (/ chance 2)))) 2)))
      ;; A fifth of the runs of each state is lost. The mean of 1 after the process has a quarter of the variance, and the weight 1/3 in each of the three settings.
      (let* ((samples (idle-means runs 4/5))
             (found (sampled-quantum-process samples :digits 30))
             (half (/ chance 2)))
        (expect-within (nth-value 1 (fidelity found '(:id 0))) 4/5 :absolute 1d-6)
        ;; What gets through is the mean of both states along z, in three settings.
        (close-p (noise-map-bound found) (/ (+ (deviation (+ process-spread (/ 1/3 runs)) half) (hoeffding 1 (* 6 runs) half)) 2))
        ;; F is (A + XX - YY + ZZ)/4, in the order before and after. Each row has a state, its weights in A, X, Y and Z, and the mean that it has along x, y and V.
        (let ((groups (loop for (a x y z . means) in '((1/2 -1/2 -1/2 1/2 0 0 16/25) (1/2 -1/2 -1/2 -1/2 0 0 -16/25) (0 1 0 0 4/5 0 12/25) (0 0 1 0 0 -4/5 0))
                            append (loop for weight in (list (- x (* 3/4 z)) (- y) (* 5/4 z))
                                         for mean in means
                                         collect (list runs
                                                       (list (/ (+ (/ a 3) weight) 4) (* 4/5 (/ (+ 1 mean) 2)))
                                                       (list (/ (- (/ a 3) weight) 4) (* 4/5 (/ (- 1 mean) 2)))
                                                       (list 0 1/5))))))
          (multiple-value-bind (fidelity bound through its-bound) (sampled-fidelity samples '(:id 0))
            (expect-within fidelity (* 4/5 17/20) :absolute 2d-6)
            (expect-equal 4/5 through)
            (close-p bound (lesser-fidelity-bound groups chance))
            (close-p its-bound (hoeffding 1 (* 6 runs) chance))))))))

(deftest errors-of-two-detectors-along-any-axes
    (:suite axes-checks
     :claim "The fidelity of two qubits to |00> is a quarter of 1, two means of one qubit and one of both. Along x, y and (3/5 0 4/5) a mean along z takes over twice the error of a detector, and that of both qubits four times the error of both detectors. So when a readout model comes from 100 times as many runs with the same shares, the bound falls by what that makes of its errors, to some millionths")
  (flet ((bound (scale)
           (nth-value 1 (sampled-fidelity (make-state-samples (loop for axes in (all-axes 2 *some-axes*)
                                                                    collect (make-sample-context axes '((#*00 . 500) (#*01 . 200) (#*10 . 200) (#*11 . 100)))))
                                          (make-quantum-register 2)
                                          :readout (sampled-readout (list (make-sample-context '(:z :z :z :z)
                                                                                               (loop for (bits . count) in '((#*0000 . 81) (#*0001 . 9) (#*0010 . 9) (#*0011 . 1) (#*1111 . 64) (#*1110 . 16) (#*1101 . 16) (#*1100 . 4))
                                                                                                     collect (cons bits (* 100 scale count)))))))))
         ;; By the inverse of a detector the two results are 20/7 apart. Both qubits have two events for each of two bits, and half of the chance is for them.
         (by-hand (scale)
           (let ((one (* 20/7 (sqrt (/ (logarithm-of-share 8 1/2000) (* 2 10000 scale))))))
             (/ (+ (* 2 2 one) (* 4 (1- (expt (1+ one) 2)))) 4))))
    (expect-within (- (bound 1) (bound 100)) (- (by-hand 1) (by-hand 100)) :absolute 5d-6)))

(deftest the-spread-along-any-axes-is-what-chance-makes-it
    (:suite axes-checks
     :claim "For a process that ends in the even mixture, and 400 drawn sets of three to five axes and four to six states, each with 20 to 60 runs of each combination, the mean of |F - F0|^2 over its bound is between 9/10 and 11/10. So what the bound says of chance can be neither smaller nor much larger")
  (let* ((prng (make-prng 20270202))
         (sum 0)
         (tries 400))
    (flet ((drawn-axes (number)
             (loop repeat number collect (rational-axis (/ (draw (integers -20 20) prng) (draw (integers 5 15) prng)) (/ (draw (integers -20 20) prng) (draw (integers 5 15) prng))))))
      (loop with count = 0
            while (< count tries)
            do (let ((states (loop for axis in (drawn-axes (draw (integers 4 6) prng)) collect (cons axis (draw (integers 0 1) prng))))
                     (axes (drawn-axes (draw (integers 3 5) prng))))
                 (handler-case
                     (multiple-value-bind (table bound)
                         (blackfire/noise::%seen-table
                          (make-state-samples
                           (loop for (before . bit) in (remove-duplicates states :test #'equal)
                                 append (loop for after in (remove-duplicates axes :test #'equal)
                                              collect (let* ((runs (draw (integers 20 60) prng))
                                                             (ones (loop repeat runs sum (draw (integers 0 1) prng))))
                                                        (make-sample-context (list before after) (list (cons (coerce (list bit 0) 'simple-bit-vector) (- runs ones))
                                                                                                       (cons (coerce (list bit 1) 'simple-bit-vector) ones)))))))
                          1)
                       (incf count)
                       ;; The bounds have other denominators each, so an exact sum would take minutes on some Lisps.
                       (incf sum (round (/ (loop for k from 1 below 16 sum (expt (row-major-aref table k) 2)) (expt 2 56)) bound)))
                   ;; Few draws are in a plane, or have an axis twice.
                   (undetermined-state () nil)))))
    (expect (< 9/10 (/ sum tries (expt 2 40)) 11/10) (format nil "~F" (/ sum tries (expt 2 40))))))
