;;;; src/gate.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Quantum gates as objects. A gate holds a linear map on qubits 0, 1 ... of its
;;;; own, made and checked once, and an operation puts that map on qubits of a quantum register.
;;;;
;;;; An event does not show a factor, so a gate is exact as soon as some multiple of
;;;; its matrix has entries p + q r, for the root r of 2 and complex rationals p and q. Then its
;;;; map is a ROOT-TWO-MAP, unless every q is 0. The multiple is always a positive one,
;;;; so that the phase is the gate's own. That is what a controlled gate needs, since
;;;; a control makes the phase show.
;;;;
;;;; A map is a list of terms, each a list of conses (QUBIT . MATRIX) with 2 by 2
;;;; matrices, and 1 on the qubits that it leaves out. The empty term is 1.

(in-package #:blackfire/quantum-register)

;;; An operation and its outcomes

(defclass quantum-operation ()
  ((qubits :initarg :qubits :reader quantum-operation-qubits
           :documentation "The number of qubits that the operation acts on.")
   (maps :initarg :maps :reader quantum-operation-maps
         :documentation "The outcomes, as a list of conses (WEIGHT . MAP). The WEIGHT is a
positive exact number, and the MAP a linear map on as many factors of dimension 2."))
  (:documentation "What can happen to some qubits, as a list of outcomes. The outcome with the
weight W and the matrix K takes the state R to a multiple of K R K*, with the probability
W tr(K R K*). Make instances with MAKE-QUANTUM-OPERATION, or get one by its name with
FIND-OPERATION."))

;;; The classes of gates, by the matrix: how a gate acts on the basis states

(defclass gate (quantum-operation)
  ((qubits :reader gate-qubits
           :documentation "The number of qubits that the gate acts on.")
   (map :initarg :map :reader gate-map
        :documentation "The linear map, on that many factors of dimension 2.")
   (error-bound :initarg :error-bound :initform 0 :reader gate-error-bound
                :documentation "The most that any probability, in any state and with any controls, can
be off because the gate stands for another one: a rational, 0 for a gate that stands for itself."))
  (:documentation "A quantum gate: a positive multiple of a unitary matrix, with exact entries:
sums of complex rationals and complex rational multiples of the root of 2. It is the operation
with one outcome, which is certain. Make instances with MAKE-GATE, or get one by its name with
FIND-GATE."))

(defclass monomial-gate (gate)
  ()
  (:documentation "A gate whose matrix has one entry in each row that is not 0, so it takes
basis states to basis states, up to a phase."))

(defclass diagonal-gate (monomial-gate)
  ()
  (:documentation "A gate whose matrix is 0 off the diagonal, so it leaves the probability of
every basis state as it was."))

(defclass permutation-gate (monomial-gate)
  ()
  (:documentation "A gate whose matrix has a positive multiple with a single 1 in each row, so it
takes basis states to basis states without a phase."))

(defclass identity-gate (diagonal-gate permutation-gate)
  ()
  (:documentation "A gate that changes nothing, a phase under a control included."))

(defmethod print-object ((operation quantum-operation) stream)
  "Print the numbers of qubits and outcomes."
  (print-unreadable-object (operation stream :type t :identity t)
    (format stream "on ~D qubit~:P, ~D outcome~:P" (quantum-operation-qubits operation)
            (length (quantum-operation-maps operation)))))

(defmethod print-object ((gate gate) stream)
  "Print the number of qubits."
  (print-unreadable-object (gate stream :type t :identity t)
    (format stream "on ~D qubit~:P" (gate-qubits gate))))

(defgeneric gate-adjoint (gate)
  (:documentation "The gate that undoes GATE, its phase included. It has the class and the
GATE-ERROR-BOUND of GATE."))

(defgeneric gate-conjugate (gate)
  (:documentation "The gate whose matrix has the complex conjugate of each entry of that of GATE, in
the same place. It is GATE-ADJOINT with rows and columns exchanged, so it undoes GATE only when the
matrix is symmetric. It has the class and the GATE-ERROR-BOUND of GATE."))

(defgeneric controlled-gate (gate &optional controls)
  (:documentation "GATE with CONTROLS controls, 1 by default, on the qubits before its own. It
acts when all of them are 1, and has the class and the GATE-ERROR-BOUND of GATE. Signals
INEXACT-OPERATION when the unitary matrix of GATE is not exact, as for a gate with the unitary matrix
#2A((1 2) (-2 1)) over the root of 5."))

;;; Matrices

(defun %tabulated (rows columns function)
  "The ROWS by COLUMNS matrix of the values of FUNCTION on a row and a column."
  (let ((matrix (make-array (list rows columns))))
    (dotimes (i rows matrix)
      (dotimes (j columns)
        (setf (aref matrix i j) (funcall function i j))))))

(defun %combined (x a y b)
  "The matrix X A + Y B, for numbers X and Y and matrices of one size."
  (%tabulated (array-dimension a 0) (array-dimension a 1)
              (lambda (i j)
                (exact-sum (exact-product x (aref a i j)) (exact-product y (aref b i j))))))

(defun %times (number matrix)
  "NUMBER times MATRIX."
  (%tabulated (array-dimension matrix 0) (array-dimension matrix 1)
              (lambda (i j) (exact-product number (aref matrix i j)))))

(defun %unit-matrix (size)
  "The matrix 1 of SIZE rows."
  (%tabulated size size (lambda (i j) (if (= i j) 1 0))))

(defun %same-matrix-p (a b)
  "True if the matrices A and B of one size have equal entries."
  (dotimes (k (array-total-size a) t)
    (unless (exact-equal-p (row-major-aref a k) (row-major-aref b k)) (return nil))))

(defun %adjoint (matrix)
  "The conjugate transpose of MATRIX."
  (%tabulated (array-dimension matrix 1) (array-dimension matrix 0)
              (lambda (i j) (exact-conjugate (aref matrix j i)))))

(defun %conjugate (matrix)
  "MATRIX with the complex conjugate of each entry."
  (%tabulated (array-dimension matrix 0) (array-dimension matrix 1)
              (lambda (i j) (exact-conjugate (aref matrix i j)))))

(defun %zero-matrix-p (matrix)
  "True if every entry of MATRIX is 0."
  (dotimes (k (array-total-size matrix) t)
    (unless (%zero-p (row-major-aref matrix k)) (return nil))))

(defun %scalar-matrix (number)
  "NUMBER times the 2 by 2 matrix 1."
  (%tabulated 2 2 (lambda (i j) (if (= i j) number 0))))

(defun %block (matrix k)
  "The K-th quarter of MATRIX, counted along the rows."
  (let ((half (floor (array-dimension matrix 0) 2)))
    (multiple-value-bind (row column) (floor k 2)
      (%tabulated half half (lambda (i j)
                              (aref matrix (+ i (* row half)) (+ j (* column half))))))))

(defparameter *is-1* (%tabulated 2 2 (lambda (i j) (if (= 1 i j) 1 0)))
  "The projection onto |1>, which a control asks for.")

;;; From a matrix to terms
;;;
;;; The matrix of n qubits has four blocks, one for each entry of a 2 by 2 matrix on its
;;; first qubit. In a basis B1 ... Br of the span of the blocks, r being 4 at most, it
;;; is the sum of Ak (x) Bk, and each Bk is written that way in turn. The basis comes
;;; from the blocks by taking multiples of earlier ones off, which leaves few terms: two for
;;; a turn with controls, 1 + P (x) (U - 1).

(defun %spanned (blocks)
  "Matrices B1 ... Br, a basis of the span of BLOCKS, as a list of lists (A B). The K-th of
BLOCKS is the sum of the K-th entries of the 2 by 2 matrices A, each times its B."
  (let ((spanned '()))                  ; lists (A B PIVOT), B being 1 at its PIVOT
    (loop for rest in blocks
          for k from 0
          do (loop for (a b pivot) in spanned
                   for number = (row-major-aref rest pivot)
                   do (setf (row-major-aref a k) number
                            rest (%combined 1 rest (exact-product -1 number) b)))
             (unless (%zero-matrix-p rest)
               (let* ((pivot (loop for index from 0
                                   unless (%zero-p (row-major-aref rest index)) return index))
                      (number (row-major-aref rest pivot))
                      (a (make-array '(2 2) :initial-element 0)))
                 (setf (row-major-aref a k) number
                       spanned (append spanned
                                       (list (list a (%times (exact-quotient 1 number) rest)
                                                   pivot)))))))
    (loop for (a b) in spanned collect (list a b))))

(defun %scaled-term (number term)
  "NUMBER times TERM."
  (cond ((%one-p number) term)
        ((null term) (list (cons 0 (%scalar-matrix number))))
        (t (destructuring-bind ((qubit . matrix) &rest others) term
             (acons qubit (%times number matrix) others)))))

(defun %scalar-of (matrix)
  "The number that the 2 by 2 MATRIX is times 1, or NIL."
  (let ((number (aref matrix 0 0)))
    (and (%same-matrix-p matrix (%scalar-matrix number)) number)))

(defun %product-terms (matrix qubit)
  "MATRIX as a list of terms on QUBIT and the qubits after it. A term leaves a qubit out
where it is a number, and has that number somewhere else."
  (flet ((with-part (part term)
           (let ((number (%scalar-of part)))
             (if number (%scaled-term number term) (acons qubit part term)))))
    (cond ((%zero-matrix-p matrix) '())
          ((= 2 (array-dimension matrix 0)) (list (with-part matrix '())))
          (t (loop for (a b) in (%spanned (loop for k below 4 collect (%block matrix k)))
                   append (loop for term in (%product-terms b (1+ qubit))
                                collect (with-part a term)))))))

;;; Making gates

(defun %gate (class qubits terms matrix error-bound)
  "An instance of CLASS, the gate with TERMS on QUBITS qubits and with ERROR-BOUND. Refuses MATRIX,
from which the TERMS come, unless they are a multiple of a unitary matrix."
  (let* ((map (make-linear-map (make-list qubits :initial-element 2) terms))
         (factor (unitary-factor map)))
    (unless factor
      (%refuse matrix "it is no multiple of a unitary matrix"))
    (make-instance class :qubits qubits
                         :map map
                         :error-bound error-bound
                         :maps (list (cons (exact-quotient 1 factor) map)))))

(defun %gate-class (matrix)
  "The name of the most specific class for the gate with MATRIX, a multiple of a unitary
matrix."
  (let* ((size (array-dimension matrix 0))
         (places (loop for i below size
                       append (loop for j below size
                                    unless (%zero-p (aref matrix i j)) collect (cons i j))))
         (entries (loop for (i . j) in places collect (aref matrix i j)))
         (monomial (= size (length places)))
         (diagonal (loop for (i . j) in places always (= i j)))
         (even (and entries
                    (%real-p (first entries))
                    (plusp (exact-sign (first entries)))
                    (every (lambda (entry) (exact-equal-p entry (first entries))) entries))))
    (cond ((and diagonal even) 'identity-gate)
          (diagonal 'diagonal-gate)
          ((and monomial even) 'permutation-gate)
          (monomial 'monomial-gate)
          (t 'gate))))

(defun %check-exact-entries (matrix)
  "Signal an error unless every entry of the array MATRIX is an exact number."
  (dotimes (k (array-total-size matrix))
    (let ((entry (row-major-aref matrix k)))
      (unless (typep entry 'root-two-number)
        (unless (numberp entry)
          (%refuse matrix "its entry ~S is no number" entry))
        ;; Clasp takes a complex float for a (COMPLEX RATIONAL), so ask for each part.
        (unless (and (rationalp (realpart entry)) (rationalp (imagpart entry)))
          (%refuse-inexact matrix "its entry ~S is not exact: give ~A" entry
                           "rational numbers, complex ones with rational parts, or those of MAKE-ROOT-TWO-NUMBER"))))))

(defun %check-matrix (matrix)
  "Signal an error unless MATRIX is a square matrix of exact numbers for some qubits. Return the
number of qubits."
  (unless (and (arrayp matrix)
               (= 2 (array-rank matrix))
               (= (array-dimension matrix 0) (array-dimension matrix 1))
               (< 1 (array-dimension matrix 0))
               (= 1 (logcount (array-dimension matrix 0))))
    (%refuse matrix "a matrix has 2 rows and columns for one qubit, 4 for two, and so on"))
  (%check-exact-entries matrix)
  (1- (integer-length (array-dimension matrix 0))))

(defun make-gate (matrix &key (error-bound 0))
  "The gate with MATRIX or a positive multiple of it, as an instance of the most specific
class of gates. MATRIX has 2 rows and columns for one qubit, 4 for two and so on, qubit 0
being the leftmost bit of a row's number, and its entries are rational or complex rational, or
numbers of MAKE-ROOT-TWO-NUMBER of HYPERLATTICES. When MATRIX stands for one that is not exact,
ERROR-BOUND is the most that this changes any probability, a rational: see GATE-ERROR-BOUND.
Signals an OPERATION-ERROR when MATRIX is no multiple of a unitary matrix."
  (unless (typep error-bound '(rational 0))
    (%refuse error-bound "a bound on the error of a gate is a rational, 0 or more"))
  (let ((qubits (%check-matrix matrix)))
    (%gate (%gate-class matrix) qubits (%product-terms matrix 0) matrix error-bound)))

;;; Gates from gates
;;;
;;; The adjoint of a matrix with one entry in each row and column has the same form, and so has
;;; its conjugate, and likewise for the other classes. With controls the matrix has the block of the gate and 1 on
;;; the rest of the diagonal. So neither changes the class.

(defun %gate-by-parts (gate function)
  "The gate whose map has FUNCTION of each matrix in the terms of GATE."
  (%gate (class-of gate) (gate-qubits gate)
         (loop for term in (linear-map-terms (gate-map gate))
               collect (loop for (qubit . matrix) in term
                             collect (cons qubit (funcall function matrix))))
         gate
         (gate-error-bound gate)))

(defmethod gate-adjoint ((gate gate))
  "Take the adjoint of each matrix."
  (%gate-by-parts gate #'%adjoint))

(defmethod gate-conjugate ((gate gate))
  "Take the conjugate of each matrix."
  (%gate-by-parts gate #'%conjugate))

(defun %terms-matrix (terms qubits)
  "The matrix of TERMS on QUBITS qubits."
  (%tabulated
   (expt 2 qubits) (expt 2 qubits)
   (lambda (i j)
     (%sum
      (loop for term in terms
            collect (loop with product = 1
                          for qubit below qubits
                          for bit = (byte 1 (- qubits 1 qubit))
                          for row = (ldb bit i)
                          for column = (ldb bit j)
                          for part = (assoc qubit term)
                          until (eql 0 product)
                          do (setf product
                                   (cond (part (exact-product product (aref (cdr part) row column)))
                                         ((= row column) product)
                                         (t 0)))
                          finally (return product)))))))

(defun %minus-one (terms qubits)
  "TERMS on QUBITS qubits, less 1. A gate with controls has the term 1. Without it the matrix
is written out, and is no larger than one that was given to MAKE-GATE."
  (if (member '() terms)
      (remove '() terms :count 1)
      (%product-terms (%combined 1 (%terms-matrix terms qubits)
                                 -1 (%unit-matrix (expt 2 qubits)))
                      0)))

(defmethod controlled-gate ((gate gate) &optional (controls 1))
  "1 + P (x) (U - 1), for the unitary matrix U and the event P that all controls are 1."
  (unless (typep controls '(integer 1))
    (%refuse controls "a number of controls is a positive integer"))
  ;; With a control the size of the matrix shows, and has to be 1.
  (let ((root (%exact-root (unitary-factor (gate-map gate))))
        (all-1 (loop for qubit below controls collect (cons qubit *is-1*)))
        (terms (linear-map-terms (gate-map gate))))
    (unless root
      (%refuse-inexact gate "with a control the gate needs a root that is not exact"))
    (%gate (class-of gate) (+ controls (gate-qubits gate))
           (cons '()
                 (loop with scale = (exact-quotient 1 root)
                       for term in (%minus-one (loop for term in terms
                                                     collect (%scaled-term scale term))
                                               (gate-qubits gate))
                       collect (append all-1
                                       (loop for (qubit . matrix) in term
                                             collect (cons (+ controls qubit) matrix)))))
           gate
           (gate-error-bound gate))))
