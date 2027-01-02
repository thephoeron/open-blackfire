;;;; tests/likelihood.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the state and the process that make samples likeliest. What is likeliest is checked here in floats, from the matrices of all results, by the same theorem that the library stops by: when the largest eigenvalue
;;; of R - Y x 1 is M, nothing can be likelier by more than the factor exp(N M). The search itself is in whole numbers, so all Lisps have to find the same. Nothing is likelier than what it returns by more than that, and the library promises it for every sample,
;;; so there are odd counts here as well, and very many runs.

(defsuite likelihood-checks :parent all
  :documentation "Maximum likelihood.")

;;; All results, in floats

(defun along-axis (numbers)
  "(1 + V)/2 for the sum V of X, Y and Z times NUMBERS: the projection on the state along them."
  (destructuring-bind (x y z) numbers
    (table 2 2 (lambda (i j)
                 (coerce (cond ((= 0 i j) (/ (+ 1 z) 2)) ((= 1 i j) (/ (- 1 z) 2)) ((= 0 i) (/ (complex x (- y)) 2)) (t (/ (complex x y) 2)))
                         '(complex double-float))))))

(defun joined (first second)
  "The matrix that does FIRST to the qubits on the left and SECOND to those on the right."
  (let ((size (array-dimension second 0)))
    (table (* size (array-dimension first 0)) (* size (array-dimension first 0))
           (lambda (i j) (* (aref first (floor i size) (floor j size)) (aref second (mod i size) (mod j size)))))))

(defun combined-tables (pairs)
  "The sum of the matrices of PAIRS, conses (NUMBER . MATRIX), each times its number."
  (let ((first (cdr (first pairs))))
    (table (array-dimension first 0) (array-dimension first 1)
           (lambda (i j) (loop for (number . matrix) in pairs sum (* number (aref matrix i j)))))))

(defun projection-along (axes bits)
  "The projection on finding BITS along AXES, or on the state that AXES and BITS prepare when the results stand for halves of Bell pairs."
  (reduce #'joined (loop for axis in axes
                            for bit in bits
                            collect (along-axis (if (zerop bit) (numbers-of axis) (mapcar #'- (numbers-of axis)))))))

(defun reading-chance (parts found true)
  "The chance that detectors with PARTS, as READOUT-MODEL-PARTS returns them, find the bits FOUND, or lose the run for :LOST, when TRUE is there."
  (reduce #'* (loop for (qubits . matrix) in parts
                    collect (flet ((number (bits) (reduce (lambda (a b) (+ a a b)) (loop for qubit in qubits collect (nth qubit bits)))))
                              (let ((column (number true)))
                                (if (eq :lost found)
                                    (if (= (array-dimension matrix 0) (array-dimension matrix 1)) 0 (aref matrix (array-dimension matrix 1) column))
                                    (aref matrix (number found) column)))))))

(defun all-results (samples count prepared-p &optional readout)
  "A list (RUNS MATRIX LOST-MATRIX) for each result in SAMPLES of COUNT qubits: how many runs had it, the matrix whose trace with the density matrix is its chance, and the one for what the process loses, or NIL. The chance is that
of a prepared state when PREPARED-P is true. READOUT is the model of the detectors, or NIL."
  (let ((parts (when readout (readout-model-parts readout)))
        (scale (if prepared-p (expt 2 count) 1)))
    (loop for context in (blackfire/samples::%samples-contexts samples)
          for axes = (context-axes context)
          for behind = (if prepared-p (subseq axes count) axes)
          for lost = (context-lost context)
          append (loop for bits in (if prepared-p (all-bits count) '(()))
                       for before = (if prepared-p (combined-tables (list (cons scale (projection-along (subseq axes 0 count) bits)))) nil)
                       append (flet ((entry (runs after &optional lost-p)
                                       (list runs (if before (joined before after) after) (if (and lost-p before) before nil)))
                                     (read-as (found)
                                       (combined-tables (loop for true in (all-bits count)
                                                              collect (cons (cond (readout (reading-chance parts found true)) ((equal found true) 1) (t 0))
                                                                            (projection-along behind true))))))
                                (append (loop for found in (all-bits count)
                                              for runs = (or (cdr (assoc (append bits found) (context-counts context) :test (lambda (list bits) (equal list (coerce bits 'list))))) 0)
                                              unless (zerop runs) collect (entry runs (read-as found)))
                                        (let ((runs (cond ((listp lost) (or (cdr (assoc bits lost :test (lambda (list bits) (equal list (coerce bits 'list))))) 0))
                                                          ((and readout (/= (array-dimension (cdr (first parts)) 0) (array-dimension (cdr (first parts)) 1))) lost)
                                                          (t 0))))
                                          (unless (zerop runs)
                                            (list (entry runs (read-as :lost) t))))))))))

(defun trace-of-both (first second)
  "The real part of the trace of the product of two matrices, or 0 when one is NIL."
  (if (and first second)
      (realpart (loop for i below (array-dimension first 0)
                      sum (loop for j below (array-dimension first 0) sum (* (aref first i j) (aref second j i)))))
      0d0))

(defun in-floats (matrix)
  "MATRIX of integers in units of 2^-48 as one of floats, or NIL."
  (when matrix
    (table (array-dimension matrix 0) (array-dimension matrix 1)
           (lambda (i j) (/ (coerce (aref matrix i j) '(complex double-float)) (expt 2d0 48))))))

(defun log-likelihood (results matrix lost-matrix)
  "The logarithm of the likelihood of RESULTS, as ALL-RESULTS returns them."
  (loop for (runs own lost) in results
        sum (* runs (log (max 1d-300 (+ (trace-of-both own matrix) (trace-of-both lost lost-matrix)))))))

(defun solution-in-floats (matrix vector)
  "The vector X for which MATRIX times X is VECTOR, by elimination with the largest pivot."
  (let* ((size (length vector))
         (rows (loop for i below size collect (coerce (append (loop for j below size collect (aref matrix i j)) (list (aref vector i))) 'vector)))
         (done '()))
    (dotimes (k size)
      (let ((pivot (reduce (lambda (a b) (if (> (abs (aref a k)) (abs (aref b k))) a b)) rows)))
        (setf rows (loop for row in rows
                         unless (eq row pivot)
                           collect (map 'vector (lambda (x y) (- x (* y (/ (aref row k) (aref pivot k))))) row pivot)))
        (push pivot done)))
    (let ((solution (make-array size :initial-element 0)))
      (loop for row in done
            for k downfrom (1- size)
            do (setf (aref solution k) (/ (- (aref row size) (loop for j from (1+ k) below size sum (* (aref row j) (aref solution j)))) (aref row k))))
      solution)))

(defun left-to-gain (results matrix lost-matrix before)
  "What the logarithm of the likelihood of RESULTS can gain at most by another state or process than the one with MATRIX and LOST-MATRIX. BEFORE is the dimension of the prepared qubits."
  (let* ((size (array-dimension matrix 0))
         (after (/ size before))
         (total (loop for (runs) in results sum runs))
         (shares (loop for (runs own lost) in results collect (/ runs (* total (+ (trace-of-both own matrix) (trace-of-both lost lost-matrix))))))
         (r (combined-tables (loop for (nil own) in results for share in shares collect (cons share own))))
         (lost-r (when lost-matrix
                   (combined-tables (cons (cons 0 lost-matrix) (loop for (nil nil lost) in results for share in shares when lost collect (cons share lost))))))
         ;; Any matrix Y before the process will do for which R is at most Y x 1. This one is as near to R as can be where the process C is, C (R - Y x 1) C leaving nothing before it. What is missing for the condition is added.
         (numbers (flet ((left (r lost-r)
                           (let ((product (times matrix (times r matrix)))
                                 (lost (if lost-matrix (times lost-matrix (times lost-r lost-matrix)) nil)))
                             (coerce (loop for k below before
                                           append (loop for l below before
                                                        collect (+ (loop for i below after sum (aref product (+ (* k after) i) (+ (* l after) i)))
                                                                   (if lost (aref lost k l) 0))))
                                     'vector))))
                    (let ((columns (loop for m below before
                                         append (loop for n below before
                                                      collect (let ((unit (table before before (lambda (k l) (if (and (= k m) (= l n)) 1d0 0d0)))))
                                                                (left (joined unit (table after after (lambda (i j) (if (= i j) 1d0 0d0)))) unit))))))
                      (solution-in-floats (table (* before before) (* before before) (lambda (i j) (aref (nth j columns) i)))
                                          (left r lost-r)))))
         (y (table before before (lambda (k l) (/ (+ (aref numbers (+ (* k before) l)) (conjugate (aref numbers (+ (* l before) k)))) 2)))))
    (flet ((largest (matrix) (reduce #'max (float-eigenvalues matrix))))
      (expect-within (+ (trace-of-both r matrix) (trace-of-both lost-r lost-matrix)) 1 :absolute 1d-9)
      (* total (+ (/ (loop for k below before sum (realpart (aref y k k))) before)
                  -1
                  (max (largest (combined-tables (list (cons 1 r) (cons -1 (joined y (table after after (lambda (i j) (if (= i j) 1d0 0d0))))))))
                       (if lost-matrix (largest (combined-tables (list (cons 1 lost-r) (cons -1 y)))) -1d9)))))))

(defparameter *six-states* '((:x . 0) (:x . 1) (:y . 0) (:y . 1) (:z . 0) (:z . 1))
  "The states along x, y and z.")

(defun likelihood-cases ()
  "Lists (NAME SAMPLES COUNT PREPARED-P READOUT) of samples that are drawn from fixed seeds."
  (let* ((xyz '(:x :y :z))
         (blurred (on-each 1 (detector 1/50 1/10)))
         (lossy (on-each 1 (detector 1/50 1/20 0 1/5)))
         (lossy-pair (on-each 2 (detector 1/50 1/20 0 1/5)))
         (filtered (list '(:h 0) (list *filter* 0)))
         (bell '((:h 0) (:cnot 0 1) (:depolarize 1 1/20))))
    (list (list "a state of one qubit" (grid-samples '() (list *some-axes*) '((:h 0) (:t 0)) 300 :seed 2027010201) 1 nil nil)
          (list "two qubits, one detector in two that errs" (grid-samples '() (list xyz xyz) bell 200 :after blurred :seed 2027010202) 2 nil (sampled-readout (readings 2 500 blurred)))
          (list "two qubits behind detectors that lose 1" (grid-samples '() (list xyz *some-axes*) bell 200 :after lossy-pair :lost-p t :seed 2027010203) 2 nil (sampled-readout (readings 2 500 lossy-pair t)))
          (list "a gate" (grid-samples (list *six-states*) (list xyz) '((:h 0) (:depolarize 0 1/20)) 100 :seed 2027010204) 1 t nil)
          (list "a process that loses runs, from four states" (grid-samples (list *four-states*) (list *some-axes*) filtered 200 :lost-p t :seed 2027010205) 1 t nil)
          (list "the same behind a detector that loses 1" (grid-samples (list *six-states*) (list xyz) filtered 200 :after lossy :lost-p t :seed 2027010206) 1 t (sampled-readout (readings 1 500 lossy t))))))

;;; ------------------------------------------------------------------
;;; The search

(deftest what-is-found-is-likeliest
    (:suite likelihood-checks
     :claim "For samples of states and processes, with errors of reading and lost runs, no other state or process can be likelier than the one that the search finds by more than the factor exp(1/20). That is worked out in floats from the matrix of every result, apart from the library. The search says so, and ends within 50 rounds. What it finds has the trace 1, and a process with its lost runs leaves the even mixture before it")
  (loop for (name samples count prepared-p readout) in (likelihood-cases)
        do (multiple-value-bind (matrix lost-matrix rounds done-p)
               (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples (if prepared-p count 0) readout))
             (let* ((matrix (in-floats matrix))
                    (lost-matrix (in-floats lost-matrix))
                    (before (if prepared-p (expt 2 count) 1))
                    (after (/ (array-dimension matrix 0) before))
                    (gain (left-to-gain (all-results samples count prepared-p readout) matrix lost-matrix before)))
               (expect done-p name)
               (expect (< 2 rounds 50) (format nil "~A: ~D rounds" name rounds))
               (expect (< gain 0.0501d0) (format nil "~A: ~F" name gain))
               (expect (> (reduce #'min (float-eigenvalues matrix)) -1d-9))
               (dotimes (k before)
                 (dotimes (l before)
                   (expect-within (+ (loop for i below after sum (aref matrix (+ (* k after) i) (+ (* l after) i))) (if lost-matrix (aref lost-matrix k l) 0))
                                  (if (= k l) (/ before) 0) :absolute 1d-9)))))))

(defun odd-samples (states axes prng lost-p digits)
  "Samples of one qubit that no state or process explains: how often each result was found is drawn from PRNG, from among 0, 1 and numbers of up to DIGITS digits. STATES are those that were prepared, conses (AXIS . BIT), or () for samples of a state. Lost runs are
counted when LOST-P is true."
  (flet ((number () (if (zerop (draw (integers 0 2) prng)) (draw (integers 0 1) prng) (draw (integers 0 (expt 10 (draw (integers 1 digits) prng))) prng))))
    (make-state-samples
     (loop for (before . bit) in (or states '(nil))
           append (loop for after in axes
                        for found = (loop for own below 2
                                          for count = (if (zerop own) (1+ (number)) (number))
                                          unless (zerop count) collect (cons (coerce (if states (list bit own) (list own)) 'simple-bit-vector) count))
                        collect (cond (lost-p (make-process-context (list before) (list after) found :lost (list (cons (coerce (list bit) 'simple-bit-vector) (number)))))
                                      (states (make-sample-context (list before after) found))
                                      (t (make-sample-context (list after) found))))))))

(deftest the-search-gets-there-for-any-counts
    (:suite likelihood-checks
     :claim "For 90 samples with drawn numbers between 0 and 10^15, of states and of processes, with lost runs and without, which mostly no state or process explains, the search ends within 100 rounds with what is proved to be likeliest. For those with fewer than a million runs the theorem says so in floats too. It does for three axes near z with 9 of 10 runs found along them, where the steps of Rehacek and others go around in a circle")
  (let* ((prng (make-prng 2027010207))
         (near-z (make-state-samples (loop for axis in (list (rational-axis 1/20 0) (rational-axis -1/40 1/25) (rational-axis 0 -1/30))
                                           for zero in '(900 890 905)
                                           collect (make-sample-context (list axis) (list (cons #*0 zero) (cons #*1 (- 1000 zero))))))))
    (loop for (samples prepared) in (cons (list near-z 0)
                                          (loop for number below 90
                                                for states = (nth (mod number 3) (list '() *six-states* *four-states*))
                                                collect (list (odd-samples states (if (zerop (mod number 2)) *some-axes* '(:x :y :z)) prng (and states (zerop (mod (floor number 3) 2))) (if (zerop (mod (floor number 6) 2)) 4 15))
                                                              (if states 1 0))))
          for counts = (blackfire/samples::%result-counts samples prepared)
          do (multiple-value-bind (matrix lost-matrix rounds done-p) (blackfire/samples::%likeliest counts)
               (expect done-p)
               (expect (< rounds 100) (format nil "~D rounds" rounds))
               (when (< (blackfire/samples::%counts-total counts) 1000000)
                 (let ((gain (left-to-gain (all-results samples 1 (= 1 prepared)) (in-floats matrix) (in-floats lost-matrix) (expt 2 prepared))))
                   (expect (< gain 0.0501d0) (format nil "~F" gain))))))))

(defun shaken-samples (samples prng)
  "SAMPLES with each count moved by up to twice its root, as chance does, by numbers from PRNG."
  (make-state-samples
   (loop for context in (blackfire/samples::%samples-contexts samples)
         collect (make-sample-context (context-axes context)
                                      (loop for (bits . count) in (context-counts context)
                                            collect (cons bits (max 1 (+ count (round (* (isqrt count) (draw (integers -200 200) prng)) 100)))))))))

(deftest many-runs-make-the-likeliest-no-worse
    (:suite likelihood-checks
     :claim "For 10 processes and 10 states of two qubits, along x, y and (3/5 0 4/5), from four states, with 10^4, 10^6 and 10^8 runs each: what is found as likeliest is at least as likely as the true one and as the nearest, but for the factor exp(1/10), and on average no farther from the true one than the nearest by more than a tenth")
  (let ((prng (make-prng 2027010208)))
    (dolist (number '(10000 1000000 100000000))
      (dolist (prepared '(1 0))
        (let ((likeliest 0)
              (nearest 0))
          (dotimes (k 10)
            (let* ((quantum-circuit (append (if (zerop prepared) '((:h 0) (:cnot 0 1)) '())
                                            (list (list :ry 0 (list :half-tangent (/ (draw (integers -9 9) prng) 10))) '(:t 0) (list :phase-flip 0 (/ (draw (integers 0 4) prng) 50)))))
                   (samples (shaken-samples (if (= 1 prepared)
                                                (grid-samples (list *four-states*) (list *some-axes*) quantum-circuit number)
                                                (grid-samples '() (list *some-axes* '(:x :y :z)) quantum-circuit number))
                                            prng))
                   (results (all-results samples (if (= 1 prepared) 1 2) (= 1 prepared)))
                   (true (if (= 1 prepared)
                             (choi-floats (process-of quantum-circuit 1))
                             (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit)))))
                   (near (if (= 1 prepared)
                             (choi-floats (sampled-quantum-process samples))
                             (as-floats (state-of (sampled-quantum-register samples :estimate :nearest)))))
                   (found (in-floats (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples prepared)))))
              (dolist (other (list true near))
                (let ((gain (- (log-likelihood results other nil) (log-likelihood results found nil))))
                  ;; The sum itself is known to about its last digits.
                  (expect (< gain (+ 1/10 (* number 1d-12))) (format nil "~D runs: ~F" number gain))))
              (incf likeliest (trace-distance true found))
              (incf nearest (trace-distance true near))))
          (expect (< likeliest (* 11/10 nearest)) (format nil "~D runs: ~F and ~F" number (/ likeliest 10) (/ nearest 10))))))))

(deftest rounding-keeps-the-likelihood
    (:suite likelihood-checks
     :claim "The process that is returned has shorter numbers than the one that the search finds, of fewer than 40 binary digits, and its samples are less likely by the factor exp(1/20) at most. So no other process is likelier by more than exp(1/10). For 24 gates with little noise, 40, 400 or 4,000 runs of each prepared state, some of them with lost runs. The same holds for 5 states of two qubits with 10^11 runs along each setting, where the 20 digits that are enough for fewer runs aren't")
  (loop for seed from 1 to 24
        for lost-p = (zerop (mod seed 2))
        for operations = (append (list (list :ry 0 (list :half-tangent (/ seed 25))) '(:t 0) (list :phase-flip 0 (/ (mod seed 4) 100))) (when lost-p (list (list *filter* 0))))
        for samples = (grid-samples (list (if (zerop (mod seed 3)) *four-states* *six-states*)) (list *some-axes*) operations (nth (mod seed 3) '(40 400 4000)) :lost-p lost-p :seed (+ 2027010209000 (* 100 seed)))
        for results = (all-results samples 1 t)
        do (multiple-value-bind (matrix lost-matrix) (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples 1))
             (let* ((choi (quantum-process-choi-matrix (sampled-quantum-process samples :estimate :likelihood)))
                    (found (as-floats choi))
                    (lost (when lost-matrix
                            (table 2 2 (lambda (k l) (- (if (= k l) 1/2 0) (aref found (* 2 k) (* 2 l)) (aref found (1+ (* 2 k)) (1+ (* 2 l)))))))))
               (expect (< (- (log-likelihood results (in-floats matrix) (in-floats lost-matrix)) (log-likelihood results found lost)) 0.0501d0))
               (expect (loop for k below 16 always (< (denominator (realpart (row-major-aref choi k))) (expt 2 78)))))))
  (dotimes (k 5)
    (let* ((samples (shaken-samples (grid-samples '() (list *some-axes* '(:x :y :z))
                                                  (list '(:h 0) '(:cnot 0 1) (list :ry 0 (list :half-tangent (/ (1+ k) 11))) '(:t 1) (list :phase-flip 0 (/ k 500)))
                                                  100000000000)
                                    (make-prng (+ 2027010211 k))))
           (results (all-results samples 2 nil)))
      (expect (< (- (log-likelihood results (in-floats (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples 0))) nil)
                    (log-likelihood results (as-floats (state-of (sampled-quantum-register samples :estimate :likelihood))) nil))
                 ;; The sum itself is known to about its last digits.
                 0.07d0)))))

(deftest what-is-not-proved-is-not-returned
    (:suite likelihood-checks
     :claim "When the search has too few rounds to get there, that is an operation-error, and no estimate. With enough it isn't")
  (let ((samples (second (first (likelihood-cases)))))
    (expect-signals operation-error (blackfire/samples::%proved-likeliest samples 0 nil 3))
    (expect (blackfire/samples::%proved-likeliest samples 0 nil))
    (expect (not (nth-value 3 (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples 0) 3))))))

(deftest every-lisp-finds-the-same
    (:suite likelihood-checks
     :claim "For the samples above, and after 5 rounds for counts of a process on two qubits, the sum of all entries of the matrices in units of 2^-48, each times its place, is a number that is written down here")
  (flet ((sum-of (matrix)
           (if matrix
               (loop for k below (array-total-size matrix)
                     for entry = (row-major-aref matrix k)
                     sum (* (1+ k) (+ (realpart entry) (* 3 (imagpart entry)))))
               0)))
    (let ((sums (loop for (samples prepared readout rounds)
                        in (append (loop for (nil samples count prepared-p readout) in (likelihood-cases) collect (list samples (if prepared-p count 0) readout 100))
                                   (list (list (counted-samples 4 (lambda (axes setting result) (declare (ignore axes)) (+ 3 (mod (* 7 (+ result (* 16 setting))) 23)))) 2 nil 5)))
                      collect (multiple-value-bind (matrix lost-matrix) (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples prepared readout) rounds)
                                (+ (sum-of matrix) (* 1000 (sum-of lost-matrix)))))))
      (expect-equal '(1506342071193833 4548448967462553 4418413127834758 391105498871500 9658214871544429 -8027800346086458 31356202357063391) sums))))

;;; ------------------------------------------------------------------
;;; What the library makes of it

(deftest likeliest-states-and-processes-are-the-true-ones
    (:suite likelihood-checks
     :claim "From shares that are nearly the probabilities the likeliest state and the likeliest process are within 1/1000 of the true ones: two qubits, groups that are apart, other axes, four prepared states, errors of reading and lost runs among them. Processes that lose no run keep the trace exactly")
  (let* ((number 1000000)
         (xyz '(:x :y :z))
         (bell '((:h 0) (:cnot 0 1) (:depolarize 0 1/50)))
         (blurred (on-each 2 (detector 1/50 1/10)))
         (lossy (on-each 1 (detector 1/50 1/20 0 1/5)))
         (filtered (list '(:h 0) (list *filter* 0))))
    (flet ((state-near (quantum-circuit samples &rest options)
             (let ((count (if (eq quantum-circuit bell) 2 1)))
               (expect (< (trace-distance (as-floats (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
                                          (as-floats (state-of (apply #'sampled-quantum-register samples :estimate :likelihood options))))
                          1/1000))))
           (process-near (operations samples &rest options)
             (let ((found (apply #'sampled-quantum-process samples :estimate :likelihood options)))
               (expect (typep found 'quantum-process))
               (expect (< (worst-event (choi-floats (process-of operations 1)) (choi-floats found)) 1/1000) (format nil "~S" operations))
               found)))
      (state-near bell (grid-samples '() (list xyz *some-axes*) bell number))
      (state-near bell (grid-samples '() (list xyz xyz) bell number :after blurred) :readout (sampled-readout (readings 2 number blurred)))
      (let ((pair (grid-samples '() (list xyz xyz) '((:h 0) (:t 0) (:x 1) (:depolarize 1 1/10)) number)))
        (dolist (groups '(((0) (1)) ((1 0))))
          (expect (< (trace-distance (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:t 0) (:x 1) (:depolarize 1 1/10)))))
                                     (as-floats (ordered-state-of (sampled-quantum-register pair :groups groups :apart t :estimate :likelihood))))
                     1/1000))))
      (expect (keeps-the-trace-p (noise-map-matrix (process-near '((:h 0) (:damp 0 9/25)) (grid-samples (list *six-states*) (list xyz) '((:h 0) (:damp 0 9/25)) number)))))
      (process-near filtered (grid-samples (list *four-states*) (list *some-axes*) filtered number :lost-p t))
      (process-near filtered (grid-samples (list *six-states*) (list xyz) filtered number :lost-p t :after lossy) :readout (sampled-readout (readings 1 number lossy t)))
      ;; Runs are counted, and none is lost.
      (expect (keeps-the-trace-p (noise-map-matrix (process-near '((:h 0) (:damp 0 9/25)) (grid-samples (list *six-states*) (list xyz) '((:h 0) (:damp 0 9/25)) number :lost-p t))))))))

(defun ordered-state-of (quantum-register)
  "The density matrix of QUANTUM-REGISTER with its qubits in increasing order."
  (blackfire/samples::%density-by-qubits quantum-register 8))

(deftest groups-have-their-likeliest-states
    (:suite likelihood-checks
     :claim "The likeliest state of a group is that of its own samples: with both qubits in one group it is the same as without groups, exactly, and not the nearest one. For two qubits that are apart, each read with errors of its own, the product of the likeliest states is within 1/1000 of the true state, from shares that are nearly the probabilities")
  (let ((drawn (samples-after 2 '((:h 0) (:cnot 0 1) (:depolarize 1 1/10)) 200 20270102)))
    (flet ((state (&rest options) (ordered-state-of (apply #'sampled-quantum-register drawn options))))
      (let ((grouped (state :groups '((0 1)) :apart t :estimate :likelihood)))
        (expect (equalp grouped (state :estimate :likelihood)))
        (expect (> (trace-distance (as-floats grouped) (as-floats (state :estimate :nearest))) 1/1000)))))
  (let* ((number 1000000)
         (quantum-circuit '((:h 0) (:t 0) (:depolarize 0 1/10) (:ry 1 (:half-tangent 1/3))))
         (after (append (on-each 2 (detector 1/50 1/10)) '((:bit-flip 1 1/20))))
         (samples (grid-samples '() '((:x :y :z) (:x :y :z)) quantum-circuit number :after after)))
    (expect (< (trace-distance (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit)))
                               (as-floats (ordered-state-of (sampled-quantum-register samples :groups '((1) (0)) :apart t :estimate :likelihood :readout (sampled-readout (readings 2 number after))))))
               1/1000))))

(deftest the-likeliest-is-nearer-to-the-truth
    (:suite likelihood-checks
     :claim "For 40 H gates with little noise and 300 drawn runs of each prepared state the likeliest process is nearer to the true one on average than the nearest process, by a fifth at least. For 40 Bell pairs with little noise and 500 runs along each setting the likeliest state is nearer than the nearest one, by a tenth at least. These seeds are never exchanged for others")
  (flet ((compare (ratio pairs)
           (let ((likeliest (reduce #'+ pairs :key #'first))
                 (nearest (reduce #'+ pairs :key #'second)))
             (expect (< (* ratio likeliest) nearest) (format nil "~F and ~F" (/ likeliest (length pairs)) (/ nearest (length pairs)))))))
    (compare 5/4
             (loop for seed from 1 to 40
                   for operations = (list '(:h 0) (list :phase-flip 0 (/ (mod seed 4) 500)))
                   for true = (choi-floats (process-of operations 1))
                   for samples = (drawn-noise-samples 1 operations 300 (+ 2027010300000 (* 1000 seed)))
                   collect (loop for estimate in '(:likelihood :nearest)
                                 collect (trace-distance true (choi-floats (sampled-quantum-process samples :estimate estimate))))))
    (compare 10/9
             (loop for seed from 1 to 40
                   for quantum-circuit = (list '(:h 0) '(:cnot 0 1) (list :depolarize 0 (/ (mod seed 4) 500)))
                   for true = (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit)))
                   for samples = (samples-after 2 quantum-circuit 500 (+ 2027010400000 (* 1000 seed)))
                   collect (loop for estimate in '(:likelihood :nearest)
                                 collect (trace-distance true (as-floats (state-of (sampled-quantum-register samples :estimate estimate)))))))))

(deftest bounds-of-the-likeliest-are-those-of-the-proofs
    (:suite likelihood-checks
     :claim "For counts that no state and no process fits, the bounds of the likeliest ones are those of docs/tomography.md for what was found, worked out in floats apart from the library: for a state by the distance and the largest eigenvalue of what the samples show less it, and for a process by half of its distance from the table and half of what chance allows this. So they count that it isn't the nearest one. The digits change a process by less than a hundredth of its bound")
  ;; Along x, y and V all of 200 runs are found as 0, 100 as each, and 190 as 0, so X is 1 and Z is 5/4 9/10 - 3/4.
  (let* ((chance 1/1000)
         (samples (make-state-samples (loop for axis in *some-axes* for mean in '(1 0 9/10) collect (means-context (list axis) nil mean 200))))
         (found (sampled-quantum-register samples :estimate :likelihood))
         (shown (combined-tables (list (cons 1/2 (along-axis '(0 0 1))) (cons 1/2 (along-axis '(0 0 -1))) (cons 1/2 (along-axis '(1 0 0))) (cons -1/2 (along-axis '(-1 0 0)))
                                       (cons 3/16 (along-axis '(0 0 1))) (cons -3/16 (along-axis '(0 0 -1))))))
         (state (as-floats (state-of found)))
         (rest (combined-tables (list (cons 1 shown) (cons -1 state))))
         (off (* (sqrt 33/1600) (+ 1 (sqrt (* 2 (logarithm-of-share 1 chance)))))))
    ;; |S - R|^2 is at most E^2 - |L - S|^2 and twice the largest eigenvalue of L - S less tr((L - S) S), and the distance is |S - R| over the root of 2.
    (let ((by-hand (sqrt (/ (+ (/ (* off off) 2) (- (trace-of-both rest rest)) (* 2 (- (reduce #'max (float-eigenvalues rest)) (trace-of-both rest state)))) 2))))
      (expect (by-little-above-p (quantum-register-sampling-bound found) by-hand) (format nil "~F, by hand ~F" (exact-float (quantum-register-sampling-bound found)) by-hand))
      (expect (> by-hand (+ 1/1000 (quantum-register-sampling-bound (sampled-quantum-register samples :estimate :nearest)))))))
  ;; A process of which 950 of 1,000 runs are found right along the axis of preparing, and along the others 550 as 0, which no process does.
  (let* ((samples (make-state-samples (loop for (before after) in (all-axes 2)
                                            append (loop for bit below 2
                                                         collect (means-context (list before after) bit
                                                                                (cond ((not (eq before after)) 1/10) ((= bit (if (eq :y before) 1 0)) 9/10) (t -9/10))
                                                                                1000)))))
         (found (sampled-quantum-process samples :estimate :likelihood))
         (matrix (as-floats (quantum-process-pauli-matrix found)))
         ;; A mean that is the same for both states of an axis belongs to the product 1 before: 2/3 of 1/10.
         (way (sqrt (loop for a below 4
                          sum (loop for b below 4
                                    sum (expt (- (realpart (aref matrix a b)) (cond ((= 0 a b) 1) ((= 0 a) 0) ((= 0 b) (* 2/3 1/10)) ((= a b) 9/10) (t 0))) 2)))))
         (off (* (sqrt (* 10 1/2000)) (+ 1 (sqrt (* 2 (logarithm-of-share 1 1/1000)))))))
    (expect (> way 1/20))
    (expect (by-little-above-p (noise-map-bound found) (/ (+ way off) 2)) (format nil "~F, by hand ~F" (exact-float (noise-map-bound found)) (/ (+ way off) 2)))
    (expect (< (worst-event (choi-floats found) (choi-floats (sampled-quantum-process samples :estimate :likelihood :digits 30))) (/ (exact-float (noise-map-bound found)) 100)))))

(deftest the-second-bound-goes-by-what-was-found
    (:suite likelihood-checks
     :claim "For counts along x, y and z that agree with what was prepared in 995, 985 and 995 of 1,000 runs, the smaller bound of the likeliest process is the second one of docs/tomography.md for the process that was found, by a Bell state and what both it and the samples miss of that. That of the nearest process is another one")
  ;; The state of Bell pairs that they show has the parts 0.9875, twice 0.0075, and -0.0025, which no process has.
  (let ((samples (make-state-samples (loop for (before after) in (all-axes 2)
                                           append (loop for bit below 2
                                                        collect (means-context (list before after) bit
                                                                               (cond ((not (eq before after)) 0)
                                                                                     (t (* (if (eq :y before) 97/100 99/100) (if (= bit (if (eq :y before) 1 0)) 1 -1))))
                                                                               1000)))))
        (threshold (sqrt (/ (* 8 (logarithm-of-share 4 1/2000)) (* 3 2000)))))
    (flet ((bounds (estimate)
             (let ((found (sampled-quantum-process samples :estimate estimate :faithful t :digits 30)))
               (values (noise-map-bound found) (+ threshold (- 1 79/80) (- 1 (exact-float (fidelity found '(:id 0)))))))))
      (multiple-value-bind (bound by-hand) (bounds :likelihood)
        (expect (by-little-above-p bound by-hand) (format nil "~F, by hand ~F" (exact-float bound) by-hand))
        (expect (> (abs (- bound (bounds :nearest))) 1/50000) (format nil "~F and ~F" (exact-float bound) (exact-float (bounds :nearest))))))))

(deftest the-likeliest-state-has-the-best-bound-there-is
    (:suite likelihood-checks
     :claim "For 500,000 drawn runs along each setting of a Bell pair with one qubit depolarized by 1/50, the bound of the likeliest state is that of the state with the smallest bound and its trace distance from there. That holds for every state, and here it is smaller than what the eigenvalues of the likeliest state itself give. This seed is never exchanged for another")
  (let* ((quantum-circuit '((:h 0) (:cnot 0 1) (:depolarize 0 1/50)))
         (samples (samples-after 2 quantum-circuit 500000 2027010210))
         (found (sampled-quantum-register samples :estimate :likelihood))
         (best (sampled-quantum-register samples))
         (way (trace-distance (as-floats (state-of found)) (as-floats (state-of best))))
         (by-hand (+ (exact-float (quantum-register-sampling-bound best)) way)))
    (expect (> way 1/10000))
    (expect (by-little-above-p (quantum-register-sampling-bound found) by-hand) (format nil "~F, by hand ~F" (exact-float (quantum-register-sampling-bound found)) by-hand))
    (expect (< (trace-distance (as-floats (state-of found)) (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit)))) by-hand))))

(deftest lost-runs-are-in-the-bound-of-the-likeliest
    (:suite likelihood-checks
     :claim "For counts that a process shows exactly, one that loses 1 of 5 or 9 of 10 runs, the likeliest process is that one, and its bound is half of what chance allows the table and half of what it allows to how often a run gets through, by the formulas in docs/tomography.md, to 1/5000. The second part is 10 times as large at least")
  (loop for (runs wrong lost) in '((1000 1/10 1/5) (2000 1/20 9/10))
        for found = (sampled-quantum-process (lossy-idle-samples runs wrong lost) :estimate :likelihood :digits 30)
        ;; The spread is that of BOUNDS-WITH-LOST-RUNS-ARE-THOSE-OF-THE-PROOFS.
        for off = (* (sqrt (* (/ (* 2d0 runs)) (+ 9 1 1/4 1/36))) (+ 1 (sqrt (* 2 (logarithm-of-share 2 1/1000)))))
        for through = (hoeffding 1 (* 18 runs) 1/2000)
        do (expect-within (nth-value 1 (fidelity found '(:id 0))) (- 1 lost) :absolute 1/10000)
           (expect (< 1/500 (/ through 2)))
           (expect-within (exact-float (noise-map-bound found)) (/ (+ off through) 2) :absolute 1/5000)))

(deftest what-the-likelihood-refuses
    (:suite likelihood-checks
     :claim "The likelihood takes states of 4 qubits and processes of 2, and refuses larger ones, samples of an empty quantum circuit, groups that aren't known to be apart, missing settings and other names of an estimate. SAMPLED-NOISE doesn't take the option")
  (flet ((even (count) (counted-samples count (constantly 1))))
    (expect (< (quantum-register-sampling-bound (sampled-quantum-register (even 1) :estimate :likelihood)) 2))
    (let ((samples (even 2)))
      (dolist (call (list (lambda () (sampled-quantum-process samples :estimate :likelihood :empty samples))
                          (lambda () (sampled-quantum-process samples :estimate :smallest-bound))
                          (lambda () (sampled-quantum-process samples :estimate :likeliest))
                          (lambda () (sampled-quantum-register samples :estimate :likeliest))
                          (lambda () (sampled-quantum-register samples :estimate :likelihood :groups '((0) (1))))
                          (lambda () (sampled-noise samples :estimate :likelihood))
                          (lambda () (blackfire/samples::%result-counts (counted-samples 5 (constantly 1)) 0))
                          (lambda () (sampled-quantum-process (counted-samples 6 (constantly 1)) :estimate :likelihood))))
        (expect-signals operation-error (funcall call))))
    (expect (blackfire/samples::%result-counts (even 4) 0))
    (expect (blackfire/samples::%result-counts (even 4) 2))
    (expect-signals undetermined-state (sampled-quantum-register (grid-samples '() '((:x :y)) '() 100) :estimate :likelihood))
    (expect-signals undetermined-state (sampled-quantum-process (noise-samples 1 '() :settings (rest (all-axes 2))) :estimate :likelihood))))
