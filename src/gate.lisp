;;;; src/gate.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Quantum gates as objects. A gate holds a linear map on qubits 0, 1 ... of its
;;;; own, made and checked once, and an operation puts that map on qubits of a register.
;;;;
;;;; An event does not show a factor, so a gate is exact as soon as some multiple of
;;;; its matrix has complex rational entries. The multiple is always a positive one,
;;;; so that the phase is the gate's own. That is what a controlled gate needs, since
;;;; a control makes the phase show.
;;;;
;;;; A map is a list of terms, each a list of conses (QUBIT . MATRIX) with 2 by 2
;;;; matrices, and 1 on the qubits that it leaves out. The empty term is 1.

(in-package #:blackfire/register)

;;; The classes, by the matrix: how a gate acts on the basis states

(defclass gate ()
  ((qubits :initarg :qubits :reader gate-qubits
           :documentation "The number of qubits that the gate acts on.")
   (map :initarg :map :reader gate-map
        :documentation "The linear map, on that many factors of dimension 2."))
  (:documentation "A quantum gate: a positive multiple of a unitary matrix, with complex
rational entries. Make instances with MAKE-GATE, or get one by its name with FIND-GATE."))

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

(defmethod print-object ((gate gate) stream)
  "Print the number of qubits."
  (print-unreadable-object (gate stream :type t :identity t)
    (format stream "on ~D qubit~:P" (gate-qubits gate))))

(defgeneric gate-adjoint (gate)
  (:documentation "The gate that undoes GATE, its phase included. It has the class of GATE."))

(defgeneric controlled-gate (gate &optional controls)
  (:documentation "GATE with CONTROLS controls, 1 by default, on the qubits before its own. It
acts when all of them are 1, and has the class of GATE. Signals INEXACT-OPERATION when the
unitary matrix of GATE is not complex rational, as for Hadamard."))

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
              (lambda (i j) (+ (* x (aref a i j)) (* y (aref b i j))))))

(defun %adjoint (matrix)
  "The conjugate transpose of MATRIX."
  (%tabulated (array-dimension matrix 1) (array-dimension matrix 0)
              (lambda (i j) (conjugate (aref matrix j i)))))

(defun %zero-matrix-p (matrix)
  "True if every entry of MATRIX is 0."
  (dotimes (k (array-total-size matrix) t)
    (unless (zerop (row-major-aref matrix k)) (return nil))))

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
;;; is the sum of Ak (x) Bk, and each Bk is written that way in turn. Fewer terms make
;;; a faster map, and taking 1 (x) B off first, for a matrix B on the last qubit, often
;;; saves some: a gate with controls then has two.

(defun %spanned (blocks)
  "Matrices B1 ... Br, a basis of the span of BLOCKS, as a list of lists (A B). The K-th of
BLOCKS is the sum of the K-th entries of the 2 by 2 matrices A, each times its B."
  (let ((spanned '()))                  ; lists (A B PIVOT), B being 1 at its PIVOT
    (loop for rest in blocks
          for k from 0
          do (loop for (a b pivot) in spanned
                   for number = (row-major-aref rest pivot)
                   do (setf (row-major-aref a k) number
                            rest (%combined 1 rest (- number) b)))
             (unless (%zero-matrix-p rest)
               (let* ((pivot (loop for index from 0
                                   unless (zerop (row-major-aref rest index)) return index))
                      (number (row-major-aref rest pivot))
                      (a (make-array '(2 2) :initial-element 0)))
                 (setf (row-major-aref a k) number
                       spanned (append spanned
                                       (list (list a (%combined (/ number) rest 0 rest)
                                                   pivot)))))))
    (loop for (a b) in spanned collect (list a b))))

(defun %product-terms (matrix qubit)
  "MATRIX as a list of terms on QUBIT and the qubits after it."
  (cond ((%zero-matrix-p matrix) '())
        ((= 2 (array-dimension matrix 0)) (list (list (cons qubit matrix))))
        (t (loop for (a b) in (%spanned (loop for k below 4 collect (%block matrix k)))
                 append (loop for term in (%product-terms b (1+ qubit))
                              collect (cons (cons qubit a) term))))))

(defun %terms-beside (matrix part qubits)
  "MATRIX, on QUBITS qubits, as terms of which the first is PART on the last qubit."
  (let ((rest (%tabulated (array-dimension matrix 0) (array-dimension matrix 1)
                          (lambda (i j)
                            (multiple-value-bind (i-before i-last) (floor i 2)
                              (multiple-value-bind (j-before j-last) (floor j 2)
                                (if (= i-before j-before)
                                    (- (aref matrix i j) (aref part i-last j-last))
                                    (aref matrix i j))))))))
    (cons (if (equalp part (%scalar-matrix 1)) '() (list (cons (1- qubits) part)))
          (%product-terms rest 0))))

(defun %matrix-terms (matrix qubits)
  "MATRIX, on QUBITS qubits, as terms, the shortest list of four that are tried."
  (if (= 1 qubits)
      (%product-terms matrix 0)
      (let* ((size (array-dimension matrix 0))
             (mean (/ (loop for i below size sum (aref matrix i i)) size))
             (corner (%tabulated 2 2 (lambda (i j) (aref matrix i j))))
             (parts (remove-if #'%zero-matrix-p
                               (list (%scalar-matrix 1) (%scalar-matrix mean) corner)))
             (tried (append (loop for part in parts
                                  collect (%terms-beside matrix part qubits))
                            (list (%product-terms matrix 0)))))
        (reduce (lambda (best terms) (if (< (length terms) (length best)) terms best))
                tried))))

;;; Making gates

(defun %gate (class qubits terms)
  "An instance of CLASS, the gate with TERMS on QUBITS qubits."
  (make-instance class :qubits qubits
                       :map (make-linear-map (make-list qubits :initial-element 2) terms)))

(defun %gate-class (matrix)
  "The name of the most specific class for the gate with MATRIX, a multiple of a unitary
matrix."
  (let* ((size (array-dimension matrix 0))
         (places (loop for i below size
                       append (loop for j below size
                                    unless (zerop (aref matrix i j)) collect (cons i j))))
         (entries (loop for (i . j) in places collect (aref matrix i j)))
         (monomial (= size (length places)))
         (diagonal (loop for (i . j) in places always (= i j)))
         (even (and (realp (first entries))
                    (plusp (first entries))
                    (every (lambda (entry) (= entry (first entries))) entries))))
    (cond ((and diagonal even) 'identity-gate)
          (diagonal 'diagonal-gate)
          ((and monomial even) 'permutation-gate)
          (monomial 'monomial-gate)
          (t 'gate))))

(defun %check-matrix (matrix)
  "Signal an error unless MATRIX is a square matrix of exact numbers for some qubits."
  (unless (and (arrayp matrix)
               (= 2 (array-rank matrix))
               (= (array-dimension matrix 0) (array-dimension matrix 1))
               (< 1 (array-dimension matrix 0))
               (= 1 (logcount (array-dimension matrix 0))))
    (%refuse matrix "the matrix of a gate has 2 rows and columns for one qubit, 4 for two, and so on"))
  (dotimes (k (array-total-size matrix))
    (let ((entry (row-major-aref matrix k)))
      (unless (numberp entry)
        (%refuse matrix "its entry ~S is no number" entry))
      (unless (typep entry '(or rational (complex rational)))
        (%refuse-inexact matrix "its entry ~S is not exact: give rational numbers, and complex ones with rational parts"
                         entry)))))

(defun make-gate (matrix)
  "The gate with MATRIX or a positive multiple of it, as an instance of the most specific
class of gates. MATRIX has 2 rows and columns for one qubit, 4 for two and so on, qubit 0
being the leftmost bit of a row's number, and its entries are rational or complex rational.
Signals an OPERATION-ERROR when it is no multiple of a unitary matrix."
  (%check-matrix matrix)
  (let* ((qubits (1- (integer-length (array-dimension matrix 0))))
         (gate (%gate (%gate-class matrix) qubits (%matrix-terms matrix qubits))))
    (unless (unitary-factor (gate-map gate))
      (%refuse matrix "it is no multiple of a unitary matrix"))
    gate))

;;; Gates from gates
;;;
;;; The adjoint of a matrix with one entry in each row and column has the same form, and
;;; so for the other classes. With controls the matrix has the block of the gate and 1 on
;;; the rest of the diagonal. So neither changes the class.

(defmethod gate-adjoint ((gate gate))
  "Take the adjoint of each matrix."
  (%gate (class-of gate) (gate-qubits gate)
         (loop for term in (linear-map-terms (gate-map gate))
               collect (loop for (qubit . matrix) in term
                             collect (cons qubit (%adjoint matrix))))))

(defun %rational-root (number)
  "The root of the positive rational NUMBER, or NIL if it is not rational."
  (let ((root (/ (isqrt (numerator number)) (isqrt (denominator number)))))
    (and (= number (* root root)) root)))

(defun %scaled-term (number term)
  "NUMBER times TERM."
  (destructuring-bind (&optional (first (cons 0 (%scalar-matrix 1))) &rest others) term
    (destructuring-bind (qubit . matrix) first
      (acons qubit (%combined number matrix 0 matrix) others))))

(defun %minus-one (terms)
  "TERMS less 1. A term on at most one qubit takes it in, so that a controlled gate has as
few terms as it can."
  (let ((term (or (member '() terms) (member 1 terms :key #'length))))
    (cond ((null term) (cons (%scaled-term -1 '()) terms))
          ((null (first term)) (append (ldiff terms term) (rest term)))
          (t (destructuring-bind ((qubit . matrix)) (first term)
               (let ((less (%combined 1 matrix -1 (%scalar-matrix 1))))
                 (append (ldiff terms term)
                         (unless (%zero-matrix-p less) (list (list (cons qubit less))))
                         (rest term))))))))

(defmethod controlled-gate ((gate gate) &optional (controls 1))
  "1 + P (x) (U - 1), for the unitary matrix U and the event P that all controls are 1."
  (unless (typep controls '(integer 1))
    (%refuse controls "a number of controls is a positive integer"))
  ;; With a control the size of the matrix shows, and has to be 1.
  (let ((root (%rational-root (unitary-factor (gate-map gate))))
        (all-1 (loop for qubit below controls collect (cons qubit *is-1*))))
    (unless root
      (%refuse-inexact gate "with a control the gate needs a root that is not rational"))
    (%gate (class-of gate) (+ controls (gate-qubits gate))
           (cons '()
                 (loop for term in (%minus-one (loop for term in (linear-map-terms (gate-map gate))
                                                     collect (if (= 1 root)
                                                                 term
                                                                 (%scaled-term (/ root) term))))
                       collect (append all-1
                                       (loop for (qubit . matrix) in term
                                             collect (cons (+ controls qubit) matrix))))))))
