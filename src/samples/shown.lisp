;;;; src/samples/shown.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; What samples show of a state or of a process, and the estimate that both share. Let L be the matrix with the means that were
;;;; seen, R the true density matrix, S the one that is chosen, D the dimension and |M| the root of the sum of the squared
;;;; entries of M. The matrix L has the trace 1, but seldom is a state.
;;;;
;;;; A process on N qubits is found as the state that it leaves of N Bell pairs when it acts on one half of each. That is a state of
;;;; 2 N qubits with one property more: what is left of it on the N qubits before the process is the even mixture, or when runs get lost what the samples show of it. So the two
;;;; classes here differ in what the nearest one is, and in nothing else. A state is a process with nothing before it.
;;;;
;;;; How far S is from R in the trace distance is bounded in these ways:
;;;;
;;;;   |S - R|^2 <= E^2 - |L - S|^2 + 2 (the largest eigenvalue of L - S, less tr((L - S) S)),
;;;;   for a state R and E above |L - R|, and the distance is at most root(r (D - r) / D) |S - R| when S has r parts, or
;;;;   root(D)/2 |S - R|;
;;;;
;;;;   the distance is at most r (T + the largest eigenvalue of S - L), for a state R, a Hermitian S with the trace 1 and r parts, and T
;;;;   above the largest eigenvalue of L - R;
;;;;
;;;;   for any Y it is at most that of S and R, and half the trace norm of Y - S.
;;;;
;;;; docs/samples.md and docs/tomography.md have the reasons. Nothing in them needs S to be the nearest state, or the eigenvectors to be right.

(in-package #:blackfire/samples)

;;; What was seen

(defclass shown-state ()
  ((matrix :initarg :matrix :reader %shown-matrix
           :documentation "L in units of 2^-48.")
   (square :initarg :square :initform 0 :reader %shown-square
           :documentation "E^2, a rational that |L - R|^2 is not above, but for a chance.")
   (threshold :initarg :threshold :initform nil :reader %shown-threshold
              :documentation "T, a rational that the largest eigenvalue of L - R is not above, but for a chance, or NIL when that can't be said.")
   (pairs :initform nil
          :documentation "What %EIGENPAIRS returns for the matrix, or NIL before anyone asks."))
  (:documentation "What samples show of a state."))

(defclass shown-process (shown-state)
  ((before :initarg :before :reader %shown-before
           :documentation "The dimension of the qubits before the process. They are the first ones of the matrix.")
   (rest :initarg :rest :initform nil :reader %shown-rest
         :documentation "What is to be left of the state on these qubits, a matrix in units of 2^-48, or NIL for the even mixture, which is left when no run is lost."))
  (:documentation "What samples show of the state that a process leaves of Bell pairs."))

(defun %matrix-of-means (means)
  "The Hermitian matrix with MEANS, in which every product is seen, in units of 2^-48: the sum of each mean times its
product, over the dimension."
  (let* ((dimension (%means-dimension means))
         (matrix (make-array (list dimension dimension))))
    (dotimes (x dimension matrix)
      (let ((entries (%sign-sums
                      (coerce (loop for mean across (svref (%means-rows means) x)
                                    for z from 0
                                    collect (* mean (%product-phase x z)))
                              'simple-vector)
                      #'+ #'-)))
        (dotimes (j dimension)
          (setf (aref matrix (logxor j x) j) (%fixed (/ (svref entries j) dimension))))))))

(defun %shown-dimension (shown)
  "The number of rows of the matrix of SHOWN."
  (array-dimension (%shown-matrix shown) 0))

(defun %shown-pairs (shown)
  "What %EIGENPAIRS returns for the matrix of SHOWN, found once."
  (with-slots (pairs) shown
    (or pairs (setf pairs (%eigenpairs (%shown-matrix shown))))))

;;; The nearest state, and the nearest process

(defun %kept-values (values &optional (total +unit+))
  "The list VALUES, in decreasing order and in units of 2^-48, less a number and without those that are not above 0 then.
The number is such that they add up to TOTAL, in these units too: these are the eigenvalues of the nearest state, or of the nearest matrix without negative ones that has this trace."
  (let ((shift (loop with shift = nil
                     for value in values
                     for k from 1
                     sum value into sum
                     while (> (* k value) (- sum total))
                     do (setf shift (/ (- sum total) k))
                     finally (return shift))))
    (loop for value in values
          for rest = (- value shift)
          while (plusp rest)
          collect (/ rest +unit+))))

(defun %eigenpairs-from (matrix vectors)
  "What %EIGENPAIRS returns for MATRIX, found from VECTORS, a list of nearly orthogonal ones that are nearly its eigenvectors, so that there is little to turn."
  (let* ((size (array-dimension matrix 0))
         (images (loop for vector in vectors collect (%image matrix vector)))
         (turned (make-array (list size size)))
         (scale (* +unit+ +unit+)))
    (loop for vector in vectors
          for i from 0
          do (loop for image in images
                   for j from 0
                   do (let ((entry (/ (%inner vector image) scale)))
                        (setf (aref turned i j) (complex (round (realpart entry)) (round (imagpart entry)))))))
    (loop for (value . inner) in (%eigenpairs turned)
          collect (cons value
                        (let ((sum (make-array size :initial-element 0)))
                          (loop for vector in vectors
                                for number across inner
                                unless (zerop number)
                                  do (dotimes (k size)
                                       (incf (svref sum k) (* number (svref vector k)))))
                          (map 'simple-vector (lambda (entry) (%fixed (/ entry scale))) sum))))))

(defgeneric %shown-trace (shown)
  (:documentation "The trace of what SHOWN is about, in units of 2^-48."))

(defmethod %shown-trace ((shown shown-state))
  "A state has the trace 1."
  +unit+)

(defmethod %shown-trace ((shown shown-process))
  "How often a run gets through from the even mixture."
  (let ((rest (%shown-rest shown)))
    (if rest
        (loop for i below (array-dimension rest 0) sum (realpart (aref rest i i)))
        +unit+)))

(defgeneric %nearest-parts (shown &optional matrix vectors)
  (:documentation "The state of the kind of SHOWN that is nearest to what it shows, or to the Hermitian MATRIX in units of 2^-48, in the length |.|: a list of conses
(WEIGHT . VECTOR) of a rational above 0 and a vector in these units, whose weights add up to 1, or to how often a run gets through. The second value is all eigenvectors that were found last. VECTORS are those of a
matrix near MATRIX, or NIL."))

(defmethod %nearest-parts ((shown shown-state) &optional matrix vectors)
  "Take one number off all eigenvalues, and leave out those that are not above 0 then."
  (let ((pairs (cond ((null matrix) (%shown-pairs shown))
                     (vectors (%eigenpairs-from matrix vectors))
                     (t (%eigenpairs matrix)))))
    (values (loop for weight in (%kept-values (mapcar #'car pairs) (%shown-trace shown))
                  for (nil . vector) in pairs
                  collect (cons weight vector))
            (mapcar #'cdr pairs))))

(defconstant +most-rounds+ 100
  "The most rounds that the search for the nearest process takes.")

(defun %parts-matrix (parts size)
  "The matrix of SIZE rows of PARTS, conses (WEIGHT . VECTOR), in units of 2^-48, rounded."
  (let ((sum (make-array (list size size) :initial-element 0)))
    (loop for (weight . vector) in parts
          for whole = (round (* weight +unit+))
          do (dotimes (i size)
               (let ((number (* whole (svref vector i))))
                 (loop for j from i below size
                       do (incf (aref sum i j) (* number (conjugate (svref vector j))))))))
    (dotimes (i size sum)
      (loop for j from i below size
            for entry = (aref sum i j)
            for rounded = (complex (ash (realpart entry) (* -2 +fraction-bits+)) (ash (imagpart entry) (* -2 +fraction-bits+)))
            do (setf (aref sum i j) rounded
                     (aref sum j i) (conjugate rounded))))))

(defun %lack-before (matrix before &optional rest)
  "What the part of MATRIX on the first factor, of the dimension BEFORE, lacks to the matrix REST, or to the even mixture when that is NIL, in units of 2^-48, and the largest size of its entries."
  (let* ((after (/ (array-dimension matrix 0) before))
         (lack (make-array (list before before)))
         (most 0))
    (dotimes (k before)
      (dotimes (l before)
        (let ((entry (- (cond (rest (aref rest k l)) ((= k l) (round +unit+ before)) (t 0))
                        (loop for i below after sum (aref matrix (+ (* after k) i) (+ (* after l) i))))))
          (setf (aref lack k l) entry
                most (max most (%size-above entry))))))
    (values lack most)))

(defmethod %nearest-parts ((shown shown-process) &optional matrix vectors)
  "Go in turn to the nearest state and to the nearest matrix whose part before the process is the even mixture, or what it is to be, by the rule of Dykstra, until the state has that as well, as nearly as the
samples can tell. What is left is for the caller, who makes the process exact."
  (let* ((size (%shown-dimension shown))
         (before (%shown-before shown))
         (after (/ size before))
         ;; A 1024th of what chance does to the whole matrix.
         (enough (max (ash +unit+ -24) (floor (* +unit+ (%root-above (%shown-square shown))) 1024)))
         (rest nil)                     ; what the last step to a state took off
         (place (or matrix (%shown-matrix shown))))
    (loop for round from 1
          do (let ((from (if rest (%sum-of-matrices place rest) place)))
               (multiple-value-bind (parts found) (call-next-method shown (if (or rest matrix) from nil) vectors)
                 (let ((state (%parts-matrix parts size)))
                   (multiple-value-bind (lack most) (%lack-before state before (%shown-rest shown))
                     (when (or (<= most enough) (= round +most-rounds+))
                       (return (values parts found)))
                     (setf vectors found
                           rest (%difference from state)
                           place state)
                     (dotimes (k before)
                       (dotimes (l before)
                         (let ((share (round (realpart (aref lack k l)) after))
                               (other (round (imagpart (aref lack k l)) after)))
                           (dotimes (i after)
                             (incf (aref place (+ (* after k) i) (+ (* after l) i)) (complex share other)))))))))))))

(defun %sum-of-matrices (first second)
  "FIRST + SECOND, for two matrices."
  (let ((sum (make-array (array-dimensions first))))
    (dotimes (i (array-total-size first) sum)
      (setf (row-major-aref sum i) (+ (row-major-aref first i) (row-major-aref second i))))))

(defun %difference (first second)
  "FIRST - SECOND, for two matrices."
  (let ((difference (make-array (array-dimensions first))))
    (dotimes (i (array-total-size first) difference)
      (setf (row-major-aref difference i)
            (- (row-major-aref first i) (row-major-aref second i))))))

;;; States as mixtures

(defun %shares-of (weights)
  "The list WEIGHTS over their sum."
  (let ((sum (reduce #'+ weights)))
    (loop for weight in weights collect (/ weight sum))))

(defconstant +short-bits+ 20
  "The binary digits after the point that the numbers of a mixture have, unless more are asked for.")

(defun %short (vector &optional (bits +short-bits+))
  "VECTOR, in units of 2^-48, with complex integers in units of 2^-BITS."
  (map 'simple-vector
       (lambda (entry)
         (flet ((part (x) (values (round x (expt 2 (- +fraction-bits+ bits))))))
           (complex (part (realpart entry)) (part (imagpart entry)))))
       vector))

(defun %mixture (weights vectors &optional (bits +short-bits+))
  "A mixture as MAKE-PROJECTION-QUANTUM-HYPERLATTICE takes it, a list of conses of a weight and a
list, for WEIGHTS and VECTORS, both rounded to units of 2^-BITS."
  (let ((parts (loop for weight in weights
                     for vector in vectors
                     for whole = (round (* weight (expt 2 bits)))
                     unless (zerop whole)
                       collect (cons whole (coerce (%short vector bits) 'list)))))
    (loop with sum = (reduce #'+ parts :key #'car)
          for (whole . vector) in parts
          collect (cons (/ whole sum) vector))))

(defun %mixture-matrix (mixture dimension)
  "The density matrix of MIXTURE in units of 2^-48. Each part of an entry is off by at most half a unit for each part of
MIXTURE."
  (let ((matrix (make-array (list dimension dimension) :initial-element 0)))
    (loop for (weight . list) in mixture
          for vector = (coerce list 'simple-vector)
          for scale = (/ weight (loop for entry across vector sum (%squared-size entry)))
          do (dotimes (i dimension)
               (dotimes (j dimension)
                 (incf (aref matrix i j)
                       (%fixed (* scale (svref vector i) (conjugate (svref vector j))))))))
    matrix))

;;; The bounds

(defun %rank-factor (rank dimension)
  "The square of the most that the trace distance of two states can be over the root of the sum of the squared
entries of their difference, when one of them has RANK parts."
  (if (< (* 2 rank) dimension)
      (/ (* rank (- dimension rank)) dimension)
      (/ dimension 4)))

(defun %length-bound (rank dimension square distance slack)
  "The first bound. SQUARE is E^2, DISTANCE at most |L - S|^2, and SLACK at least the largest eigenvalue of L - S less
tr((L - S) S)."
  (%root-above (* (%rank-factor rank dimension)
                  (max 0 (+ square (- distance) (* 2 slack))))))

(defun %distance-bound (mixture matrix vectors square threshold)
  "The lesser of the bounds on the trace distance of MIXTURE and the true state. MATRIX is L in units of 2^-48, VECTORS are
nearly its eigenvectors, SQUARE is E^2 and THRESHOLD is T, or NIL when there is none."
  (%bound-by-rank (%mixture-matrix mixture (array-dimension matrix 0)) (length mixture) matrix vectors square threshold))

(defun %bound-by-rank (state rank matrix vectors square threshold &optional (rounded rank))
  "%DISTANCE-BOUND for the density matrix STATE in units of 2^-48, which has RANK parts at most, and each part of whose entries is off by half of ROUNDED units at most. VECTORS are nearly
the eigenvectors of MATRIX less STATE."
  (let* ((dimension (array-dimension matrix 0))
         (rest (%difference matrix state))
         ;; Both matrices are rounded. In |M| neither is off by more than this, and so are their eigenvalues.
         (off (/ (* 2 dimension (1+ rounded)) +unit+))
         (squares (/ (loop for i below (array-total-size rest) sum (%squared-size (row-major-aref rest i)))
                     (expt +unit+ 2)))
         (length (%root-above squares))
         (overlap (/ (loop for i below (array-total-size rest)
                           sum (realpart (* (row-major-aref rest i)
                                            (conjugate (row-major-aref state i)))))
                     (expt +unit+ 2))))
    (multiple-value-bind (least largest) (%eigenvalues-within rest vectors)
      (let ((first (%length-bound rank dimension square
                                  (- squares (* 2 off length))
                                  ;; |S| is at most 1.
                                  (- (+ largest off)
                                     (- overlap (* off (+ 1 off length))))))
            (second (and threshold (* rank (+ threshold (- least) off)))))
        (if second (min first second) first)))))


(defun %half-trace-norm-above (matrix)
  "A rational that half of the sum of the sizes of the eigenvalues of the Hermitian MATRIX, in units of 2^-48, is not above."
  ;; MATRIX is the sum of VALUE V V* over the pairs, and what is left. The trace norm of a sum is at most the sum of those, and that of any matrix at most the root of the number of its
  ;; rows times its length.
  (let* ((size (array-dimension matrix 0))
         (pairs (%eigenpairs matrix))
         (rest (make-array (list size size)))
         (sum 0))
    (dotimes (k (array-total-size rest))
      (setf (row-major-aref rest k) (* +unit+ +unit+ (row-major-aref matrix k))))
    (loop for (nil . vector) in pairs
          for length = (loop for entry across vector sum (%squared-size entry)) ; squared, and nearly 1
          ;; The value that leaves least, since the turns of %EIGENPAIRS change the lengths of vectors a little.
          for value = (round (* +unit+ +unit+ (realpart (%inner vector (%image matrix vector)))) (* length length))
          do (incf sum (* (abs value) length))
             (dotimes (i size)
               (let ((number (* value (svref vector i))))
                 (dotimes (j size)
                   (decf (aref rest i j) (* number (conjugate (svref vector j))))))))
    (/ (+ (/ sum (expt +unit+ 3))
          (%root-above (/ (* size (loop for k below (array-total-size rest) sum (%squared-size (row-major-aref rest k))))
                          (expt +unit+ 6))))
       2)))

(defun %bound-by-parts (shown matrix)
  "A bound on the trace distance of any state or process from the true one, or NIL when there is no threshold. MATRIX is its own, in units of 2^-48, each entry rounded by a few of
them at most. It is the second bound for the largest parts of what SHOWN has, as many as make it small, and half the trace norm of the way from these to MATRIX."
  (let ((threshold (%shown-threshold shown)))
    (when threshold
      (let* ((shown-matrix (%shown-matrix shown))
             (size (array-dimension matrix 0))
             (pairs (%shown-pairs shown))
             (values (loop for (value) in pairs collect (/ value +unit+)))
             (vectors (mapcar #'cdr pairs))
             (kept (%kept-values (mapcar #'car pairs)))
             (rank (loop with best = 1 with least = nil with sum = 0 with share = 0
                         for rank from 1
                         for weight in kept
                         for value in values
                         do (incf sum value)
                            (incf share weight)
                            (let* ((more (/ (- 1 sum) rank))
                                   (guess (+ (- 1 share) (* rank (+ threshold (max more (- (reduce #'min values))))))))
                              ;; The parts have to be above 0 with what each gets.
                              (when (and (plusp (+ value more)) (or (null least) (< guess least)))
                                (setf least guess
                                      best rank)))
                         finally (return best)))
             (more (/ (- 1 (reduce #'+ (subseq values 0 rank))) rank))
             (shares (%shares-of (loop for value in (subseq values 0 rank) collect (max (/ 1 (* 4 size)) (+ value more)))))
             (mixture (%mixture shares vectors))
             (state (%mixture-matrix mixture size))
             (least (%eigenvalues-within (%difference shown-matrix state) vectors))
             ;; What rounding does to an eigenvalue of any of the matrices, or to a trace norm, is far below this.
             (off (/ (* 8 size size (1+ rank)) +unit+)))
        (+ (* (length mixture) (+ threshold (- least) off))
           (%half-trace-norm-above (%difference matrix state))
           off)))))
