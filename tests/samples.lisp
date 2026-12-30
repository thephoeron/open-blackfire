;;;; tests/samples.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of states from samples. The references are written here, apart from the library: products of
;;; Pauli matrices as matrices, the trace distance by Jacobi's method in floats, and binomial
;;; tails as exact sums. Samples come from registers with drawn seeds. Every bound holds but for a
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

(defun context-of (register axes number)
  "NUMBER samples of the state of REGISTER along AXES, as a context. REGISTER is changed."
  (run-circuit register (axes-circuit axes))
  (make-sample-context axes (sample-qubits register (all-qubits (register-qubits register)) number)))

(defun samples-after (count circuit number seed &key (settings (all-axes count)) order)
  "NUMBER samples along each of SETTINGS of the state of COUNT qubits after CIRCUIT."
  (make-state-samples
   (loop for axes in settings
         for k from 0
         collect (context-of (run-circuit (make-register count :seed (+ seed k) :order order) circuit)
                             axes number))))

(defun exact-context (count circuit axes &optional (least 1))
  "A context of LEAST samples or more whose shares are exactly the probabilities along AXES after CIRCUIT, which are
rational."
  (let* ((state (state-of (run-circuit (make-register count) (append circuit (axes-circuit axes)))))
         (shares (loop for i below (expt 2 count) collect (aref state i i)))
         (size (* least (reduce #'lcm shares :key #'denominator))))
    (make-sample-context axes
                         (loop for share in shares
                               for i from 0
                               collect (cons (coerce (bits-at i (all-qubits count) count) 'simple-bit-vector)
                                             (* share size))))))

(defun exact-samples (count circuit &key (settings (all-axes count)) (least 1))
  "The EXACT-CONTEXTs along SETTINGS, each of LEAST samples or more."
  (make-state-samples (loop for axes in settings collect (exact-context count circuit axes least))))

(defun operations-of (drawn)
  "The number of qubits, and the operations, of a circuit that NOISY-CIRCUITS drew."
  (values (first drawn) (mapcar #'first (second drawn))))

(defparameter *ghz* '((:h 0) (:cnot 0 1) (:cnot 1 2))
  "The circuit of the GHZ state of three qubits.")

(defun chain (count)
  "The circuit of the GHZ state of COUNT qubits."
  (cons '(:h 0) (loop for qubit below (1- count) collect (list :cnot qubit (1+ qubit)))))

(defun along (count axes)
  "The settings with each of AXES on all of COUNT qubits."
  (loop for axis in axes collect (make-list count :initial-element axis)))

;;; ------------------------------------------------------------------
;;; Contexts

(deftest samples-package-api
    (:suite sample-checks
     :claim "BLACKFIRE/SAMPLES exports the names its documentation lists, each with a docstring, and none is a name that HYPERLATTICES or BLACKFIRE/REGISTER exports")
  (let ((names '()))
    (do-external-symbols (symbol "BLACKFIRE/SAMPLES") (push symbol names))
    (expect-equal '("ADD-CONTEXT" "AGREES-P" "ALL-AXES" "AXES-CIRCUIT" "CONFIRM-REGISTER" "CONTEXT-AXES"
                    "CONTEXT-COUNTS" "CONTEXT-SIZE" "MAKE-SAMPLE-CONTEXT" "MAKE-STATE-SAMPLES"
                    "SAMPLE-CONTEXT" "SAMPLED-REGISTER" "STATE-SAMPLES" "UNDETERMINED-STATE" "UNSEEN-AXES")
                  (sort (mapcar #'symbol-name names) #'string<))
    (dolist (symbol names)
      (expect (or (documentation symbol 'function) (documentation symbol 'type))
              (format nil "~S has a docstring" symbol))
      (dolist (package '("HYPERLATTICES" "BLACKFIRE/REGISTER"))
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
  (expect-signals operation-error (axes-circuit '(:x :q)))
  (expect-signals operation-error (all-axes 0))
  (let* ((one (make-sample-context '(:z) '((#*0 . 5))))
         (two (make-sample-context '(:z :z) '((#*00 . 5))))
         (samples (make-state-samples (list one))))
    (dolist (contexts (list '() one (list one two) (list one 1)))
      (expect-signals operation-error (make-state-samples contexts)))
    (expect-signals operation-error (add-context samples two))
    (expect-signals operation-error (unseen-axes samples :limit -1))
    (dolist (chance '(0 1 -1/2 2 0.5 nil))
      (expect-signals operation-error (blackfire/samples:agrees-p (make-register 1) samples chance))
      (expect-signals operation-error (sampled-register samples :chance chance))
      (expect-signals operation-error (confirm-register (make-register 1) samples :chance chance)))
    (expect-signals operation-error (blackfire/samples:agrees-p (make-register 2) samples 1/20))
    (expect-signals operation-error
      (blackfire/samples:agrees-p (register-hyperlattice (make-register 2)) samples 1/20))
    (expect-signals operation-error (confirm-register (make-register 2) samples))))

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
    (expect-signals operation-error (blackfire/samples:agrees-p (make-register 64) samples 1/20))
    (expect-signals undetermined-state (sampled-register samples))))

(deftest means-are-those-of-pauli-matrices
    (:suite sample-checks :trials 150 :evidence (:max-failure-rate 1/20)
     :claim "With counts in the exact shares of a drawn state, each product of Pauli matrices that a setting shows has the mean tr(R P), and the matrix of all of them is the density matrix")
  (with-factors ((drawn (noisy-circuits :max-qubits 2)))
    (multiple-value-bind (count circuit) (operations-of drawn)
      (let* ((state (state-of (run-circuit (make-register count) circuit)))
             (size (expt 2 count))
             (means (blackfire/samples::%seen-means (exact-samples count circuit)))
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
  (with-factors ((first (noisy-circuits :max-qubits 2 :lossless t))
                 (second (noisy-circuits :max-qubits 2 :lossless t)))
    (multiple-value-bind (count circuit) (operations-of first)
      (let ((register (run-circuit (make-register count) circuit))
            (samples (exact-samples count circuit))
            (some (exact-samples count circuit :settings (list (first (all-axes count))))))
        (expect-equal '(t 0) (subseq (multiple-value-list (blackfire/samples:agrees-p register samples 1/20)) 0 2))
        (expect-equal '(t 0) (subseq (multiple-value-list (blackfire/samples:agrees-p register some 1/20)) 0 2))
        (when (= count (first second))
          (let ((other (run-circuit (make-register count) (nth-value 1 (operations-of second)))))
            (expect (eq (equal-states-p (register-hyperlattice register) (register-hyperlattice other))
                        (zerop (nth-value 1 (blackfire/samples:agrees-p other samples 1/20)))))))))))

(deftest true-states-agree-and-others-are-refuted
    (:suite sample-checks :trials 100 :evidence (:max-failure-rate 1/20)
     :claim "Samples agree with the state that they come from, also when it needs the root of 2 and in any order of the qubits, and 3,000 along each setting refute the same circuit with X on a qubit unless the state is near")
  (with-factors ((drawn (root-two-circuits :max-qubits 3 :lossless t))
                 (seed (integers 0 1000000))
                 (turn (integers 0 2)))
    (multiple-value-bind (count circuit) (operations-of drawn)
      (let* ((order (loop for k below count collect (mod (+ k turn) count)))
             (samples (samples-after count circuit 3000 seed :order order))
             (state (state-of (run-circuit (make-register count) circuit)))
             (other (append circuit '((:x 0)))))
        (dolist (order (list nil (reverse order)))
          (expect (blackfire/samples:agrees-p (run-circuit (make-register count :order order) circuit)
                                              samples 1/1000)))
        (when (> (trace-distance (as-floats state)
                                 (as-floats (state-of (run-circuit (make-register count) other))))
                 0.6d0)
          (expect (not (blackfire/samples:agrees-p (run-circuit (make-register count) other)
                                                   samples 1/1000))))))))

(deftest counts-along-one-axis-leave-a-set
    (:suite sample-checks
     :claim "Samples along z alone agree with a GHZ state, with the other sign and with their mixture, and more settings leave only the first")
  (let ((some (samples-after 3 *ghz* 4000 1 :settings '((:z :z :z))))
        (all (samples-after 3 *ghz* 4000 1)))
    (loop for more in '(() ((:z 0)) ((:phase-flip 0 1/2)))
          for register = (run-circuit (make-register 3) (append *ghz* more))
          do (expect (blackfire/samples:agrees-p register some 1/1000))
             (expect (eq (null more) (blackfire/samples:agrees-p register all 1/1000))))))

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
     :claim "The state of SAMPLED-REGISTER is no farther from the true one than REGISTER-SAMPLING-BOUND, for drawn noisy circuits and numbers of samples, all settings alike or not, and it is within 1/100 with 100,000,000 samples or more in the exact shares")
  (with-factors ((drawn (noisy-circuits :max-qubits 3 :lossless t))
                 (number (one-of '(5 100 2000)))
                 (seed (integers 0 1000000)))
    (multiple-value-bind (count circuit) (operations-of drawn)
      (let* ((state (state-of (run-circuit (make-register count) circuit)))
             (samples (samples-after count circuit number seed)))
        (dolist (samples (list samples
                               (add-context samples
                                            (context-of (run-circuit (make-register count :seed seed) circuit)
                                                        (first (all-axes count)) 3000))))
          (let ((register (sampled-register samples :chance 1/1000)))
            (multiple-value-bind (bound chance) (register-sampling-bound register)
              (expect-equal 1/1000 chance)
              (expect (<= (trace-distance state (state-of register)) (+ bound 1d-9))))))
        (when (< count 3)
          (expect (< (trace-distance state (state-of (sampled-register
                                                      (exact-samples count circuit :least (expt 10 8)))))
                     1/100)))))))

(deftest more-samples-make-the-bound-smaller
    (:suite sample-checks
     :claim "The bound for a Bell state and one for |0> and |1> alike go down with the root of the number of samples, and few samples give 1 at most")
  (loop for circuit in '(((:h 0) (:cnot 0 1)) ((:h 0) (:cnot 0 1) (:phase-flip 0 1/2)))
        for bounds = (loop for number in '(1 1000 100000)
                           collect (register-sampling-bound
                                    (sampled-register (samples-after 2 circuit number 5))))
        do (expect (<= 9/10 (first bounds) 1))
           (expect (< 6 (/ (second bounds) (third bounds)) 14))))

(deftest sampled-registers-are-registers
    (:suite sample-checks
     :claim "A sampled register has an exact state and goes on like any other, keeps its sampling bound, and has no error bound of gates, and a register from MAKE-REGISTER has the sampling bound 0 with the chance 0")
  (expect-equal '(0 0) (multiple-value-list (register-sampling-bound (make-register 2))))
  (let* ((samples (samples-after 2 *bell-pair* 2000 3))
         (register (sampled-register samples :seed 17))
         (bound (multiple-value-list (register-sampling-bound register))))
    (expect-equal 1/1000 (second bound))
    (expect-equal 1 (projection-rank (state-support (register-hyperlattice register))))
    (expect-equal 17 (register-seed register))
    (expect-equal 1 (trace-of (state-of register)))
    (expect-equal 0 (register-error-bound register))
    (run-circuit register '((:t 0) (:cnot 0 1) (:depolarize 1 1/10)))
    (measure-qubits register '(0))
    (expect-equal bound (multiple-value-list (register-sampling-bound register)))))

(deftest missing-settings-are-named
    (:suite sample-checks
     :claim "Samples without some settings signal an UNDETERMINED-STATE error, an OPERATION-ERROR with the samples and up to three of the settings")
  (loop for (settings count) in '((((:x :x)) 8) (((:x :x) (:x :y) (:x :z) (:y :x) (:y :y) (:y :z) (:z :x)) 2))
        for samples = (samples-after 2 '() 10 1 :settings settings)
        do (handler-case (progn (sampled-register samples) (expect nil "an error"))
             (undetermined-state (condition)
               (expect (typep condition 'operation-error))
               (expect (eq samples (operation-error-operation condition)))
               (expect (search (format nil "~D of the 9 settings" count) (operation-error-reason condition)))
               (expect (search (format nil "~S" (first (unseen-axes samples)))
                               (operation-error-reason condition)))
               (expect (eq (> count 3) (not (null (search "others" (operation-error-reason condition))))))))))

;;; ------------------------------------------------------------------
;;; The confirmation

(defun clifford-circuits (max-qubits)
  "A generator of lists of a number of qubits and a circuit of gates that take products of Pauli matrices to such."
  (make-generator
   (lambda (prng)
     (let ((count (draw (integers 1 max-qubits) prng)))
       (list count
             (loop repeat (draw (integers 0 12) prng)
                   collect (if (and (> count 1) (zerop (draw (integers 0 2) prng)))
                               (cons (draw (one-of '(:cnot :cz)) prng) (draw-qubits 2 count prng))
                               (list (draw (one-of '(:h :s :sdg :x :z)) prng)
                                     (draw (integers 0 (1- count)) prng)))))))
   "drawn Clifford circuits"))

(deftest known-states-are-confirmed-by-two-settings
    (:suite sample-checks
     :claim "10,000 samples along x and as many along z confirm GHZ states of 2, 3 and 16 qubits to 0.039, leave the register as it was, and are not enough for the state with the other sign")
  (dolist (count '(2 3 16))
    (let* ((samples (samples-after count (chain count) 10000 1 :settings (along count '(:x :z))))
           (register (run-circuit (make-register count :seed 4) (chain count)))
           (state (register-hyperlattice register)))
      (expect-equal '(4873/125000 19/12500) (multiple-value-list (confirm-register register samples)))
      (expect (eq state (register-hyperlattice register)))
      (expect-equal (sample-qubits (run-circuit (make-register count :seed 4) (chain count)) '(0) 100)
                    (sample-qubits register '(0) 100))
      (expect-equal 1 (confirm-register (run-circuit (make-register count) (append (chain count) '((:z 0))))
                                        samples)))))

(deftest confirmations-that-fail-say-why
    (:suite sample-checks
     :claim "A mixed state, a state after T, one whose bit is 1 with a chance of 1/626 only, and settings that don't show enough give NIL and a reason")
  (loop for (circuit settings reason) in '((((:h 0) (:cnot 0 1) (:phase-flip 0 1/100)) ((:x :x) (:z :z)) "mixed")
                                           (((:h 0) (:t 0)) ((:x :z) (:y :z) (:z :z)) "1 of the 2 ")
                                           (((:ry 0 (:half-tangent 1/25))) ((:z :z)) "1 of the 2 ")
                                           (((:h 0) (:cnot 0 1)) ((:z :z)) "1 of the 2 ")
                                           (((:h 0) (:cnot 0 1)) ((:x :y)) "0 of the 2 "))
        do (destructuring-bind (bound why)
               (multiple-value-list
                (confirm-register (run-circuit (make-register 2) circuit)
                                  (samples-after 2 circuit 50 1 :settings settings)
                                  :chance 1/20))
             (expect-equal nil bound)
             (expect (search reason why) why))))

(deftest confirmations-are-within-their-bound
    (:suite sample-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "Along all settings every drawn Clifford circuit is confirmed by its own samples without a failure, and the bound for samples of it with noise, or of another circuit, is not below the trace distance, with the chance 1/1,000,000 to be wrong")
  (with-factors ((known (clifford-circuits 3))
                 (other (clifford-circuits 3))
                 (noise (one-of '(1/100 1/10 1/2)))
                 (number (one-of '(20 400)))
                 (seed (integers 0 1000000)))
    (destructuring-bind (count circuit) known
      (let* ((register (run-circuit (make-register count :order (reverse (all-qubits count))) circuit))
             (state (state-of (run-circuit (make-register count) circuit)))
             (own (nth-value 1 (confirm-register register (samples-after count circuit number seed)
                                                 :chance 1/1000000)))
             (parts (min 1 (* (expt 3 count) (blackfire/samples::%failure-bound
                                              0 number (/ 1/1000000 (expt 3 count)))))))
        (expect (and (rationalp own) (<= own (+ parts 1/1000000))))
        (dolist (true (list* (append circuit (loop for q below count collect (list :depolarize q noise)))
                             (when (= count (first other)) (list (second other)))))
          (expect (<= (trace-distance state (state-of (run-circuit (make-register count) true)))
                      (+ (confirm-register register (samples-after count true number seed)
                                            :chance 1/1000000)
                         1d-9))))))))

(deftest confirmations-are-wrong-as-often-as-they-may-be
    (:suite sample-checks
     :claim "Of 400 confirmations of |0> by samples of |+>, with the chance 1/4 to be wrong, about as many have too small a bound: no more than 1/4 allows, and more than 1/8 does")
  ;; Along z alone the bound is that on the chance of a failure, 1/2, and the distance is the root of it.
  (let ((wrong (loop for seed below 400
                     count (< (nth-value 1 (confirm-register
                                            (make-register 1)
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
    (dolist (circuit '(() ((:h 0) (:cnot 0 1)) ((:h 0) (:cnot 0 1) (:depolarize 0 1/10)) ((:h 0) (:h 1) (:t 0))))
      (let ((state (state-from 2 circuit)))
        (expect (not (minusp (exact-sign (exact-difference (exact-sum 1 (probability state bell))
                                                           (exact-sum (probability state z)
                                                                      (probability state x)))))))))))
