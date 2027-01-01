;;;; src/samples/eigenvectors.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Eigenvalues and eigenvectors of Hermitian matrices, in whole numbers. Every number is an integer, or a
;;;; complex one, in units of 2^-48, so every Lisp finds the same. The method is that of Jacobi. How accurate it is
;;;; doesn't matter: %EIGENVALUES-WITHIN proves bounds on the eigenvalues of a matrix from any vectors that are nearly
;;;; its eigenvectors.

(in-package #:blackfire/samples)

(defconstant +fraction-bits+ 48
  "The number of binary digits after the point.")

(defconstant +unit+ (expt 2 +fraction-bits+)
  "The integer that stands for 1.")

(defun %fixed (number)
  "The complex rational NUMBER in units of 2^-48, each part rounded to the nearest."
  (flet ((part (x) (values (round (* x +unit+)))))
    (complex (part (realpart number)) (part (imagpart number)))))

(defun %fixed-product (first second)
  "The product of FIRST and SECOND, both in units of 2^-48, rounded down to them."
  (let ((product (* first second)))
    (complex (ash (realpart product) (- +fraction-bits+))
             (ash (imagpart product) (- +fraction-bits+)))))

(defun %squared-size (number)
  "The square of the absolute value of the complex rational NUMBER."
  (+ (expt (realpart number) 2) (expt (imagpart number) 2)))

(defun %rotation (above below entry size)
  "The cosine, and the sine with a phase, of the rotation that takes ENTRY to 0. It is the entry of a Hermitian
matrix between two places whose entries on the diagonal are ABOVE and BELOW, and SIZE is its absolute value, rounded down."
  (let* ((difference (- below above))
         (root (isqrt (+ (* difference difference) (* 4 size size))))
         (tangent (* (if (minusp difference) -1 1)
                     (floor (* 2 size +unit+) (+ (abs difference) root))))
         (cosine (floor (* +unit+ +unit+) (isqrt (+ (* +unit+ +unit+) (* tangent tangent)))))
         (sine (ash (* tangent cosine) (- +fraction-bits+)))
         ;; When ENTRY is a few units, SIZE is too short for its phase to have the length 1, and the vectors would change their lengths.
         (length (isqrt (* (%squared-size entry) +unit+ +unit+))))
    (flet ((part (number) (values (round (* sine number +unit+) length))))
      (values cosine
              (complex (part (realpart entry)) (part (imagpart entry)))))))

(defun %rotate (matrix vectors p q)
  "Take the entry of the Hermitian MATRIX at P and Q near 0 by a rotation, and VECTORS along with it, unless
the entry is near 0 already. Return true when it was not."
  (let* ((entry (aref matrix p q))
         (size (isqrt (%squared-size entry))))
    (when (> size 16)
      (multiple-value-bind (cosine sine)
          (%rotation (realpart (aref matrix p p)) (realpart (aref matrix q q)) entry size)
        (let ((conjugate (conjugate sine)))
          (flet ((turn-columns (array)
                   (dotimes (k (array-dimension array 0))
                     (let ((x (aref array k p))
                           (y (aref array k q)))
                       (setf (aref array k p) (- (%fixed-product cosine x) (%fixed-product conjugate y))
                             (aref array k q) (+ (%fixed-product sine x) (%fixed-product cosine y)))))))
            (turn-columns matrix)
            (turn-columns vectors))
          (dotimes (k (array-dimension matrix 0))
            (let ((x (aref matrix p k))
                  (y (aref matrix q k)))
              (setf (aref matrix p k) (- (%fixed-product cosine x) (%fixed-product sine y))
                    (aref matrix q k) (+ (%fixed-product conjugate x) (%fixed-product cosine y)))))))
      t)))

(defun %eigenpairs (matrix)
  "Conses (VALUE . VECTOR) for the Hermitian MATRIX in units of 2^-48, about its eigenvalues and eigenvectors in
the same units, the largest value first. A vector is a simple vector of the length 1, or nearly."
  (let* ((size (array-dimension matrix 0))
         (rest (make-array (list size size)))
         (vectors (make-array (list size size) :initial-element 0)))
    (dotimes (i size)
      (setf (aref vectors i i) +unit+)
      (dotimes (j size)
        (setf (aref rest i j) (aref matrix i j))))
    ;; Each sweep about squares what is left, so few are needed.
    (loop repeat 20
          while (loop with turned = nil
                      for p from 0 below size
                      do (loop for q from (1+ p) below size
                               do (when (%rotate rest vectors p q)
                                    (setf turned t)))
                      finally (return turned)))
    (stable-sort (loop for i below size
                       collect (cons (realpart (aref rest i i))
                                     (coerce (loop for k below size collect (aref vectors k i))
                                             'simple-vector)))
                 #'> :key #'car)))

(defun %size-above (number)
  "An integer that the absolute value of the complex integer NUMBER is not above."
  (+ (abs (realpart number)) (abs (imagpart number))))

(defun %inner (first second)
  "The sum of the products of the conjugates of the elements of the vector FIRST and those of SECOND."
  (loop for x across first
        for y across second
        sum (* (conjugate x) y)))

(defun %image (matrix vector)
  "MATRIX times VECTOR."
  (let ((size (length vector)))
    (coerce (loop for i below size
                  collect (loop for j below size sum (* (aref matrix i j) (svref vector j))))
            'simple-vector)))

(defun %eigenvalues-within (matrix vectors)
  "Two rationals that the smallest and the largest eigenvalue of the Hermitian MATRIX, in units of 2^-48, are not
below and not above. VECTORS is a list of as many vectors, in the same units, as MATRIX has rows. The nearer they are to
eigenvectors of the length 1, the nearer are the bounds."
  ;; For the matrix V of the vectors, any x is V y. When V* M V is D + F with D diagonal, and V* V is 1 + E, then
  ;; x* M x is at most (largest of D + |F|) |y|^2, and |x|^2 is from (1 - |E|) |y|^2 to (1 + |E|) |y|^2. The largest sum of
  ;; the sizes in a row is not below the norm of a Hermitian matrix.
  (let* ((images (loop for vector in vectors collect (%image matrix vector)))
         (diagonal '())
         (off 0)
         (skew 0))
    (loop for vector in vectors
          for i from 0
          do (let ((off-row 0)
                   (skew-row 0))
               (loop for other in vectors
                     for image in images
                     for j from 0
                     for entry = (%inner vector image)
                     for overlap = (%inner vector other)
                     do (cond ((= i j)
                               (push (realpart entry) diagonal)
                               (incf skew-row (%size-above (- overlap (* +unit+ +unit+)))))
                              (t
                               (incf off-row (%size-above entry))
                               (incf skew-row (%size-above overlap)))))
               (setf off (max off off-row)
                     skew (max skew skew-row))))
    (let ((largest (/ (+ (reduce #'max diagonal) off) (expt +unit+ 3)))
          (least (/ (- (reduce #'min diagonal) off) (expt +unit+ 3)))
          (skew (/ skew (expt +unit+ 2))))
      (unless (< skew 1)
        (error "The vectors are not nearly orthogonal."))
      ;; A bound of the other sign is divided by the larger of the two lengths.
      (values (/ least (if (minusp least) (- 1 skew) (+ 1 skew)))
              (/ largest (if (minusp largest) (+ 1 skew) (- 1 skew)))))))
