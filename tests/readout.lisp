;;;; tests/readout.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of runs that get lost and of bits that are read wrong. All samples are simulated. Most have shares that are nearly the probabilities, so that what is found has to be nearly the truth, and some
;;; are drawn with fixed seeds. The bounds are compared with their formulas, worked out here in floats for counts that are written down.

(defsuite readout-checks :parent all
  :documentation "Lost runs, and errors of reading.")

(defun detector (zero one &optional (lost-zero 0) (lost-one 0))
  "What a detector does to a qubit that it reads along z: it takes 0 for 1 with the chance ZERO and 1 for 0 with ONE, and loses them with LOST-ZERO and LOST-ONE."
  (make-quantum-operation
   (remove 0 (list (cons (- 1 zero lost-zero) #2A((1 0) (0 0)))
                   (cons zero #2A((0 0) (1 0)))
                   (cons (- 1 one lost-one) #2A((0 0) (0 1)))
                   (cons one #2A((0 1) (0 0))))
           :key #'car)))

(defparameter *filter* (make-noise-map '((1 . #2A((1 0) (0 1/2)))))
  "What lets |0> through always and |1> in 1 of 4 runs, and keeps their phase.")

(defun on-each (count operation)
  "OPERATION on each of COUNT qubits."
  (loop for qubit below count collect (list operation qubit)))

(defun found-and-lost (count operations number)
  "What NUMBER runs of OPERATIONS on COUNT qubits find along z, as shares that are nearly the probabilities, a list of conses (BITS . COUNT), and how many are lost."
  (let* ((quantum-register (run-quantum-circuit (make-quantum-register count) operations))
         (through (exact-float (quantum-register-success-probability quantum-register)))
         (state (state-of quantum-register))
         (counts (loop for bits in (all-bits count)
                       for i from 0
                       collect (cons (coerce bits 'simple-bit-vector) (round (* number through (exact-float (aref state i i))))))))
    (values counts (- number (reduce #'+ counts :key #'cdr)))))

(defun process-samples (count operations number &key after (settings (all-axes (* 2 count))) (lost-p t))
  "Samples of what OPERATIONS do to COUNT qubits, with NUMBER runs of each prepared state and AFTER before the bits are read, and with the lost runs if LOST-P is true."
  (make-state-samples
   (loop for axes in settings
         collect (let ((lost '())
                       (counts '())
                       (before (subseq axes 0 count))
                       (behind (subseq axes count)))
                   (dolist (bits (all-bits count))
                     (multiple-value-bind (found missing)
                         (found-and-lost count (append (prepared-quantum-circuit before bits) operations (axes-quantum-circuit behind) after) number)
                       (push (cons (coerce bits 'simple-bit-vector) missing) lost)
                       (loop for (own . times) in found
                             do (push (cons (concatenate 'simple-bit-vector bits own) times) counts))))
                   (if lost-p
                       (make-process-context before behind counts :lost lost)
                       (make-sample-context axes counts))))))

(defun state-samples-read (count quantum-circuit number after &optional lost-p)
  "Samples of COUNT qubits after QUANTUM-CIRCUIT, NUMBER along each setting, with AFTER before the bits are read, and with the lost runs if LOST-P is true."
  (make-state-samples
   (loop for axes in (all-axes count)
         collect (multiple-value-bind (found missing) (found-and-lost count (append quantum-circuit (axes-quantum-circuit axes) after) number)
                   (make-sample-context axes found :lost (and lost-p missing))))))

(defun readings (count number after &optional lost-p)
  "Samples of preparing COUNT qubits along z and reading them at once, for SAMPLED-READOUT, with AFTER before the bits are read."
  (process-samples count '() number :after after :settings (list (make-list (* 2 count) :initial-element :z)) :lost-p lost-p))

(defun worst-event (first second)
  "The most that the probability of an event differs between FIRST and SECOND, matrices in floats with any trace: the larger sum of eigenvalues of one sign."
  (let ((values (float-eigenvalues (table (array-dimension first 0) (array-dimension first 1)
                                          (lambda (i j) (- (aref first i j) (aref second i j)))))))
    ;; Each is there twice.
    (/ (max (loop for value in values when (plusp value) sum value)
            (- (loop for value in values when (minusp value) sum value)))
       2)))

(defun choi-floats (process)
  "The Choi matrix of PROCESS over the dimension, in floats."
  (as-floats (quantum-process-choi-matrix process)))

(defun process-of (operations count)
  "The QUANTUM-PROCESS of OPERATIONS on COUNT qubits."
  (make-quantum-process (quantum-circuit-noise-map operations count)))

(defun expect-within (found wanted &key absolute)
  "Expect that FOUND and WANTED are at most ABSOLUTE apart."
  (expect (<= (abs (- found wanted)) absolute) (format nil "~F, and not ~F" found wanted)))

(defun hoeffding (range runs chance)
  "How far the mean of RUNS numbers with this RANGE is from the true one at most, in both directions, but with the CHANCE."
  (* range (sqrt (/ (logarithm-of-share 2 chance) (* 2 runs)))))

;;; ------------------------------------------------------------------
;;; Lost runs

(deftest contexts-count-lost-runs
    (:suite readout-checks
     :claim "MAKE-PROCESS-CONTEXT keeps the counts and the lost runs of each prepared state, and puts those along the same axes together, also when a state lost all its runs. MAKE-SAMPLE-CONTEXT keeps the number of lost runs, which is unknown when one of two contexts doesn't say it. Malformed ones, one without the lost runs, and samples that count them only in part are refused, and so are samples of a process where those of a state are needed, and the other way around")
  (let* ((first (make-process-context '(:z) '(:x) '((#*00 . 3) (#*01 . 2)) :lost '((#*0 . 5) (#*1 . 0))))
         (second (make-process-context '(:z) '(:x) '() :lost '((#*1 . 7))))
         (both (first (blackfire/samples::%samples-contexts (make-state-samples (list first second))))))
    (expect (equal '(:z :x) (context-axes first)))
    (expect (equal '((#*0 . 5)) (context-lost first)))
    (expect (equal '((#*0 . 5) (#*1 . 7)) (context-lost both)))
    (expect (equal '((#*00 . 3) (#*01 . 2)) (context-counts both)))
    (expect-equal 5 (context-size both))
    (expect (search "12 lost" (princ-to-string both)))
    (flet ((lost (&rest numbers)
             (context-lost (first (blackfire/samples::%samples-contexts
                                   (make-state-samples (loop for number in numbers collect (make-sample-context '(:z) '((#*0 . 1)) :lost number))))))))
      (expect-equal 5 (lost 2 3))
      (expect-equal 0 (lost 0))
      (expect-equal nil (lost 2 nil))
      (expect-equal nil (lost nil)))
    (dolist (call (list (lambda () (make-process-context '(:z) '(:x) '((#*00 . 3))))
                        (lambda () (make-process-context '(:z) '(:x :z) '((#*000 . 3)) :lost '()))
                        (lambda () (make-process-context '(:z) '(:x) '((#*0 . 3)) :lost '()))
                        (lambda () (make-process-context '(:z) '(:x) '() :lost '()))
                        (lambda () (make-process-context '(:z) '(:x) '((#*00 . 3)) :lost 4))
                        (lambda () (make-process-context '(:z) '(:x) '((#*00 . 3)) :lost '((#*00 . 4))))
                        (lambda () (make-sample-context '(:z) '((#*0 . 1)) :lost -1))
                        (lambda () (make-sample-context '(:z) '((#*0 . 1)) :lost 1/2))
                        (lambda () (make-state-samples (list first (make-sample-context '(:z :z) '((#*00 . 1))))))
                        (lambda () (sampled-quantum-register (process-samples 1 '() 100)))
                        (lambda () (sampled-fidelity (process-samples 1 '() 100) (make-quantum-register 2)))
                        (lambda () (part-samples (process-samples 1 '() 100) '(0 1)))
                        (lambda () (sampled-noise-model (process-samples 1 '() 100)))
                        (lambda () (sampled-quantum-process (process-samples 1 '() 100) :empty (process-samples 1 '() 100 :lost-p nil)))))
      (expect-signals operation-error (funcall call)))))

(deftest lossy-processes-are-found
    (:suite readout-checks
     :claim "From shares that are nearly the probabilities a filter that lets |1> through in 1 of 4 runs, with a gate or noise, is found to 1/1000 when the lost runs are counted, and how often each state gets through with it. From the runs that were found alone it is off by more than 1/5. The same holds for two qubits, for noise behind a gate, and when what an empty quantum circuit loses is divided out")
  (loop for (count operations) in (list (list 1 (list (list *filter* 0)))
                                        (list 1 (list '(:h 0) (list *filter* 0) '(:damp 0 9/25)))
                                        (list 2 (list '(:cnot 0 1) (list *filter* 1) '(:lose 0 1/3))))
        for true = (process-of operations count)
        for samples = (process-samples count operations 1000000)
        for found = (sampled-quantum-process samples)
        do (expect (< (worst-event (choi-floats found) (choi-floats true)) 1/1000) (format nil "~S" operations))
           (expect-within (nth-value 1 (fidelity found '(:h 0))) (exact-float (nth-value 1 (fidelity true '(:h 0)))) :absolute 1/1000)
           (expect (typep found 'quantum-process))
           (expect (< 1/5 (worst-event (choi-floats (sampled-quantum-process (process-samples count operations 1000000 :lost-p nil))) (choi-floats true)))))
  (let ((true (process-of (list (list *filter* 0)) 1)))
    (expect (< (worst-event (choi-floats (sampled-noise (process-samples 1 (list '(:h 0) (list *filter* 0)) 1000000) :gate '(:h 0))) (choi-floats true)) 1/1000))
    (expect (< (worst-event (choi-floats (sampled-quantum-process (process-samples 1 (list (list *filter* 0)) 10000000 :after '((:lose 0 1/2)))
                                                                  :empty (process-samples 1 '() 10000000 :after '((:lose 0 1/2)))))
                            (choi-floats true))
               1/1000))))

(deftest nothing-lost-changes-nothing
    (:suite readout-checks
     :claim "When no run is lost and all are counted, the process and the fidelity are those that the runs give without the count, and only the bound has a part more, for how often a run may get lost all the same")
  (loop for (count operations number) in '((1 ((:h 0) (:damp 0 9/25)) 1000) (1 ((:t 0) (:depolarize 0 1/10)) 50) (2 ((:cnot 0 1) (:depolarize 1 1/10)) 200))
        for plain = (process-samples count operations number :lost-p nil)
        for counted = (process-samples count operations number)
        for first = (sampled-quantum-process plain :digits 20)
        for second = (sampled-quantum-process counted :digits 20)
        do (expect (< (worst-event (choi-floats first) (choi-floats second)) 1/1000))
           (expect (< (noise-map-bound first) (noise-map-bound second)))
           (multiple-value-bind (fidelity bound through) (sampled-fidelity counted '(:h 0) :chance 1/100)
             (expect-equal 1 through)
             (expect-within fidelity (sampled-fidelity plain '(:h 0)) :absolute 2/1000000)
             (expect (< 0 bound)))))

(deftest runs-that-get-through-are-not-off-on-average
    (:suite readout-checks
     :claim "For 40 drawn samples of a gate that works in 1 of 10 runs, with 60 runs of each prepared state, the mean of how often a run gets through the process that was found is within 4 of its standard deviations of 1/10. A search that lets that number go adds runs, and is off by far more")
  (let* ((number 60)
         (repeats 40)
         (sum (loop for seed from 1 to repeats
                    sum (nth-value 1 (fidelity (sampled-quantum-process (drawn-process-samples 1 '((:h 0) (:lose 0 9/10)) number (* 1000 seed))) '(:h 0)))))
         (deviation (sqrt (/ (* 1/10 9/10) (* repeats number 2 9)))))
    (expect (< (abs (- (/ sum repeats) 1/10)) (* 4 deviation)) (format nil "~F" (/ sum repeats)))))

(defun drawn-process-samples (count operations number seed &key (settings (all-axes (* 2 count))) after)
  "Samples as PROCESS-SAMPLES returns, drawn from SEED."
  (make-state-samples
   (loop for axes in settings
         collect (let ((lost '())
                       (before (subseq axes 0 count)))
                   (let ((counts (loop for bits in (all-bits count)
                                       append (let ((found (sample-runs (make-quantum-register count :seed (incf seed))
                                                                        (append (prepared-quantum-circuit before bits) operations (axes-quantum-circuit (subseq axes count)) after)
                                                                        (all-qubits count) number)))
                                                (push (cons (coerce bits 'simple-bit-vector) (- number (reduce #'+ found :key #'cdr))) lost)
                                                (loop for (own . times) in found collect (cons (concatenate 'simple-bit-vector bits own) times))))))
                     (make-process-context before (subseq axes count) counts :lost lost))))))

(defun lossy-idle-samples (runs wrong lost)
  "Samples of doing nothing to one qubit with RUNS runs of each prepared state, of which the share LOST is lost, and the share WRONG of the others is found on the other side along the axis of preparing."
  (make-state-samples
   (loop for (before after) in (all-axes 2)
         collect (make-process-context
                  (list before) (list after)
                  (loop for bit below 2
                        append (loop for found below 2
                                     for right = (if (eq :y before) (- 1 bit) bit)
                                     for share = (cond ((not (eq before after)) 1/2) ((= found right) (- 1 wrong)) (t wrong))
                                     collect (cons (coerce (list bit found) 'simple-bit-vector) (* share (- 1 lost) runs))))
                  :lost (list (cons #*0 (* lost runs)) (cons #*1 (* lost runs)))))))

(deftest bounds-with-lost-runs-are-those-of-the-proofs
    (:suite readout-checks
     :claim "For counts that are written down here the bound of SAMPLED-QUANTUM-PROCESS with lost runs is that of docs/tomography.md, worked out apart from the library, to some millionths: half of the distance that chance allows the table, and half of what it allows to how often a run gets through, each with half of the chance. FAITHFUL changes nothing then. So is the bound on how often a run gets through, and that of SAMPLED-FIDELITY, where a lost run is a third result, for few and for many runs")
  (loop for (runs wrong lost) in '((1000 1/10 1/5) (2000 1/20 9/10))
        for samples = (lossy-idle-samples runs wrong lost)
        for chance = 1/1000
        ;; In a setting each mean has the variance 1/(2 RUNS) at most, and a quarter of that when it only says what got through. Nine products need one setting, three are 1 before and three 1 after, each in three settings, and the 1 is in all nine.
        for spread = (* (/ (* 2d0 runs)) (+ 9 (* 3 1/3) (* 3 1/3 1/4) (* 1/9 1/4)))
        for off = (* (sqrt spread) (+ 1 (sqrt (* 2 (logarithm-of-share 2 chance)))))
        for through = (lambda (share) (hoeffding 1 (* 18 runs) share))
        for by-hand = (/ (+ off (funcall through (/ chance 2))) 2)
        do (dolist (faithful '(nil t))
             (let ((found (sampled-quantum-process samples :digits 30 :faithful faithful)))
               (expect (by-little-above-p (noise-map-bound found) by-hand) (format nil "~F, by hand ~F" (exact-float (noise-map-bound found)) by-hand))
               (expect-within (nth-value 1 (fidelity found '(:id 0))) (- 1 lost) :absolute 1d-6)))
           ;; F is (1 + X + Y + Z)/4 for the means of the three settings that have one axis before and after, and their share of the 1 is a third. A run adds 1/3 (with the 1 of its own mean: 4/3) or 1/3 - 1, over 4, or 0.
           (let* ((diagonal (make-state-samples (remove-if-not (lambda (context) (eq (first (context-axes context)) (second (context-axes context))))
                                                               (blackfire/samples::%samples-contexts samples))))
                  (values (list (list (/ 1d0 3) (- 1 lost (* wrong (- 1 lost)))) (list (/ -1d0 6) (* wrong (- 1 lost))) (list 0d0 lost)))
                  (mean (loop for (value share) in values sum (* value share)))
                  (variance (* (/ runs (1- runs)) (loop for (value share) in values sum (* share (expt (- value mean) 2)))))
                  ;; There are six groups, and each has the weight 1/2 in its setting.
                  (range-bound (/ (hoeffding 1/2 1 (/ chance 2)) (sqrt (/ (* 4 runs) 6d0))))
                  (logarithm (logarithm-of-share 8 chance))
                  (variance-bound (+ (sqrt (* 2 logarithm (/ (* 6 variance) (* 4 runs))))
                                     (* logarithm (/ (* 1/2 1/2) runs) (+ 1/3 (* 2 (sqrt (/ runs (- runs 1d0)))))))))
             (multiple-value-bind (fidelity bound got-through its-bound) (sampled-fidelity diagonal '(:id 0))
               (expect-within fidelity (* 3 mean) :absolute 2d-6)
               (expect-equal (- 1 lost) got-through)
               (expect (by-little-above-p bound (min range-bound variance-bound)) (format nil "~F, by hand ~F and ~F" (exact-float bound) range-bound variance-bound))
               (expect (by-little-above-p its-bound (hoeffding 1 (* 6 runs) chance)))))))

(deftest how-often-runs-get-through-is-part-of-the-bound
    (:suite readout-checks
     :claim "For pairs of exact processes that lose runs, among them such as differ in that alone, the probability of no event differs by more than half of the length of the difference of their tables and half of the difference of how often a run gets through. For one that forgets the state and one that loses 1 of 4 runs as well it is just that, so neither part can be left out. What the library finds from the table of one is within its bound from the other")
  (flet ((check (first second qubits least-share)
           (let* ((first (process-of first qubits))
                  (second (process-of second qubits))
                  (tables (loop for process in (list first second) collect (blackfire/noise::%table-of-noise process)))
                  (off (blackfire/noise::%length-above (blackfire/samples::%difference (first tables) (second tables))))
                  (through (abs (- (nth-value 1 (fidelity first (identity-gates qubits))) (nth-value 1 (fidelity second (identity-gates qubits))))))
                  (worst (worst-event (choi-floats first) (choi-floats second)))
                  (bound (/ (+ off through) 2)))
             (expect (<= worst (+ bound 1/1000000)) (format nil "~F, and the bound ~F" worst bound))
             (expect (<= (* least-share bound) worst) (format nil "~F of ~F" worst bound))
             (multiple-value-bind (outcomes distance) (blackfire/noise::%noise-near (first tables) off qubits nil through)
               (expect (<= (worst-event (choi-floats (make-quantum-process (make-quantum-operation outcomes))) (choi-floats second)) distance))))))
    (check '((:depolarize 0 3/4)) '((:depolarize 0 3/4) (:lose 0 1/4)) 1 999/1000)
    (check '((:h 0)) '((:h 0) (:lose 0 1/4)) 1 1/2)
    (check (list (list *filter* 0)) '((:lose 0 3/8)) 1 1/4)
    (check (list (list *filter* 0)) '() 1 1/4)
    (check '((:depolarize 0 1 15/16)) '((:depolarize 0 1 15/16) (:lose 1 1/2)) 2 999/1000)
    (check '((:cnot 0 1)) (list '(:cnot 0 1) (list *filter* 1)) 2 1/8)))

(defun identity-gates (qubits)
  "A quantum circuit that does nothing to each of QUBITS qubits."
  (loop for qubit below qubits collect (list :id qubit)))

(deftest lossy-processes-are-within-their-bounds
    (:suite readout-checks
     :claim "Of 60 processes that lose runs, from drawn samples with 50 or 500 runs of each prepared state and a chance of 1/2 to be wrong, no more are farther from the true one than their bound than chance allows, 1 time in a billion excepted, where far means the most that any probability differs. The same holds for the fidelity to H, and for how often a run gets through")
  (let ((failures (list 0 0 0)))
    (loop for seed from 1 to 60
          for operations = (list '(:h 0) (nth (mod seed 3) (list (list *filter* 0) '(:lose 0 9/10) '(:lose 0 1/10))) '(:depolarize 0 1/10))
          for true = (process-of operations 1)
          for samples = (drawn-process-samples 1 operations (nth (mod seed 2) '(50 500)) (* 1000 seed))
          for found = (sampled-quantum-process samples :chance 1/2)
          do (when (> (worst-event (choi-floats true) (choi-floats found)) (noise-map-bound found))
               (incf (first failures)))
             (multiple-value-bind (fidelity through) (fidelity true '(:h 0))
               (multiple-value-bind (own bound own-through through-bound) (sampled-fidelity samples '(:h 0) :chance 1/2)
                 (when (> (abs (- own (exact-float fidelity))) bound) (incf (second failures)))
                 (when (> (abs (- own-through (exact-float through))) through-bound) (incf (third failures))))))
    (dolist (number failures)
      (expect (or (<= number 30) (agrees-p number 60 1/2)) (format nil "~D failures" number)))))

;;; ------------------------------------------------------------------
;;; Errors of reading

(deftest readout-models-are-what-was-found
    (:suite readout-checks
     :claim "For counts that are written down SAMPLED-READOUT has the share of each list of bits that was found for each that was prepared, for qubits apart, for a group in any order, and with a row for lost runs. It takes the contexts along z from among others. Groups that leave a qubit out or are apart although runs were lost, bits that were never prepared, detectors that say nothing and contexts of no use are refused")
  (let* ((counts '((#*0000 . 90) (#*0001 . 10) (#*0101 . 80) (#*0100 . 20) (#*1010 . 70) (#*1000 . 30) (#*1111 . 100)))
         (context (make-sample-context '(:z :z :z :z) counts))
         (other (make-sample-context '(:z :z :z :x) '((#*0000 . 7)))))
    (flet ((parts (&rest options) (readout-model-parts (apply #'sampled-readout options))))
      (let ((parts (parts (list other context))))
        (expect (equal '((0) (1)) (mapcar #'car parts)))
        ;; Qubit 0 was found as 1 in none of its 200 runs with 0, and as 0 in 30 of those with 1.
        (expect (equalp #2A((1 3/20) (0 17/20)) (cdr (first parts))))
        (expect (equalp #2A((19/20 1/10) (1/20 9/10)) (cdr (second parts)))))
      (expect (equalp #2A((9/10 1/5 3/10 0) (1/10 4/5 0 0) (0 0 7/10 0) (0 0 0 1)) (cdr (first (parts (make-state-samples (list context)) :groups '((0 1)))))))
      (let ((turned (first (parts (list context) :groups '((1 0))))))
        (expect (equal '(1 0) (car turned)))
        ;; The rows and columns 1 and 2 have changed places.
        (expect (equalp #2A((9/10 3/10 1/5 0) (0 7/10 0 0) (1/10 0 4/5 0) (0 0 0 1)) (cdr turned))))
      (let ((lossy (make-process-context '(:z) '(:z) '((#*00 . 8) (#*01 . 1) (#*11 . 5)) :lost '((#*0 . 1) (#*1 . 5)))))
        (expect (equalp #2A((4/5 0) (1/10 1/2) (1/10 1/2)) (cdr (first (parts (list lossy)))))))
      (expect (equalp #2A((4/5 0) (1/5 1)) (cdr (first (parts (list (make-process-context '(:z) '(:z) '((#*00 . 8) (#*01 . 2) (#*11 . 5)) :lost '()))))))))
    (let ((lossy (make-process-context '(:z :z) '(:z :z) counts :lost '((#*00 . 1)))))
      (expect (equal '((0 1)) (mapcar #'car (readout-model-parts (sampled-readout (list lossy))))))
      (dolist (call (list (lambda () (sampled-readout (list lossy) :groups '((0) (1))))
                          (lambda () (sampled-readout (list context) :groups '((0))))
                          (lambda () (sampled-readout (list context) :group '((0) (1))))
                          (lambda () (sampled-readout (list other)))
                          (lambda () (sampled-readout '()))
                          (lambda () (sampled-readout '(1 2)))
                          (lambda () (sampled-readout (list (make-sample-context '(:z :z :z) '((#*000 . 1))))))
                          (lambda () (sampled-readout (list (make-sample-context '(:z :z) '((#*00 . 1))))))
                          (lambda () (sampled-readout (list (make-sample-context '(:z :z) '((#*00 . 1) (#*01 . 1) (#*10 . 1) (#*11 . 1))))))))
        (expect-signals operation-error (funcall call))))))

(deftest corrected-shares-are-those-before-the-detectors
    (:suite readout-checks
     :claim "For drawn distributions of the bits of 1 to 3 qubits and drawn errors of reading, for qubits apart or in groups, and with lost runs in one group, the shares that CORRECTED-SHARES returns are those that went in, exactly. The mean of each product of bits is that of the shares, exactly. A corrected share is refused as a count"
     :trials 30 :evidence (:max-failure-rate 1/8))
  (with-factors ((seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (count (draw (integers 1 3) prng))
           (size (expt 2 count))
           (groups (draw (one-of (case count (1 '(((0)))) (2 '(((0) (1)) ((1 0)))) (t '(((0) (1) (2)) ((2 0) (1)) ((1 2 0)))))) prng))
           (lossy-p (and (null (rest groups)) (zerop (draw (integers 0 1) prng)))))
      (flet ((drawn-shares (number &optional (first 0))
               ;; Of 1000, more for the one FIRST, so that the matrix has an inverse.
               (let ((numbers (loop for k below number collect (+ (draw (integers 0 20) prng) (if (= k first) 200 0)))))
                 (loop with sum = (reduce #'+ numbers) for x in numbers collect (/ x sum)))))
        (let* ((matrices (loop for group in groups
                               for states = (expt 2 (length group))
                               collect (loop for prepared below states collect (drawn-shares (if lossy-p (1+ states) states) prepared))))
               (chances (flet ((bits-of (number group) (loop with sum = 0 for qubit in group do (setf sum (+ sum sum (ldb (byte 1 (- count qubit 1)) number))) finally (return sum))))
                          ;; the chance to find each number, for each that was prepared
                          (table size size (lambda (found prepared)
                                             (loop with product = 1
                                                   for group in groups
                                                   for matrix in matrices
                                                   do (setf product (* product (nth (bits-of found group) (nth (bits-of prepared group) matrix))))
                                                   finally (return product))))))
               (before (drawn-shares size (draw (integers 0 (1- size)) prng)))
               (after (loop for found below size collect (loop for share in before for prepared from 0 sum (* share (aref chances found prepared))))))
          (labels ((whole (shares) (reduce #'lcm shares :key #'denominator))
                   (bits (number width) (coerce (loop for k from (1- width) downto 0 collect (ldb (byte 1 k) number)) 'simple-bit-vector)))
            (let* ((runs (whole (loop for k below (* size size) collect (row-major-aref chances k))))
                   (counts (loop for prepared below size
                                 append (loop for found below size
                                              collect (cons (bits (+ (* size prepared) found) (* 2 count)) (* runs (aref chances found prepared))))))
                   (axes (make-list count :initial-element :z))
                   (readout (sampled-readout (list (if lossy-p
                                                       (make-process-context axes axes counts
                                                                             :lost (loop for prepared below size
                                                                                         collect (cons (bits prepared count) (* runs (- 1 (loop for found below size sum (aref chances found prepared)))))))
                                                       (make-sample-context (append axes axes) counts)))
                                             :groups groups))
                   (number (whole after))
                   (found (make-sample-context axes (loop for share in after for k from 0 collect (cons (bits k count) (* number share)))
                                               :lost (* number (- 1 (reduce #'+ after)))))
                   (shares (corrected-shares found readout)))
              (expect (equalp (loop for share in before for k from 0 collect (cons (bits k count) share)) shares))
              (dolist (qubits (case count (1 '((0))) (2 '((0) (1 0))) (t '((1) (0 2) (2 1 0)))))
                (expect-equal (loop for (bits . share) in shares
                                    sum (if (evenp (loop for qubit in qubits sum (sbit bits qubit))) share (- share)))
                              (corrected-mean found readout qubits)))
              (unless (every #'integerp before)
                (expect-signals operation-error (make-sample-context axes shares))))))))))

(deftest bounds-of-corrected-means-are-those-of-the-proofs
    (:suite readout-checks
     :claim "For counts that are written down here the bound of CORRECTED-MEAN is that of docs/tomography.md, worked out apart from the library, to some millionths: for one qubit and for the product of two that are read apart, for two that are read together, and for one whose detector loses runs. Every context that doesn't fit is refused")
  (let ((chance 1/1000))
    (flet ((check (found readout qubits range runs biases)
             ;; BIASES are lists of the range of a group, how many events and columns all groups have, and the runs of each of its prepared states.
             (let ((by-hand (+ (hoeffding range runs (/ chance 2))
                               (1- (reduce #'* (loop for (own events prepared) in biases
                                                     collect (1+ (* own (sqrt (/ (logarithm-of-share events (/ chance 2)) (* 2 prepared)))))))))))
               (multiple-value-bind (mean bound) (corrected-mean found readout qubits :chance chance)
                 (expect (rationalp mean))
                 (expect (by-little-above-p bound by-hand) (format nil "~S: ~F, by hand ~F" qubits (exact-float bound) by-hand))))))
      ;; 0 is read as 1 in 1 of 10 runs, and 1 as 0 in 1 of 5. So 1 - 1/10 - 1/5 is 7/10, and the signs become 2/(7/10) apart. The state with the fewer runs counts.
      (let ((one (sampled-readout (list (make-sample-context '(:z :z) '((#*00 . 900) (#*01 . 100) (#*10 . 800) (#*11 . 3200)))))))
        (check '((#*0 . 300) (#*1 . 200)) one '(0) 20/7 500 '((20/7 4 1000))))
      ;; Two such qubits, each of them prepared as 0 and as 1 in 2,000 of 4,000 runs. One with the signs 1 and -1 gives 11/7 and -9/7 to what is found, so the product of both is between -99/49 and 121/49.
      (let* ((alone (lambda (found prepared) (if (= 0 prepared) (if (= 0 found) 9/10 1/10) (if (= 0 found) 1/5 4/5))))
             (counts (loop for (a b c d) in (all-bits 4)
                           collect (cons (coerce (list a b c d) 'simple-bit-vector) (* 1000 (funcall alone c a) (funcall alone d b)))))
             (context (make-sample-context '(:z :z :z :z) counts))
             (apart (sampled-readout (list context)))
             (found '((#*00 . 250) (#*11 . 250))))
        (check found apart '(0 1) 220/49 500 '((20/7 8 2000) (20/7 8 2000)))
        (check found apart '(1) 20/7 500 '((20/7 8 2000)))
        ;; In one group there are 2^4 - 2 events for each of 4 prepared states, which have 1,000 runs.
        (check found (sampled-readout (list context) :groups '((0 1))) '(0 1) 220/49 500 (list (list 220/49 (* 4 14) 1000)))
        (dolist (call (list (lambda () (corrected-mean found apart '()))
                            (lambda () (corrected-mean found apart '(0 0)))
                            (lambda () (corrected-mean found apart '(2)))
                            (lambda () (corrected-mean found apart '(0) :chance 0))
                            (lambda () (corrected-mean found apart '(0) :change 1/2))
                            (lambda () (corrected-mean '((#*0 . 1)) apart '(0)))
                            (lambda () (corrected-mean (make-sample-context '(:z) '((#*0 . 1))) apart '(0)))
                            (lambda () (corrected-mean context apart '(0)))
                            (lambda () (corrected-mean (process-samples 1 '() 10) apart '(0)))))
          (expect-signals operation-error (funcall call))))
      ;; 1 is lost in 1 of 5 runs, and nothing is read wrong. So 1 gets the number -5/4, and a lost run 0. There are 2^3 - 2 events for each of the two prepared states.
      (let ((lossy (sampled-readout (list (make-process-context '(:z) '(:z) '((#*00 . 1000) (#*11 . 800)) :lost '((#*1 . 200)))))))
        (check (make-sample-context '(:z) '((#*0 . 100) (#*1 . 80)) :lost 20) lossy '(0) 9/4 200 '((9/4 12 1000)))
        (expect-equal 0 (corrected-mean (make-sample-context '(:z) '((#*0 . 100) (#*1 . 80)) :lost 20) lossy '(0)))
        (expect-signals operation-error (corrected-mean '((#*0 . 100) (#*1 . 80)) lossy '(0)))
        (expect-signals operation-error (corrected-mean (make-sample-context '(:z) '((#*0 . 100) (#*1 . 80))) lossy '(0)))))))

(deftest states-are-found-behind-their-detectors
    (:suite readout-checks
     :claim "From shares that are nearly the probabilities the states of 1 and 2 qubits are found to 1/1000 when errors of reading are corrected, and are off by more than 1/20 as they were read. That holds for qubits apart, for a pair that is read wrong together when it is a group, for detectors that lose 1 in 1 of 5 runs, and for groups of qubits. The fidelity from the counts is right to 1/1000 then as well")
  (let* ((bell '((:h 0) (:cnot 0 1) (:depolarize 0 1/50)))
         (apart (on-each 2 (detector 1/50 6/100)))
         (together (list (list (make-quantum-operation '((4/5 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1))) (1/5 . #2A((0 0 0 1) (0 0 1 0) (0 1 0 0) (1 0 0 0))))) 0 1)))
         (lossy (on-each 2 (detector 1/100 1/50 0 1/5)))
         (number 10000000))
    (loop for (count quantum-circuit after groups lost-p) in (list (list 1 '((:h 0) (:t 0) (:depolarize 0 1/20)) (on-each 1 (detector 1/50 1/5)) nil nil)
                                                                   (list 2 bell apart nil nil)
                                                                   (list 2 '((:h 0) (:x 1) (:depolarize 0 1/50)) together '((0 1)) nil)
                                                                   (list 2 bell lossy nil t))
          for samples = (state-samples-read count quantum-circuit number after lost-p)
          for readout = (sampled-readout (readings count number after lost-p) :groups groups)
          for true = (as-floats (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
          for target = (run-quantum-circuit (make-quantum-register count) (butlast quantum-circuit))
          for found = (sampled-quantum-register samples :readout readout :estimate :nearest)
          do (expect (< (trace-distance true (as-floats (state-of found))) 1/1000) (format nil "~S" after))
             (expect (< 1/20 (trace-distance true (as-floats (state-of (sampled-quantum-register samples :estimate :nearest))))))
             (expect-within (sampled-fidelity samples target :readout readout)
                            (exact-float (fidelity (run-quantum-circuit (make-quantum-register count) quantum-circuit) target)) :absolute 1/1000))
    (let* ((apart (list (list (detector 1/50 6/100) 0) (list (detector 1/10 1/4) 1)))
           (samples (state-samples-read 2 '((:h 0) (:x 1)) number apart))
           (readout (sampled-readout (readings 2 number apart))))
      (dolist (groups '(((1) (0)) ((1 0))))
        (expect-within (exact-float (fidelity (sampled-quantum-register samples :readout readout :groups groups :apart t)
                                              (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:x 1)))))
                       1 :absolute 1/1000))
      (dolist (call (list (lambda () (sampled-quantum-register samples :readout (sampled-readout (readings 2 100 apart) :groups '((0 1))) :groups '((0) (1))))
                          (lambda () (sampled-quantum-register samples :readout (sampled-readout (readings 1 100 '()))))
                          (lambda () (sampled-quantum-register samples :readout :yes))
                          (lambda () (sampled-quantum-register samples :read readout))
                          (lambda () (sampled-quantum-register samples :readout (sampled-readout (readings 2 1000 lossy t))))
                          (lambda () (sampled-fidelity samples (make-quantum-register 2) :readout (sampled-readout (readings 1 100 '()))))))
        (expect-signals operation-error (funcall call))))))

(deftest processes-are-found-behind-their-detectors
    (:suite readout-checks
     :claim "From shares that are nearly the probabilities a noisy gate is found to 1/1000 both ways, by a readout model and by an empty quantum circuit, when preparing has no errors, and so is its fidelity. With a readout model that loses runs a process that loses some itself is found as well. Both ways together are refused, and so is FAITHFUL with one of them")
  (let* ((operations '((:h 0) (:damp 0 9/25)))
         (after (on-each 1 (detector 1/50 1/10)))
         (number 10000000)
         (samples (process-samples 1 operations number :after after :lost-p nil))
         (empty (process-samples 1 '() number :after after :lost-p nil))
         (readout (sampled-readout empty))
         (true (process-of operations 1))
         (fidelity (exact-float (fidelity true '(:h 0)))))
    (flet ((near (found) (expect (< (worst-event (choi-floats true) (choi-floats found)) 1/1000))))
      (near (sampled-quantum-process samples :readout readout))
      (near (sampled-quantum-process samples :empty empty))
      (near (sampled-noise samples :readout readout)))
    (expect (< 1/50 (worst-event (choi-floats true) (choi-floats (sampled-quantum-process samples)))))
    (expect-within (sampled-fidelity samples '(:h 0) :readout readout) fidelity :absolute 1/1000)
    (dolist (call (list (lambda () (sampled-quantum-process samples :readout readout :empty empty))
                        (lambda () (sampled-noise samples :readout readout :empty empty))
                        (lambda () (sampled-fidelity samples '(:h 0) :readout readout :empty empty))
                        (lambda () (sampled-quantum-process samples :readout readout :faithful t))
                        (lambda () (sampled-quantum-process samples :empty empty :faithful t))
                        (lambda () (sampled-quantum-process samples :reading readout))))
      (expect-signals operation-error (funcall call)))
    (let* ((operations (list '(:h 0) (list *filter* 0)))
           (after (on-each 1 (detector 1/50 1/10 0 1/5)))
           (lossy (process-samples 1 operations number :after after))
           (readout (sampled-readout (readings 1 number after t)))
           (true (process-of operations 1)))
      (expect (< (worst-event (choi-floats true) (choi-floats (sampled-quantum-process lossy :readout readout))) 1/1000))
      (multiple-value-bind (fidelity through) (fidelity true '(:h 0))
        (multiple-value-bind (own bound own-through) (sampled-fidelity lossy '(:h 0) :readout readout)
          (expect (plusp bound))
          (expect-within own (exact-float fidelity) :absolute 1/1000)
          (expect-within own-through (exact-float through) :absolute 1/1000))))))

(deftest bounds-behind-detectors-are-those-of-the-proofs
    (:suite readout-checks
     :claim "For counts that are written down here the bounds of states, fidelities and processes that are corrected for errors of reading are those of docs/tomography.md, worked out apart from the library, to some millionths")
  ;; The detector takes 0 for 1 in 1 of 10 runs, and 1 for 0 in 1 of 5, as in the test of the means. It was looked at with 10,000 runs of each.
  (let* ((chance 1/1000)
         (readout (sampled-readout (list (make-sample-context '(:z :z) '((#*00 . 9000) (#*01 . 1000) (#*10 . 2000) (#*11 . 8000))))))
         (range (/ 20d0 7))
         (bias (lambda (share) (* range (sqrt (/ (logarithm-of-share 4 share) (* 2 10000))))))
         (deviation (lambda (spread share) (* (sqrt spread) (+ 1 (sqrt (* 2 (logarithm-of-share 1 share))))))))
    (flet ((read-as (number share) (let ((zero (+ (* 9/10 share) (* 1/5 (- 1 share))))) (list (cons #*0 (* number zero)) (cons #*1 (* number (- 1 zero))))))
           (close-p (bound by-hand) (expect (by-little-above-p bound by-hand) (format nil "~F, by hand ~F" (exact-float bound) by-hand))))
      ;; A state with the means 3/5, 0 and 0. It is what the samples show, and has both parts, so the bound is half of what the three means can be off by.
      (let* ((samples (make-state-samples (list (make-sample-context '(:x) (read-as 1000 4/5)) (make-sample-context '(:y) (read-as 1000 1/2)) (make-sample-context '(:z) (read-as 1000 1/2)))))
             (spread (* 3 (/ (expt (/ range 2) 2) 1000)))
             (found (sampled-quantum-register samples :readout readout :estimate :nearest)))
        (expect-within (probability-of-plus found) 4/5 :absolute 1d-5)
        (close-p (quantum-register-sampling-bound found)
                 (/ (+ (funcall deviation spread (/ chance 2)) (* (sqrt 3d0) (funcall bias (/ chance 2)))) 2))
        ;; The fidelity to |0> + |1> is (1 + X)/2. One setting counts.
        (let ((target (run-quantum-circuit (make-quantum-register 1) '((:h 0)))))
          (multiple-value-bind (fidelity bound) (sampled-fidelity samples target :readout readout)
            (expect-within fidelity 4/5 :absolute 2d-6)
            (close-p bound (+ (hoeffding (/ range 2) 1000 (/ chance 4)) (/ (funcall bias (/ chance 2)) 2))))))
      ;; Doing nothing to a qubit, with means of 4/5. What is prepared and what is found have 1,000 runs for each of two states.
      (let* ((samples (make-state-samples
                       (loop for (before after) in (all-axes 2)
                             collect (make-sample-context
                                      (list before after)
                                      (loop for bit below 2
                                            append (loop for (own . count) in (read-as 1000 (cond ((not (eq before after)) 1/2) ((= bit (if (eq :y before) 1 0)) 9/10) (t 1/10)))
                                                         collect (cons (concatenate 'simple-bit-vector (list bit) own) count)))))))
             ;; Nine products need one setting, and three are the mean of three.
             (spread (* 10 (/ (expt (/ range 2) 2) 2000)))
             (found (sampled-quantum-process samples :readout readout :digits 30)))
        (expect-within (fidelity found '(:id 0)) (/ (+ 1 (* 3 4/5)) 4) :absolute 1d-5)
        (close-p (noise-map-bound found)
                 (/ (+ (funcall deviation spread (/ chance 2)) (* (sqrt 3d0) (funcall bias (/ chance 2)))) 2))))))

(defun read-by-a-lossy-detector (runs axes-before axes-after)
  "A context of doing nothing to one qubit, with RUNS runs of each prepared state. Before the detector the bit is found on the other side in 1 of 10 runs along the axis of preparing, and the detector then loses 1 in 1 of 5."
  (flet ((zero-share (bit)
           (cond ((not (eq axes-before axes-after)) 1/2)
                 ((= bit (if (eq :y axes-before) 1 0)) 9/10)
                 (t 1/10))))
    (make-process-context (list axes-before) (list axes-after)
                          (loop for bit below 2
                                for zero = (zero-share bit)
                                collect (cons (coerce (list bit 0) 'simple-bit-vector) (* runs zero))
                                collect (cons (coerce (list bit 1) 'simple-bit-vector) (* runs 4/5 (- 1 zero))))
                          :lost (loop for bit below 2
                                      collect (cons (coerce (list bit) 'simple-bit-vector) (* runs 1/5 (- 1 (zero-share bit))))))))

(deftest bounds-behind-lossy-detectors-are-those-of-the-proofs
    (:suite readout-checks
     :claim "For counts that are written down here, of a detector that loses 1 in 1 of 5 runs, the bounds of a process, of a fidelity and of how often a run gets through are those of docs/tomography.md, worked out apart from the library, to some millionths. Each counts what the detector's model can be off by, for the lost runs as well")
  (let* ((chance 1/1000)
         (runs 1000)
         (readout (sampled-readout (list (make-process-context '(:z) '(:z) '((#*00 . 10000) (#*11 . 8000)) :lost '((#*1 . 2000))))))
         ;; A found 0 counts 1, a found 1 counts 5/4, and a lost run 0, with the signs 1 and -5/4. There are 2^3 - 2 events for each of two prepared states.
         (slack (lambda (share) (sqrt (/ (logarithm-of-share 12 share) (* 2 10000)))))
         (lost-bias (lambda (share) (* 5/4 (funcall slack share))))
         (bias (lambda (share) (* 9/4 (funcall slack share)))))
    (flet ((close-p (bound by-hand) (expect (by-little-above-p bound by-hand) (format nil "~F, by hand ~F" (exact-float bound) by-hand))))
      ;; The chance goes to the means, to the detector and to how often a run gets through, a third to each.
      (let* ((third (/ chance 3))
             (found (sampled-quantum-process (make-state-samples (loop for (before after) in (all-axes 2) collect (read-by-a-lossy-detector runs before after)))
                                             :readout readout :digits 30))
             ;; Nine products need one setting. Three are 1 before and three 1 after, each in three settings, and the 1 is in all nine.
             (spread (/ (+ (* 10 (expt 9/8 2)) (* 10/9 (expt 5/8 2))) (* 2d0 runs)))
             (off (* (sqrt spread) (+ 1 (sqrt (* 2 (logarithm-of-share 1 third))))))
             (length (sqrt (+ (expt (funcall lost-bias third) 2) (* 3 (expt (funcall bias third) 2)))))
             (through (+ (hoeffding 5/4 (* 18 runs) third) (funcall lost-bias third))))
        (multiple-value-bind (fidelity got-through) (fidelity found '(:id 0))
          (expect-within fidelity (/ (+ 1 (* 3 4/5)) 4) :absolute 1d-5)
          (expect-within got-through 1 :absolute 1d-5))
        (close-p (noise-map-bound found) (/ (+ off length through) 2)))
      ;; F is (1 + X + Y + Z)/4, and each of the three settings has a third of the 1. So the right bit counts 4/3 and the other one -2/3, and a found 1 counts 5/4 of that.
      (let* ((half (/ chance 2))
             (groups (list (list '(4/3 9/10) '(-5/6 2/25) '(0 1/50))      ; the right bit is 0
                           (list '(-2/3 1/10) '(5/3 18/25) '(0 9/50))))    ; the right bit is 1
             ;; Each is over 4, and has the weight 1/2 in its setting.
             (ranges '(13/48 7/24))
             (variances (loop for group in groups
                              for mean = (loop for (value share) in group sum (* value share))
                              collect (/ (* (/ runs (1- runs)) (loop for (value share) in group sum (* share (expt (- value mean) 2)))) 64)))
             (range-bound (sqrt (/ (* (logarithm-of-share 4 half) 3 (loop for range in ranges sum (* range range))) (* 2d0 runs))))
             (logarithm (logarithm-of-share 8 half))
             (variance-bound (+ (sqrt (* 2 logarithm (/ (* 3 (reduce #'+ variances)) runs)))
                                (* logarithm (/ 7/24 runs) (+ 1/3 (* 2 (sqrt (/ runs (- runs 1d0)))))))))
        (multiple-value-bind (fidelity bound through its-bound)
            (sampled-fidelity (make-state-samples (loop for axis in '(:x :y :z) collect (read-by-a-lossy-detector runs axis axis))) '(:id 0) :readout readout)
          (expect-within fidelity (/ (+ 1 (* 3 4/5)) 4) :absolute 2d-6)
          (expect-equal 1 through)
          (close-p bound (+ (min range-bound variance-bound) (/ (+ (funcall lost-bias half) (* 3 (funcall bias half))) 4)))
          (close-p its-bound (+ (hoeffding 5/4 (* 6 runs) half) (funcall lost-bias half))))))))

(deftest no-state-gets-through-more-than-always
    (:suite readout-checks
     :claim "When a model says that the detector loses half of the runs with 1, and no run of the samples is lost, more runs than were started would have got through before the detector. The process that is found then lets every state through always. Had the surplus been left for the last step, which divides by it, a part of the runs would be lost in every state but one")
  (let* ((readout (sampled-readout (list (make-process-context '(:z) '(:z) '((#*00 . 1000) (#*11 . 500)) :lost '((#*1 . 500))))))
         (samples (process-samples 1 '() 1000)))
    (expect (< 1 (nth-value 2 (sampled-fidelity samples '(:id 0) :readout readout))))
    (expect-within (nth-value 1 (fidelity (sampled-quantum-process samples :readout readout) '(:id 0))) 1 :absolute 1/1000)))

(deftest options-that-no-method-knows
    (:suite readout-checks
     :claim "Each function with options refuses one that it doesn't know. With :ALLOW-OTHER-KEYS and a true value it ignores that one, and returns what it does without it. With NIL this changes nothing, and of two values the first counts, as the standard says")
  (let* ((steps (process-samples 1 '() 100 :lost-p nil))
         (state (state-samples-read 1 '() 100 '()))
         (readings (list (make-sample-context '(:z :z) '((#*00 . 90) (#*01 . 10) (#*10 . 5) (#*11 . 95)))))
         (readout (sampled-readout readings))
         (calls (list (lambda (&rest options) (noise-map-bound (apply #'sampled-noise steps options)))
                      (lambda (&rest options) (noise-map-bound (apply #'sampled-quantum-process steps options)))
                      (lambda (&rest options) (apply #'sampled-fidelity steps '(:id 0) options))
                      (lambda (&rest options) (apply #'sampled-fidelity state (make-quantum-register 1) options))
                      (lambda (&rest options) (quantum-register-sampling-bound (apply #'sampled-quantum-register state options)))
                      (lambda (&rest options) (readout-model-parts (apply #'sampled-readout readings options)))
                      (lambda (&rest options) (readout-model-parts (apply #'sampled-readout (make-state-samples readings) options)))
                      (lambda (&rest options) (apply #'corrected-mean '((#*0 . 10)) readout '(0) options))
                      (lambda (&rest options) (apply #'readout-model-excess readout readings options)))))
    (loop for call in calls
          for plain = (multiple-value-list (funcall call))
          do (expect-signals operation-error (funcall call :no-such-option 1))
             (expect-signals operation-error (funcall call :no-such-option 1 :allow-other-keys nil))
             (expect-signals operation-error (funcall call :allow-other-keys nil :no-such-option 1 :allow-other-keys t))
             (expect (equalp plain (multiple-value-list (funcall call :allow-other-keys nil))))
             (expect (equalp plain (multiple-value-list (funcall call :no-such-option 1 :allow-other-keys t))))
             (expect (equalp plain (multiple-value-list (funcall call :allow-other-keys t :no-such-option 1 :allow-other-keys nil)))))))

(defun probability-of-plus (quantum-register)
  "The probability of |0> + |1> in the state of QUANTUM-REGISTER, which has one qubit, as a float."
  (exact-float (fidelity quantum-register (run-quantum-circuit (make-quantum-register 1) '((:h 0))))))

(deftest corrected-samples-are-within-their-bounds
    (:suite readout-checks
     :claim "Of 60 states and processes from drawn samples that are read with errors, with drawn readings of 50 to 1,000 runs and a chance of 1/2 to be wrong, no more are farther from the truth than their bound than chance allows, 1 time in a billion excepted. The same holds for the mean of a product of two bits, and for the fidelity")
  (let ((failures (list 0 0 0 0)))
    (loop for seed from 1 to 60
          for number = (nth (mod seed 3) '(50 200 1000))
          for after = (on-each 1 (nth (mod seed 2) (list (detector 1/50 6/100) (detector 1/10 1/4))))
          for readout = (sampled-readout (drawn-noise-samples 1 '() number (* 7000 seed) :settings '((:z :z)) :after after))
          for operations = '((:h 0) (:t 0) (:depolarize 0 1/10))
          for state = (run-quantum-circuit (make-quantum-register 1) operations)
          for target = (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0)))
          for samples = (make-state-samples
                         (loop for axes in '((:x) (:y) (:z))
                               for k from 0
                               collect (make-sample-context axes (sample-runs (make-quantum-register 1 :seed (+ k (* 100 seed))) (append operations (axes-quantum-circuit axes) after) '(0) number))))
          do (let ((found (sampled-quantum-register samples :readout readout :chance 1/2)))
               (when (> (trace-distance (as-floats (state-of state)) (as-floats (state-of found))) (quantum-register-sampling-bound found))
                 (incf (first failures))))
             (multiple-value-bind (fidelity bound) (sampled-fidelity samples target :readout readout :chance 1/2)
               (when (> (abs (- fidelity (exact-float (fidelity state target)))) bound)
                 (incf (second failures))))
             (let ((found (sampled-quantum-process (drawn-noise-samples 1 operations number (* 9000 seed) :after after) :readout readout :chance 1/2)))
               (when (> (worst-event (choi-floats (process-of operations 1)) (choi-floats found)) (noise-map-bound found))
                 (incf (third failures))))
             (let ((pair (on-each 2 (detector 1/10 1/4))))
               (multiple-value-bind (mean bound)
                   (corrected-mean (sample-runs (make-quantum-register 2 :seed seed) (append '((:h 0) (:cnot 0 1)) pair) '(0 1) number)
                                   (sampled-readout (drawn-noise-samples 2 '() number (* 11000 seed) :settings '((:z :z :z :z)) :after pair))
                                   '(0 1) :chance 1/2)
                 (when (> (abs (- mean 1)) bound)
                   (incf (fourth failures))))))
    (dolist (number failures)
      (expect (or (<= number 30) (agrees-p number 60 1/2)) (format nil "~D failures" number)))))

(deftest shared-errors-of-reading-are-noticed
    (:suite readout-checks
     :claim "READOUT-MODEL-EXCESS is below 1 for qubits that are read apart, and above 1 for a pair that is read wrong together in 1 of 20 runs, and it names the pair among three qubits. When the pair is one group it is below 1 again, and 0 when all qubits are one. For counts that are written down here it is the difference over what chance allows both, the model and the runs, worked out by hand. What doesn't fit is refused")
  (let* ((apart (on-each 3 (detector 1/50 6/100)))
         (both (make-quantum-operation '((19/20 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1))) (1/20 . #2A((0 0 0 1) (0 0 1 0) (0 1 0 0) (1 0 0 0))))))
         (shared (append apart (list (list both 0 2)))))
    (flet ((excess (after &optional groups)
             (let ((samples (drawn-noise-samples 3 '() 5000 20270114 :settings (list (make-list 6 :initial-element :z)) :after after)))
               (multiple-value-list (readout-model-excess (sampled-readout samples :groups groups) samples)))))
      (expect (< (first (excess apart)) 1))
      (destructuring-bind (excess qubits) (excess shared)
        (expect (> excess 1) (format nil "~F" (exact-float excess)))
        (expect (equal '(0 2) qubits)))
      (expect (< (first (excess shared '((2 0) (1)))) 1))
      (expect-equal 0 (first (excess shared '((0 1 2)))))))
  ;; Two qubits that take 0 for 1 in 1 of 10 runs and 1 for 0 in 1 of 5, each found from 8,000 runs of both bits. Then 1,000 runs of each list, where after 00 both bits are right together 1 time in 20 more often than that, and wrong together as well.
  (flet ((context (runs surplus)
           (make-sample-context '(:z :z :z :z)
                                (loop for (a b c d) in (all-bits 4)
                                      for share = (* (if (= 0 a) (if (= 0 c) 9/10 1/10) (if (= 0 c) 1/5 4/5)) (if (= 0 b) (if (= 0 d) 9/10 1/10) (if (= 0 d) 1/5 4/5)))
                                      collect (cons (coerce (list a b c d) 'simple-bit-vector)
                                                    (* runs (+ share (if (= 0 a b) (if (= c d) surplus (- surplus)) 0))))))))
    (multiple-value-bind (excess qubits) (readout-model-excess (sampled-readout (list (context 4000 0))) (list (context 1000 1/20)) :chance 1/1000)
      ;; The mean of both signs is off by 4/20. Each bit's is known to twice what an event is, for 2 events in each of 4 columns. There are 4 means to compare.
      (let* ((sign (* 2 (sqrt (/ (logarithm-of-share 8 1/2000) (* 2 8000)))))
             (allowed (+ sign sign (* sign sign) (sqrt (/ (* 2 (logarithm-of-share 8 1/2000)) 1000)))))
        (expect-within excess (/ 4/20 allowed) :absolute 5d-6)
        (expect (equal '(0 1) qubits)))))
  (let ((readout (sampled-readout (readings 2 100 '()))))
    (expect-signals operation-error (readout-model-excess readout (readings 1 100 '())))
    (expect-signals operation-error (readout-model-excess readout (readings 2 100 '()) :chance 2))
    (expect-signals operation-error (readout-model-excess readout (readings 2 100 '()) :most 2))))
