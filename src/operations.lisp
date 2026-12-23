;;;; src/operations.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Quantum gates as linear maps over the complex rationals.
;;;;
;;;; An operation is a list (NAME QUBIT... ANGLE...), as the photonic back end
;;;; takes them.  An event does not show a factor, so a gate is exact as soon as
;;;; some multiple of its matrix has complex rational entries.  The multiple kept
;;;; here is always a positive one, so that the phase is the gate's own.  That is
;;;; what a controlled gate needs, since a control makes the phase show.
;;;;
;;;; Between the matrices and the linear map, a gate is a sum: a list of terms
;;;; (NUMBER (QUBIT . MATRIX)...), each a number times a product of 2 by 2
;;;; matrices, with 1 on every other qubit.

(in-package #:blackfire/register)

;;; Conditions

(define-condition operation-error (error)
  ((operation :initarg :operation :reader operation-error-operation
              :documentation "The operation, or other argument, that was refused.")
   (reason :initarg :reason :reader operation-error-reason
           :documentation "Why, as a string."))
  (:report (lambda (condition stream)
             (format stream "The register refused ~S: ~A"
                     (operation-error-operation condition)
                     (operation-error-reason condition))))
  (:documentation "Signalled for an operation, a circuit or a number of qubits that a
register can't use."))

(define-condition inexact-operation (operation-error)
  ()
  (:documentation "Signalled for a gate that has no multiple with complex rational entries,
such as T, or a turn by an angle in radians."))

(defun %refuse (operation control &rest arguments)
  "Signal an OPERATION-ERROR about OPERATION."
  (error 'operation-error :operation operation
                          :reason (apply #'format nil control arguments)))

(defun %refuse-inexact (operation control &rest arguments)
  "Signal an INEXACT-OPERATION about OPERATION."
  (error 'inexact-operation :operation operation
                            :reason (apply #'format nil control arguments)))

(defun %proper-list-p (object)
  "True if OBJECT is a list that ends in NIL."
  (and (listp object)
       (handler-case (list-length object) (type-error () nil))
       t))

;;; Angles
;;;
;;; A turn by the angle A shows cos(A/2) and sin(A/2), up to a positive factor. Here
;;; an angle is a list of two rationals (C S) in that proportion, with C at least 0.

(defun %half-angle (angle operation)
  "The list (C S) for ANGLE, an argument of OPERATION."
  (cond ((and (realp angle) (zerop angle)) '(1 0))
        ((eq angle :half-turn) '(0 1))
        ((and (%proper-list-p angle)
              (= 2 (length angle))
              (eq :half-tangent (first angle))
              (rationalp (second angle)))
         (list 1 (second angle)))
        ((realp angle)
         (%refuse-inexact operation "no turn by ~S radians is exact: give ~A" angle
                          "(:half-tangent T), for the angle A with tan(A/2) = T, a rational, or :half-turn"))
        (t (%refuse operation "~S is no angle: an angle is ~A" angle
                    "(:half-tangent T), for a rational T, :half-turn or 0"))))

(defun %cosine (half-angle)
  "The cosine of the whole angle."
  (destructuring-bind (c s) half-angle
    (/ (- (* c c) (* s s)) (+ (* c c) (* s s)))))

(defun %sine (half-angle)
  "The sine of the whole angle."
  (destructuring-bind (c s) half-angle
    (/ (* 2 c s) (+ (* c c) (* s s)))))

(defun %unit (half-angle)
  "exp(i A), for the whole angle A."
  (complex (%cosine half-angle) (%sine half-angle)))

;;; Matrices

(defun %matrix (a b c d)
  "The matrix with the rows A B and C D."
  (make-array '(2 2) :initial-contents (list (list a b) (list c d))))

(defun %combined (x a y b)
  "The matrix X A + Y B, for numbers X and Y."
  (let ((sum (make-array '(2 2))))
    (dotimes (k 4 sum)
      (setf (row-major-aref sum k)
            (+ (* x (row-major-aref a k)) (* y (row-major-aref b k)))))))

(defparameter *identity* (%matrix 1 0 0 1)
  "The matrix 1.")

(defparameter *pauli-x* (%matrix 0 1 1 0)
  "Pauli X.")

(defparameter *pauli-y* (%matrix 0 #C(0 -1) #C(0 1) 0)
  "Pauli Y.")

(defparameter *pauli-z* (%matrix 1 0 0 -1)
  "Pauli Z.")

(defparameter *is-1* (%matrix 0 0 0 1)
  "The projection onto |1>, which a control asks for.")

(defparameter *gates*
  '((:id 1 0) (:x 1 0) (:y 1 0) (:z 1 0) (:h 1 0) (:s 1 0) (:sdg 1 0) (:sqrt-x 1 0)
    (:phase 1 1) (:rx 1 1) (:ry 1 1) (:rz 1 1) (:u3 1 3)
    (:swap 2 0) (:sqrt-swap 2 0) (:ising 2 1) (:cnot 2 0) (:cz 2 0) (:barenco 2 3)
    (:toffoli 3 0) (:fredkin 3 0) (:nand 3 0) (:deutsch 3 1))
  "The name of each exact gate, its number of qubits and its number of angles.")

(defun gate-names ()
  "The names of the exact gates, as a fresh list. The name :CONTROLLED, which adds
controls to one of them, is not among them."
  (mapcar #'first *gates*))

(defun %one-qubit-matrix (name angles)
  "A positive multiple of the matrix of the gate NAME on one qubit, for ANGLES as
%HALF-ANGLE returns them."
  (destructuring-bind (&optional (theta '(1 0)) (phi '(1 0)) (lam '(1 0))) angles
    (destructuring-bind (c s) theta
      (ecase name
        (:id *identity*)
        (:x *pauli-x*)
        (:y *pauli-y*)
        (:z *pauli-z*)
        (:h (%matrix 1 1 1 -1))
        (:s (%matrix 1 0 0 #C(0 1)))
        (:sdg (%matrix 1 0 0 #C(0 -1)))
        (:sqrt-x (%matrix #C(1/2 1/2) #C(1/2 -1/2) #C(1/2 -1/2) #C(1/2 1/2)))
        (:phase (%matrix 1 0 0 (%unit theta)))
        (:rx (%matrix c (complex 0 (- s)) (complex 0 (- s)) c))
        (:ry (%matrix c (- s) s c))
        (:rz (%matrix (complex c (- s)) 0 0 (complex c s)))
        (:u3 (%matrix c (- (* (%unit lam) s))
                      (* (%unit phi) s) (* (%unit phi) (%unit lam) c)))))))

;;; Sums

(defun %one-qubit-sum (matrix qubit)
  "The sum of the one term MATRIX on QUBIT."
  (list (list 1 (cons qubit matrix))))

(defun %pauli-sum (one xx yy zz a b)
  "ONE + XX X(x)X + YY Y(x)Y + ZZ Z(x)Z on the qubits A and B, without the terms that
are 0."
  (remove 0 (list (list one)
                  (list xx (cons a *pauli-x*) (cons b *pauli-x*))
                  (list yy (cons a *pauli-y*) (cons b *pauli-y*))
                  (list zz (cons a *pauli-z*) (cons b *pauli-z*)))
          :key #'first))

(defun %minus-one (sum)
  "SUM - 1. A sum of one matrix stays one, which keeps a controlled gate at two terms."
  (let ((scalar (find 1 sum :key #'length)))
    (cond ((and (null (rest sum)) (= 2 (length (first sum))))
           (destructuring-bind (number (qubit . matrix)) (first sum)
             (%one-qubit-sum (%combined number matrix -1 *identity*) qubit)))
          (scalar (cons (list (1- (first scalar))) (remove scalar sum)))
          (t (cons (list -1) sum)))))

(defun %controlled-sum (controls sum)
  "1 + P (x) (SUM - 1), for the event P that all CONTROLS are 1."
  (cons (list 1)
        (loop for (number . parts) in (%minus-one sum)
              collect (list* number
                             (append (loop for qubit in controls collect (cons qubit *is-1*))
                                     parts)))))

(defun %gate-sum (name qubits angles)
  "A positive multiple of the gate NAME on the list QUBITS, as a sum."
  (destructuring-bind (a &optional b c) qubits
    (case name
      (:swap (%pauli-sum 1/2 1/2 1/2 1/2 a b))
      ;; The root of SWAP is 1 on symmetric vectors and i on the others.
      (:sqrt-swap (%pauli-sum #C(3/4 1/4) #C(1/4 -1/4) #C(1/4 -1/4) #C(1/4 -1/4) a b))
      (:ising (destructuring-bind ((c s)) angles
                (%pauli-sum c (complex 0 (- s)) 0 0 a b)))
      (:cnot (%controlled-sum (list a) (%one-qubit-sum *pauli-x* b)))
      (:cz (%controlled-sum (list a) (%one-qubit-sum *pauli-z* b)))
      (:barenco (destructuring-bind (phi alpha theta) angles
                  (let ((diagonal (* (%unit alpha) (%cosine theta)))
                        (other (* #C(0 -1) (%unit alpha) (%sine theta))))
                    (%controlled-sum
                     (list a)
                     (%one-qubit-sum (%matrix diagonal (* other (conjugate (%unit phi)))
                                              (* other (%unit phi)) diagonal)
                                     b)))))
      (:toffoli (%controlled-sum (list a b) (%one-qubit-sum *pauli-x* c)))
      (:fredkin (%controlled-sum (list a) (%gate-sum :swap (list b c) '())))
      ;; Toffoli and then X on its target.
      (:nand (list (list 1 (cons c *pauli-x*))
                   (list 1 (cons a *is-1*) (cons b *is-1*)
                         (cons c (%combined 1 *identity* -1 *pauli-x*)))))
      (:deutsch (destructuring-bind (theta) angles
                  (let ((diagonal (complex 0 (%cosine theta)))
                        (other (%sine theta)))
                    (%controlled-sum (list a b)
                                     (%one-qubit-sum (%matrix diagonal other other diagonal) c)))))
      (t (%one-qubit-sum (%one-qubit-matrix name angles) a)))))

(defun %sum-map (sum count)
  "SUM as a linear map of COUNT qubits."
  (make-linear-map (make-list count :initial-element 2)
                   (loop for (number . parts) in sum
                         collect (destructuring-bind ((qubit . matrix) &rest others)
                                     (or parts (list (cons 0 *identity*)))
                                   (cons (cons qubit (%combined number matrix 0 matrix))
                                         others)))))

;;; Operations

(defun %rational-root (number)
  "The root of the positive rational NUMBER, or NIL if it is not rational."
  (let ((root (/ (isqrt (numerator number)) (isqrt (denominator number)))))
    (and (= number (* root root)) root)))

(defun %check-qubits (qubits operation count)
  "Signal an error unless QUBITS are different numbers of the COUNT qubits."
  (dolist (qubit qubits)
    (unless (typep qubit `(integer 0 (,count)))
      (%refuse operation "~S is no qubit: the qubits are the integers from 0 below ~D"
               qubit count)))
  (unless (= (length qubits) (length (remove-duplicates qubits)))
    (%refuse operation "it names one qubit twice")))

(defun %controlled-operation-sum (operation count)
  "The sum and the qubits of OPERATION, (:CONTROLLED CONTROLS OPERATION)."
  (unless (and (= 3 (length operation))
               (%proper-list-p (second operation))
               (second operation))
    (%refuse operation "a controlled operation is (:controlled (QUBIT...) OPERATION)"))
  (destructuring-bind (controls inner) (rest operation)
    (multiple-value-bind (sum qubits) (%operation-sum inner count)
      (let ((all (append controls qubits)))
        (%check-qubits all operation count)
        ;; With a control the size of the matrix shows, and has to be 1.
        (let ((root (%rational-root (unitary-factor (%sum-map sum count)))))
          (unless root
            (%refuse-inexact operation "with a control, ~S needs a root that is not rational"
                             inner))
          (values (%controlled-sum controls
                                   (loop for (number . parts) in sum
                                         collect (cons (/ number root) parts)))
                  all))))))

(defun %operation-sum (operation count)
  "The sum of OPERATION on COUNT qubits, and as a second value the list of the qubits it
names. Signals an OPERATION-ERROR when it is malformed or not exact."
  (unless (and (consp operation) (%proper-list-p operation))
    (%refuse operation "an operation is a list (NAME QUBIT... ANGLE...)"))
  (when (eq :controlled (first operation))
    (return-from %operation-sum (%controlled-operation-sum operation count)))
  (when (member (first operation) '(:t :tdg))
    (%refuse-inexact operation "T needs the root of 2, which no multiple of its matrix avoids"))
  (destructuring-bind (&optional name (arity 0) (angles 0)) (assoc (first operation) *gates*)
    (unless name
      (%refuse operation "there is no gate of that name: the gates are ~{~S~^ ~}, and ~A"
               (gate-names) ":controlled adds controls to one"))
    (unless (= (length (rest operation)) (+ arity angles))
      (%refuse operation "~S takes ~D qubit~:P and ~D angle~:P" name arity angles))
    (let ((qubits (subseq operation 1 (1+ arity))))
      (%check-qubits qubits operation count)
      (values (%gate-sum name qubits
                         (loop for angle in (nthcdr (1+ arity) operation)
                               collect (%half-angle angle operation)))
              qubits))))

(defun %check-count (count)
  "Signal an error unless COUNT is a number of qubits."
  (unless (typep count '(integer 1))
    (%refuse count "a number of qubits is a positive integer")))

(defun %operation-map (operation count)
  "The linear map of OPERATION, a gate, on COUNT qubits."
  (%sum-map (values (%operation-sum operation count)) count))

(defun operation-maps (operation qubits)
  "The linear maps of OPERATION on a register of QUBITS qubits, as a fresh list of
conses (WEIGHT . MAP). The state R goes to the sum of the WEIGHT K R K*, over the maps
K. A gate has one map, and its weight is 1 over the UNITARY-FACTOR of the map."
  (%check-count qubits)
  (let ((map (%operation-map operation qubits)))
    (list (cons (/ (unitary-factor map)) map))))
