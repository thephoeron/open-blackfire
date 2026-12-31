;;;; src/samples/sampled.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A quantum register in a state that is found from samples along all settings of x, y and z. Let L be the matrix with
;;;; the means that were seen, R the true density matrix, S the one that is chosen, D the dimension and |M| the root of
;;;; the sum of the squared entries of M. The matrix L has the trace 1, but seldom is a state. S is the state nearest to
;;;; it, or its largest parts. How far S is from R in the trace distance is bounded in two ways, each with half of the
;;;; chance to be wrong, and the lesser bound counts:
;;;;
;;;;   |S - R|^2 <= E^2 - |L - S|^2 + 2 (the largest eigenvalue of L - S, less tr((L - S) S)),
;;;;   for E above |L - R|, and the distance is at most root(r (D - r) / D) |S - R| when S has r parts, or
;;;;   root(D)/2 |S - R|;
;;;;
;;;;   the distance is at most r (T + the largest eigenvalue of S - L), for T above the largest eigenvalue of L - R.
;;;;
;;;; docs/samples.md has the reasons. Nothing in them needs S to be the nearest state, or the eigenvectors to be right.

(in-package #:blackfire/samples)

(define-condition undetermined-state (operation-error)
  ()
  (:documentation "Signalled for samples that leave more than one state possible, because settings are missing.
OPERATION-ERROR-OPERATION is the samples, for UNSEEN-AXES and AGREES-P, and the reason names some of the settings."))

(defun %check-determined (samples)
  "Signal an UNDETERMINED-STATE error when a setting is missing in SAMPLES."
  (multiple-value-bind (some missing) (unseen-axes samples :limit 3)
    (when (plusp missing)
      (error 'undetermined-state
             :operation samples
             :reason (let ((*print-pretty* nil))
                       (format nil "~D of the ~D settings are missing,~{ ~S~}~:[~; and others~], ~A"
                               missing (expt 3 (%samples-qubits samples)) some
                               (> missing (length some))
                               "so more than one state is possible"))))))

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

;;; The parts of the state

(defun %kept-values (values)
  "The list VALUES, in decreasing order and in units of 2^-48, less a number and without those that are not above 0 then.
The number is such that they add up to 1: these are the eigenvalues of the nearest state."
  (let ((shift (loop with shift = nil
                     for value in values
                     for k from 1
                     sum value into sum
                     while (> (* k value) (- sum +unit+))
                     do (setf shift (/ (- sum +unit+) k))
                     finally (return shift))))
    (loop for value in values
          for rest = (- value shift)
          while (plusp rest)
          collect (/ rest +unit+))))

(defun %shares-of (weights)
  "The list WEIGHTS over their sum."
  (let ((sum (reduce #'+ weights)))
    (loop for weight in weights collect (/ weight sum))))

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

(defun %best-rank (values weights square threshold most)
  "How many of the parts with WEIGHTS to keep, MOST of them if it isn't NIL, so that the lesser bound is least, as far as the eigenvalues VALUES of L, in
units of 2^-48, tell. THRESHOLD is T, or NIL when there is none."
  (let ((dimension (length values))
        (values (loop for value in values collect (/ value +unit+)))
        (best 1)
        (least nil))
    (loop for rank from 1 to (if most (min most (length weights)) (length weights))
          do (let* ((shares (%shares-of (subseq weights 0 rank)))
                    (rest (loop for value in values
                                for k from 0
                                collect (- value (if (< k rank) (nth k shares) 0))))
                    (first (%length-bound rank dimension square
                                          (loop for x in rest sum (* x x))
                                          (- (reduce #'max rest)
                                             (loop for x in rest for share in shares sum (* x share)))))
                    (second (and threshold (* rank (- threshold (reduce #'min rest)))))
                    (bound (if second (min first second) first)))
               (when (or (null least) (< bound least))
                 (setf least bound
                       best rank))))
    best))

(defun %short (vector)
  "VECTOR, in units of 2^-48, with complex integers in units of 2^-20."
  (map 'simple-vector
       (lambda (entry)
         (flet ((part (x) (values (round x (expt 2 (- +fraction-bits+ 20))))))
           (complex (part (realpart entry)) (part (imagpart entry)))))
       vector))

(defun %mixture (weights vectors)
  "A mixture as MAKE-PROJECTION-QUANTUM-HYPERLATTICE takes it, a list of conses of a weight and a
list, for WEIGHTS and VECTORS, both rounded."
  (let ((parts (loop for weight in weights
                     for vector in vectors
                     for whole = (round (* weight (expt 2 20)))
                     unless (zerop whole)
                       collect (cons whole (coerce (%short vector) 'list)))))
    (loop with sum = (reduce #'+ parts :key #'car)
          for (whole . vector) in parts
          collect (cons (/ whole sum) vector))))

;;; The bounds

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

(defun %difference (first second)
  "FIRST - SECOND, for two matrices."
  (let ((difference (make-array (array-dimensions first))))
    (dotimes (i (array-total-size first) difference)
      (setf (row-major-aref difference i)
            (- (row-major-aref first i) (row-major-aref second i))))))

(defun %distance-bound (mixture matrix vectors square threshold)
  "The lesser of the bounds on the trace distance of MIXTURE and the true state. MATRIX is L in units of 2^-48, VECTORS are
nearly its eigenvectors, SQUARE is E^2 and THRESHOLD is T, or NIL when there is none."
  (let* ((dimension (array-dimension matrix 0))
         (rank (length mixture))
         (state (%mixture-matrix mixture dimension))
         (rest (%difference matrix state))
         ;; Both matrices are rounded. In |M| neither is off by more than this, and so are their eigenvalues.
         (off (/ (* 2 dimension (1+ rank)) +unit+))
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

(defun %largest-deviation (samples dimension chance)
  "A rational T that the largest eigenvalue of L - R is not above, but with the CHANCE, or NIL when that can't be said: the
root of 8/3 log(D/CHANCE)/N, for the least number N of SAMPLES along a setting, when it is at most 1."
  (let ((root (%root-above (/ (* 8 (%logarithm-above (/ dimension chance)))
                              3 (reduce #'min (%samples-contexts samples) :key #'context-size)))))
    (if (> root 1) nil root)))

(defun %estimate (samples chance &optional most)
  "The state that SAMPLES, which have all settings, are nearest to, or its largest parts, as a mixture, and a rational that
its trace distance from the true one is not above, but with the CHANCE. It has MOST parts at most, if that is given."
  (let* ((means (%seen-means samples))
         (dimension (%means-dimension means))
         (square (/ (%statistical-square (%means-spread means) (/ chance 2)) dimension))
         (threshold (%largest-deviation samples dimension (/ chance 2)))
         (matrix (%matrix-of-means means))
         (pairs (%eigenpairs matrix))
         (values (mapcar #'car pairs))
         (vectors (mapcar #'cdr pairs))
         (weights (%kept-values values))
         (rank (%best-rank values weights square threshold most))
         (mixture (%mixture (%shares-of (subseq weights 0 rank)) vectors)))
    (values mixture (%as-shown (%distance-bound mixture matrix vectors square threshold)))))

(defun %hyperlattice-of (mixture qubits)
  "The projection hyperlattice of QUBITS qubits with the state MIXTURE."
  (make-projection-quantum-hyperlattice
   (make-projection-hyperlattice (make-list qubits :initial-element 2))
   mixture))

(defgeneric sampled-quantum-register (samples &key chance seed groups apart)
  (:documentation "A new quantum register in the state that SAMPLES, along every setting of x, y and z, are nearest to.
Small parts of it are left out where that makes the bound smaller. QUANTUM-REGISTER-SAMPLING-BOUND is a bound on its
trace distance from the true state, which is the most that the probability of anything differs. It is wrong with the
CHANCE at most, a rational between 0 and 1. SEED is that of MAKE-QUANTUM-REGISTER. The state is exact, so the quantum
register goes on like any other. Signals an UNDETERMINED-STATE error when a setting is missing. It takes 3^N settings
for N qubits, and up to ten times as many samples for each qubit more, so this is for about 6 qubits at most, or for
groups of so many.
GROUPS is a list of lists that have each qubit once. The state is then the product of those of the groups, and takes the settings
of each group alone, which can be measured at the same time. When APART is true, the caller knows that the groups are independent,
as QUANTUM-CIRCUIT-GROUPS says, and the bound is the sum of theirs. Otherwise the product is of pure states, and the
bound is the root of that sum. It then proves that the groups are nearly independent, if it is small. The samples that
gave the idea of the groups can't be used for that."))

(defmethod sampled-quantum-register ((samples state-samples) &key (chance 1/1000) seed groups apart)
  "Put the estimate, or those of GROUPS, on a hyperlattice."
  (%check-chance chance)
  (cond (groups
         (%check-groups groups (%samples-qubits samples))
         (%grouped-quantum-register samples groups apart chance seed))
        (apart
         (%refuse samples "only groups can be apart, and none are given"))
        (t
         (%check-determined samples)
         (multiple-value-bind (mixture bound) (%estimate samples chance)
           (let ((qubits (%samples-qubits samples)))
             (%quantum-register-in (make-quantum-register qubits :seed seed)
                                   (%hyperlattice-of mixture qubits)
                                   bound
                                   chance))))))
