;;;; tests/sampled-noise.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of noise from samples. All samples are simulated. Most have exactly the shares that the probabilities say, as if there were endlessly many
;;; runs, so that these tests never fail by chance. The probabilities are those of a quantum register that prepares, has the noise by
;;; name and measures.

(defun prepared-context (count axes operations &key before after gate-noise (runs (constantly 100000000)))
  "The context of the noise of OPERATIONS on COUNT qubits along AXES, twice as many, with RUNS of a number for each prepared state, whose shares are the probabilities.
Each qubit has the noise BEFORE at first and AFTER at last, and GATE-NOISE after each gate that prepares or turns it, each of them a list of a name and its number, or NIL."
  (let ((inputs (subseq axes 0 count))
        (outputs (subseq axes count)))
    (flet ((on-each (noise)
             (when noise (loop for qubit below count collect (list* (first noise) qubit (rest noise)))))
           (with-noise (gates)
             (loop for gate in gates
                   collect gate
                   when gate-noise collect (list* (first gate-noise) (second gate) (rest gate-noise)))))
      (make-sample-context
       axes
       (loop for bits in (all-bits count)
             for number from 0
             append (let* ((state (state-of (run-quantum-circuit
                                             (make-quantum-register count)
                                             (append (on-each before) (with-noise (prepared-quantum-circuit inputs bits)) operations
                                                     (with-noise (axes-quantum-circuit outputs)) (on-each after)))))
                           (all (funcall runs number)))
                      (loop for found in (all-bits count)
                            for i from 0
                            collect (cons (coerce (append bits found) 'simple-bit-vector)
                                          ;; The root of 2 cancels in what is measured here, and all is rounded.
                                          (round (* all (rational (exact-float (aref state i i)))))))))))))

(defun noise-samples (count operations &rest options &key (settings (all-axes (* 2 count))) &allow-other-keys)
  "Samples of the noise of OPERATIONS on COUNT qubits along SETTINGS, with shares that are nearly the probabilities."
  (let ((options (loop for (key value) on options by #'cddr unless (eq :settings key) append (list key value))))
    (make-state-samples (loop for axes in settings collect (apply #'prepared-context count axes operations options)))))

(defun drawn-noise-samples (count operations number seed &key (settings (all-axes (* 2 count))) after)
  "Samples as NOISE-SAMPLES returns, with NUMBER runs of each prepared state, drawn from SEED. AFTER is a list of operations that come before the bits are read."
  (make-state-samples
   (loop for axes in settings
         collect (make-sample-context
                  axes
                  (loop for bits in (all-bits count)
                        append (loop for (found . times)
                                       in (sample-runs (make-quantum-register count :seed (incf seed))
                                                       (append (prepared-quantum-circuit (subseq axes 0 count) bits) operations
                                                               (axes-quantum-circuit (subseq axes count)) after)
                                                       (all-qubits count) number)
                                     collect (cons (concatenate 'simple-bit-vector bits found) times)))))))

(defun mean-table (matrix)
  "The mean of each product of Pauli matrices after noise with the one MATRIX, for each before it, in the order of LETTER-LISTS, in floats."
  (let* ((matrix (as-floats matrix))
         (dimension (isqrt (array-dimension matrix 0)))
         (products (mapcar #'pauli-product (letter-lists (1- (integer-length dimension)))))
         (size (length products)))
    (table size size
           (lambda (a b)
             (let ((after (nth a products))
                   (before (nth b products))
                   (sum 0))
               ;; tr(A M(B)) over the dimension
               (dotimes (i dimension (/ (realpart sum) dimension))
                 (dotimes (j dimension)
                   (unless (zerop (aref after j i))
                     (dotimes (k (* dimension dimension))
                       (incf sum (* (aref after j i) (aref matrix (+ (* dimension i) j) k) (row-major-aref before k))))))))))))

(defun table-gap (a b)
  "The largest difference between the entries of the tables A and B."
  (loop for k below (array-total-size a) maximize (abs (- (row-major-aref a k) (row-major-aref b k)))))

(defun table-product (&rest tables)
  "The product of TABLES of floats."
  (reduce #'times tables))

;;; ------------------------------------------------------------------
;;; Preparing

(deftest prepared-states-stand-for-bell-pairs
    (:suite measured-noise-checks
     :claim "For each of the 9 settings and both bits, damping of a qubit from PREPARED-QUANTUM-CIRCUIT gives the probabilities of the same damping on one half of a Bell pair, given that the other half was found with this bit")
  (dolist (axes (all-axes 2))
    (dolist (bits '((0) (1)))
      (let ((pair (state-of (run-quantum-circuit (make-quantum-register 2) (append '((:h 0) (:cnot 0 1) (:damp 1 9/25)) (axes-quantum-circuit axes)))))
            (one (state-of (run-quantum-circuit (make-quantum-register 1)
                                                (append (prepared-quantum-circuit (list (first axes)) bits) '((:damp 0 9/25))
                                                        (axes-quantum-circuit (list (second axes))))))))
        (loop for found below 2
              for place = (+ (* 2 (first bits)) found)
              do (expect-equal (aref one found found) (exact-product 2 (aref pair place place)) :test #'exact-equal-p)))))
  (expect-equal '((:h 0) (:x 1) (:h 1) (:h 3) (:sdg 3) (:h 4) (:s 4) (:x 5)) (prepared-quantum-circuit '(:x :x :z :y :y :z) '(0 1 0 0 1 1)))
  (dolist (arguments '(((:x) (0 1)) ((:x) (2)) ((:w) (0)) ((:x) 0) (() ())))
    (expect-signals operation-error (apply #'prepared-quantum-circuit arguments) :description (format nil "~S" arguments))))

;;; ------------------------------------------------------------------
;;; Noise from samples

(defparameter *some-noise*
  '((:damp 0 79/1600) (:rx 0 (:half-tangent 1/40)) (:phase-flip 0 1/50))
  "Noise on one qubit that has something of each kind.")

(deftest noise-is-found-from-exact-samples
    (:suite measured-noise-checks
     :claim "From samples with exact shares, SAMPLED-NOISE finds the noise on one qubit, with small errors, to 1 part in 100,000 with 40 digits, whatever the numbers of runs are for each setting and for each prepared state. The result keeps the trace exactly, and hardly any of its bound is the way to the nearest noise. Without DIGITS the bound grows by a hundredth at most. The bound is that of the plan for equal numbers")
  (let ((true (quantum-circuit-noise-map *some-noise* 1)))
    (flet ((gap (noise-map) (noise-map-distance noise-map true)))
      (let ((counter 0))
        (dolist (runs (list (constantly 100000000)
                            (lambda (number) (* 100000000 (if (zerop number) 6 4)))
                            (lambda (number) (* 100000000 (+ 1 number (mod (incf counter) 5))))))
          (multiple-value-bind (found way) (sampled-noise (noise-samples 1 *some-noise* :runs runs) :digits 40)
            (expect (<= (gap found) 1/100000))
            (expect (<= way 1/100000))
            (expect (keeps-the-trace-p (noise-map-matrix found)))
            (expect-equal 1/1000 (nth-value 1 (noise-map-bound found))))))
    (let* ((samples (noise-samples 1 *some-noise* :runs (constantly 50000)))
           (long (sampled-noise samples :digits 40))
           (short (sampled-noise samples)))
      ;; T for 100,000 runs along each setting is (1 + root(2 log 1000)) root(10/100,000)/2.
      (expect (<= (abs (- (noise-map-bound long) (* 5d-3 (1+ (sqrt (* 2 (log 1000d0)))) (sqrt 1d0)))) 1/2000)
              (format nil "the bound ~F" (noise-map-bound long)))
      (expect (<= (noise-map-bound long) (noise-map-bound short) (+ 1/1000000 (* 101/100 (noise-map-bound long)))))
      (expect (keeps-the-trace-p (noise-map-matrix short)))
      (expect (<= (gap short) (noise-map-bound short)))
      (expect (every (lambda (outcome) (typep (car outcome) 'rational)) (quantum-operation-maps short)))
      (expect (> (noise-map-bound (sampled-noise samples :chance 1/1000000)) (noise-map-bound short)))))))

(deftest small-errors-stay-in-the-noise
    (:suite measured-noise-checks
     :claim "Depolarizing by 1/1000 is found with a chance of an error of 1/1000, to a tenth of it, though its bound is far larger: the small parts are kept")
  (let* ((found (sampled-noise (noise-samples 1 '((:depolarize 0 1/1000))) :digits 24))
         (table (mean-table (noise-map-matrix found))))
    ;; The means of the three products are 1 - 4/3 of the chance.
    (loop for k from 1 to 3
          do (expect (< 12/10000 (- 1 (aref table k k)) 15/10000) (format nil "~F" (aref table k k))))))

(deftest two-qubits-and-a-gate
    (:suite measured-noise-checks
     :claim "The noise on two qubits after a CNOT is found from exact samples of both, to 1 part in 10,000, when the gate is named, and not without that")
  (let* ((noise '((:depolarize 0 1 1/50) (:damp 1 79/1600)))
         (samples (noise-samples 2 (cons '(:cnot 1 0) noise)))
         (true (quantum-circuit-noise-map noise 2)))
    (expect (<= (noise-map-distance true (sampled-noise samples :gate '(:cnot 1 0) :digits 30)) 1/10000))
    (expect (>= (noise-map-distance true (sampled-noise samples :digits 30)) 1/2))
    (expect-signals operation-error (sampled-noise samples :gate '(:damp 0 79/1600)))
    (expect-signals operation-error (sampled-noise samples :gate '(:cnot 1 2)))))

(deftest a-bound-covers-what-fits-no-noise
    (:suite measured-noise-checks
     :claim "When reading takes some bits for the other one, and preparing has noise of its own, the samples can fit no noise. The bound of SAMPLED-NOISE then covers the way to the nearest noise, which is most of it and is the second value, however many runs there are")
  (let* ((axes-noise '(:damp 9/25))
         (samples (noise-samples 1 '() :gate-noise axes-noise)))
    (multiple-value-bind (found way) (sampled-noise samples :digits 40)
      ;; The means that the samples show, as a table: each prepared state counts the same.
      (let ((seen (table 4 4 (lambda (a b)
                               (float (/ (aref (blackfire/noise::%seen-table samples 1) (nth a '(0 2 3 1)) (nth b '(0 2 3 1))) (expt 2 48)) 1d0))))
            (said (mean-table (noise-map-matrix found))))
        (let ((length (sqrt (loop for k below 16 sum (expt (- (row-major-aref seen k) (row-major-aref said k)) 2)))))
          (expect (> length 1/20) "no noise fits")
          (expect (<= (/ length 2) (+ way 1/1000000) (+ (/ length 2) 1/100000)) "the way")
          (expect (>= (noise-map-bound found) way)))))))

(deftest errors-of-preparing-and-reading-are-divided-out
    (:suite measured-noise-checks
     :claim "With samples of the empty quantum circuit, errors before preparing and before reading leave nothing in the noise that is found, to 1 part in 2,000, where it is off by more than 1 in 100 without them. With noise after each gate that prepares or turns, what is found is B^-1 E B for the noise E and the map B of preparing, as the documentation says, to the way that the second value gives")
  (let* ((errors '(:before (:bit-flip 1/200) :after (:reset 1/50)))
         (true (quantum-circuit-noise-map *some-noise* 1))
         (samples (apply #'noise-samples 1 *some-noise* errors))
         (empty (apply #'noise-samples 1 '() errors)))
    (expect (> (noise-map-distance true (sampled-noise samples :digits 40)) 1/100))
    (multiple-value-bind (found way) (sampled-noise samples :empty empty :digits 40)
      ;; An error before preparing makes every prepared state weaker, which changes the view a little.
      (expect (<= way 1/2000))
      (expect (<= (noise-map-distance true found) 1/2000) (format nil "~F" (noise-map-distance true found)))
      (expect (> (noise-map-bound found) (noise-map-bound (sampled-noise samples))) "at the price of a larger bound"))
    (expect-signals operation-error (sampled-noise samples :empty (noise-samples 1 '((:depolarize 0 3/4))))))
  (let* ((errors '(:gate-noise (:damp 79/1600)))
         (samples (apply #'noise-samples 1 *some-noise* errors))
         (empty (apply #'noise-samples 1 '() errors)))
    (multiple-value-bind (found way) (sampled-noise samples :empty empty :digits 40)
      ;; B takes 1 to the mean of all prepared states, twice, and each Pauli matrix to the difference of the two states of its axis.
      (let* ((e (mean-table (noise-map-matrix (quantum-circuit-noise-map *some-noise* 1))))
             (states (loop for axis in '(:x :y :z)
                           collect (loop for bit below 2
                                         collect (as-floats (state-of (run-quantum-circuit
                                                                       (make-quantum-register 1)
                                                                       (loop for gate in (prepared-quantum-circuit (list axis) (list bit))
                                                                             collect gate collect '(:damp 0 79/1600))))))))
             (b (table 4 4 (lambda (row column)
                             (let ((product (pauli-product (list (nth row '(:i :x :y :z))))))
                               (flet ((mean (state) (realpart (trace-of (times product state)))))
                                 (if (zerop column)
                                     (/ (loop for pair in states sum (loop for state in pair sum (mean state))) 6)
                                     ;; Along y the bit 0 prepares the state with the mean -1.
                                     (* (if (= 2 column) -1/2 1/2)
                                        (- (mean (first (nth (1- column) states))) (mean (second (nth (1- column) states)))))))))))
             (gap (table-gap (table-product b (mean-table (noise-map-matrix found))) (table-product e b))))
        (expect (<= gap (+ (* 2 way) 1/10000)) (format nil "~F and ~F" gap way))
        (expect (< way 1/100))))))

(deftest too-few-samples-are-refused
    (:suite measured-noise-checks
     :claim "A missing setting is an UNDETERMINED-STATE error. A prepared state without a run, samples of an odd number of qubits or of more than 3, samples that are too few to divide by, and malformed options are an OPERATION-ERROR")
  (let ((few (noise-samples 1 '() :runs (constantly 20)))
        (samples (noise-samples 1 '((:damp 0 9/25)))))
    (expect-signals undetermined-state (sampled-noise (noise-samples 1 '() :settings (rest (all-axes 2)))))
    (expect-signals undetermined-state (sampled-noise samples :empty (noise-samples 1 '() :settings (rest (all-axes 2)))))
    (expect-signals operation-error (sampled-noise (noise-samples 1 '() :runs (lambda (number) (* 1000 number)))))
    (expect-signals operation-error (sampled-noise samples :empty few))
    (expect (noise-map-bound (sampled-noise few)) "a wide bound is no error")
    (expect-signals operation-error (sampled-noise (exact-samples 1 '())))
    (expect-signals operation-error (sampled-noise (make-state-samples (list (make-sample-context '(:x :x :x :x :x :x :x :x) '((#*00000000 . 1)))))))
    (dolist (options '((:chance 0) (:chance 1) (:chance 0.1) (:digits 0) (:digits 41) (:digits 3/2) (:empty 7) (:gate :x) (:gate (:x 1))))
      (expect-signals operation-error (apply #'sampled-noise samples options) :description (format nil "~S" options)))))

(deftest bounds-hold-for-drawn-samples
    (:suite measured-noise-checks
     :claim "Of 60 noise maps from drawn samples with 50 runs of each prepared state, no more are farther from the true noise than their bound than chance allows when each is with a chance of 1/4, 1 time in a billion excepted, and the ones from 40 times as many runs are nearer on average. All are noise exactly")
  (let ((true (quantum-circuit-noise-map '((:damp 0 9/25)) 1))
        (failures 0)
        (sums '()))
    (dolist (number '(50 2000))
      (push (loop for seed below (if (= 50 number) 60 6)
                  sum (let* ((found (sampled-noise (drawn-noise-samples 1 '((:damp 0 9/25)) number (* 1000 (+ number seed))) :chance 1/4))
                             (distance (trace-distance (as-floats (bell-pairs-after found)) (as-floats (bell-pairs-after true)))))
                        (expect (keeps-the-trace-p (noise-map-matrix found)))
                        (when (and (= 50 number) (> distance (noise-map-bound found))) (incf failures))
                        distance))
            sums))
    (expect (or (<= failures 15) (agrees-p failures 60 1/4)) (format nil "~D failures" failures))
    (expect (< (* 3 (/ (first sums) 6)) (/ (second sums) 60)) "more runs are nearer")))

(deftest noise-with-memory-shows
    (:suite measured-noise-checks
     :claim "A qubit that turns with a hidden one has a mean of Z of 4/5 after one step, and 7/25 after two, where noise without memory would leave 16/25. The noise of two steps is then farther from that of one step done twice than both bounds, and nearer for damping, which has no memory")
  (flet ((memory (one two)
           (let ((once (sampled-noise one))
                 (twice (sampled-noise two)))
             (let ((composed (compose-noise-maps once once)))
               (> (noise-map-distance composed twice) (* 2 (+ (noise-map-bound composed) (noise-map-bound twice)))))))
         (hidden (steps)
           ;; The hidden qubit is new at the start, and is left out at the end.
           (make-state-samples
            (loop for axes in (all-axes 2)
                  collect (make-sample-context
                           axes
                           (loop for bits in '((0) (1))
                                 append (let ((state (state-of (run-quantum-circuit
                                                                (make-quantum-register 2)
                                                                (append (prepared-quantum-circuit (list (first axes)) bits)
                                                                        (loop repeat steps collect '(:ising 0 1 (:half-tangent 1/3)))
                                                                        (axes-quantum-circuit (list (second axes))))))))
                                          (loop for found below 2
                                                collect (cons (coerce (append bits (list found)) 'simple-bit-vector)
                                                              (round (* 1000000 (rational (exact-float (marginal-of state found)))))))))))))
         (damped (steps)
           (noise-samples 1 (loop repeat steps collect '(:damp 0 9/25)) :runs (constantly 1000000))))
    (expect (memory (hidden 1) (hidden 2)) "memory")
    (expect (not (memory (damped 1) (damped 2))) "none")))

(defun marginal-of (state bit)
  "The exact probability of BIT on the first of two qubits in STATE."
  (exact-sum (aref state (* 2 bit) (* 2 bit)) (aref state (1+ (* 2 bit)) (1+ (* 2 bit)))))

;;; ------------------------------------------------------------------
;;; A whole system

(deftest settings-show-every-pair
    (:suite measured-noise-checks
     :claim "SYSTEM-SETTINGS has 9 settings for one qubit, 81 for 2 to 10, and 161 for 11 to 100, and every two qubits have all 81 choices of their axes before and after in them")
  (loop for (count number) in '((1 9) (2 81) (5 81) (10 81) (11 161) (23 161))
        for settings = (system-settings count)
        do (expect-equal number (length settings))
           (expect-equal number (length (remove-duplicates settings :test #'equal)))
           (expect (every (lambda (axes) (and (= (* 2 count) (length axes)) (subsetp axes '(:x :y :z)))) settings))
           (loop for a below count
                 do (loop for b from (1+ a) below count
                          ;; Of 23 qubits only some pairs, for the time that it takes.
                          when (or (< count 23) (and (member a '(0 9 10 20)) (member b '(9 10 19 20 22))))
                            do (expect-equal 81 (length (remove-duplicates
                                                         (loop for axes in settings
                                                               collect (list (nth a axes) (nth b axes) (nth (+ count a) axes) (nth (+ count b) axes)))
                                                         :test #'equal))
                                             :description (format nil "~D and ~D of ~D" a b count)))))
  (expect-signals operation-error (system-settings 0)))

(defun both-at-once (chance &rest letters)
  "Noise of two qubits that is the product of the Pauli matrices LETTERS with CHANCE."
  (make-noise-map (list (cons (- 1 chance) (unit-matrix 4)) (cons chance (pauli-product letters)))))

(defun turn-of-both (half-tangent &rest letters)
  "Noise of two qubits that is a turn about the product of the Pauli matrices LETTERS, with the HALF-TANGENT of its angle."
  (let ((length (+ 1 (* half-tangent half-tangent))))
    (make-noise-map (list (cons (/ length) (plus (unit-matrix 4) (scaled (* #C(0 -1) half-tangent) (pauli-product letters))))))))

(deftest shared-noise-is-found
    (:suite measured-noise-checks
     :claim "From samples of two qubits with exact shares, SAMPLED-NOISE-MODEL finds damping of each qubit, and an error or a turn that both share, to 1 part in 100, and to 1 in 500 for the error alone, where a model without the pair is off by more than 1 in 20 and 1 in 50. Errors that are not small, 1 in 5, are found as well. Every part keeps the trace exactly, and its bound says nothing. A CNOT that happens sometimes is no shared noise of this kind, and stays off, as the second value says")
  (flet ((gap (parts samples &rest options)
           (let* ((model (apply #'sampled-noise-model samples options))
                  (found (noise-model-parts model 2)))
             (dolist (part found)
               (expect-values '(1 0) (noise-map-bound (first part)))
               (expect (keeps-the-trace-p (noise-map-matrix (first part)))))
             (noise-map-distance (quantum-circuit-noise-map parts 2) (quantum-circuit-noise-map found 2)))))
    (loop with own = '((:damp 0 79/1600) (:phase-flip 1 1/50))
          for (shared near far) in (list (list (both-at-once 1/50 :x :x) 1/500 1/50) (list (turn-of-both 1/20 :z :y) 1/100 1/20) (list (both-at-once 1/5 :y :x) 1/500 1/5))
          for parts = (append own (list (list shared 0 1)))
          for samples = (noise-samples 2 parts)
          do (let ((with (gap parts samples :pairs '((1 0)) :digits 20))
                   (without (gap parts samples :digits 20)))
               (expect (<= with near) (format nil "~F" with))
               (expect (>= without far) (format nil "~F" without))
               (expect (<= (gap parts samples :pairs '((0 1))) (* 2 near)) "with 12 digits")))
    (let ((samples (noise-samples 2 (list (list (make-noise-map (list (cons 19/20 (unit-matrix 4)) (cons 1/20 (moves 0 1 3 2)))) 0 1)))))
      (multiple-value-bind (model way places) (sampled-noise-model samples :pairs '((0 1)))
        (expect-equal '(0 1) places)
        (expect (< 1/20 way 1/5) (format nil "~F" way))
        (expect (> (noise-model-excess model samples) 1) "the check finds that")))))

(deftest the-search-for-shared-noise-leads-to-the-samples
    (:suite measured-noise-checks
     :claim "With errors that two qubits share 2 times in 5, beside damping, and only 100 drawn runs of each prepared state, the rates and angles that are found show a table that is nearer to that of the samples than the one without shared noise, by more than a third, for 3 seeds. The distance is worked out here")
  (loop for seed in '(1000 2000 3000)
        for samples = (drawn-noise-samples 2 (list '(:damp 0 9/25) (list (both-at-once 2/5 :x :x) 0 1)) 100 seed)
        do (flet ((table (&rest places)
                    (values (blackfire/noise::%places-table samples nil places))))
             (let ((both (table 0 1))
                   (first (table 0))
                   (second (table 1)))
               (flet ((far (numbers)
                        (let ((off (blackfire/noise::%shared-fit numbers both first second)))
                          (sqrt (loop for k below 256 sum (expt (scale-float (float (row-major-aref off k) 1d0) -48) 2))))))
                 (let ((found (far (blackfire/noise::%shared-numbers-found both first second)))
                       (none (far (make-list 18 :initial-element 0))))
                   (expect (<= found (* 2/3 none)) (format nil "~F and ~F" found none))))))))

(deftest strong-shared-noise-is-found-from-drawn-samples
    (:suite measured-noise-checks
     :claim "From 81 settings with 2,000 drawn runs of each prepared state, SAMPLED-NOISE-MODEL finds errors that two qubits share 1 time in 4, 3 in 10 and 2 in 5, beside damping, flips of one qubit and a turn that both share, to 1 part in 10. Its second value isn't far from what it is off by. With errors 1 time in 2 it refuses the samples: nothing is left of what a qubit has by itself")
  (flet ((samples (parts seed)
           (drawn-noise-samples 2 parts 2000 seed)))
    (loop for (parts seed) in (list (list (list '(:damp 0 9/25) '(:damp 1 79/1600) (list (both-at-once 1/4 :x :x) 0 1)) 1000000)
                                    (list (list '(:phase-flip 0 1/5) (list (both-at-once 3/10 :x :z) 0 1)) 2000000)
                                    (list (list (list (turn-of-both 1/20 :z :y) 0 1) (list (both-at-once 2/5 :x :x) 0 1)) 3000000))
          do (multiple-value-bind (model way) (sampled-noise-model (samples parts seed) :pairs '((0 1)))
               (let ((gap (noise-map-distance (quantum-circuit-noise-map parts 2) (quantum-circuit-noise-map (noise-model-parts model 2) 2))))
                 (expect (<= gap 1/10) (format nil "~F" gap))
                 (expect (<= way 3/20) (format nil "~F" way)))))
    (expect-signals operation-error (sampled-noise-model (samples (list (list (both-at-once 1/2 :x :x) 0 1)) 4000000) :pairs '((0 1))))))

(deftest models-are-checked
    (:suite measured-noise-checks
     :claim "NOISE-MODEL-EXCESS is at most 1 for the model that drawn samples of 3 qubits come from, for 6 seeds and two kinds of settings, and above 1 for a model without the errors that two qubits share that are no neighbors, and for one without errors of three qubits at once, which it names. Products on two qubits can't show the last")
  (let* ((own (loop for qubit below 3 collect (list :damp qubit 79/1600)))
         (same '((:x :x :x :x :x :x) (:y :y :y :y :y :y) (:z :z :z :z :z :z)))
         (far (append own (list (list (both-at-once 1/50 :x :x) 0 2))))
         (even (make-noise-map (loop for letters in '((:i :i :i) (:x :x :i) (:i :x :x) (:x :i :x))
                                     collect (cons 1/4 (pauli-product letters)))))
         (alone (make-noise-model :each '(:bit-flip 1/2))))
    (loop for seed from 1 to 6
          for settings = (if (oddp seed) same (subseq (system-settings 3) (* 9 seed) (+ 6 (* 9 seed))))
          do (multiple-value-bind (excess qubits)
                 (noise-model-excess (make-noise-model :parts far) (drawn-noise-samples 3 far 1000 (* 100000 seed) :settings settings) :chance 1/1000000)
               (expect (<= excess 1) (format nil "~F" excess))
               (expect (subsetp qubits '(0 1 2)))))
    (let ((samples (drawn-noise-samples 3 far 5000 77 :settings same)))
      ;; This model has the same noise on each qubit by itself.
      (multiple-value-bind (excess qubits)
          (noise-model-excess (make-noise-model :parts (append own '((:bit-flip 0 1/50) (:bit-flip 2 1/50)))) samples)
        (expect (> excess 2) (format nil "~F" excess))
        (expect (subsetp '(0 2) qubits))))
    ;; An even number of flips among three qubits looks to every two of them like a coin for each.
    (let ((samples (drawn-noise-samples 3 (list (list even 0 1 2)) 100 99 :settings same)))
      (expect-values '(t (0 1 2)) (multiple-value-bind (excess qubits) (noise-model-excess alone samples) (values (> excess 2) qubits)))
      (expect (<= (noise-model-excess alone samples :most 2 :chance 1/1000000) 1)))))

(deftest models-with-errors-of-reading
    (:suite measured-noise-checks
     :claim "With samples of the empty quantum circuit SAMPLED-NOISE-MODEL finds the noise of two qubits behind errors of reading, to 1 part in 100, and NOISE-MODEL-EXCESS allows for these errors, which would refute the true model otherwise")
  (let* ((parts (list '(:damp 0 79/1600) '(:damp 1 9/25) (list (both-at-once 1/50 :z :z) 0 1)))
         (errors '(:after (:reset 1/20)))
         (samples (apply #'noise-samples 2 parts errors))
         (empty (apply #'noise-samples 2 '() errors))
         (true (quantum-circuit-noise-map parts 2))
         (model (make-noise-model :parts parts)))
    (flet ((gap (&rest options)
             (noise-map-distance true (quantum-circuit-noise-map
                                       (noise-model-parts (apply #'sampled-noise-model samples :pairs '((0 1)) :digits 20 options) 2) 2))))
      (expect (<= (gap :empty empty) 1/100) (format nil "~F" (gap :empty empty)))
      (expect (> (gap) 1/20)))
    (expect (> (noise-model-excess model samples) 1))
    (expect (<= (noise-model-excess model samples :empty empty) 1))
    (expect (> (noise-model-excess (make-noise-model :each '(:damp 79/1600)) samples :empty empty) 1) "and still finds what is wrong")))

(deftest a-sampled-model-runs
    (:suite measured-noise-checks
     :claim "A model from drawn samples is the noise of a system: a Bell pair made with QUANTUM-CHAOTIC has equal bits with a chance that is off by 2 in 100 at most from that of the true noise, and the bound of the system says 1, which is that nothing is proved")
  (let* ((parts (list '(:damp 0 9/25) '(:damp 1 79/1600) (list (both-at-once 1/20 :x :i) 0 1)))
         (model (sampled-noise-model (drawn-noise-samples 2 parts 2000 5) :pairs '((0 1)) :digits 8)))
    (flet ((chance (model)
             (let ((system (make-virtual-quantum-system 2 :noise model)))
               (funcall (phi:quantum-chaotic (lambda (system) (phi:h system 0) (phi:cnot system 0 1)) *class*) system)
               (values (let ((state (state-of system))) (exact-float (exact-sum (aref state 0 0) (aref state 3 3))))
                       (quantum-register-sampling-bound system)))))
      (multiple-value-bind (found bound) (chance model)
        (expect-equal 1 bound)
        (expect (< (abs (- found (chance (make-noise-model :parts parts)))) 1/50) (format nil "~F" found))))))

(deftest wrong-system-samples-are-refused
    (:suite measured-noise-checks
     :claim "Malformed pairs, digits and samples signal an OPERATION-ERROR, and a missing setting an UNDETERMINED-STATE error")
  (let ((samples (noise-samples 2 '() :runs (constantly 1000)))
        (model (make-noise-model :each '(:damp 9/25))))
    (dolist (options '((:pairs 7) (:pairs ((0 0))) (:pairs ((0 2))) (:pairs ((0 1) (1 0))) (:pairs ((0))) (:pairs (0 1)) (:digits 0) (:digits nil) (:empty 7)))
      (expect-signals operation-error (apply #'sampled-noise-model samples options) :description (format nil "~S" options)))
    (expect-signals operation-error (sampled-noise-model (exact-samples 1 '())))
    (expect-signals operation-error (sampled-noise-model samples :empty (noise-samples 1 '())))
    (expect-signals undetermined-state (sampled-noise-model (noise-samples 2 '() :settings (subseq (all-axes 4) 0 9))))
    (dolist (options '((:chance 0) (:most 0) (:empty 7)))
      (expect-signals operation-error (apply #'noise-model-excess model samples options) :description (format nil "~S" options)))
    (expect-signals operation-error (noise-model-excess model (exact-samples 1 '())))
    (expect-signals operation-error (noise-model-excess (make-noise-model :parts '((:damp 2 9/25))) samples))))
