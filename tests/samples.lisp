;;;; tests/samples.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of states from samples. The references are written here, apart from the library: products of
;;; Pauli matrices as matrices, the trace distance by Jacobi's method in floats, and binomial
;;; tails as exact sums. Samples come from quantum registers with drawn seeds. Every bound holds but for a
;;; chance, so tests of bounds ask for a rate of failures, and most bounds are so cautious that none is seen.

(defsuite sample-checks :parent all
  :documentation "The contexts, the set of states, the estimate and the confirmation of BLACKFIRE/SAMPLES.")

;;; ------------------------------------------------------------------
;;; References

(defun pauli-product (letters)
  "The matrix of the product of the Pauli matrices named by the list LETTERS, :I, :X, :Y or :Z."
  (reduce (lambda (matrix letter)
            (let ((next (ecase letter
                          (:i #2A((1 0) (0 1))) (:x #2A((0 1) (1 0)))
                          (:y #2A((0 #C(0 -1)) (#C(0 1) 0))) (:z #2A((1 0) (0 -1)))))
                  (size (array-dimension matrix 0)))
              (table (* 2 size) (* 2 size)
                     (lambda (i j)
                       (* (aref matrix (floor i 2) (floor j 2)) (aref next (mod i 2) (mod j 2)))))))
          letters :initial-value #2A((1))))

(defun letter-lists (count)
  "Every list of COUNT letters."
  (if (zerop count)
      '(())
      (loop for rest in (letter-lists (1- count))
            append (loop for letter in '(:i :x :y :z) collect (cons letter rest)))))

(defun float-eigenvalues (matrix)
  "The eigenvalues of the Hermitian MATRIX in floats, each twice: those of the real matrix with twice as many
rows, by Jacobi's method."
  (let* ((half (array-dimension matrix 0))
         (size (* 2 half))
         (a (table size size
                   (lambda (i j)
                     (let ((entry (aref matrix (mod i half) (mod j half))))
                       (float (cond ((eq (< i half) (< j half)) (realpart entry))
                                    ((< i half) (- (imagpart entry)))
                                    (t (imagpart entry)))
                              1d0))))))
    (loop repeat 40
          do (dotimes (k (* size size))
               (when (< (abs (row-major-aref a k)) 1d-20)
                 (setf (row-major-aref a k) 0d0)))
          while (loop for i below size thereis (loop for j below i thereis (> (abs (aref a i j)) 1d-13)))
          do (dotimes (p size)
               (loop for q from (1+ p) below size
                     ;; CLISP signals an error for a number that is too small for a float.
                     when (> (abs (aref a p q)) 1d-15)
                       do (let* ((angle (/ (atan (* 2 (aref a p q)) (- (aref a q q) (aref a p p))) 2))
                                 (c (cos angle))
                                 (s (sin angle)))
                            (dotimes (k size)
                              (let ((x (aref a k p)) (y (aref a k q)))
                                (setf (aref a k p) (- (* c x) (* s y))
                                      (aref a k q) (+ (* s x) (* c y)))))
                            (dotimes (k size)
                              (let ((x (aref a p k)) (y (aref a q k)))
                                (setf (aref a p k) (- (* c x) (* s y))
                                      (aref a q k) (+ (* s x) (* c y)))))))))
    (loop for i below size collect (aref a i i))))

(defun trace-distance (first second)
  "Half the sum of the absolute eigenvalues of FIRST - SECOND, as a float."
  (let ((size (array-dimension first 0)))
    (/ (reduce #'+ (float-eigenvalues
                    (table size size (lambda (i j) (- (aref first i j) (aref second i j)))))
               :key #'abs)
       4)))

(defun as-floats (matrix)
  "MATRIX with floats in place of its exact numbers."
  (table (array-dimension matrix 0) (array-dimension matrix 1)
         (lambda (i j)
           (let ((p (exact-rational-part (aref matrix i j)))
                 (q (exact-root-part (aref matrix i j))))
             (+ (coerce p '(complex double-float)) (* (sqrt 2d0) (coerce q '(complex double-float))))))))

(defun exact-tail (failures size rate)
  "The exact chance of at most FAILURES failures in SIZE samples that each fail with the chance RATE."
  (loop for k from 0 to failures
        for choices = 1 then (/ (* choices (- size k -1)) k)
        sum (* choices (expt rate k) (expt (- 1 rate) (- size k)))))

;;; ------------------------------------------------------------------
;;; Samples

(defun all-qubits (count)
  "The list of COUNT qubits."
  (loop for qubit below count collect qubit))

(defun context-of (quantum-register axes number)
  "NUMBER samples of the state of QUANTUM-REGISTER along AXES, as a context. QUANTUM-REGISTER is
changed."
  (run-quantum-circuit quantum-register (axes-quantum-circuit axes))
  (make-sample-context axes (sample-qubits quantum-register (all-qubits (quantum-register-qubits quantum-register)) number)))

(defun samples-after (count quantum-circuit number seed &key (settings (all-axes count)) order)
  "NUMBER samples along each of SETTINGS of the state of COUNT qubits after QUANTUM-CIRCUIT."
  (make-state-samples
   (loop for axes in settings
         for k from 0
         collect (context-of (run-quantum-circuit (make-quantum-register count :seed (+ seed k) :order order) quantum-circuit)
                             axes number))))

(defun exact-context (count quantum-circuit axes &optional (least 1))
  "A context of LEAST samples or more whose shares are exactly the probabilities along AXES after
QUANTUM-CIRCUIT, which are rational."
  (let* ((state (state-of (run-quantum-circuit (make-quantum-register count) (append quantum-circuit (axes-quantum-circuit axes)))))
         (shares (loop for i below (expt 2 count) collect (aref state i i)))
         (size (* least (reduce #'lcm shares :key #'denominator))))
    (make-sample-context axes
                         (loop for share in shares
                               for i from 0
                               collect (cons (coerce (bits-at i (all-qubits count) count) 'simple-bit-vector)
                                             (* share size))))))

(defun exact-samples (count quantum-circuit &key (settings (all-axes count)) (least 1))
  "The EXACT-CONTEXTs along SETTINGS, each of LEAST samples or more."
  (make-state-samples (loop for axes in settings collect (exact-context count quantum-circuit axes least))))

(defun operations-of (drawn)
  "The number of qubits, and the operations, of a quantum circuit that NOISY-QUANTUM-CIRCUITS drew."
  (values (first drawn) (mapcar #'first (second drawn))))

(defparameter *ghz* '((:h 0) (:cnot 0 1) (:cnot 1 2))
  "The quantum circuit of the GHZ state of three qubits.")

(defun chain (count)
  "The quantum circuit of the GHZ state of COUNT qubits."
  (cons '(:h 0) (loop for qubit below (1- count) collect (list :cnot qubit (1+ qubit)))))

(defun along (count axes)
  "The settings with each of AXES on all of COUNT qubits."
  (loop for axis in axes collect (make-list count :initial-element axis)))

;;; ------------------------------------------------------------------
;;; Contexts

(deftest samples-package-api
    (:suite sample-checks
     :claim "BLACKFIRE/SAMPLES exports the names its documentation lists, each with a docstring, and none is a name that HYPERLATTICES or BLACKFIRE/QUANTUM-REGISTER exports")
  (let ((names '()))
    (do-external-symbols (symbol "BLACKFIRE/SAMPLES") (push symbol names))
    (expect-equal '("ADD-CONTEXT" "AGREES-P" "ALL-AXES" "AXES-QUANTUM-CIRCUIT"
                    "CONFIRM-QUANTUM-REGISTER" "CONFIRMING-AXES" "CONTEXT-AXES"
                    "CONTEXT-COUNTS" "CONTEXT-LOST" "CONTEXT-SIZE" "CORRECTED-MEAN" "CORRECTED-SHARES" "FIDELITY" "FIDELITY-AXES"
                    "MAKE-PROCESS-CONTEXT" "MAKE-SAMPLE-CONTEXT" "MAKE-STATE-SAMPLES" "PART-SAMPLES" "PROCESS-CONTEXT" "QUANTUM-CIRCUIT-GROUPS"
                    "QUANTUM-REGISTER-DISTANCE" "READOUT-MODEL" "READOUT-MODEL-EXCESS" "READOUT-MODEL-PARTS"
                    "SAMPLE-CONTEXT" "SAMPLED-FIDELITY" "SAMPLED-GROUPS" "SAMPLED-ORDER" "SAMPLED-QUANTUM-REGISTER" "SAMPLED-READOUT"
                    "STATE-SAMPLES" "STATE-SAMPLES-BOUND" "UNDETERMINED-STATE" "UNSEEN-AXES")
                  (sort (mapcar #'symbol-name names) #'string<))
    (dolist (symbol names)
      (expect (or (documentation symbol 'function) (documentation symbol 'type))
              (format nil "~S has a docstring" symbol))
      (dolist (package '("HYPERLATTICES" "BLACKFIRE/QUANTUM-REGISTER"))
        (expect (not (eq :external (nth-value 1 (find-symbol (symbol-name symbol) package))))
                (format nil "~S is no name of ~A" symbol package)))))
  (expect (documentation (find-package "BLACKFIRE/SAMPLES") t) "the package has a docstring"))

(deftest contexts-keep-what-was-found
    (:suite sample-checks
     :claim "A context keeps the axes and the counts, with equal bits put together, zeros left out and the bits in order, and what it returns can be changed without changing it")
  (let* ((axes (list :x :y))
         (context (make-sample-context axes (list (cons (copy-seq #*10) 3) (cons (copy-seq #*01) 5)
                                                  (cons (copy-seq #*10) 4) (cons (copy-seq #*11) 0)))))
    (setf (first axes) :z)
    (dotimes (k 2)
      (expect-equal '(:x :y) (context-axes context))
      (expect-equal '((#*01 . 5) (#*10 . 7)) (context-counts context))
      (setf (first (context-axes context)) :z
            (sbit (car (first (context-counts context))) 0) 1))
    (expect-equal 12 (context-size context))
    (expect (search "12 along x y" (princ-to-string context)))))

(deftest malformed-samples-are-refused
    (:suite sample-checks
     :claim "Axes, counts, contexts, chances and numbers of qubits that don't fit signal an OPERATION-ERROR")
  (loop for (axes counts) in '((() ((#* . 1))) ((:x . :y) ((#*00 . 1))) ((:w) ((#*0 . 1))) (:x ((#*0 . 1)))
                               ((:x) ()) ((:x) ((#*0 . 0))) ((:x) ((#*00 . 1))) ((:x) ((#*0 . -1)))
                               ((:x) ((#*0 . 1/2))) ((:x) (((0) . 1))) ((:x) (#*0)) ((:x) ((#*0 . 1) . 2)))
        do (expect-signals operation-error (make-sample-context axes counts)))
  (expect-signals operation-error (axes-quantum-circuit '(:x :q)))
  (expect-signals operation-error (all-axes 0))
  (let* ((one (make-sample-context '(:z) '((#*0 . 5))))
         (two (make-sample-context '(:z :z) '((#*00 . 5))))
         (samples (make-state-samples (list one))))
    (dolist (contexts (list '() one (list one two) (list one 1)))
      (expect-signals operation-error (make-state-samples contexts)))
    (expect-signals operation-error (add-context samples two))
    (expect-signals operation-error (unseen-axes samples :limit -1))
    (dolist (chance '(0 1 -1/2 2 0.5 nil))
      (expect-signals operation-error (blackfire/samples:agrees-p (make-quantum-register 1) samples chance))
      (expect-signals operation-error (sampled-quantum-register samples :chance chance))
      (expect-signals operation-error (confirm-quantum-register (make-quantum-register 1) samples :chance chance)))
    (expect-signals operation-error (blackfire/samples:agrees-p (make-quantum-register 2) samples 1/20))
    (expect-signals operation-error
      (blackfire/samples:agrees-p (quantum-register-hyperlattice (make-quantum-register 2)) samples 1/20))
    (expect-signals operation-error (confirm-quantum-register (make-quantum-register 2) samples))))

(deftest settings-are-all-of-them-once
    (:suite sample-checks
     :claim "ALL-AXES gives 3^n different settings, and UNSEEN-AXES those that no context has, their number, and no more than asked for, also for 64 qubits")
  (loop for count from 1 to 4
        for all = (all-axes count)
        do (expect-equal (expt 3 count) (length (remove-duplicates all :test #'equal))))
  (let ((samples (make-state-samples
                  (loop for axes in '((:x :y) (:z :z) (:x :y))
                        collect (make-sample-context axes '((#*00 . 2)))))))
    (expect-equal (list (remove '(:z :z) (remove '(:x :y) (all-axes 2) :test #'equal) :test #'equal) 7)
                  (multiple-value-list (unseen-axes samples)))
    (expect-equal '(((:x :x) (:x :z)) 7) (multiple-value-list (unseen-axes samples :limit 2)))
    (expect (search "6 along 2 settings" (princ-to-string samples))))
  (let ((samples (make-state-samples (list (make-sample-context (make-list 64 :initial-element :x)
                                                                (list (cons (make-array 64 :element-type 'bit) 1)))))))
    (multiple-value-bind (axes number) (unseen-axes samples :limit 1)
      (expect-equal (list (append (make-list 63 :initial-element :x) '(:y))) axes)
      (expect-equal (1- (expt 3 64)) number))
    (expect-signals operation-error (blackfire/samples:agrees-p (make-quantum-register 64) samples 1/20))
    (expect-signals undetermined-state (sampled-quantum-register samples))))

(deftest means-are-those-of-pauli-matrices
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "With counts in the exact shares of a drawn state, each product of Pauli matrices that a setting shows has the mean tr(R P), and the matrix of all of them is the density matrix")
  (with-factors ((drawn (noisy-quantum-circuits :max-qubits 2)))
    (multiple-value-bind (count quantum-circuit) (operations-of drawn)
      (let* ((state (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
             (size (expt 2 count))
             (means (blackfire/samples::%seen-means (exact-samples count quantum-circuit)))
             (matrix (blackfire/samples::%matrix-of-means means)))
        (dolist (letters (letter-lists count))
          (flet ((mask (members)
                   (reduce (lambda (n letter) (+ n n (if (member letter members) 1 0)))
                           letters :initial-value 0)))
            (expect-equal (trace-of (times state (pauli-product letters)))
                          (svref (svref (blackfire/samples::%means-rows means) (mask '(:x :y)))
                                 (mask '(:z :y))))))
        (expect-equal t (equalp matrix (table size size (lambda (i j)
                                                          (blackfire/samples::%fixed (aref state i j))))))))))

;;; ------------------------------------------------------------------
;;; The set of states

(deftest exact-samples-agree-with-their-state-alone
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "With counts in the exact shares of a drawn state the sum of the squares is 0 for it along any settings, and with all settings above 0 for every other")
  (with-factors ((first (noisy-quantum-circuits :max-qubits 2 :lossless t))
                 (second (noisy-quantum-circuits :max-qubits 2 :lossless t)))
    (multiple-value-bind (count quantum-circuit) (operations-of first)
      (let ((quantum-register (run-quantum-circuit (make-quantum-register count) quantum-circuit))
            (samples (exact-samples count quantum-circuit))
            (some (exact-samples count quantum-circuit :settings (list (first (all-axes count))))))
        (expect-equal '(t 0) (subseq (multiple-value-list (blackfire/samples:agrees-p quantum-register samples 1/20)) 0 2))
        (expect-equal '(t 0) (subseq (multiple-value-list (blackfire/samples:agrees-p quantum-register some 1/20)) 0 2))
        (when (= count (first second))
          (let ((other (run-quantum-circuit (make-quantum-register count) (nth-value 1 (operations-of second)))))
            (expect (eq (equal-states-p (quantum-register-hyperlattice quantum-register) (quantum-register-hyperlattice other))
                        (zerop (nth-value 1 (blackfire/samples:agrees-p other samples 1/20)))))))))))

(deftest true-states-agree-and-others-are-refuted
    (:suite sample-checks :trials 100 :evidence (:max-failure-rate 1/20)
     :claim "Samples agree with the state that they come from, also when it needs the root of 2 and in any order of the qubits, and 3,000 along each setting refute the same quantum circuit with X on a qubit unless the state is near")
  (with-factors ((drawn (root-two-quantum-circuits :max-qubits 3 :lossless t))
                 (seed (integers 0 1000000))
                 (turn (integers 0 2)))
    (multiple-value-bind (count quantum-circuit) (operations-of drawn)
      (let* ((order (loop for k below count collect (mod (+ k turn) count)))
             (samples (samples-after count quantum-circuit 3000 seed :order order))
             (state (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
             (other (append quantum-circuit '((:x 0)))))
        (dolist (order (list nil (reverse order)))
          (expect (blackfire/samples:agrees-p (run-quantum-circuit (make-quantum-register count :order order) quantum-circuit)
                                              samples 1/1000)))
        (when (> (trace-distance (as-floats state)
                                 (as-floats (state-of (run-quantum-circuit (make-quantum-register count) other))))
                 0.6d0)
          (expect (not (blackfire/samples:agrees-p (run-quantum-circuit (make-quantum-register count) other)
                                                   samples 1/1000))))))))

(deftest counts-along-one-axis-leave-a-set
    (:suite sample-checks
     :claim "Samples along z alone agree with a GHZ state, with the other sign and with their mixture, and more settings leave only the first")
  (let ((some (samples-after 3 *ghz* 4000 1 :settings '((:z :z :z))))
        (all (samples-after 3 *ghz* 4000 1)))
    (loop for more in '(() ((:z 0)) ((:phase-flip 0 1/2)))
          for quantum-register = (run-quantum-circuit (make-quantum-register 3) (append *ghz* more))
          do (expect (blackfire/samples:agrees-p quantum-register some 1/1000))
             (expect (eq (null more) (blackfire/samples:agrees-p quantum-register all 1/1000))))))

;;; ------------------------------------------------------------------
;;; Numbers

(deftest roots-and-logarithms-are-above
    (:suite sample-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "%ROOT-ABOVE and %LOGARITHM-ABOVE are above the root and the logarithm, and by less than 1e-12 of it")
  (with-factors ((numerator (integers 1 1000000000)) (denominator (integers 1 1000)))
    (let* ((number (/ (+ numerator denominator) denominator))
           (root (blackfire/samples::%root-above number))
           (logarithm (blackfire/samples::%logarithm-above number)))
      (expect (< number (* root root) (* number (+ 1 (/ (expt 10 12))))))
      (expect (<= -1d-14 (- logarithm (log (float number 1d0))) 1d-12))
      ;; e^x is above every partial sum of its series.
      (expect (< (loop for k from 1 to 200
                       for term = 1 then (/ (floor (* term (- logarithm (/ (expt 10 12))) (expt 10 40)) (1- k))
                                            (expt 10 40))
                       sum term)
                 number)))))

(deftest rates-of-failures-are-bounded-by-the-binomial-tail
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "%FAILURE-BOUND is the least multiple of 2^-24 for which so few failures are no likelier than the chance, by exact fractions")
  (with-factors ((size (integers 1 60)) (share (integers 0 60)) (part (integers 2 1000)))
    (let* ((failures (min size share))
           (bound (blackfire/samples::%failure-bound failures size (/ part)))
           (step (expt 2 -24)))
      (if (= failures size)
          (expect-equal 1 bound)
          (progn
            (expect (integerp (/ bound step)))
            (expect (<= (exact-tail failures size bound) (/ part)))
            ;; One step less is too small, but for what is rounded.
            (expect (> (exact-tail failures size (- bound step)) (* (/ part) (- 1 (expt 2 -58))))))))))

(defun hermitian-matrices (max-size)
  "A generator of Hermitian matrices of complex integers over 100, of up to MAX-SIZE rows."
  (make-generator
   (lambda (prng)
     (let* ((size (draw (integers 1 max-size) prng))
            (parts (table size size (lambda (i j)
                                      (declare (ignore i j))
                                      (complex (draw (integers -100 100) prng)
                                               (draw (integers -100 100) prng))))))
       (table size size (lambda (i j) (/ (+ (aref parts i j) (conjugate (aref parts j i))) 200)))))
   "drawn Hermitian matrices"))

(deftest eigenvalues-are-found-and-bounded
    (:suite sample-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "%EIGENPAIRS gives the eigenvalues to 1e-10, and %EIGENVALUES-WITHIN bounds on them that hold for vectors that are off, too, and are within 1e-10 for good ones")
  (with-factors ((matrix (hermitian-matrices 6)) (seed (integers 1 1000)))
    (let* ((size (array-dimension matrix 0))
           (fixed (table size size (lambda (i j) (blackfire/samples::%fixed (aref matrix i j)))))
           (pairs (blackfire/samples::%eigenpairs fixed))
           (true (loop for (value) on (sort (float-eigenvalues matrix) #'>) by #'cddr collect value))
           (bad (loop for (nil . vector) in pairs
                      for k from 1
                      collect (map 'simple-vector
                                   (lambda (x) (+ x (floor blackfire/samples::+unit+ (* 40 k seed))))
                                   vector))))
      (expect (loop for (value) in pairs
                    for reference in true
                    always (< (abs (- (/ value blackfire/samples::+unit+) reference)) 1d-10)))
      (loop for vectors in (list (mapcar #'cdr pairs) bad)
            for slack in '(1d-10 100)
            do (multiple-value-bind (least largest) (blackfire/samples::%eigenvalues-within fixed vectors)
                 (expect (<= -1d-12 (- (first (last true)) least) slack))
                 (expect (<= -1d-12 (- largest (first true)) slack)))))))

(deftest kept-values-are-those-of-the-nearest-state
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "%KEPT-VALUES takes one number from all values, leaves out what is not above 0 then, and leaves a sum of 1")
  (with-factors ((drawn (integers 1 1000000)) (size (integers 1 8)))
    (let* ((unit blackfire/samples::+unit+)
           (parts (loop for k below size collect (- (mod (* drawn (+ 7 (* k k k)) 7919) 2001) 1000)))
           (values (sort (loop for part in parts
                               collect (+ (floor unit size)
                                          (floor (* unit (- part (/ (reduce #'+ parts) size))) 1000)))
                         #'>))
           (kept (blackfire/samples::%kept-values values))
           (shift (- (/ (first values) unit) (first kept))))
      (expect-equal 1 (reduce #'+ kept))
      (expect (every #'plusp kept))
      (loop for value in values
            for k from 0
            do (expect-equal (max 0 (- (/ value unit) shift)) (or (nth k kept) 0))))))

;;; ------------------------------------------------------------------
;;; The estimate

(deftest estimates-are-within-their-bound
    (:suite sample-checks :trials 120 :evidence (:max-failure-rate 1/20)
     :claim "The state of SAMPLED-QUANTUM-REGISTER is no farther from the true one than QUANTUM-REGISTER-SAMPLING-BOUND, for drawn noisy quantum circuits and numbers of samples, all settings alike or not, and it is within 1/100 with 100,000,000 samples or more in the exact shares")
  (with-factors ((drawn (noisy-quantum-circuits :max-qubits 3 :lossless t))
                 (number (one-of '(5 100 2000)))
                 (seed (integers 0 1000000)))
    (multiple-value-bind (count quantum-circuit) (operations-of drawn)
      (let* ((state (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
             (samples (samples-after count quantum-circuit number seed)))
        (dolist (samples (list samples
                               (add-context samples
                                            (context-of (run-quantum-circuit (make-quantum-register count :seed seed) quantum-circuit)
                                                        (first (all-axes count)) 3000))))
          (let ((quantum-register (sampled-quantum-register samples :chance 1/1000)))
            (multiple-value-bind (bound chance) (quantum-register-sampling-bound quantum-register)
              (expect-equal 1/1000 chance)
              (expect (<= (trace-distance state (state-of quantum-register)) (+ bound 1d-9))))))
        (when (< count 3)
          (expect (< (trace-distance state (state-of (sampled-quantum-register
                                                      (exact-samples count quantum-circuit :least (expt 10 8)))))
                     1/100)))))))

(deftest more-samples-make-the-bound-smaller
    (:suite sample-checks
     :claim "The bound for a Bell state and one for |0> and |1> alike go down with the root of the number of samples, and few samples give 1 at most")
  (loop for quantum-circuit in '(((:h 0) (:cnot 0 1)) ((:h 0) (:cnot 0 1) (:phase-flip 0 1/2)))
        for bounds = (loop for number in '(1 1000 100000)
                           collect (quantum-register-sampling-bound
                                    (sampled-quantum-register (samples-after 2 quantum-circuit number 5))))
        do (expect (<= 9/10 (first bounds) 1))
           (expect (< 6 (/ (second bounds) (third bounds)) 14))))

(deftest sampled-quantum-registers-are-quantum-registers
    (:suite sample-checks
     :claim "A sampled quantum register has an exact state and goes on like any other, keeps its sampling bound, and has no error bound of gates, and a quantum register from MAKE-QUANTUM-REGISTER has the sampling bound 0 with the chance 0")
  (expect-equal '(0 0) (multiple-value-list (quantum-register-sampling-bound (make-quantum-register 2))))
  (let* ((samples (samples-after 2 *bell-pair* 2000 3))
         (quantum-register (sampled-quantum-register samples :seed 17))
         (bound (multiple-value-list (quantum-register-sampling-bound quantum-register))))
    (expect-equal 1/1000 (second bound))
    (expect-equal 1 (projection-rank (state-support (quantum-register-hyperlattice quantum-register))))
    (expect-equal 17 (quantum-register-seed quantum-register))
    (expect-equal 1 (trace-of (state-of quantum-register)))
    (expect-equal 0 (quantum-register-error-bound quantum-register))
    (run-quantum-circuit quantum-register '((:t 0) (:cnot 0 1) (:depolarize 1 1/10)))
    (measure-qubits quantum-register '(0))
    (expect-equal bound (multiple-value-list (quantum-register-sampling-bound quantum-register)))))

(deftest missing-settings-are-named
    (:suite sample-checks
     :claim "Samples without some settings signal an UNDETERMINED-STATE error, an OPERATION-ERROR with the samples and up to three of the settings")
  (loop for (settings count) in '((((:x :x)) 8) (((:x :x) (:x :y) (:x :z) (:y :x) (:y :y) (:y :z) (:z :x)) 2))
        for samples = (samples-after 2 '() 10 1 :settings settings)
        do (handler-case (progn (sampled-quantum-register samples) (expect nil "an error"))
             (undetermined-state (condition)
               (expect (typep condition 'operation-error))
               (expect (eq samples (operation-error-operation condition)))
               (expect (search (format nil "~D of the 9 settings" count) (operation-error-reason condition)))
               (expect (search (format nil "~S" (first (unseen-axes samples)))
                               (operation-error-reason condition)))
               (expect (eq (> count 3) (not (null (search "others" (operation-error-reason condition))))))))))

;;; ------------------------------------------------------------------
;;; The confirmation

(defun clifford-quantum-circuits (max-qubits)
  "A generator of lists of a number of qubits and a quantum circuit of gates that take products of
Pauli matrices to such."
  (make-generator
   (lambda (prng)
     (let ((count (draw (integers 1 max-qubits) prng)))
       (list count
             (loop repeat (draw (integers 0 12) prng)
                   collect (if (and (> count 1) (zerop (draw (integers 0 2) prng)))
                               (cons (draw (one-of '(:cnot :cz)) prng) (draw-qubits 2 count prng))
                               (list (draw (one-of '(:h :s :sdg :x :z)) prng)
                                     (draw (integers 0 (1- count)) prng)))))))
   "drawn Clifford quantum circuits"))

(deftest known-states-are-confirmed-by-two-settings
    (:suite sample-checks
     :claim "10,000 samples along x and as many along z confirm GHZ states of 2, 3 and 16 qubits to 0.039, leave the quantum register as it was, and are not enough for the state with the other sign")
  (dolist (count '(2 3 16))
    (let* ((samples (samples-after count (chain count) 10000 1 :settings (along count '(:x :z))))
           (quantum-register (run-quantum-circuit (make-quantum-register count :seed 4) (chain count)))
           (state (quantum-register-hyperlattice quantum-register)))
      (expect-equal '(4873/125000 19/12500) (multiple-value-list (confirm-quantum-register quantum-register samples)))
      (expect (eq state (quantum-register-hyperlattice quantum-register)))
      (expect-equal (sample-qubits (run-quantum-circuit (make-quantum-register count :seed 4) (chain count)) '(0) 100)
                    (sample-qubits quantum-register '(0) 100))
      (expect-equal 1 (confirm-quantum-register (run-quantum-circuit (make-quantum-register count) (append (chain count) '((:z 0))))
                                                samples)))))

(deftest confirmations-that-fail-say-why
    (:suite sample-checks
     :claim "A mixed state, a state after T, one whose bit is 1 with a chance of 1/626 only, and settings that don't show enough give NIL and a reason")
  (loop for (quantum-circuit settings reason) in '((((:h 0) (:cnot 0 1) (:phase-flip 0 1/100)) ((:x :x) (:z :z)) "mixed")
                                                   (((:h 0) (:t 0)) ((:x :z) (:y :z) (:z :z)) "1 of the 2 ")
                                                   (((:ry 0 (:half-tangent 1/25))) ((:z :z)) "1 of the 2 ")
                                                   (((:h 0) (:cnot 0 1)) ((:z :z)) "1 of the 2 ")
                                                   (((:h 0) (:cnot 0 1)) ((:x :y)) "0 of the 2 "))
        do (destructuring-bind (bound why)
               (multiple-value-list
                (confirm-quantum-register (run-quantum-circuit (make-quantum-register 2) quantum-circuit)
                                          (samples-after 2 quantum-circuit 50 1 :settings settings)
                                          :chance 1/20))
             (expect-equal nil bound)
             (expect (search reason why) why))))

(deftest confirmations-are-within-their-bound
    (:suite sample-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "Along all settings every drawn Clifford quantum circuit is confirmed by its own samples without a failure, and the bound for samples of it with noise, or of another quantum circuit, is not below the trace distance, with the chance 1/1,000,000 to be wrong")
  (with-factors ((known (clifford-quantum-circuits 3))
                 (other (clifford-quantum-circuits 3))
                 (noise (one-of '(1/100 1/10 1/2)))
                 (number (one-of '(20 400)))
                 (seed (integers 0 1000000)))
    (destructuring-bind (count quantum-circuit) known
      (let* ((quantum-register (run-quantum-circuit (make-quantum-register count :order (reverse (all-qubits count))) quantum-circuit))
             (state (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
             (own (nth-value 1 (confirm-quantum-register quantum-register (samples-after count quantum-circuit number seed)
                                                         :chance 1/1000000)))
             (parts (min 1 (* (expt 3 count) (blackfire/samples::%failure-bound
                                              0 number (/ 1/1000000 (expt 3 count)))))))
        (expect (and (rationalp own) (<= own (+ parts 1/1000000))))
        (dolist (true (list* (append quantum-circuit (loop for q below count collect (list :depolarize q noise)))
                             (when (= count (first other)) (list (second other)))))
          (expect (<= (trace-distance state (state-of (run-quantum-circuit (make-quantum-register count) true)))
                      (+ (confirm-quantum-register quantum-register (samples-after count true number seed)
                                            :chance 1/1000000)
                         1d-9))))))))

(deftest confirmations-are-wrong-as-often-as-they-may-be
    (:suite sample-checks
     :claim "Of 400 confirmations of |0> by samples of |+>, with the chance 1/4 to be wrong, about as many have too small a bound: no more than 1/4 allows, and more than 1/8 does")
  ;; Along z alone the bound is that on the chance of a failure, 1/2, and the distance is the root of it.
  (let ((wrong (loop for seed below 400
                     count (< (nth-value 1 (confirm-quantum-register
                                            (make-quantum-register 1)
                                            (samples-after 1 '((:h 0)) 1000 seed :settings '((:z)))
                                            :chance 1/4))
                              1/2))))
    (observe :wrong wrong)
    (expect (or (<= wrong 100) (agrees-p wrong 400 1/4)))
    (expect (or (>= wrong 50) (agrees-p wrong 400 1/8)))))

(deftest confirmed-events-meet-in-the-state
    (:suite sample-checks
     :claim "For a Bell state the events that no sample fails along z and along x commute, their meet is the state, and in drawn states its probability is at least the sum of theirs, less 1")
  (let* ((lattice (meet-lattice (make-projection-hyperlattice '(2 2))))
         (z (projection-onto lattice '((1 0 0 0) (0 0 0 1))))
         (x (projection-onto lattice '((1 0 0 1) (0 1 1 0))))
         (bell (projection-onto lattice '((1 0 0 1)))))
    (expect (commutes-p lattice z x))
    (expect (equal-elements-p lattice (meet lattice z x) bell))
    (dolist (quantum-circuit '(() ((:h 0) (:cnot 0 1)) ((:h 0) (:cnot 0 1) (:depolarize 0 1/10)) ((:h 0) (:h 1) (:t 0))))
      (let ((state (state-from 2 quantum-circuit)))
        (expect (not (minusp (exact-sign (exact-difference (exact-sum 1 (probability state bell))
                                                           (exact-sum (probability state z)
                                                                      (probability state x)))))))))))

;;; ------------------------------------------------------------------
;;; Parts and groups

(deftest parts-have-the-samples-of-their-qubits
    (:suite sample-checks :trials 100 :evidence (:max-failure-rate 1/20)
     :claim "With counts in the exact shares, the samples of some qubits, in any order, agree exactly with the reduced state of these, and the least bound is that for so few qubits")
  (with-factors ((drawn (noisy-quantum-circuits :max-qubits 3 :lossless t)) (turn (integers 0 5)) (length (integers 1 3)))
    (multiple-value-bind (count quantum-circuit) (operations-of drawn)
      (let* ((order (nth (mod turn count) (list (all-qubits count) (reverse (all-qubits count))
                                                (append (rest (all-qubits count)) '(0)))))
             (part (subseq order 0 (min length count)))
             (samples (part-samples (exact-samples count quantum-circuit) part))
             ;; The first qubits of a quantum register whose first qubits are those of PART.
             (whole (run-quantum-circuit (make-quantum-register count :order (append part (set-difference (all-qubits count) part)))
                                         quantum-circuit))
             (state (reduced-state (quantum-register-hyperlattice whole) (all-qubits (length part)))))
        (expect-equal 0 (nth-value 1 (unseen-axes samples)))
        (expect-equal '(t 0) (subseq (multiple-value-list (blackfire/samples:agrees-p state samples 1/20)) 0 2))))))

(deftest malformed-parts-and-groups-are-refused
    (:suite sample-checks
     :claim "Parts and groups that don't fit the samples signal an OPERATION-ERROR, and a group without all its settings an UNDETERMINED-STATE error with the samples of the group")
  (let ((samples (exact-samples 2 '((:h 0)))))
    (dolist (part '(() 0 (0 0) (2) (0 . 1)))
      (expect-signals operation-error (part-samples samples part)))
    (dolist (groups '(((0)) ((0) (0 1)) ((0) (2)) ((0 1) ()) 1 ((0) . 1)))
      (expect-signals operation-error (sampled-quantum-register samples :groups groups)))
    (expect-signals operation-error (sampled-quantum-register samples :apart t))
    (expect-signals operation-error (sampled-groups samples :chance 2))
    (expect-signals operation-error (quantum-circuit-groups '((:h 2)) 2)))
  (handler-case (progn (sampled-quantum-register (exact-samples 2 '() :settings '((:x :x) (:y :x) (:z :x)))
                                                 :groups '((0) (1)))
                       (expect nil "an error"))
    (undetermined-state (condition)
      (expect-equal '(((:y) (:z)) 2)
                    (multiple-value-list (unseen-axes (operation-error-operation condition)))))))

(deftest groups-are-what-operations-join
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "QUANTUM-CIRCUIT-GROUPS has each qubit once, and two qubits in one group exactly when a chain of operations joins them")
  (with-factors ((drawn (clifford-quantum-circuits 6)))
    (destructuring-bind (count quantum-circuit) drawn
      (let ((groups (quantum-circuit-groups quantum-circuit count))
            (joined (table count count (lambda (i j) (if (= i j) 1 0)))))
        (expect-equal (all-qubits count) (sort (copy-list (reduce #'append groups)) #'<))
        (loop for (name a b) in quantum-circuit
              when (member name '(:cnot :cz)) do (setf (aref joined a b) 1 (aref joined b a) 1))
        (loop repeat count do (setf joined (times joined joined)))
        (dotimes (a count)
          (dotimes (b count)
            (expect (eq (plusp (aref joined a b))
                        (not (null (find-if (lambda (group) (subsetp (list a b) group)) groups))))))))))
  (expect-equal '((0 1 3) (2)) (quantum-circuit-groups '((:controlled (3) (:x 1)) (:depolarize 0 3 1/10) (:h 2)) 4)))

(deftest groups-are-within-their-bounds
    (:suite sample-checks :trials 30 :evidence (:max-failure-rate 1/10)
     :claim "For drawn noisy quantum circuits the product of the states of two groups is no farther from the true state than its bound: with :APART when no operation joins the groups, and without it for any quantum circuit")
  (with-factors ((left (noisy-quantum-circuits :max-qubits 2 :lossless t))
                 (joined (noisy-quantum-circuits :max-qubits 3 :lossless t))
                 (number (one-of '(100 1000 3000)))
                 (seed (integers 0 1000000)))
    (flet ((check (count quantum-circuit groups apart)
             (let ((quantum-register (sampled-quantum-register (samples-after count quantum-circuit number seed)
                                                               :groups groups :apart apart)))
               (expect-equal (reduce #'append groups) (quantum-register-order quantum-register))
               (expect (<= (trace-distance (ordered-state count quantum-circuit (quantum-register-order quantum-register))
                                           (state-of quantum-register))
                           (+ (quantum-register-sampling-bound quantum-register) 1d-9))))))
      (multiple-value-bind (count quantum-circuit) (operations-of left)
        (let ((apart (append quantum-circuit (list (list :ry count '(:half-tangent 1/3)) (list :bit-flip count 1/10))))
              (groups (list (list count) (reverse (all-qubits count)))))
          (check (1+ count) apart groups t)
          (check (1+ count) apart groups nil)))
      (multiple-value-bind (count quantum-circuit) (operations-of joined)
        (when (> count 1)
          (check count quantum-circuit (list (list 1) (remove 1 (all-qubits count))) nil))))))

(defun ordered-state (count quantum-circuit order)
  "The density matrix of COUNT qubits after QUANTUM-CIRCUIT, with the qubits in ORDER."
  (state-of (run-quantum-circuit (make-quantum-register count :order order) quantum-circuit)))

(defun apart-samples (count quantum-circuit number)
  "NUMBER samples of COUNT qubits along each of three settings, with the same axis everywhere. Each qubit is on its own after
QUANTUM-CIRCUIT, one of a single qubit."
  (make-state-samples
   (loop for axis in '(:x :y :z)
         collect (loop with counts = '()
                       with quantum-registers = (loop for seed below count
                                                      collect (run-quantum-circuit (make-quantum-register 1 :seed seed)
                                                                                   (append quantum-circuit (axes-quantum-circuit (list axis)))))
                       with drawn = (loop for quantum-register in quantum-registers
                                          collect (loop repeat number
                                                        collect (sbit (first (first (sample-qubits quantum-register '(0) 1))) 0)))
                       repeat number
                       for bits = (coerce (mapcar #'first drawn) 'simple-bit-vector)
                       do (setf drawn (mapcar #'rest drawn))
                          (push (cons bits 1) counts)
                       finally (return (make-sample-context (make-list count :initial-element axis)
                                                            (combined-counts counts)))))))

(defun combined-counts (counts)
  "COUNTS with one entry for each list of bits."
  (let ((table (make-hash-table :test #'equal)))
    (loop for (bits . number) in counts do (incf (gethash bits table 0) number))
    (loop for bits being the hash-keys of table using (hash-value number) collect (cons bits number))))

(deftest groups-reach-many-qubits
    (:suite sample-checks
     :claim "Three settings give 12 mixed qubits that are apart, with a state of few parts, and nine give six pairs, with a bound that is good without assuming anything")
  (let ((quantum-register (sampled-quantum-register (apart-samples 12 '((:ry 0 (:half-tangent 1/3)) (:bit-flip 0 1/10)) 1000)
                                                    :groups (loop for qubit below 12 collect (list qubit)) :apart t)))
    (expect-equal 1 (projection-rank (state-support (quantum-register-hyperlattice quantum-register))))
    (expect-equal 1 (quantum-register-sampling-bound quantum-register)))
  (let* ((pairs '((0 6) (1 7) (2 8) (3 9) (4 10) (5 11)))
         (quantum-circuit (loop for (a b) in pairs append `((:h ,a) (:cnot ,a ,b))))
         (settings (loop for (a b) in (all-axes 2)
                         collect (append (make-list 6 :initial-element a) (make-list 6 :initial-element b))))
         (samples (samples-after 12 quantum-circuit 10000 1 :settings settings)))
    (expect-equal pairs (quantum-circuit-groups quantum-circuit 12))
    (let ((state (quantum-register-hyperlattice (sampled-quantum-register samples :groups pairs))))
      (expect-equal 1 (projection-rank (state-support state))))
    (expect (< (quantum-register-sampling-bound (sampled-quantum-register samples :groups pairs :apart t)) 2/5))
    (expect (< (quantum-register-sampling-bound (sampled-quantum-register samples :groups pairs)) 2/3))
    ;; The halves of a pair look like independent coins, but nothing is proved for groups that cut it.
    (let ((pair (part-samples samples '(0 6))))
      (expect-equal 1 (quantum-register-sampling-bound (sampled-quantum-register pair :groups '((0) (1)))))
      (expect (< (quantum-register-sampling-bound (sampled-quantum-register pair :groups '((0) (1)) :apart t)) 1/5)))
    (expect-equal 1 (quantum-register-sampling-bound
                     (sampled-quantum-register samples :groups (loop for qubit below 12 collect (list qubit)))))))

;;; ------------------------------------------------------------------
;;; The layout

(defun mixed-settings (count number)
  "NUMBER settings of COUNT qubits, with axes from a fixed sequence that looks drawn."
  (loop with state = 12345
        repeat number
        collect (loop repeat count
                      do (setf state (mod (+ (* 1103515245 state) 12345) (expt 2 31)))
                      collect (nth (mod (floor state 65536) 3) '(:x :y :z)))))

(defun shuffled-line (order)
  "The quantum circuit of a cluster state on a line, in which the qubits follow each other as in the
list ORDER."
  (append (loop for qubit in order collect (list :h qubit))
          (loop for (a b) on order while b collect (list :cz a b))))

(deftest lines-are-found-from-samples
    (:suite sample-checks :trials 6
     :claim "300 mixed settings of 50 samples, which have all axes on any three qubits, of a cluster state on a line of up to 7 qubits with drawn numbers suggest an order in which no cut is larger than 2, and all qubits as one group")
  (with-factors ((count (integers 3 7)) (seed (integers 1 100000)))
    (let* ((order (sort (all-qubits count) #'< :key (lambda (q) (mod (* seed (+ 3 (* 7 q) (* q q q))) 101))))
           (quantum-circuit (shuffled-line order))
           (settings (mixed-settings count 300))
           (samples (samples-after count quantum-circuit 50 seed :settings settings))
           (found (sampled-order samples)))
      (dotimes (a count)
        (loop for b from (1+ a) below count
              do (loop for c from (1+ b) below count
                       do (expect-equal 27 (length (remove-duplicates
                                                    (loop for axes in settings
                                                          collect (list (nth a axes) (nth b axes) (nth c axes)))
                                                    :test #'equal))))))
      (expect-equal (all-qubits count) (sort (copy-list found) #'<))
      (expect (<= (reduce #'max (schmidt-ranks (quantum-register-hyperlattice
                                                (run-quantum-circuit (make-quantum-register count :order found) quantum-circuit))))
                  2))
      (expect-equal (list (all-qubits count)) (sampled-groups samples)))))

(deftest groups-are-found-from-samples
    (:suite sample-checks
     :claim "Hidden pairs are found as groups, with their qubits side by side in the order, and independent qubits stay single, but a state in which no three qubits depend on each other looks like single qubits")
  (let* ((pairs '((0 4) (1 7) (2 5) (3 6)))
         (quantum-circuit (loop for (a b) in pairs append `((:ry ,a (:half-tangent 1/2)) (:cnot ,a ,b) (:h ,b))))
         (samples (samples-after 8 quantum-circuit 400 1 :settings (mixed-settings 8 40)))
         (order (sampled-order samples)))
    (expect-equal pairs (sampled-groups samples))
    (loop for (a b) in pairs
          do (expect-equal 1 (abs (- (position a order) (position b order))))))
  (expect-equal '((0) (1) (2) (3) (4))
                (sampled-groups (samples-after 5 (loop for q below 5 collect (list :h q)) 400 1
                                               :settings (mixed-settings 5 40))))
  (expect-equal '(0 1) (sampled-order (exact-samples 2 *bell-pair*)))
  ;; The even mixture of all states of four bits with an even number of ones.
  (let ((hidden (append (loop for q below 3 append `((:h ,q) (:phase-flip ,q 1/2)))
                        '((:cnot 0 3) (:cnot 1 3) (:cnot 2 3)))))
    (expect-equal '((0) (1) (2) (3))
                  (sampled-groups (samples-after 4 hidden 400 1 :settings (mixed-settings 4 40))))))

;;; ------------------------------------------------------------------
;;; Confirmation by a quantum circuit

(defun product-letters (product count)
  "The names of the Pauli matrices of PRODUCT, an integer as in src/samples/images.lisp, on COUNT qubits."
  (loop for qubit below count
        for bit = (- count qubit 1)
        collect (cond ((and (logbitp bit product) (logbitp (+ count bit) product)) :y)
                      ((logbitp bit product) :z)
                      ((logbitp (+ count bit) product) :x)
                      (t :i))))

(deftest images-are-those-of-whole-matrices
    (:suite sample-checks :trials 100 :evidence (:max-failure-rate 1/20)
     :claim "The products that %QUANTUM-CIRCUIT-PRODUCTS gives for a drawn quantum circuit add up to the sum of U Z U* over all qubits, worked out with whole matrices, and CONFIRMING-AXES shows each of them")
  (with-factors ((drawn (quantum-circuits :max-qubits 3 :max-length 6)))
    (destructuring-bind (count operations) drawn
      (let* ((quantum-circuit (mapcar #'first operations))
             (size (expt 2 count))
             (products (blackfire/samples::%quantum-circuit-products quantum-circuit count))
             (expected (table size size (constantly 0)))
             (found (table size size (constantly 0))))
        (flet ((add (sum matrix) (table size size (lambda (i j) (+ (aref sum i j) (aref matrix i j))))))
          (dotimes (qubit count)
            (let ((matrix (pauli-product (loop for q below count collect (if (= q qubit) :z :i)))))
              (loop for (nil qubits gate) in operations
                    for whole = (embedded gate qubits count)
                    for factor = (aref (times (dagger whole) whole) 0 0)
                    do (setf matrix (scaled (/ factor) (times whole (times matrix (dagger whole))))))
              (setf expected (add expected matrix))))
          (loop for (product . coefficient) in products
                do (setf found (add found (scaled coefficient (pauli-product (product-letters product count)))))))
        (expect (equalp expected found))
        (let ((settings (confirming-axes quantum-circuit count)))
          (loop for (product) in products
                for letters = (product-letters product count)
                do (expect (some (lambda (axes)
                                   (every (lambda (letter axis) (member letter (list :i axis))) letters axes))
                                 settings))))))))

(deftest quantum-circuits-confirm-their-states
    (:suite sample-checks :trials 60 :evidence (:max-failure-rate 1/10)
     :claim "With its quantum circuit, T and turns included, a quantum register is confirmed by samples along CONFIRMING-AXES, and the bound is not below the trace distance for samples of the state with noise, or of another quantum circuit")
  (with-factors ((known (root-two-quantum-circuits :max-qubits 3 :max-length 6 :noise 0))
                 (other (root-two-quantum-circuits :max-qubits 3 :max-length 6 :noise 0))
                 (noise (one-of '(0 1/100 1/2)))
                 (number (one-of '(30 1000)))
                 (seed (integers 0 1000000)))
    (multiple-value-bind (count quantum-circuit) (operations-of known)
      (let* ((quantum-register (run-quantum-circuit (make-quantum-register count :order (reverse (all-qubits count))) quantum-circuit))
             (state (as-floats (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit))))
             (settings (confirming-axes quantum-circuit count)))
        (dolist (true (list* (append quantum-circuit (loop for q below count collect (list :depolarize q noise)))
                             (when (= count (first other)) (list (nth-value 1 (operations-of other))))))
          (multiple-value-bind (bound missed)
              ;; For one qubit the bound is wrong just as often as its chance says, so 1/1000 would fail here in some runs of the tests.
              (confirm-quantum-register quantum-register (samples-after count true number seed :settings settings) :quantum-circuit quantum-circuit :chance (expt 10 -9))
            (expect (<= 0 missed bound 1))
            (expect (<= (trace-distance state (as-floats (state-of (run-quantum-circuit (make-quantum-register count) true))))
                        (+ bound 1d-9)))))))))

(deftest quantum-circuits-confirm-what-parities-do-not
    (:suite sample-checks
     :claim "Eight qubits after T gates and CZ are refused without the quantum circuit, and confirmed with it from two settings, better by more samples and by uneven ones, and a quantum register in another state, noise in the quantum circuit and missing settings are told apart")
  (let* ((quantum-circuit (append (loop for q below 8 append `((:h ,q) (:t ,q) (:h ,q)))
                                  (loop for q below 7 collect (list :cz q (1+ q)))))
         (quantum-register (run-quantum-circuit (make-quantum-register 8) quantum-circuit))
         (settings (confirming-axes quantum-circuit 8))
         (few (samples-after 8 quantum-circuit 2000 1 :settings settings))
         (many (add-context few (context-of (run-quantum-circuit (make-quantum-register 8 :seed 9) quantum-circuit) (first settings) 6000)))
         (most (samples-after 8 quantum-circuit 30000 1 :settings settings)))
    (expect-equal 2 (length settings))
    (expect-equal nil (confirm-quantum-register quantum-register few))
    (let ((bounds (loop for samples in (list few many most)
                        collect (confirm-quantum-register quantum-register samples :quantum-circuit quantum-circuit))))
      (expect (< (third bounds) (second bounds) (first bounds) 1/2)))
    (expect-equal 1 (confirm-quantum-register quantum-register (samples-after 8 quantum-circuit 1 1 :settings settings) :quantum-circuit quantum-circuit))
    (multiple-value-bind (bound why)
        (confirm-quantum-register quantum-register (samples-after 8 quantum-circuit 10 1 :settings (last settings)) :quantum-circuit quantum-circuit)
      (expect-equal nil bound)
      (expect (search "leave out 8 of the 16 products" why)))
    (expect-signals operation-error (confirm-quantum-register (make-quantum-register 8) few :quantum-circuit quantum-circuit))
    (expect-signals operation-error (confirm-quantum-register quantum-register few :quantum-circuit '((:bit-flip 0 1/10))))
    (expect-signals operation-error (confirming-axes '((:bit-flip 0 1/10)) 1))
    (expect-signals operation-error (confirming-axes '() 0))
    (expect-equal '((:z :z)) (confirming-axes '() 2))))
