;;;; src/gates.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The gates by name, one method on FIND-GATE for each. A gate without angles is made once,
;;;; when this file is loaded, and one with angles when it is asked for.

(in-package #:blackfire/quantum-register)

(defgeneric find-gate (name &rest angles)
  (:documentation "The gate NAME, for ANGLES if it takes any. A gate is a name of itself. A
method with an EQL specializer on NAME adds a gate, and one that takes angles also needs a
method on GATE-ANGLE-COUNT. Signals an OPERATION-ERROR for an unknown name or a wrong angle,
and INEXACT-OPERATION for an angle that is not exact and has no tolerance."))

(defgeneric gate-angle-count (name)
  (:documentation "The number of angles that the gate NAME takes, 0 unless a method says more. An
operation needs it to tell its angles from its qubits.")
  (:method (name)
    "No angles."
    (declare (ignore name))
    0))

(defparameter *gate-names*
  '(:id :x :y :z :h :s :sdg :t :tdg :sqrt-x :phase :rx :ry :rz :u :u3 :u-theta :u2 :swap :sqrt-swap :ising
    :cnot :cz :ch :barenco :toffoli :fredkin :nand :deutsch)
  "The names of the gates in this file.")

(defparameter *noise-names*
  '(:bit-flip :phase-flip :bit-phase-flip :depolarize :reset :damp :lose)
  "The names of the noise in noise.lisp.")

(defun gate-names ()
  "The names of the gates of this library, as a fresh list. A gate that a method on
FIND-GATE added elsewhere is not among them, nor are :CONTROLLED, which adds controls to a
gate, :ADJOINT, which undoes one, and :CONJUGATE, which takes the complex conjugate of one."
  (copy-list *gate-names*))

(defun noise-names ()
  "The names of the noise of this library, as a fresh list. A name that a method on
FIND-OPERATION added elsewhere is not among them."
  (copy-list *noise-names*))

;;; Angles, as lists (C S ERROR) from %HALF-ANGLE

(defun %half-angles (name angles &optional length-shows)
  "The lists (C S ERROR) for ANGLES. Signals an OPERATION-ERROR unless there are as many as the gate
NAME takes. LENGTH-SHOWS has a true value for each angle whose C and S are entries of the matrix as
they are, so that a control needs the root of C^2 + S^2."
  (let ((operation (cons name angles))
        (count (gate-angle-count name)))
    (unless (= count (length angles))
      (%refuse operation "~S takes ~D angle~:P, and it was given ~D" name count (length angles)))
    (loop for angle in angles
          for rest = length-shows then (rest rest)
          collect (%half-angle angle operation (first rest)))))

(defun %error-sum (half-angles &rest factors)
  "The sum of the errors of HALF-ANGLES, each times one of FACTORS, or 1 when there are none. When K
times an angle is what turns, the sine of K times half its error is at most K times the sine."
  (loop for (nil nil error) in half-angles
        for rest = factors then (rest rest)
        sum (* error (or (first rest) 1))))

(defun %without-angles (name angles gate)
  "GATE, unless ANGLES has members, which the gate NAME does not take."
  (%half-angles name angles)
  gate)

(defun %unit (half-angle)
  "exp(i A), for the whole angle A: (C + i S)^2 / (C^2 + S^2)."
  (destructuring-bind (c s error) half-angle
    (declare (ignore error))
    (let ((sum (exact-sum c (exact-product #C(0 1) s))))
      (exact-quotient sum (exact-conjugate sum)))))

(defun %cosine (half-angle)
  "The cosine of the whole angle."
  (let ((unit (%unit half-angle)))
    (exact-quotient (exact-sum unit (exact-conjugate unit)) 2)))

(defun %sine (half-angle)
  "The sine of the whole angle."
  (let ((unit (%unit half-angle)))
    (exact-quotient (exact-difference unit (exact-conjugate unit)) #C(0 2))))

(defun %matrix (&rest rows)
  "The square matrix with the lists ROWS."
  (make-array (list (length rows) (length rows)) :initial-contents rows))

;;; No gate of that name, or no exact one

(defmethod find-gate (name &rest angles)
  "Refuse NAME."
  (%refuse (cons name angles) "there is no gate of that name: this library has ~{~S~^ ~}, and ~A~{ ~S~}"
           *gate-names* ":controlled, :adjoint and :conjugate make a gate from another. The noise, for FIND-OPERATION, is"
           *noise-names*))

(defmethod find-gate ((name gate) &rest angles)
  "NAME itself."
  (%without-angles name angles name))

;;; One qubit

(defmethod find-gate ((name (eql :id)) &rest angles)
  "The gate that changes nothing."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0) (0 1))))))

(defmethod find-gate ((name (eql :x)) &rest angles)
  "Pauli X."
  (%without-angles name angles (load-time-value (make-gate #2A((0 1) (1 0))))))

(defmethod find-gate ((name (eql :y)) &rest angles)
  "Pauli Y."
  (%without-angles name angles (load-time-value (make-gate #2A((0 #C(0 -1)) (#C(0 1) 0))))))

(defmethod find-gate ((name (eql :z)) &rest angles)
  "Pauli Z."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0) (0 -1))))))

(defmethod find-gate ((name (eql :h)) &rest angles)
  "Hadamard, times the root of 2."
  (%without-angles name angles (load-time-value (make-gate #2A((1 1) (1 -1))))))

(defmethod find-gate ((name (eql :s)) &rest angles)
  "S, the root of Z."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0) (0 #C(0 1)))))))

(defmethod find-gate ((name (eql :sdg)) &rest angles)
  "The inverse of S."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0) (0 #C(0 -1)))))))

(defmethod find-gate ((name (eql :t)) &rest angles)
  "T, the root of S, with exp(i pi/4) = (1 + i)/2 times the root of 2 on |1>."
  (%without-angles name angles
                   (load-time-value
                    (make-gate (%matrix '(1 0) (list 0 (make-root-two-number 0 #C(1/2 1/2))))))))

(defmethod find-gate ((name (eql :tdg)) &rest angles)
  "The inverse of T."
  (%without-angles name angles
                   (load-time-value
                    (make-gate (%matrix '(1 0) (list 0 (make-root-two-number 0 #C(1/2 -1/2))))))))

(defmethod find-gate ((name (eql :sqrt-x)) &rest angles)
  "The root of X, times 2."
  (%without-angles name angles (load-time-value (make-gate #2A((#C(1 1) #C(1 -1))
                                                               (#C(1 -1) #C(1 1)))))))

(defmethod gate-angle-count ((name (eql :phase)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :phase)) &rest angles)
  "The phase exp(i A) on |1>."
  (let ((half-angles (%half-angles name angles)))
    (make-gate (%matrix '(1 0) (list 0 (%unit (first half-angles))))
               :error-bound (%error-sum half-angles))))

(defmethod gate-angle-count ((name (eql :rx)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :rx)) &rest angles)
  "exp(-i A X/2)."
  (destructuring-bind ((c s error)) (%half-angles name angles '(t))
    (let ((other (exact-product #C(0 -1) s)))
      (make-gate (%matrix (list c other) (list other c)) :error-bound error))))

(defmethod gate-angle-count ((name (eql :ry)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :ry)) &rest angles)
  "exp(-i A Y/2)."
  (destructuring-bind ((c s error)) (%half-angles name angles '(t))
    (make-gate (%matrix (list c (exact-product -1 s)) (list s c)) :error-bound error)))

(defmethod gate-angle-count ((name (eql :rz)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :rz)) &rest angles)
  "exp(-i A Z/2)."
  (destructuring-bind ((c s error)) (%half-angles name angles '(t))
    (let ((sum (exact-sum c (exact-product #C(0 1) s))))
      (make-gate (%matrix (list (exact-conjugate sum) 0) (list 0 sum)) :error-bound error))))

(defmethod gate-angle-count ((name (eql :u)))
  "Three angles."
  3)

(defmethod find-gate ((name (eql :u)) &rest angles)
  "RZ by the third angle, RY by the first and RZ by the second, as one gate with the phase of the three."
  (let ((half-angles (%half-angles name angles '(t t t))))
    (destructuring-bind ((c s error) phi lam) half-angles
      (declare (ignore error))
      ;; RZ is the diagonal matrix of the conjugate of this number, and of the number.
      (flet ((half-unit (half-angle)
               (exact-sum (first half-angle) (exact-product #C(0 1) (second half-angle)))))
        (let ((phi (half-unit phi))
              (lam (half-unit lam)))
          (flet ((entry (number before after)
                   (exact-product number (exact-product before after))))
            (make-gate (%matrix (list (entry c (exact-conjugate lam) (exact-conjugate phi))
                                      (entry (exact-product -1 s) lam (exact-conjugate phi)))
                                (list (entry s (exact-conjugate lam) phi)
                                      (entry c lam phi)))
                       :error-bound (%error-sum half-angles))))))))

(defmethod gate-angle-count ((name (eql :u3)))
  "Three angles."
  3)

(defmethod find-gate ((name (eql :u3)) &rest angles)
  "RZ by the third angle, RY by the first and RZ by the second, times the phase that makes the
first entry real."
  (let ((half-angles (%half-angles name angles '(t))))
    (destructuring-bind ((c s error) phi lam) half-angles
      (declare (ignore error))
      (let ((phi (%unit phi))
            (lam (%unit lam)))
        (make-gate (%matrix (list c (exact-product -1 (exact-product lam s)))
                            (list (exact-product phi s)
                                  (exact-product (exact-product phi lam) c)))
                   :error-bound (%error-sum half-angles))))))

(defmethod gate-angle-count ((name (eql :u-theta)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :u-theta)) &rest angles)
  "The turn of QGAME: cos A on the diagonal, sin A above it and -sin A below. It is :RY by -2 A."
  (let* ((half-angles (%half-angles name angles))
         (cosine (%cosine (first half-angles)))
         (sine (%sine (first half-angles))))
    (make-gate (%matrix (list cosine sine) (list (exact-product -1 sine) cosine))
               :error-bound (%error-sum half-angles 2))))

(defmethod gate-angle-count ((name (eql :u2)))
  "Four angles."
  4)

(defmethod find-gate ((name (eql :u2)) &rest angles)
  "The general gate of QGAME, for the angles PHI, THETA, PSI and ALPHA: diag(exp(-i PHI), exp(i PHI)),
times a turn with cos THETA on the diagonal and sin THETA below it, times diag(exp(-i PSI), exp(i PSI)),
times exp(i ALPHA)."
  (let ((half-angles (%half-angles name angles)))
    (destructuring-bind (phi theta psi alpha) half-angles
      (let ((phi (%unit phi))
            (psi (%unit psi))
            (alpha (%unit alpha))
            (cosine (%cosine theta))
            (sine (%sine theta)))
        (flet ((entry (number left right)
                 (exact-product number (exact-product alpha (exact-product left right)))))
          (make-gate (%matrix (list (entry cosine (exact-conjugate phi) (exact-conjugate psi))
                                    (entry (exact-product -1 sine) (exact-conjugate phi) psi))
                              (list (entry sine phi (exact-conjugate psi))
                                    (entry cosine phi psi)))
                     ;; PHI, THETA and PSI are turns by twice the angle.
                     :error-bound (%error-sum half-angles 2 2 2 1)))))))

;;; Two qubits

(defmethod find-gate ((name (eql :swap)) &rest angles)
  "Exchange two qubits."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0 0 0)
                                                               (0 0 1 0)
                                                               (0 1 0 0)
                                                               (0 0 0 1))))))

(defmethod find-gate ((name (eql :sqrt-swap)) &rest angles)
  "The root of SWAP, which is 1 on symmetric vectors and i on the others, times 2."
  (%without-angles name angles (load-time-value (make-gate #2A((2 0 0 0)
                                                               (0 #C(1 1) #C(1 -1) 0)
                                                               (0 #C(1 -1) #C(1 1) 0)
                                                               (0 0 0 2))))))

(defmethod gate-angle-count ((name (eql :ising)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :ising)) &rest angles)
  "exp(-i A X(x)X/2)."
  (destructuring-bind ((c s error)) (%half-angles name angles '(t))
    (let ((other (exact-product #C(0 -1) s)))
      (make-gate (%matrix (list c 0 0 other)
                          (list 0 c other 0)
                          (list 0 other c 0)
                          (list other 0 0 c))
                 :error-bound error))))

(defmethod find-gate ((name (eql :cnot)) &rest angles)
  "X with a control."
  (%without-angles name angles
                   (load-time-value (controlled-gate (make-gate #2A((0 1) (1 0)))))))

(defmethod find-gate ((name (eql :cz)) &rest angles)
  "Z with a control."
  (%without-angles name angles
                   (load-time-value (controlled-gate (make-gate #2A((1 0) (0 -1)))))))

(defmethod find-gate ((name (eql :ch)) &rest angles)
  "Hadamard with a control."
  (%without-angles name angles
                   (load-time-value (controlled-gate (make-gate #2A((1 1) (1 -1)))))))

(defmethod gate-angle-count ((name (eql :barenco)))
  "Three angles."
  3)

(defmethod find-gate ((name (eql :barenco)) &rest angles)
  "Barenco's gate for the angles PHI, ALPHA and THETA, a turn with a phase, with a control."
  (let ((half-angles (%half-angles name angles)))
    (destructuring-bind (phi alpha theta) half-angles
      (let ((phi (%unit phi))
            (diagonal (exact-product (%unit alpha) (%cosine theta)))
            (other (exact-product (exact-product #C(0 -1) (%unit alpha)) (%sine theta))))
        ;; A phase of PHI on both sides of a turn by twice THETA, and one phase of ALPHA.
        (controlled-gate
         (make-gate (%matrix (list diagonal (exact-product other (exact-conjugate phi)))
                             (list (exact-product other phi) diagonal))
                    :error-bound (%error-sum half-angles 2 1 2)))))))

;;; Three qubits

(defmethod find-gate ((name (eql :toffoli)) &rest angles)
  "X with two controls."
  (%without-angles name angles
                   (load-time-value (controlled-gate (make-gate #2A((0 1) (1 0))) 2))))

(defmethod find-gate ((name (eql :fredkin)) &rest angles)
  "SWAP with a control."
  (%without-angles name angles (load-time-value (make-gate #2A((1 0 0 0 0 0 0 0)
                                                               (0 1 0 0 0 0 0 0)
                                                               (0 0 1 0 0 0 0 0)
                                                               (0 0 0 1 0 0 0 0)
                                                               (0 0 0 0 1 0 0 0)
                                                               (0 0 0 0 0 0 1 0)
                                                               (0 0 0 0 0 1 0 0)
                                                               (0 0 0 0 0 0 0 1))))))

(defmethod find-gate ((name (eql :nand)) &rest angles)
  "Toffoli, and then X on its target."
  (%without-angles name angles (load-time-value (make-gate #2A((0 1 0 0 0 0 0 0)
                                                               (1 0 0 0 0 0 0 0)
                                                               (0 0 0 1 0 0 0 0)
                                                               (0 0 1 0 0 0 0 0)
                                                               (0 0 0 0 0 1 0 0)
                                                               (0 0 0 0 1 0 0 0)
                                                               (0 0 0 0 0 0 1 0)
                                                               (0 0 0 0 0 0 0 1))))))

(defmethod gate-angle-count ((name (eql :deutsch)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :deutsch)) &rest angles)
  "Deutsch's gate: i cos A on the diagonal and sin A off it, with two controls."
  (let* ((half-angles (%half-angles name angles))
         (diagonal (exact-product #C(0 1) (%cosine (first half-angles))))
         (other (%sine (first half-angles))))
    ;; It turns by twice the angle.
    (controlled-gate (make-gate (%matrix (list diagonal other) (list other diagonal))
                                :error-bound (%error-sum half-angles 2))
                     2)))
