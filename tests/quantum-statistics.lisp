;;;; tests/quantum-statistics.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Whether what a virtual quantum system finds follows the statistics of quantum mechanics while a program runs. docs/quantum-statistics.md explains the questions, the
;;; proofs, and what an answer means. A pass says how large a fault can still be there, and never that there is none.
;;;
;;; This file has the reference, the six questions and the tests of right systems. tests/wrong-systems.lisp has systems that are wrong on purpose, which the same
;;; questions have to refuse.
;;;
;;; THE RULE FOR SEEDS. Every seed here was written down before anyone had looked at what it gives, and none is ever exchanged for another to make a test pass. So one
;;; commit gives one result, the same on each Lisp. When a test fails, run it again with fresh seeds, by tests/tools/quantum-statistics.lisp, and explain the
;;; failure in the pull request.
;;;
;;; A RECORD is what a question is asked about: a list of lists (STEP AXES COUNTS), for runs that end after STEP operations of a program, where each qubit is measured along
;;; its one of AXES. COUNTS is a vector with a place for each list of bits, that of qubit 0 the highest. An axis is :X, :Y, :Z, or a list of three rationals whose squares add up to 1.
;;; The questions see the record alone, so it can come from any source.

(defsuite statistics-checks :parent all
  :documentation "Whether the counts of programs follow quantum mechanics, step by step.")

(defparameter +false-alarm+ 1/1000000
  "The chance, at most, that any of the questions in this suite and in that of the photonic back end refuses a system that is right, if all seeds were drawn anew.")

(defparameter +most-verdicts+ 50
  "As many verdicts on right systems as one run of the suites asks for, or more: 11 and 22 for programs, 2 for a Bell pair, 4 for waiting ones, 3 in time, 1 for a state that is handed over, and 4 for the photonic back end.
Each has the same share of +FALSE-ALARM+.")

(defun refused-p (doubt &optional (spent 0))
  "True when the DOUBT of one verdict is so small that the system is refused. SPENT is what the verdict has used of its share already, such as the chance that a bound is wrong which the doubt rests on."
  (<= doubt (- (/ +false-alarm+ +most-verdicts+) spent)))

(defun small-exponential (x)
  "The exponential of X as a double-float, or 0 when it is too small for one. Some Lisps signal an error there, and that of a rational would be a single-float."
  (if (< x -600) 0d0 (exp (float x 1d0))))

;;; ------------------------------------------------------------------
;;; The reference: whole matrices of double-floats with the gates of the textbooks, and projections along the axes. Nothing in it calls the library.

(defparameter *pauli-matrices*
  '(:1 #2A((1 0) (0 1)) :x #2A((0 1) (1 0)) :y #2A((0 #C(0 -1)) (#C(0 1) 0)) :z #2A((1 0) (0 -1)))
  "1 and the three matrices of Pauli, by their names.")

(defun axis-matrix (axis)
  "The matrix with the values 1 and -1 along AXIS, or 1 for NIL."
  (cond ((null axis) (getf *pauli-matrices* :1))
        ((keywordp axis) (getf *pauli-matrices* axis))
        (t (table 2 2 (lambda (i j)
                        (loop for number in axis
                              for name in '(:x :y :z) sum (* number (aref (getf *pauli-matrices* name) i j))))))))

(defun textbook-gate (name &optional angle)
  "The matrix of the gate NAME in a textbook, for ANGLE as (:HALF-TANGENT T)."
  (let ((root (sqrt 0.5d0)))
    (flet ((turn (axis)
             ;; cos - i sin times the matrix of the axis
             (let* ((cosine (/ (sqrt (+ 1d0 (expt (second angle) 2)))))
                    (sine (* (second angle) cosine))
                    (matrix (getf *pauli-matrices* axis)))
               (table 2 2 (lambda (i j) (- (if (= i j) cosine 0) (* #C(0 1) sine (aref matrix i j))))))))
      (ecase name
        (:h (table 2 2 (lambda (i j) (if (= 1 i j) (- root) root))))
        ((:x :y :z) (getf *pauli-matrices* name))
        (:s #2A((1 0) (0 #C(0 1))))
        (:sdg #2A((1 0) (0 #C(0 -1))))
        (:t (table 2 2 (lambda (i j) (cond ((/= i j) 0) ((= 0 i) 1) (t (complex root root))))))
        (:rx (turn :x))
        (:ry (turn :y))
        (:cnot #2A((1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)))
        (:cz #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 -1)))
        (:toffoli (table 8 8 (lambda (i j) (if (= i (if (> j 5) (- 13 j) j)) 1 0))))))))

(defun textbook-maps (operation count)
  "The whole matrices of OPERATION on COUNT qubits: one for a gate, and several for noise by name. Of a noise map the outcomes are taken as they are, since they
say what it is."
  (destructuring-bind (name qubit &rest more) operation
    (when (typep name 'noise-map)
      (return-from textbook-maps
        (loop for (weight . matrix) in (blackfire/noise::%outcomes name)
              collect (embedded (scaled (sqrt (float weight 1d0)) (as-floats matrix)) (rest operation) count))))
    (flet ((on-one (chance matrix)
             (embedded (scaled (sqrt (float chance 1d0)) matrix) (list qubit) count)))
      (let ((chance (first more))
            (one (getf *pauli-matrices* :1)))
        (ecase name
          (:bit-flip (list (on-one (- 1 chance) one) (on-one chance (getf *pauli-matrices* :x))))
          (:phase-flip (list (on-one (- 1 chance) one) (on-one chance (getf *pauli-matrices* :z))))
          (:depolarize (cons (on-one (- 1 chance) one)
                             (loop for axis in '(:x :y :z) collect (on-one (/ chance 3) (getf *pauli-matrices* axis)))))
          (:damp (list (on-one 1 (table 2 2 (lambda (i j) (cond ((/= i j) 0) ((= 0 i) 1) (t (sqrt (- 1d0 chance)))))))
                       (on-one chance #2A((0 1) (0 0)))))
          ((:h :x :y :z :s :sdg :t :rx :ry :cnot :cz :toffoli)
           (list (embedded (textbook-gate name (find-if #'consp more)) (remove-if-not #'integerp (rest operation)) count))))))))

(defun changed-by (maps state)
  "The density matrix STATE after MAPS: the sum of K STATE K*."
  (let ((sum (table (array-dimension state 0) (array-dimension state 0) (constantly 0))))
    (dolist (map maps sum)
      (let ((new (times map (times state (dagger map)))))
        (dotimes (k (array-total-size sum))
          (incf (row-major-aref sum k) (row-major-aref new k)))))))

(defun first-state (count)
  "The density matrix of COUNT qubits that are all 0."
  (table (expt 2 count) (expt 2 count) (lambda (i j) (if (= 0 i j) 1 0))))

(defun reference-states (program count)
  "The density matrices of COUNT qubits before the first operation of PROGRAM and after each."
  (let ((state (first-state count)))
    (cons state (loop for operation in program
                      do (setf state (changed-by (textbook-maps operation count) state))
                      collect state))))

(defun chosen-axes (axes mask)
  "AXES with NIL for each qubit whose bit in MASK is 0."
  (loop for axis in axes
        for qubit from 0
        collect (when (= 1 (bit-at mask qubit (length axes))) axis)))

(defvar *whole-products* (make-hash-table :test 'equal)
  "The whole matrices of products of axes, by the lists of these.")

(defun whole-product (axes)
  "The whole matrix of the product of the results of the qubits along AXES, those with NIL left out."
  (or (gethash axes *whole-products*)
      (setf (gethash axes *whole-products*)
            (reduce (lambda (a b)
                      (let ((size (array-dimension a 0)))
                        (table (* 2 size) (* 2 size)
                               (lambda (i j) (* (aref a (floor i 2) (floor j 2)) (aref b (mod i 2) (mod j 2)))))))
                    (mapcar #'axis-matrix axes) :initial-value #2A((1))))))

(defun mean-in (state matrix)
  "The mean of MATRIX in STATE, the real part of the trace of their product."
  (let ((sum 0d0))
    (dotimes (i (array-dimension state 0) sum)
      (dotimes (j (array-dimension state 0))
        (let ((entry (aref matrix j i)))
          (unless (eql 0 entry)
            (incf sum (realpart (* (aref state i j) entry)))))))))

(defun parity-means (state axes)
  "The vector of the mean in STATE, for each MASK, of the product of the results of its qubits along AXES."
  (let ((means (make-array (expt 2 (length axes)))))
    (dotimes (mask (length means) means)
      (setf (aref means mask) (mean-in state (whole-product (chosen-axes axes mask)))))))

(defun parity-sign (mask number)
  "1, or -1 when MASK and NUMBER have an odd number of bits in common."
  (if (evenp (logcount (logand mask number))) 1 -1))

(defun signed-sums (vector)
  "For each number K the sum of the elements M of VECTOR with the sign of K and M."
  (let ((sums (make-array (length vector))))
    (dotimes (k (length vector) sums)
      (setf (aref sums k) (loop for m below (length vector) sum (* (parity-sign m k) (aref vector m)))))))

(defun chances-of (means)
  "The chance of each list of bits, from the vector MEANS that PARITY-MEANS returns. What rounding leaves below 0 is taken for 0."
  (map 'vector (lambda (x) (max 0d0 (/ x (length means)))) (signed-sums means)))

(defun reference-means (program count)
  "A function of a number of operations of PROGRAM on COUNT qubits and of axes that returns PARITY-MEANS, each worked out once."
  (let ((states (coerce (reference-states program count) 'vector))
        (known (make-hash-table :test 'equal)))
    (lambda (step axes)
      (let ((key (cons step axes)))
        (or (gethash key known)
            (setf (gethash key known) (parity-means (aref states step) axes)))))))

;;; ------------------------------------------------------------------
;;; Exact tails of counts

(defvar *factorial-logarithms* (make-array 1 :adjustable t :fill-pointer 1 :initial-element 0d0)
  "The logarithms of the factorials of 0, 1, 2 and so on, as far as they were needed.")

(defun choices-logarithm (n k)
  "The logarithm of the number of ways to choose K of N."
  (loop for next = (fill-pointer *factorial-logarithms*)
        while (<= next n)
        do (vector-push-extend (+ (aref *factorial-logarithms* (1- next)) (log (float next 1d0))) *factorial-logarithms*))
  (- (aref *factorial-logarithms* n) (aref *factorial-logarithms* k) (aref *factorial-logarithms* (- n k))))

(defun count-chance (k n p)
  "The chance that K of N runs find what has the chance P."
  (cond ((<= p 0) (if (zerop k) 1d0 0d0))
        ((>= p 1) (if (= k n) 1d0 0d0))
        (t (small-exponential (+ (choices-logarithm n k) (* k (log p)) (* (- n k) (log (- 1 p))))))))

(defun side-sum (term first last ratio)
  "The sum of terms from the one with the number FIRST, which is TERM, to that of LAST, each of which is RATIO of its number times the one before it, until they no longer matter."
  (loop with step = (if (> last first) 1 -1)
        with sum = 0d0
        for k = first then (+ k step)
        do (incf sum term)
        until (or (= k last) (< term (* 1d-17 sum)) (< term 1d-250))
        do (setf term (* term (funcall ratio (+ k step))))
        finally (return sum)))

(defun count-doubt (k n p)
  "The chance of a count that is as strange as K of N for the chance P, on either side: twice the smaller side. P can be off by 1e-14 from rounding, in favor of K."
  (let* ((up (>= k (* n p)))
         (p (float (min 1 (max 0 (+ p (if up 1d-14 -1d-14)))) 1d0))
         (term (count-chance k n p)))
    (min 1d0 (* 2 (if (or (<= p 0) (>= p 1))
                      term
                      (let ((odds (/ p (- 1 p))))
                        (if up
                            (side-sum term k n (lambda (j) (/ (* (- n j -1) odds) j)))
                            (side-sum term k 0 (lambda (j) (/ (1+ j) (* (- n j) odds)))))))))))

(defun shared-chance-doubt (a m b n)
  "The chance of counts that are as strange as A of M and B of N when both have one chance, whatever it is: twice the smaller side of Fisher's exact test."
  (let* ((found (+ a b))
         (low (max 0 (- found n)))
         (high (min m found)))
    (flet ((term (j) (small-exponential (- (+ (choices-logarithm m j) (choices-logarithm n (- found j))) (choices-logarithm (+ m n) found)))))
      (min 1d0 (* 2 (if (>= (* a (+ m n)) (* found m))
                        (side-sum (term a) a high (lambda (j) (/ (* (- m j -1) (- found j -1)) (* j (+ n (- found) j)))))
                        (side-sum (term a) a low (lambda (j) (/ (* (1+ j) (+ n (- found) j 1)) (* (- m j) (- found j)))))))))))

;;; ------------------------------------------------------------------
;;; The questions. Each returns a doubt: for a system that is right the chance that it is A or less is A at most, for each A.

(defun even-count (counts mask)
  "How many runs of COUNTS have an even number of 1s among the qubits in MASK."
  (loop for number from 0
        for count across counts
        when (= 1 (parity-sign mask number)) sum count))

(defun least-doubt (doubts)
  "The smallest of the list DOUBTS times how many there are, and that number. The chances of false alarms add up at most."
  (values (min 1d0 (* (length doubts) (reduce #'min doubts :initial-value 1d0))) (length doubts)))

(defun doubt-within (k n p slack)
  "COUNT-DOUBT for a chance that is somewhere within SLACK of P: that of the one nearest to what was found."
  (let ((share (/ k n)))
    (if (<= (abs (- share p)) slack)
        1d0
        (count-doubt k n (if (> share p) (+ p slack) (- p slack))))))

(defun each-count-doubt (record means &key (slack 0))
  "Is each list of bits, and each even parity of some of the qubits, as frequent in RECORD as it should be? MEANS is what REFERENCE-MEANS returns, and every chance may be off from it by
SLACK. The second value is the number of questions."
  (least-doubt (loop for (step axes counts) in record
                     for runs = (reduce #'+ counts)
                     for expected = (funcall means step axes)
                     append (loop for count across counts
                                  for chance across (chances-of expected)
                                  collect (doubt-within count runs chance slack))
                     append (loop for mask from 1 below (length counts)
                                  collect (doubt-within (even-count counts mask) runs (/ (+ 1 (aref expected mask)) 2) slack)))))

(defun spread-doubt (record means)
  "Do the counts of RECORD scatter as chance makes them, neither more nor less? For each entry it is the parity whose chance is nearest to 1/2, and whether its count is within 0.6745
standard deviations of what is expected, which about half of all counts are. How many are is a sum of independent coins with known chances. The second value is how many coins there are."
  (let ((distribution (vector 1d0))
        (near 0))
    (loop for (step axes counts) in record
          for runs = (reduce #'+ counts)
          for expected = (funcall means step axes)
          for mask = (loop with best = 1
                           for mask from 2 below (length expected)
                           ;; A tie, but for rounding, goes to the first.
                           when (< (+ (abs (aref expected mask)) 1d-9) (abs (aref expected best))) do (setf best mask)
                           finally (return best))
          for chance = (/ (+ 1 (aref expected mask)) 2)
          when (< 1/100 chance 99/100)
            do (let* ((middle (* runs chance))
                      (limit (* 0.6745d0 (sqrt (* runs chance (- 1 chance)))))
                      (share (loop for k from (ceiling (- middle limit)) to (floor (+ middle limit)) sum (count-chance k runs chance)))
                      (new (make-array (1+ (length distribution)) :initial-element 0d0)))
                 (loop for k from 0
                       for old across distribution
                       ;; What is far from the middle would become too small for a double-float.
                       when (> old 1d-250)
                         do (incf (aref new k) (* (- 1 share) old))
                            (incf (aref new (1+ k)) (* share old)))
                 (setf distribution new)
                 (when (<= (abs (- (even-count counts mask) middle)) limit)
                   (incf near))))
    (values (min 1d0 (* 2 (min (reduce #'+ distribution :start near) (reduce #'+ distribution :end (1+ near)))))
            (1- (length distribution)))))

(defun signal-doubt (record)
  "Do some of the qubits know which axes the others are measured along? What they find at a step may not depend on it. Each entry of RECORD is compared with all others that have the same axes for these qubits. It
takes no reference."
  (let ((groups (make-hash-table :test 'equal))
        (keys '()))
    (loop for (step axes counts) in record
          do (loop for mask from 1 below (1- (length counts))
                   for key = (list* step mask (chosen-axes axes mask))
                   do (unless (gethash key groups) (push key keys))
                      (push (cons (even-count counts mask) (reduce #'+ counts)) (gethash key groups))))
    (least-doubt (loop for key in keys
                       for group = (gethash key groups)
                       for found = (reduce #'+ group :key #'car)
                       for runs = (reduce #'+ group :key #'cdr)
                       when (rest group)
                         append (loop for (own . number) in (if (cddr group) group (rest group))
                                      collect (shared-chance-doubt own number (- found own) (- runs number)))))))

(defun eigenvector-of-least (matrix)
  "The eigenvector of the Hermitian MATRIX with the smallest eigenvalue, by the method of Jacobi, as a vector of the length 1."
  (let* ((size (array-dimension matrix 0))
         (rest (table size size (lambda (i j) (coerce (aref matrix i j) '(complex double-float)))))
         (vectors (table size size (lambda (i j) (if (= i j) #C(1d0 0d0) #C(0d0 0d0))))))
    (flet ((turn (array p q c s)
             ;; The columns P and Q become C P + S* Q and C Q - S P.
             (dotimes (i size)
               (let ((x (aref array i p))
                     (y (aref array i q)))
                 (setf (aref array i p) (+ (* c x) (* (conjugate s) y))
                       (aref array i q) (- (* c y) (* s x)))))))
      (loop repeat 50
            while (loop for i below size thereis (loop for j below i thereis (> (abs (aref rest i j)) 1d-13)))
            do (dotimes (p size)
                 (loop for q from (1+ p) below size
                       for entry = (aref rest p q)
                       for length = (abs entry)
                       when (> length 1d-15)
                         do (let* ((angle (/ (atan (* 2 length) (- (realpart (aref rest p p)) (realpart (aref rest q q)))) 2))
                                   (c (cos angle))
                                   (s (* (/ entry length) (sin angle))))
                              (turn rest p q c s)
                              (turn vectors p q c s)
                              (dotimes (i size)
                                (let ((x (aref rest p i))
                                      (y (aref rest q i)))
                                  (setf (aref rest p i) (+ (* c x) (* s y))
                                        (aref rest q i) (- (* c y) (* (conjugate s) x))))))))))
    (let ((least (loop with best = 0
                       for k from 1 below size
                       when (< (realpart (aref rest k k)) (realpart (aref rest best best))) do (setf best k)
                       finally (return best))))
      (coerce (loop for i below size collect (aref vectors i least)) 'vector))))

(defun times-seen (record)
  "A table from each product of axes, a list with NIL for a qubit that is left out, to the number of entries of RECORD that show it."
  (let ((seen (make-hash-table :test 'equal)))
    (loop for (nil axes counts) in record
          do (dotimes (mask (length counts))
               (incf (gethash (chosen-axes axes mask) seen 0))))
    seen))

(defun shown-matrix (record)
  "The matrix that RECORD, of one step and all settings, shows when nothing makes it a state: the sum of the means of all products of axes times their matrices."
  (let* ((seen (times-seen record))
         (size (length (third (first record))))
         (matrix (table size size (constantly 0))))
    (loop for (nil axes counts) in record
          for runs = (reduce #'+ counts)
          do (dotimes (mask size)
               (let* ((product (chosen-axes axes mask))
                      (share (/ (float (- (* 2 (even-count counts mask)) runs) 1d0) (* runs size (gethash product seen))))
                      (whole (whole-product product)))
                 (dotimes (k (array-total-size matrix))
                   (unless (eql 0 (row-major-aref whole k))
                     (incf (row-major-aref matrix k) (* share (row-major-aref whole k))))))))
    matrix))

(defun negative-doubt (record vector)
  "How strange RECORD, of one step and all settings, is for a state, in which the projection on VECTOR has a mean of 0 or more: exp(-2 x^2/(sum of W^2/N)), by the inequality of Hoeffding, when
the mean that is found is -x, W is the range of what one run adds, and N the number of runs of an entry."
  (let* ((size (length vector))
         (seen (times-seen record))
         (projection (table size size (lambda (i j) (* (aref vector i) (conjugate (aref vector j))))))
         (mean 0d0)
         (spread 0d0))
    (loop for (nil axes counts) in record
          for runs = (reduce #'+ counts)
          for numbers = (signed-sums (coerce (loop for mask below size
                                                   for product = (chosen-axes axes mask)
                                                   collect (/ (mean-in projection (whole-product product)) (* size (gethash product seen))))
                                             'vector))
          do (incf mean (/ (loop for number across numbers for count across counts sum (* number count)) runs))
             (incf spread (/ (expt (- (reduce #'max numbers) (reduce #'min numbers)) 2) runs)))
    (if (minusp mean) (small-exponential (/ (* -2 (expt mean 2)) spread)) 1d0)))

(defun state-doubt (first second)
  "Is there a quantum state that gives the counts of all settings at a step? The record FIRST says which direction looks most negative at each step, and SECOND, of other runs along the same settings, whether its mean can
be 0 or more. It takes no reference."
  (flet ((at (step record) (remove step record :key #'first :test-not #'eql)))
    (least-doubt (loop for step in (remove-duplicates (mapcar #'first first))
                       collect (negative-doubt (at step second) (eigenvector-of-least (shown-matrix (at step first))))))))

(defparameter *slanted-axes* '((:z (3/5 0 4/5)) (:z (-3/5 0 4/5)) (:x (3/5 0 4/5)) (:x (-3/5 0 4/5)))
  "Two axes for each of two qubits. The sum of the first three means of the product of both results, less the last one, is 2 at most when all results are settled beforehand, 14/5 for a Bell pair, and at most
2 root 2 in quantum mechanics.")

(defun bell-sum (record mask)
  "The sum of Bell's test from RECORD, whose four entries have *SLANTED-AXES* on the two qubits in MASK, and the number of runs of each, which is the same."
  (values (loop for (nil nil counts) in record
                for sign in '(1 1 1 -1)
                for runs = (reduce #'+ counts)
                sum (* sign (/ (- (* 2 (even-count counts mask)) runs) runs)))
          (reduce #'+ (third (first record)))))

(defun above-doubt (sum limit runs means)
  "How strange SUM is when the true one is not above LIMIT: a sum of MEANS means of numbers from -1 to 1, each of RUNS runs, by the inequality of Hoeffding."
  (if (> sum limit) (small-exponential (/ (* -1 runs (expt (- sum limit) 2)) (* 2 means))) 1d0))

;;; ------------------------------------------------------------------
;;; Records of the library

(defun axis-operations (axes)
  "Operations of the library that take AXES to z: those of AXES-QUANTUM-CIRCUIT, and for a list V the gate with the matrix Z + V, which exchanges z and V."
  (loop for axis in axes
        for qubit from 0
        append (if (consp axis)
                   (destructuring-bind (x y z) axis
                     (list (list (make-gate (make-array '(2 2) :initial-contents (list (list (+ 1 z) (complex x (- y))) (list (complex x y) (- -1 z))))) qubit)))
                   (loop for (name) in (axes-quantum-circuit (list axis)) collect (list name qubit)))))

(defun counts-vector (pairs count)
  "The conses (BITS . NUMBER) in PAIRS, for COUNT qubits, as a vector."
  (let ((vector (make-array (expt 2 count) :initial-element 0)))
    (loop for (bits . number) in pairs
          do (incf (aref vector (reduce (lambda (sum bit) (+ sum sum bit)) bits :initial-value 0)) number))
    vector))

(defun library-source (count seed &key (change #'identity))
  "A source of records: a function of a program, a number of its operations, axes and a number of runs that returns the counts. It is a virtual quantum system of COUNT qubits with SEED. CHANGE makes another list of operations
of what is done of the program, as noise does."
  (let ((system (make-virtual-quantum-system count :seed seed)))
    (lambda (program step axes runs)
      (counts-vector (sample-runs system (append (funcall change (subseq program 0 step)) (axis-operations axes)) (all-qubits count) runs)
                     count))))

(defun record-of (source program settings runs &key (batches 1) (steps (loop for step from 1 to (length program) collect step)))
  "The record of SOURCE after each of STEPS operations of PROGRAM, along each of SETTINGS, with RUNS runs in each of BATCHES entries."
  (loop for step in steps
        append (loop for axes in settings
                     append (loop repeat batches collect (list step axes (funcall source program step axes runs))))))

(defparameter *programs*
  '((1 ((:h 0) (:t 0) (:rx 0 (:half-tangent 1/3)) (:h 0) (:s 0) (:ry 0 (:half-tangent 2/3))))
    (2 ((:h 0) (:cnot 0 1) (:t 1) (:h 1) (:ry 0 (:half-tangent 1/3)) (:cz 0 1) (:s 0) (:h 0)))
    (3 ((:h 0) (:cnot 0 1) (:cnot 1 2) (:t 2) (:h 1) (:toffoli 0 1 2) (:rx 2 (:half-tangent 1/2)) (:cz 1 2))))
  "Lists of a number of qubits and a program. The second has a Bell pair after two operations, and the third a GHZ state after three.")

(defun draw-program (seed)
  "A list of a number of qubits, 1 to 3, and a program of 8 operations, gates and noise, drawn from SEED."
  (let* ((prng (make-prng seed))
         (count (1+ (mod seed 3))))
    (flet ((qubit () (draw (integers 0 (1- count)) prng))
           (half-tangent () (list :half-tangent (/ (draw (integers -6 6) prng) (draw (integers 1 6) prng)))))
      (list count
            (loop repeat 8
                  collect (case (draw (integers 0 5) prng)
                            ((0 1) (list (draw (one-of '(:h :s :t :x :y)) prng) (qubit)))
                            (2 (list (draw (one-of '(:rx :ry)) prng) (qubit) (half-tangent)))
                            ((3 4) (if (= 1 count)
                                       (list :h 0)
                                       (cons (draw (one-of '(:cnot :cz)) prng) (draw-qubits 2 count prng))))
                            (t (list (draw (one-of '(:bit-flip :phase-flip :depolarize)) prng) (qubit) (draw (one-of '(1/10 1/50)) prng)))))))))

(defun verdicts-on (source count program &key (runs 1000) (batches 1) (means (reference-means program count)))
  "The doubts of SOURCE with PROGRAM on COUNT qubits after each operation, along all settings of x, y and z: a property list for each count, the spread of chance, signals, and a state that fits. MEANS
is the reference. One qubit has no other to get a signal from."
  (let* ((settings (all-axes count))
         (first (record-of source program settings runs :batches batches))
         (second (record-of source program settings runs :batches batches)))
    (append (list :each-count (each-count-doubt first means)
                  :spread (spread-doubt first means))
            (when (> count 1)
              (list :signal (signal-doubt first)))
            (list :state (state-doubt first second)))))

(defun expect-right (doubts description &key (spent 0))
  "Expect that none of DOUBTS, a property list, refuses the system that DESCRIPTION names. SPENT is that of REFUSED-P."
  (loop for (question doubt) on doubts by #'cddr
        do (expect (not (refused-p doubt spent)) (format nil "~A, ~(~A~): a doubt of ~,2E" description question doubt))))

;;; ------------------------------------------------------------------
;;; The questions themselves

(deftest doubts-are-exact-tails
    (:suite statistics-checks
     :claim "COUNT-DOUBT is twice the sum of the binomial terms on the side of the count, and SHARED-CHANCE-DOUBT that of the hypergeometric ones, to 9 digits, as sums of rationals say. The chance that a doubt is 1/20 or less is not above 1/20, for 12 chances and 40 runs. ABOVE-DOUBT is 1 below its limit")
  (flet ((choose (n k) (loop with x = 1 for i from 1 to k do (setf x (/ (* x (- n i -1)) i)) finally (return x)))
         (near-p (a b) (<= (abs (- a b)) (* 1d-9 (abs b)))))
    (loop for (k n p) in '((3 40 1/9) (4 40 1/9) (17 40 1/9) (40 40 1/2) (0 40 1/2) (55 60 24/25) (120 1000 1/10))
          do (flet ((term (j) (* (choose n j) (expt p j) (expt (- 1 p) (- n j)))))
               (expect (near-p (count-doubt k n p)
                               (min 1 (* 2 (if (>= k (* n p)) (loop for j from k to n sum (term j)) (loop for j from 0 to k sum (term j))))))
                       (format nil "~D of ~D at ~A" k n p))))
    (loop for (a m b n) in '((3 20 9 30) (12 20 9 30) (0 10 5 10) (10 10 5 10) (7 1000 20 1000))
          do (flet ((term (j) (/ (* (choose m j) (choose n (- (+ a b) j))) (choose (+ m n) (+ a b)))))
               (expect (near-p (shared-chance-doubt a m b n)
                               (min 1 (* 2 (if (>= (* a (+ m n)) (* m (+ a b)))
                                               (loop for j from a to (min m (+ a b)) sum (term j))
                                               (loop for j from (max 0 (- (+ a b) n)) to a sum (term j))))))
                       (format nil "~D of ~D and ~D of ~D" a m b n))))
    (loop for i from 1 to 12
          for p = (/ i 13)
          do (expect (<= (loop for k from 0 to 40 when (<= (count-doubt k 40 p) 1/20) sum (* (choose 40 k) (expt p k) (expt (- 1 p) (- 40 k)))) 1/20))))
  (expect (< (count-doubt 1 1000 0) 1d-10) "what has the chance 0")
  (expect (= 1 (count-doubt 0 1000 0)))
  (expect (= 1 (above-doubt 1.9d0 2 1000 4)))
  (expect (< (above-doubt 2.5d0 2 1000 4) 1d-10)))

(deftest the-reference-is-that-of-the-textbooks
    (:suite statistics-checks
     :claim "The reference gives a Bell pair, a GHZ state and the state after a turn the chances that they have, agrees with the density matrices of the library after each operation of the three programs and of 6 drawn ones, to 12 digits, and a Bell pair has the sum 14/5 in Bell's test")
  (flet ((means (count program step axes) (funcall (reference-means program count) step axes)))
    (expect (every (lambda (x y) (< (abs (- x y)) 1d-12)) #(0.5 0 0 0.5) (chances-of (means 2 (second (second *programs*)) 2 '(:x :x)))))
    (expect (every (lambda (x y) (< (abs (- x y)) 1d-12)) #(0 0.5 0.5 0) (chances-of (means 2 (second (second *programs*)) 2 '(:y :y)))))
    (expect (< (abs (- -1 (aref (means 3 (second (third *programs*)) 3 '(:x :y :y)) 7))) 1d-12))
    (expect (< (abs (- 3/5 (aref (means 1 '((:rx 0 (:half-tangent 1/2))) 1 '(:z)) 1))) 1d-12))
    (let ((sum (loop for axes in *slanted-axes* for sign in '(1 1 1 -1) sum (* sign (aref (means 2 (second (second *programs*)) 2 axes) 3)))))
      (expect (< (abs (- 14/5 sum)) 1d-12))))
  (loop for (count program) in (append *programs* (loop for seed from 1 to 6 collect (draw-program seed)))
        for states = (reference-states program count)
        do (loop for step from 1 to (length program)
                 for state in (rest states)
                 do (expect (< (table-gap state (as-floats (state-of (run-quantum-circuit (make-quantum-register count) (subseq program 0 step))))) 1d-12)))))

;;; ------------------------------------------------------------------
;;; Right systems

(deftest programs-follow-quantum-statistics
    (:suite statistics-checks
     :claim "After each operation of three programs on 1 to 3 qubits, along all settings of x, y and z, no count, no parity, no spread, no signal and no lack of a fitting state refuses a virtual quantum system. All these questions together refuse a right one once in a million at most")
  (loop for (count program) in *programs*
        for batches in '(20 5 2)
        for seed from 20270101
        do (expect-right (verdicts-on (library-source count seed) count program :batches batches) (format nil "~D qubit~:P" count))))

(deftest drawn-programs-follow-quantum-statistics
    (:suite statistics-checks
     :claim "The same holds for 6 drawn programs of 8 operations on 1 to 3 qubits, gates and noise by name, with the noise in the reference too")
  (loop for seed from 1 to 6
        for (count program) = (draw-program seed)
        for batches in '(5 2 10 5 2 10)
        do (expect-right (verdicts-on (library-source count (+ 20270110 seed)) count program :batches batches) (format nil "program ~D" seed))))

(deftest bell-pairs-are-quantum-and-no-more
    (:suite statistics-checks
     :claim "With slanted axes a Bell pair of a virtual quantum system is above 2 in Bell's test, which no results settled beforehand are, and not above 2 root 2. Each count is as frequent as it should be")
  (destructuring-bind (count program) (second *programs*)
    (let ((record (record-of (library-source count 20270120) program *slanted-axes* 20000 :steps '(2))))
      (multiple-value-bind (sum runs) (bell-sum record 3)
        (expect (refused-p (above-doubt sum 2 runs 4)) (format nil "the sum ~,3F is above 2" sum))
        (expect-right (list :quantum (above-doubt sum (* 2 (sqrt 2d0)) runs 4)
                            :each-count (each-count-doubt record (reference-means program count)))
                      "a Bell pair")))))

(defun waiting-program (steps)
  "A Bell pair on the qubits 0 and 1, which wait while STEPS operations are done to a third qubit."
  (append '((:h 0) (:cnot 0 1))
          (loop for k below steps collect (if (evenp k) '(:h 2) '(:t 2)))))

(defun with-noise-after-steps (program name &rest parameters)
  "PROGRAM, as WAITING-PROGRAM makes it, with the noise NAME, for its PARAMETERS, on each of 3 qubits after each step. The first operation on the third qubit is in the first step, beside that on the pair."
  (let ((noise (loop for qubit below 3 collect (list* name qubit parameters)))
        (pair (subseq program 0 (min 2 (length program))))
        (others (nthcdr 2 program)))
    (loop while (or pair others)
          append (append (when pair (list (pop pair))) (when others (list (pop others))) noise))))

(deftest waiting-pairs-in-noisy-systems
    (:suite statistics-checks
     :claim "A Bell pair that waits in a system with noise on every qubit after each step has the counts of the reference with the same noise, after 2 and 5 operations of the program, which are 2 and 3 steps, along slanted axes. That is so for noise by name, and for a noise map with 4 digits that SAMPLED-NOISE found in 2,000 runs of each prepared state. The pair gets weaker in Bell's test")
  (let ((program (waiting-program 3))
        (settings (loop for (a b) in *slanted-axes* collect (list a b :z))))
    (loop for noise in (list '(:depolarize 1/50) (list (sampled-noise (drawn-noise-samples 1 '((:depolarize 0 1/50)) 2000 20270131) :digits 4)))
          for seed in '(20270132 20270133)
          do (let* ((noisy (phi:quantum-chaotic (lambda (system program) (run-quantum-circuit system program)) 'virtual-quantum-system))
                    (system (make-virtual-quantum-system 3 :noise (make-noise-model :each (if (rest noise) noise (first noise)))))
                    (source (library-source 3 seed :change (lambda (program)
                                                             (function-quantum-circuit system (lambda (system) (funcall noisy system program))))))
                    (sums (loop for step in '(2 5)
                                for record = (record-of source program settings 20000 :steps (list step))
                                for states = (reference-states (apply #'with-noise-after-steps (subseq program 0 step) noise) 3)
                                do (expect-right (list :each-count (each-count-doubt record (lambda (step axes)
                                                                                              (declare (ignore step))
                                                                                              (parity-means (first (last states)) axes))))
                                                 (format nil "~S after ~D operations" noise step))
                                collect (bell-sum record 6))))
               ;; By the reference the sum is 2.58 after 2 rounds of noise and 2.45 after 3, which is 9 times the spread of their difference.
               (expect (> (first sums) (second sums)) "the pair gets weaker")))))

;;; ------------------------------------------------------------------
;;; In time: what one run finds at several times
;;;
;;; A program in time is a list of operations, of (:MEASURE QUBIT), and of (:WHEN NUMBER OPERATION), which does OPERATION when the result with that NUMBER was 1.

(defun in-time-chances (program count &key (looking-changes-p t) (between #'identity))
  "A list of conses (RESULTS . CHANCE) for PROGRAM on COUNT qubits, by the reference. Without LOOKING-CHANGES-P a measurement leaves the state as it was. BETWEEN is done to the state after each operation."
  (let ((branches (list (list '() 1d0 (first-state count)))))
    (dolist (operation program)
      (setf branches
            (loop for (bits chance state) in branches
                  append (flet ((with (operation) (funcall between (changed-by (textbook-maps operation count) state))))
                           (case (first operation)
                             (:measure
                              (loop for bit below 2
                                    for event = (embedded (if (zerop bit) #2A((1 0) (0 0)) #2A((0 0) (0 1))) (rest operation) count)
                                    for share = (mean-in state event)
                                    when (> share 1d-12)
                                      collect (list (append bits (list bit))
                                                    (* chance share)
                                                    (if looking-changes-p (scaled (/ share) (times event (times state event))) state))))
                             (:when (list (list bits chance (if (= 1 (nth (second operation) bits)) (with (third operation)) state))))
                             (t (list (list bits chance (with operation)))))))))
    (loop for (bits chance) in branches collect (cons bits chance))))

(defun library-in-time (program count runs seed)
  "A list of conses (RESULTS . NUMBER) for RUNS runs of PROGRAM on virtual quantum systems of COUNT qubits, each with a seed of its own that is drawn from SEED."
  (let ((found (make-hash-table :test 'equal))
        (prng (make-prng seed)))
    (loop repeat runs
          do (let ((system (make-virtual-quantum-system count :seed (draw (integers 0 (1- (expt 2 62))) prng)))
                   (bits '()))
               (dolist (operation program)
                 (case (first operation)
                   (:measure (setf bits (append bits (coerce (measure-qubits system (rest operation)) 'list))))
                   (:when (when (= 1 (nth (second operation) bits)) (run-quantum-circuit system (list (third operation)))))
                   (t (run-quantum-circuit system (list operation)))))
               (incf (gethash bits found 0))))
    (loop for bits being the hash-keys of found using (hash-value number) collect (cons bits number))))

(defun in-time-doubt (counts chances)
  "Is each list of results in COUNTS as frequent as CHANCES have it? One that can't be refuses the system when it comes once."
  (let ((runs (reduce #'+ counts :key #'cdr)))
    (if (loop for (bits) in counts thereis (null (assoc bits chances :test #'equal)))
        0d0
        (least-doubt (loop for (bits . chance) in chances
                           collect (count-doubt (or (cdr (assoc bits counts :test #'equal)) 0) runs chance))))))

(defparameter *turn* '(:rx 0 (:half-tangent 1/2))
  "A turn whose cosine is 3/5.")

(defparameter *looks* (list '(:h 0) '(:measure 0) *turn* '(:measure 0) *turn* '(:measure 0) '(:measure 0))
  "A qubit that is measured at three times with turns between, and once more at once after the third time.")

(defparameter *teleportation*
  '((:ry 0 (:half-tangent 1/3)) (:t 0) (:h 1) (:cnot 1 2) (:cnot 0 1) (:h 0) (:measure 0) (:measure 1) (:when 1 (:x 2)) (:when 0 (:z 2)) (:sdg 2) (:h 2) (:measure 2))
  "A state of the qubit 0 that is brought to the qubit 2, which is then measured along y.")

(defun program-at-times (looks)
  "A qubit that is turned twice, and measured at those of the times 1, 2 and 3 that are in the list LOOKS."
  (loop for time from 1 to 3
        append (list (if (= 1 time) '(:h 0) *turn*))
        when (member time looks) collect '(:measure 0)))

(defun sum-over-times (counter)
  "C12 + C23 - C13 for the means C of the products of the results at two times, where COUNTER returns the counts of a program."
  (loop for (looks sign) in '(((1 2) 1) ((2 3) 1) ((1 3) -1))
        for counts = (funcall counter (program-at-times looks))
        sum (* sign (/ (loop for ((a b) . number) in counts sum (if (= a b) number (- number)))
                       (reduce #'+ counts :key #'cdr)))))

(deftest results-in-time-follow-quantum-statistics
    (:suite statistics-checks
     :claim "4,000 runs that measure one qubit four times, and as many that bring a state to another qubit by two measurements and what follows from them, find each list of results as often as they should. For one qubit at three times C12 + C23 - C13 is above 1, which no value that looking only shows can be, and not above 3/2, the most in quantum mechanics")
  (loop for (name program count seed) in (list (list "four looks" *looks* 1 20270141) (list "teleportation" *teleportation* 3 20270142))
        do (expect-right (list :each-count (in-time-doubt (library-in-time program count 4000 seed) (in-time-chances program count))) name))
  (let* ((runs 4000)
         (seed 20270143)
         (sum (sum-over-times (lambda (program) (library-in-time program 1 runs (incf seed))))))
    (expect (refused-p (above-doubt sum 1 runs 3)) (format nil "the sum ~,3F is above 1" sum))
    (expect-right (list :quantum (above-doubt sum 3/2 runs 3)) "three times")))

(deftest a-state-from-samples-goes-on-as-it-should
    (:suite statistics-checks
     :claim "A virtual quantum system that takes over a Bell pair, which was found from samples, goes on with a program, and no count after each later operation is farther from the reference than the bound of the estimate and chance allow. Such a bound is the price: a smaller fault doesn't show. The bound is wrong once in 100,000,000 at most, which is half of the verdict's share, and the doubt has the other half")
  (destructuring-bind (count program) (second *programs*)
    (let* ((spent (/ +false-alarm+ +most-verdicts+ 2))
           (found (sampled-quantum-register (samples-after count (subseq program 0 2) 5000 20270151) :chance spent :seed 20270152))
           (bound (quantum-register-sampling-bound found))
           (system (make-virtual-quantum-system found :seed 20270153))
           (source (lambda (program step axes runs)
                     (counts-vector (sample-runs system (append (subseq program 2 step) (axis-operations axes)) '(0 1) runs) count)))
           (record (record-of source program (all-axes count) 5000 :steps '(2 3 4 5 6 7 8))))
      (expect (< 0 bound 1/5))
      (expect-right (list :each-count (each-count-doubt record (reference-means program count) :slack bound)) "a state that was handed over" :spent spent))))
