;;;; src/gates.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The exact gates by name, one method on FIND-GATE for each. A gate without angles is
;;;; made once, when this file is loaded, and one with angles when it is asked for.

(in-package #:blackfire/register)

(defgeneric find-gate (name &rest angles)
  (:documentation "The gate NAME, for ANGLES if it takes any. A gate is a name of itself. A
method with an EQL specializer on NAME adds a gate, and one that takes angles also needs a
method on GATE-ANGLE-COUNT. Signals an OPERATION-ERROR for an unknown name or a wrong angle,
and INEXACT-OPERATION for a gate that no exact matrix gives."))

(defgeneric gate-angle-count (name)
  (:documentation "The number of angles that the gate NAME takes, 0 unless a method says more. An
operation needs it to tell its angles from its qubits.")
  (:method (name)
    "No angles."
    (declare (ignore name))
    0))

(defparameter *gate-names*
  '(:id :x :y :z :h :s :sdg :t :tdg :sqrt-x :phase :rx :ry :rz :u3 :swap :sqrt-swap :ising :cnot :cz :ch
    :barenco :toffoli :fredkin :nand :deutsch)
  "The names of the gates in this file.")

(defparameter *noise-names*
  '(:bit-flip :phase-flip :bit-phase-flip :depolarize :reset :damp :lose)
  "The names of the noise in noise.lisp.")

(defun gate-names ()
  "The names of the exact gates of this library, as a fresh list. A gate that a method on
FIND-GATE added elsewhere is not among them, nor is :CONTROLLED, which adds controls to a
gate."
  (copy-list *gate-names*))

(defun noise-names ()
  "The names of the noise of this library, as a fresh list. A name that a method on
FIND-OPERATION added elsewhere is not among them."
  (copy-list *noise-names*))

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

(defun %half-angles (name angles)
  "The lists (C S) for ANGLES. Signals an OPERATION-ERROR unless there are as many as the gate
NAME takes."
  (let ((operation (cons name angles))
        (count (gate-angle-count name)))
    (unless (= count (length angles))
      (%refuse operation "~S takes ~D angle~:P, and it was given ~D" name count (length angles)))
    (loop for angle in angles collect (%half-angle angle operation))))

(defun %without-angles (name angles gate)
  "GATE, unless ANGLES has members, which the gate NAME does not take."
  (%half-angles name angles)
  gate)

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

(defun %matrix (&rest rows)
  "The square matrix with the lists ROWS."
  (make-array (list (length rows) (length rows)) :initial-contents rows))

;;; No gate of that name, or no exact one

(defmethod find-gate (name &rest angles)
  "Refuse NAME."
  (%refuse (cons name angles) "there is no gate of that name: this library has ~{~S~^ ~}, and ~A~{ ~S~}"
           *gate-names* ":controlled adds controls to a gate. The noise, for FIND-OPERATION, is"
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
  (destructuring-bind (angle) (%half-angles name angles)
    (make-gate (%matrix '(1 0) (list 0 (%unit angle))))))

(defmethod gate-angle-count ((name (eql :rx)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :rx)) &rest angles)
  "exp(-i A X/2)."
  (destructuring-bind ((c s)) (%half-angles name angles)
    (let ((other (complex 0 (- s))))
      (make-gate (%matrix (list c other) (list other c))))))

(defmethod gate-angle-count ((name (eql :ry)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :ry)) &rest angles)
  "exp(-i A Y/2)."
  (destructuring-bind ((c s)) (%half-angles name angles)
    (make-gate (%matrix (list c (- s)) (list s c)))))

(defmethod gate-angle-count ((name (eql :rz)))
  "One angle."
  1)

(defmethod find-gate ((name (eql :rz)) &rest angles)
  "exp(-i A Z/2)."
  (destructuring-bind ((c s)) (%half-angles name angles)
    (make-gate (%matrix (list (complex c (- s)) 0) (list 0 (complex c s))))))

(defmethod gate-angle-count ((name (eql :u3)))
  "Three angles."
  3)

(defmethod find-gate ((name (eql :u3)) &rest angles)
  "RZ by the third angle, RY by the first and RZ by the second, times the phase that makes the
first entry real."
  (destructuring-bind ((c s) phi lam) (%half-angles name angles)
    (make-gate (%matrix (list c (- (* (%unit lam) s)))
                        (list (* (%unit phi) s) (* (%unit phi) (%unit lam) c))))))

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
  (destructuring-bind ((c s)) (%half-angles name angles)
    (let ((other (complex 0 (- s))))
      (make-gate (%matrix (list c 0 0 other)
                          (list 0 c other 0)
                          (list 0 other c 0)
                          (list other 0 0 c))))))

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
  (destructuring-bind (phi alpha theta) (%half-angles name angles)
    (let ((diagonal (* (%unit alpha) (%cosine theta)))
          (other (* #C(0 -1) (%unit alpha) (%sine theta))))
      (controlled-gate
       (make-gate (%matrix (list diagonal (* other (conjugate (%unit phi))))
                           (list (* other (%unit phi)) diagonal)))))))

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
  (destructuring-bind (theta) (%half-angles name angles)
    (let ((diagonal (complex 0 (%cosine theta)))
          (other (%sine theta)))
      (controlled-gate (make-gate (%matrix (list diagonal other) (list other diagonal))) 2))))
