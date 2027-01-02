;;;; tests/likelihood.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the state and the process that make samples likeliest. What is likeliest is checked here in floats, from the matrices of all results, by the same theorem that the library stops by: when the largest eigenvalue
;;; of R - Y x 1 is M, nothing can be likelier by more than the factor exp(N M). The search itself is in whole numbers, so all Lisps have to find the same.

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

(defun left-to-gain (results matrix lost-matrix before)
  "What the logarithm of the likelihood of RESULTS can gain at most by another state or process than the one with MATRIX and LOST-MATRIX. BEFORE is the dimension of the prepared qubits."
  (let* ((size (array-dimension matrix 0))
         (after (/ size before))
         (total (loop for (runs) in results sum runs))
         (shares (loop for (runs own lost) in results collect (/ runs (* total (+ (trace-of-both own matrix) (trace-of-both lost lost-matrix))))))
         (r (combined-tables (loop for (nil own) in results for share in shares collect (cons share own))))
         (lost-r (when lost-matrix
                   (combined-tables (cons (cons 0 lost-matrix) (loop for (nil nil lost) in results for share in shares when lost collect (cons share lost))))))
         (product (times r matrix))
         (left (table before before (lambda (k l)
                                      (+ (loop for i below after sum (aref product (+ (* k after) i) (+ (* l after) i)))
                                         (if lost-matrix (loop for m below before sum (* (aref lost-r k m) (aref lost-matrix m l))) 0)))))
         (y (table before before (lambda (k l) (/ (* before (+ (aref left k l) (conjugate (aref left l k)))) 2)))))
    (flet ((largest (matrix) (reduce #'max (float-eigenvalues matrix))))
      (expect-within (loop for k below before sum (realpart (aref left k k))) 1 :absolute 1d-9)
      (* total (max (largest (table size size (lambda (i j)
                                                (multiple-value-bind (k own) (floor i after)
                                                  (multiple-value-bind (l other) (floor j after)
                                                    (- (aref r i j) (if (= own other) (aref y k l) 0)))))))
                    (if lost-matrix (largest (combined-tables (list (cons 1 lost-r) (cons -1 y)))) 0))))))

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
     :claim "For samples of states and processes, with errors of reading and lost runs, no other state or process can be likelier than the one that is found by more than the factor exp(1/10). That is worked out in floats from the matrix of every result, apart from the library. The search says so, and ends within 2,000 rounds. What it finds has the trace 1, and a process with its lost runs leaves the even mixture before it")
  (loop for (name samples count prepared-p readout) in (likelihood-cases)
        do (multiple-value-bind (matrix lost-matrix rounds done-p)
               (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples (if prepared-p count 0) readout))
             (let* ((matrix (in-floats matrix))
                    (lost-matrix (in-floats lost-matrix))
                    (before (if prepared-p (expt 2 count) 1))
                    (after (/ (array-dimension matrix 0) before))
                    (gain (left-to-gain (all-results samples count prepared-p readout) matrix lost-matrix before)))
               (expect done-p name)
               (expect (< 2 rounds 2000) (format nil "~A: ~D rounds" name rounds))
               (expect (< gain 0.1001d0) (format nil "~A: ~F" name gain))
               (expect (> (reduce #'min (float-eigenvalues matrix)) -1d-9))
               (dotimes (k before)
                 (dotimes (l before)
                   (expect-within (+ (loop for i below after sum (aref matrix (+ (* k after) i) (+ (* l after) i))) (if lost-matrix (aref lost-matrix k l) 0))
                                  (if (= k l) (/ before) 0) :absolute 1d-9)))))))

(deftest the-likelihood-never-falls
    (:suite likelihood-checks
     :claim "Round by round, for 30 rounds, the likelihood of what the search has rises, for each of the samples above and for three axes near z with 9 of 10 runs found along them. There the step of Rehacek and others goes around in a circle: of the chance P of 0 it makes F^2/P, for the share F, over the sum of both")
  (let ((near-z (list (rational-axis 1/20 0) (rational-axis -1/40 1/25) (rational-axis 0 -1/30))))
    (loop for (name samples count prepared-p readout)
            in (cons (list "near z" (make-state-samples (loop for axis in near-z for zero in '(900 890 905) collect (make-sample-context (list axis) (list (cons #*0 zero) (cons #*1 (- 1000 zero)))))) 1 nil nil)
                     (likelihood-cases))
          for counts = (blackfire/samples::%result-counts samples (if prepared-p count 0) readout)
          for results = (all-results samples count prepared-p readout)
          do (loop with before = nil
                   for rounds from 0 to 30
                   do (multiple-value-bind (matrix lost-matrix) (blackfire/samples::%likeliest counts rounds)
                        (let ((own (log-likelihood results (in-floats matrix) (in-floats lost-matrix))))
                          (when before
                            (expect (>= own (- before 1d-7)) (format nil "~A, round ~D: ~F after ~F" name rounds own before)))
                          (setf before own)))))))

(deftest every-lisp-finds-the-same
    (:suite likelihood-checks
     :claim "After 25 rounds for the samples above, and after 5 for counts of a process on two qubits, the sum of all entries of the matrices in units of 2^-48, each times its place, is a number that is written down here")
  (flet ((sum-of (matrix)
           (if matrix
               (loop for k below (array-total-size matrix)
                     for entry = (row-major-aref matrix k)
                     sum (* (1+ k) (+ (realpart entry) (* 3 (imagpart entry)))))
               0)))
    (let ((sums (loop for (samples prepared readout rounds)
                        in (append (loop for (nil samples count prepared-p readout) in (likelihood-cases) collect (list samples (if prepared-p count 0) readout 25))
                                   (list (list (counted-samples 4 (lambda (axes setting result) (declare (ignore axes)) (+ 3 (mod (* 7 (+ result (* 16 setting))) 23)))) 2 nil 5)))
                      collect (multiple-value-bind (matrix lost-matrix) (blackfire/samples::%likeliest (blackfire/samples::%result-counts samples prepared readout) rounds)
                                (+ (sum-of matrix) (* 1000 (sum-of lost-matrix)))))))
      (expect-equal '(1503058253094367 4545397548964582 4401533964737318 393414079822993 10124426373258741 -8206070710155739 29725832544414667) sums))))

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
  ;; Along x, y and V all of 1,000 runs are found as 0, 500 as each, and 950 as 0, so X is 1 and Z is 5/4 9/10 - 3/4.
  (let* ((chance 1/1000)
         (samples (make-state-samples (loop for axis in *some-axes* for mean in '(1 0 9/10) collect (means-context (list axis) nil mean 1000))))
         (found (sampled-quantum-register samples :estimate :likelihood))
         (shown (combined-tables (list (cons 1/2 (along-axis '(0 0 1))) (cons 1/2 (along-axis '(0 0 -1))) (cons 1/2 (along-axis '(1 0 0))) (cons -1/2 (along-axis '(-1 0 0)))
                                       (cons 3/16 (along-axis '(0 0 1))) (cons -3/16 (along-axis '(0 0 -1))))))
         (state (as-floats (state-of found)))
         (rest (combined-tables (list (cons 1 shown) (cons -1 state))))
         (off (* (sqrt 33/8000) (+ 1 (sqrt (* 2 (logarithm-of-share 1 chance)))))))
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
