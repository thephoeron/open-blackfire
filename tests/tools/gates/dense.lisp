;;;; dense.lisp -- gates as whole matrices on whole vectors, the reference

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.
;;;;
;;;; This file uses nothing of hyperlattices, so that agreement with it means
;;;; something. A matrix is a two-dimensional array of rationals and complex
;;;; rationals, a vector is a list, and qubit 0 is the leftmost bit.

(in-package #:open-blackfire-gates-evidence)

(defun matrix (rows columns function)
  "The ROWS by COLUMNS array of the values of FUNCTION on a row and a column."
  (let ((m (make-array (list rows columns))))
    (dotimes (i rows m)
      (dotimes (j columns)
        (setf (aref m i j) (funcall function i j))))))

(defun product (a b)
  "The matrix product A B."
  (matrix (array-dimension a 0) (array-dimension b 1)
          (lambda (i j)
            (loop for k below (array-dimension b 0)
                  sum (* (aref a i k) (aref b k j))))))

(defun dagger (a)
  "The conjugate transpose of A."
  (matrix (array-dimension a 1) (array-dimension a 0)
          (lambda (i j) (conjugate (aref a j i)))))

(defun scaled (factor a)
  "FACTOR times A."
  (matrix (array-dimension a 0) (array-dimension a 1)
          (lambda (i j) (* factor (aref a i j)))))

(defun kronecker (a b)
  "The tensor product of the matrices A and B."
  (let ((rows (array-dimension b 0))
        (columns (array-dimension b 1)))
    (matrix (* rows (array-dimension a 0)) (* columns (array-dimension a 1))
            (lambda (i j)
              (* (aref a (floor i rows) (floor j columns))
                 (aref b (mod i rows) (mod j columns)))))))

(defun trace-of (a)
  "The trace of A."
  (loop for i below (array-dimension a 0) sum (aref a i i)))

(defun apply-dense (matrix vector)
  "MATRIX times the list VECTOR."
  (loop for i below (array-dimension matrix 0)
        collect (loop for x in vector
                      for j from 0
                      sum (* (aref matrix i j) x))))

(defun inner (u v)
  "The inner product of the lists U and V, conjugate linear in U."
  (loop for a in u for b in v sum (* (conjugate a) b)))

(defun outer (vector)
  "The projection onto the list VECTOR."
  (let ((v (coerce vector 'simple-vector))
        (norm (realpart (inner vector vector))))
    (matrix (length v) (length v)
            (lambda (i j) (/ (* (svref v i) (conjugate (svref v j))) norm)))))

(defun unit-factor (a)
  "The positive c with A* A = c 1, or NIL. A is then a unitary times the root of
c, which no projection shows."
  (let* ((p (product (dagger a) a))
         (c (aref p 0 0)))
    (and (plusp (realpart c))
         (equalp p (matrix (array-dimension p 0) (array-dimension p 1)
                           (lambda (i j) (if (= i j) c 0))))
         c)))

;;; One-qubit matrices, up to a factor

(defparameter *id* #2A((1 0) (0 1)) "The identity.")
(defparameter *x* #2A((0 1) (1 0)) "Pauli X.")
(defparameter *y* #2A((0 #C(0 -1)) (#C(0 1) 0)) "Pauli Y.")
(defparameter *z* #2A((1 0) (0 -1)) "Pauli Z.")
(defparameter *h* #2A((1 1) (1 -1)) "Hadamard, times the root of 2.")
(defparameter *s* #2A((1 0) (0 #C(0 1))) "S.")
(defparameter *p0* #2A((1 0) (0 0)) "The projection onto |0>.")
(defparameter *p1* #2A((0 0) (0 1)) "The projection onto |1>.")

(defun dense-operator (terms n)
  "The whole matrix on N qubits of TERMS, as TRANSFORM-BASIS takes them."
  (let ((sum (matrix (expt 2 n) (expt 2 n) (constantly 0))))
    (dolist (term terms sum)
      (let ((m (reduce #'kronecker
                       (loop for q below n
                             collect (or (cdr (assoc q term)) *id*)))))
        (dotimes (k (array-total-size sum))
          (incf (row-major-aref sum k) (row-major-aref m k)))))))
