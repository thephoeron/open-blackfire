;;;; src/angles.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Angles. A turn by the angle A shows cos(A/2) and sin(A/2), up to a positive factor, so it is
;;;; exact when these are in the proportion C : S of two exact numbers. Any other angle stands for
;;;; the simplest exact one within a tolerance.
;;;;
;;;; That one is found by whole numbers alone, so a quantum circuit has the same gates on every
;;;; Lisp. Here the whole number N at BITS binary digits stands for N / 2^BITS, and a UNIT is 1
;;;; / 2^BITS. Each function says how many units its results can be off.

(in-package #:blackfire/quantum-register)

(defvar *angle-tolerance* nil
  "How far off, in radians, the turn may be that stands for an angle without a tolerance of its own:
a positive real number, or NIL when such an angle is refused unless it is exact.")

(defvar *controlled-p* nil
  "True while the gate that is looked for gets a control, which makes the length of (C S) show.")

;;; Pi, the cosine and the sine
;;;
;;; F. Bellard's series of 1997 is 64 pi = b(0) - b(1)/1024 + b(2)/1024^2 - ..., with
;;;
;;;   b(n) = 256/(10n+1) - 32/(4n+1) - 1/(4n+3) - 64/(10n+3) - 4/(10n+5) - 4/(10n+7) + 1/(10n+9).
;;;
;;; What is added in b(n) is below 257 and what is taken off is below 56, so |b(n)| < 257, and all
;;; terms from the N-th on are together less than 258 / 1024^N.

(defun %pi (bits)
  "Pi at BITS binary digits, less than 1 unit off."
  ;; Each of the 7 quotients of a term is less than 1 off at BITS + GUARD digits, so all of them
  ;; together are less than 2^GUARD off, which is 1/64 of a unit in the end. The terms that are left
  ;; out make less than 258/64/1024 of a unit, and rounding at most 1/2.
  (let* ((terms (1+ (ceiling bits 10)))
         (guard (integer-length (* 7 terms)))
         (sum 0))
    (dotimes (n terms)
      (let ((power (ash 1 (- (+ bits guard) (* 10 n)))))
        (flet ((part (numerator factor offset)
                 (floor (* numerator power) (+ (* factor n) offset))))
          (let ((term (- (+ (part 256 10 1) (part 1 10 9))
                         (part 32 4 1) (part 1 4 3) (part 64 10 3) (part 4 10 5) (part 4 10 7))))
            (if (evenp n) (incf sum term) (decf sum term))))))
    (values (round sum (ash 1 (+ guard 6))))))

(defun %cosine-and-sine (x bits)
  "The cosine and the sine of X, from 0 to 2, all at BITS binary digits, and how many units each of
them can be off."
  ;; The terms are x^k/k!, each the floor of the one before times x/k. Let e(k) be what the floors
  ;; have lost. Then e(k) <= e(k-1) 2/k + 1, so e(1) <= 1, e(2) <= 2, e(3) <= 7/3, and none is above
  ;; 7/3. The first term that comes out as 0 is thus less than 3 in truth. It is the third or a later
  ;; one unless X is 0, so each after it is at most 2/3 of the one before, and all of them are less
  ;; than 9.
  (let ((term (ash 1 bits))
        (sums (list 0 0 0 0)))
    (loop for k from 0
          until (zerop term)
          do (incf (nth (mod k 4) sums) term)
             (setf term (floor (* term x) (* (1+ k) (ash 1 bits))))
          finally (destructuring-bind (a b c d) sums
                    (return (values (- a c) (- b d) (+ 9 (* 3 k))))))))

;;; Angles at so many binary digits

(defun %angle-in-units (angle bits)
  "ANGLE, a list (:RADIANS A) or (:PI R) with a rational from 0, less whole turns, at BITS binary
digits and less than 1 unit off. It is about -pi at least, and about pi at most. The second value is
true when the number of turns taken off is odd."
  (destructuring-bind (kind number) angle
    ;; Pi is multiplied by a number that is at most 2^GUARD/2, so it needs GUARD more digits.
    (let* ((guard (+ 2 (integer-length (ceiling number))))
           (pi-in-units (%pi (+ bits guard))))
      (ecase kind
        (:pi
         (let ((turns (round number 2)))
           (values (round (* (- number (* 2 turns)) pi-in-units) (ash 1 guard))
                   (oddp turns))))
        (:radians
         (let* ((there (* number (ash 1 (+ bits guard))))
                (turns (round there (* 2 pi-in-units))))
           (values (round (- there (* 2 turns pi-in-units)) (ash 1 guard))
                   (oddp turns))))))))

;;; The simplest exact turn within a tolerance

(defun %simplest-between (low high)
  "The fraction with the least denominator from LOW to HIGH, both included. LOW is positive and not
above HIGH."
  (let ((whole (ceiling low)))
    (if (<= whole high)
        whole
        (let ((below (1- whole)))
          (+ below (/ (%simplest-between (/ (- high below)) (/ (- low below)))))))))

(defun %simplest-tangent (low high bits)
  "The simplest fraction that is surely the tangent of an angle from LOW to HIGH, both at BITS binary
digits, with 0 < LOW < HIGH < 2 and LOW below a quarter turn. NIL when so few digits show none."
  (multiple-value-bind (low-cosine low-sine low-error) (%cosine-and-sine low bits)
    (multiple-value-bind (high-cosine high-sine high-error) (%cosine-and-sine high bits)
      (when (and (< low-error low-cosine) (< high-error high-sine))
        (let ((least (/ (+ low-sine low-error) (- low-cosine low-error)))
              ;; Past a quarter turn the tangent is negative, and every larger one is on the way
              ;; there, so any positive number will do for the largest.
              (largest (/ (- high-sine high-error) (+ (max 0 high-cosine) high-error))))
          (when (<= least largest)
            (%simplest-between least largest)))))))

(defun %error-of-turn (units c s bits)
  "A bound on the sine of half the angle between UNITS, an angle at BITS binary digits and less than 1
unit off, and the turn that shows C and S, whole numbers."
  ;; It is |sin(A/2) C - cos(A/2) S| over the root of C^2 + S^2. Half of UNITS, rounded, is less than
  ;; 1 unit off, and so are its cosine and sine for that reason. The root has 32 binary digits after
  ;; the point, rounded down.
  (multiple-value-bind (cosine sine error) (%cosine-and-sine (floor units 2) bits)
    (/ (ceiling (ash (+ (abs (- (* sine c) (* cosine s)))
                        (* (1+ error) (+ (abs c) (abs s))))
                     32)
                (isqrt (ash (+ (* c c) (* s s)) 64)))
       (ash 1 bits))))

(defun %turn-within (units tolerance rational-p bits)
  "The simplest turn, as two whole numbers C and S, that is surely within TOLERANCE of the angle UNITS,
from 0 to about pi and less than 1 unit off, both at BITS binary digits. When RATIONAL-P, the root of
C^2 + S^2 is rational. NIL when so few digits show none."
  ;; With U the tangent of a quarter of the angle, C = 1 - U^2 and S = 2 U, and then the root is
  ;; 1 + U^2.
  (let* ((parts (if rational-p 4 2))
         (low (ceiling (- (1+ units) tolerance) parts))
         (high (floor (+ (1- units) tolerance) parts)))
    (cond ((<= low 0) '(1 0))
          ((< (%pi bits) (+ (- units 2) tolerance)) '(0 1))
          ((<= high low) nil)
          (t (let ((tangent (%simplest-tangent low high bits)))
               (when tangent
                 (let ((q (denominator tangent))
                       (p (numerator tangent)))
                   (if rational-p
                       (list (- (* q q) (* p p)) (* 2 p q))
                       (list q p)))))))))

(defun %nearest-half-angle (angle tolerance rational-p)
  "The list (C S ERROR) for the simplest turn within TOLERANCE, a positive rational, of ANGLE, a list
(:RADIANS A) or (:PI R) with a rational. When RATIONAL-P, the root of C^2 + S^2 is rational. The one
for the opposite of ANGLE has the opposite S, so that turning back undoes a turn exactly."
  (destructuring-bind (kind number) angle
    ;; More digits always help in the end, since the angles within TOLERANCE are more than one.
    (loop
      for bits = (+ 32 (integer-length (ceiling tolerance))
                    (integer-length (ceiling (/ tolerance))))
        then (* 2 bits)
      do (multiple-value-bind (units odd) (%angle-in-units (list kind (abs number)) bits)
           (let ((turn (%turn-within (abs units) (floor (* tolerance (ash 1 bits))) rational-p
                                     bits)))
             (when turn
               (destructuring-bind (c s) turn
                 (let ((sign (if odd -1 1)))
                   (return (list (* sign c)
                                 (* sign (if (eq (minusp number) (minusp units)) 1 -1) s)
                                 (%error-of-turn (abs units) c s bits)))))))))))

;;; What an angle can be

(defun %angle-forms ()
  "The angles that an operation takes, in words, for an error."
  "(:half-tangent T), for the angle A with tan(A/2) = T, an exact number, (:pi R) for R pi, (:radians A), :half-turn or 0")

(defun %tolerance-of (rest angle operation)
  "The tolerance in the list REST, what is left of ANGLE, or the one of *ANGLE-TOLERANCE*, as a
rational, or NIL when there is none. OPERATION is what an error is about."
  (let ((tolerance (if rest (first rest) *angle-tolerance*)))
    (when tolerance
      (or (and (null (rest rest))
               (realp tolerance)
               (plusp tolerance)
               (%rational-of tolerance))
          (%refuse operation "~S has no tolerance that can be used: it is a positive number of radians"
                   angle)))))

(defun %rational-of (number)
  "The real NUMBER as the rational that it is, or NIL for a float that is none, such as infinity."
  ;; ABCL makes a rational of infinity, and other Lisps signal an error, if they have it at all.
  (handler-case (and (or (rationalp number)
                         (<= (abs number) most-positive-long-float))
                     (rational number))
    (error () nil)))

(defun %exact-part-of-pi (number)
  "The list (C S 0) for the turn by NUMBER times pi, or NIL when it is not exact, which it is for every
quarter."
  ;; Then exp(i A) is a power of exp(i pi/4), and no other root of 1 is exact.
  (multiple-value-bind (turns rest) (round number 2)
    (let ((half-angle (case (abs rest)
                        (0 '(1 0))
                        (1/4 (list 1 (make-root-two-number -1 1)))
                        (1/2 '(1 1))
                        (3/4 (list 1 (make-root-two-number 1 1)))
                        (1 '(0 1)))))
      (when half-angle
        (destructuring-bind (c s) half-angle
          (let ((sign (if (oddp turns) -1 1)))
            (list (* sign c) (exact-product (if (minusp rest) (- sign) sign) s) 0)))))))

(defun %half-angle (angle operation &optional length-shows-p)
  "The list (C S ERROR) for ANGLE, an argument of OPERATION: two exact numbers in the proportion of
the cosine and the sine of half the turn that stands for it, and a bound on the sine of half the angle
between that turn and ANGLE. When LENGTH-SHOWS-P and the gate gets a control, the root of C^2 + S^2 is
exact if ANGLE has a tolerance."
  (let ((length-shows-p (and length-shows-p *controlled-p*)))
    (flet ((nearest (kind number rest)
             (let ((tolerance (%tolerance-of rest angle operation)))
               (if tolerance
                   (%nearest-half-angle (list kind number) tolerance length-shows-p)
                   (%refuse-inexact operation "no turn by ~S~:[ radians~;~] is exact: give ~A" angle
                                    (consp angle)
                                    "a tolerance, as in (:radians 1/2 1/1000000), or an angle that is exact: (:half-tangent T), for the angle A with tan(A/2) = T, a multiple of (:pi 1/4), or :half-turn"))))
           (bad ()
             (%refuse operation "~S is no angle: an angle is ~A" angle (%angle-forms))))
      (cond ((eq angle :half-turn) (list 0 1 0))
            ((and (realp angle) (zerop angle)) (list 1 0 0))
            ((realp angle) (nearest :radians (or (%rational-of angle) (bad)) '()))
            ((not (and (%proper-list-p angle) (rest angle))) (bad))
            (t (destructuring-bind (kind number . rest) angle
                 (when (and rest (member kind '(:pi :radians)))
                   (%tolerance-of rest angle operation))
                 (case kind
                   (:half-tangent
                    (if (and (null rest)
                             (typep number '(or rational root-two-number))
                             (%real-p number))
                        (list 1 number 0)
                        (bad)))
                   (:pi
                    (unless (rationalp number) (bad))
                    (let ((exact (%exact-part-of-pi number)))
                      (if (and exact
                               (or (not length-shows-p)
                                   (integerp (* 2 number))
                                   (null (%tolerance-of rest angle operation))))
                          exact
                          (nearest :pi number rest))))
                   (:radians
                    (let ((number (and (realp number) (%rational-of number))))
                      (cond ((null number) (bad))
                            ((zerop number) (list 1 0 0))
                            (t (nearest :radians number rest)))))
                   (t (bad)))))))))

(defun nearest-turn (angle tolerance)
  "The simplest exact angle within TOLERANCE, a positive number of radians, of ANGLE: 0, :HALF-TURN or a
list (:HALF-TANGENT T). ANGLE is a real number of radians, or anything else that a gate takes as an
angle, and one that is exact stays as it is. The second value is the most that a turn by the new angle
in place of ANGLE changes any probability, in any state: a bound on the sine of half the angle between
them. Whole turns are taken off, which only a gate with a control shows."
  (destructuring-bind (c s error)
      (let ((*angle-tolerance* tolerance)
            (*controlled-p* nil))
        (%half-angle angle angle))
    (values (cond ((%zero-p c) :half-turn)
                  ((%zero-p s) 0)
                  (t (list :half-tangent (exact-quotient s c))))
            error)))
