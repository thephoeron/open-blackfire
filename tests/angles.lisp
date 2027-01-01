;;;; tests/angles.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of turns by any angle. The reference works out pi, cosines and sines in other ways than the
;;; library: pi by J. Machin's formula of 1706, and the cosine and the sine of a small part of the
;;; angle, which is then doubled again and again. It does so in whole numbers of UNITs of 2^-256, and
;;; is good to 1e-60 for the angles here. What gates do to states is worked out from there in double
;;; floats, which is enough for tolerances from 1/50000 on. COMPUTABLE-REALS is a second reference,
;;; on the Lisps where it runs.

(defsuite angle-checks :parent all
  :documentation "Turns by any angle, and the bounds on what they change.")

;;; ------------------------------------------------------------------
;;; The reference

(defparameter +unit+ (expt 2 256)
  "How many units make 1.")

(defparameter +slack+ (expt 2 56)
  "How many units the reference may be off, less than 1e-60.")

(defun in-units (number)
  "The rational NUMBER in units."
  (values (round (* (numerator number) +unit+) (denominator number))))

(defun product (a b)
  "The product of A and B, all in units."
  (values (round (* a b) +unit+)))

(defparameter *pi*
  (flet ((arc-tangent (whole)
           ;; Of 1/WHOLE.
           (loop for power = (round +unit+ whole) then (round power (* -1 whole whole))
                 for n from 1 by 2
                 until (zerop power)
                 sum (round power n))))
    (- (* 16 (arc-tangent 5)) (* 4 (arc-tangent 239))))
  "Pi in units.")

(defun cosine-and-sine-near (x)
  "The cosine and the sine of X, below 1000 or so, as a cons, all in units."
  ;; First those of x = X/2^50, with 60 more binary digits, since doubling an angle at most doubles
  ;; the error and adds 1. TERM is x^k/k! with the sign that it has in the cosine, and times x/(k+1)
  ;; it is the next one of the sine.
  (let* ((unit (ash +unit+ 60))
         (small (ash x 10))
         (c 0)
         (s 0))
    (flet ((product (a b) (round (* a b) unit)))
      (loop for k from 0 below 16 by 2
            for term = unit then (round (product (product term small) (- small)) (* k (1- k)))
            do (incf c term)
               (incf s (round (product term small) (1+ k))))
      (loop repeat 50
            do (psetf c (- (product c c) (product s s))
                      s (* 2 (product c s)))))
    (cons (round c (ash 1 60)) (round s (ash 1 60)))))

(defun half-angle-near (angle)
  "The cosine and the sine of half ANGLE, given as an operation takes it, as a cons, in units."
  (cond ((eq :half-turn angle) (cons 0 +unit+))
        ((realp angle) (cosine-and-sine-near (in-units (/ (rational angle) 2))))
        (t (destructuring-bind (kind number . rest) angle
             (declare (ignore rest))
             (ecase kind
               (:radians (cosine-and-sine-near (in-units (/ (rational number) 2))))
               (:pi (cosine-and-sine-near (product (in-units (/ number 2)) *pi*)))
               (:half-tangent
                ;; Of T, from the length of (1, T).
                (let* ((tangent (+ (in-units (exact-rational-part number))
                                   (product (in-units (exact-root-part number))
                                            (isqrt (* 2 +unit+ +unit+)))))
                       (length (isqrt (+ (* +unit+ +unit+) (* tangent tangent)))))
                  (cons (round (* +unit+ +unit+) length)
                        (round (* tangent +unit+) length)))))))))

(defun near-polynomial (a)
  "A complex double float near A, a polynomial as in root-two.lisp."
  (destructuring-bind (a0 a1 a2 a3) (loop for part in a collect (float part 1d0))
    (complex (+ a0 (/ (- a1 a3) (sqrt 2d0))) (+ a2 (/ (+ a1 a3) (sqrt 2d0))))))

(defun operation-matrix (operation count)
  "The matrix, of polynomials, of OPERATION, a gate on COUNT qubits."
  (map-matrix (cdr (first (operation-maps operation count))) count))

(defun draw-any-angle (prng)
  "A drawn angle as an operation takes it, of any form, and up to about 3 whole turns. About 1 in 4 is
exact. A tolerance is from 1/20 to 1/50000."
  (let ((tolerance (list (/ (draw (integers 1 50) prng) (draw (one-of '(1000 30000 50000)) prng))))
        (denominator (draw (integers 1 40) prng)))
    (flet ((up-to (limit)
             (/ (draw (integers (* -1 limit denominator) (* limit denominator)) prng) denominator)))
      (ecase (draw (integers 0 7) prng)
        ((0 1) (list* :pi (up-to 6) tolerance))
        ((2 3) (list* :radians (up-to 20) tolerance))
        (4 (list* :radians (float (up-to 20) 1d0) tolerance))
        (5 (list :pi (/ (draw (integers -24 24) prng) 4)))
        (6 (list :half-tangent (exact-sum (up-to 2) (make-root-two-number 0 (up-to 1)))))
        (7 (draw (one-of '(0 :half-turn (:radians 0) (:half-tangent 3/4))) prng))))))

(defun any-angles ()
  "A generator of angles in all the forms that an operation takes."
  (make-generator #'draw-any-angle "angles"))

(defun back (angle)
  "The angle with the opposite sign."
  (cond ((eq :half-turn angle) angle)
        ((realp angle) (- angle))
        (t (list* (first angle)
                  (exact-product -1 (if (floatp (second angle))
                                        (rational (second angle))
                                        (second angle)))
                  (cddr angle)))))

;;; ------------------------------------------------------------------
;;; The references, and the numbers of the library

(defun computable-real (name &rest arguments)
  "The value of the function NAME of COMPUTABLE-REALS on ARGUMENTS."
  (apply #'uiop:symbol-call "COMPUTABLE-REALS" name arguments))

(defun computable-value (real)
  "REAL, a real number of COMPUTABLE-REALS, in units."
  (computable-real '#:approx-r real 256))

(deftest the-reference-agrees-with-computable-reals
    (:suite angle-checks
     :claim "Pi, 200 cosines and 200 sines of the reference agree to 1e-60 with those of COMPUTABLE-REALS, a library with exact real numbers. Skipped on a Lisp where that does not run")
  (unless (find-package "COMPUTABLE-REALS")
    (skip-test))
  (flet ((near (a b) (<= (abs (- a (computable-value b))) +slack+)))
    (expect (near *pi* (symbol-value (find-symbol "+PI-R+" "COMPUTABLE-REALS"))))
    (loop with prng = (make-prng 20261230)
          repeat 200
          for x = (/ (draw (integers -40000 40000) prng) 1999)
          for (c . s) = (cosine-and-sine-near (in-units x))
          do (expect (near c (computable-real '#:cos-r x)) (format nil "the cosine of ~A" x))
             (expect (near s (computable-real '#:sin-r x)) (format nil "the sine of ~A" x)))))

(deftest pi-in-whole-numbers
    (:suite angle-checks
     :claim "The library's pi at 1 to 200 binary digits is less than 1 unit off, and at 500, 1000 and 3000 digits it goes on as at fewer")
  (loop for bits from 1 to 200
        do (expect (< (abs (- (* (blackfire/quantum-register::%pi bits) (/ +unit+ (expt 2 bits))) *pi*))
                      (+ (/ +unit+ (expt 2 bits)) +slack+))
                   (format nil "at ~D digits" bits)))
  (loop for (bits more) on '(200 500 1000 3000)
        while more
        do (expect (<= (abs (- (ash (blackfire/quantum-register::%pi more) (- bits more))
                               (blackfire/quantum-register::%pi bits)))
                       1)
                   (format nil "at ~D digits" more))))

(deftest cosines-and-sines-in-whole-numbers
    (:suite angle-checks :trials 500
     :claim "The library's cosine and sine of a number from 0 to 2, at 20 to 180 binary digits, are off by no more units than it says, and it says less than 300")
  (with-factors ((bits (integers 20 180)) (part (integers 0 100000)))
    (let ((x (floor (* 2 part (expt 2 bits)) 100000))
          (scale (/ +unit+ (expt 2 bits))))
      (multiple-value-bind (cosine sine error) (blackfire/quantum-register::%cosine-and-sine x bits)
        (destructuring-bind (c . s) (cosine-and-sine-near (* x scale))
          (observe :error error)
          (expect (<= (abs (- (* cosine scale) c)) (+ (* error scale) +slack+)))
          (expect (<= (abs (- (* sine scale) s)) (+ (* error scale) +slack+)))
          (expect (< error 300)))))))

;;; ------------------------------------------------------------------
;;; The nearest turn

(defun same-angle-p (a b)
  "True if A and B, as NEAREST-TURN returns them, are equal."
  (or (eql a b)
      (and (consp a) (consp b)
           (eq (first a) (first b))
           (exact-equal-p (second a) (second b)))))

(defun simplest-fraction (low high)
  "The fraction with the least denominator from LOW to HIGH, both in units, found by trying each
denominator."
  (loop for denominator from 1
        for numerator = (ceiling (* low denominator) +unit+)
        when (<= (* numerator +unit+) (* high denominator)) return (/ numerator denominator)))

(defun reduced (angle)
  "ANGLE less whole turns, from -pi to pi, in units."
  (- angle (* 2 *pi* (round angle (* 2 *pi*)))))

(defun tangent-near (x)
  "The tangent of X, or a large number when that is beyond a quarter turn, in units."
  (destructuring-bind (c . s) (cosine-and-sine-near x)
    (if (plusp c) (round (* s +unit+) c) (* +unit+ +unit+))))

(deftest nearest-turns-are-the-simplest
    (:suite angle-checks :trials 500
     :claim "The turn for an angle A has tan(B/2) the fraction of the least denominator with |A - B| within the tolerance, as a search of the denominators finds it, and with the opposite sign for -A; it is 0 or a half turn when these are near enough")
  (with-factors ((a (integers -200000 200000)) (scale (integers 20000 40000))
                 (tolerance (one-of '(1/10 1/50 1/100 1/333 1/1000))))
    (let* ((angle (/ a scale))
           (distance (abs (reduced (in-units angle))))
           (within (in-units tolerance))
           (turn (nearest-turn angle tolerance)))
      (observe :denominator (if (consp turn) (denominator (second turn)) 1))
      (expect-equal (cond ((<= distance within) 0)
                          ((<= (- *pi* within) distance) :half-turn)
                          (t (list :half-tangent
                                   (* (signum (reduced (in-units angle)))
                                      (simplest-fraction
                                       (tangent-near (round (- distance within) 2))
                                       (tangent-near (round (+ distance within) 2)))))))
                    turn)
      (expect-equal (back turn) (nearest-turn (- angle) tolerance)))))

(deftest bounds-of-nearest-turns
    (:suite angle-checks :trials 500
     :claim "The bound of NEAREST-TURN is at least the sine of half the angle between the turn and the angle it stands for, in any form, no more than that of half the tolerance, and at most 1 part in 1000 or 1/1000 of the tolerance above the truth; and it is 0 for an exact angle, which stays as it is")
  (with-factors ((angle (any-angles)) (tolerance (one-of '(1/20 1/700 1/10000000 1.0d-12))))
    (let ((angle (if (and (consp angle) (cddr angle)) (subseq angle 0 2) angle)))
      (multiple-value-bind (turn bound) (nearest-turn angle tolerance)
        (destructuring-bind ((c . s) (d . e)) (mapcar #'half-angle-near (list angle turn))
          (let ((error (abs (- (product s d) (product c e))))
                (tolerance (in-units (rational tolerance)))
                (in-units (in-units bound)))
            (observe :bound (float bound 1d0))
            (expect (rationalp bound))
            (expect (<= error (+ in-units +slack+)))
            (expect (<= (* 1000 in-units) (+ (* 1001 error) tolerance +slack+)))
            (expect (<= (* 2 error) (+ tolerance +slack+)))
            (when (zerop bound)
              (multiple-value-bind (again bound) (nearest-turn turn 1/2)
                (expect (same-angle-p turn again) "an exact angle stays")
                (expect-equal 0 bound)))))))))

(deftest too-few-digits-show-no-turn
    (:suite angle-checks :trials 600
     :claim "With 4 to 40 binary digits the library finds a turn that is within the tolerance, or none when the digits are too few to be sure; both happen, and the root of C^2 + S^2 is rational when that is asked for")
  (with-factors ((angle (integers 0 31415)) (bits (integers 4 40)) (rational-p (one-of '(t nil)))
                 (tolerance (one-of '(1/3 1/10 1/100 1/1000))))
    (let* ((angle (/ angle 10000))
           (turn (blackfire/quantum-register::%turn-within (round (* angle (expt 2 bits)))
                                                           (floor (* tolerance (expt 2 bits)))
                                                           rational-p bits)))
      (observe :found (not (null turn)))
      (when turn
        (destructuring-bind (c s) turn
          (let* ((sum (+ (* c c) (* s s)))
                 (length (isqrt (* +unit+ +unit+ sum))))
            (destructuring-bind (d . e) (cosine-and-sine-near (in-units (/ angle 2)))
              ;; The sine of half the angle between the two is below half of the tolerance.
              (expect (<= (abs (- (* s d) (* c e)))
                          (/ (* tolerance length) 2))))
            (when rational-p
              (expect-equal sum (expt (isqrt sum) 2)))))))))

(deftest known-nearest-turns
    (:suite angle-checks
     :claim "NEAREST-TURN finds the turns that the documentation shows, the exact ones for whole eighths of a turn, the same for a float and the rational that it is, and whole turns make no difference")
  (loop for (angle tolerance turn)
          in `((1 1/1000 (:half-tangent 35/64)) (-1 1/1000 (:half-tangent -35/64))
               ((:pi 1/3) 1/1000 (:half-tangent 15/26)) (0 1 0) (:half-turn 1 :half-turn)
               ((:half-tangent 5/7) 1 (:half-tangent 5/7))
               (1/1000 1/100 0) (22/7 1/100 :half-turn) (-22/7 1/100 :half-turn)
               ((:pi 0) 1/9 0) ((:pi 2) 1/9 0) ((:pi 1) 1/9 :half-turn) ((:pi -3) 1/9 :half-turn)
               ((:pi 1/2) 1/9 (:half-tangent 1)) ((:pi -5/2) 1/9 (:half-tangent -1))
               ((:pi 1/4) 1/9 (:half-tangent ,(make-root-two-number -1 1)))
               ((:pi -9/4) 1/9 (:half-tangent ,(make-root-two-number 1 -1)))
               ((:pi 3/4) 1/9 (:half-tangent ,(make-root-two-number 1 1))))
        do (expect-equal turn (nearest-turn angle tolerance)
                         :test #'same-angle-p
                         :description (format nil "~S to ~S" angle tolerance)))
  (expect-equal (multiple-value-list (nearest-turn (rational 0.1d0) 1/100000000))
                (multiple-value-list (nearest-turn 0.1d0 1/100000000)))
  (expect-equal (nearest-turn '(:pi 1/7) 1/10000) (nearest-turn '(:pi 1400001/7) 1/10000)
                :description "after 100000 whole turns")
  (expect-equal 0 (nth-value 1 (nearest-turn '(:pi 7/4) 1/100)))
  (expect (plusp (nth-value 1 (nearest-turn '(:pi 1/8) 1/100)))))

;;; ------------------------------------------------------------------
;;; Gates

(defun near-matrix (name angles)
  "The unitary matrix of the gate NAME for ANGLES, as an operation takes them, in double floats."
  ;; What is below +SLACK+ can't be told from 0. As a float it would be 1d-75 or so, and a few of those
  ;; multiplied are too small for a float, which some Lisps signal.
  (flet ((near (number) (if (< (abs number) +slack+) 0d0 (scale-float (float number 1d0) -256))))
    (textbook-matrix name (loop for angle in angles
                                for (c . s) = (half-angle-near angle)
                                collect (cons (near c) (near s))))))

(defun controllable (angle)
  "ANGLE, or one like it that any gate can take when it gets a control: it has a tolerance if it is
no whole number of half turns."
  (cond ((atom angle) angle)
        ((eq :half-tangent (first angle)) 0)
        ((cddr angle) angle)
        (t (append angle '(1/100)))))

(defun draw-any-turn (count prng)
  "A drawn gate with angles of any form on COUNT qubits: a list of the operation, its qubits and its
unitary matrix in double floats. About half have a control, when there is a qubit for it."
  (destructuring-bind (name arity number)
      (draw (one-of (remove-if (lambda (signature)
                                 (or (> (second signature) count) (zerop (third signature))))
                               *signatures*))
            prng)
    (let* ((controls (draw (integers 0 (min 1 (- count arity))) prng))
           (places (draw-qubits (+ arity controls) count prng))
           (angles (loop repeat number
                         collect (let ((angle (draw-any-angle prng)))
                                   (if (zerop controls) angle (controllable angle)))))
           (operation (append (list name) (nthcdr controls places) angles))
           (matrix (near-matrix name angles)))
      (if (zerop controls)
          (list operation places matrix)
          (list (list :controlled (subseq places 0 1) operation) places (controlled matrix))))))

(defun any-turns (count)
  "A generator of drawn gates with angles of any form on COUNT qubits."
  (make-generator (lambda (prng) (draw-any-turn count prng)) "gates by any angle"))

(defun draw-vector (size prng)
  "A drawn state, not scaled, as a matrix of one column with SIZE rows."
  (table size 1 (lambda (i j)
                  (declare (ignore i j))
                  (complex (draw (integers -9 9) prng) (draw (integers -9 9) prng)))))

(defun overlap (a b)
  "The square of the inner product of the columns A and B, over those of their lengths."
  (flet ((inner (a b) (aref (times (dagger a) b) 0 0)))
    (let ((product (inner a b)))
      (/ (realpart (* product (conjugate product)))
         (realpart (inner a a))
         (realpart (inner b b))))))

(deftest gates-are-as-near-as-their-bounds-say
    (:suite angle-checks :trials 600
     :claim "In a drawn state of 4 qubits, a gate by angles of any form, with a control or none, changes no probability by more than its GATE-ERROR-BOUND from what the true gate gives; for pure states the largest change is the root of 1 less the square of their inner product")
  (with-factors ((drawn (any-turns 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (operation places matrix) drawn
      (multiple-value-bind (gate qubits) (blackfire/quantum-register::%quantum-operation operation 4)
        (expect-equal places qubits)
        (let* ((bound (gate-error-bound gate))
               (whole (map-matrix (gate-map gate) (gate-qubits gate)))
               (library (table (array-dimension whole 0) (array-dimension whole 1)
                               (lambda (i j) (near-polynomial (aref whole i j)))))
               (state (draw-vector 16 (make-prng seed)))
               (change (- 1 (overlap (times (embedded matrix places 4) state)
                                     (times (embedded library places 4) state)))))
          (observe :bound (float bound 1d0))
          (expect (rationalp bound))
          (expect (<= change (+ (* bound bound) 1d-13))
                  (format nil "~S" operation)))))))

(deftest bounds-of-gates-are-those-of-their-angles
    (:suite angle-checks :trials 200
     :claim "GATE-ERROR-BOUND is the sum of the bounds of the angles, those of the first and the last of :BARENCO, those of :U2 but for the last, and those of :DEUTSCH and :U-THETA twice; GATE-ADJOINT, GATE-CONJUGATE and CONTROLLED-GATE keep it, and it is 0 for each gate without angles")
  (with-factors ((signature (one-of (remove 0 *signatures* :key #'third)))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (name arity number) signature
      (let* ((prng (make-prng seed))
             (angles (loop repeat number
                           collect (list :radians (/ (draw (integers -900 900) prng) 100) 1/500)))
             (bounds (loop for (nil a tolerance) in angles
                           collect (nth-value 1 (nearest-turn a tolerance))))
             (gate (apply #'find-gate name angles)))
        (expect-equal arity (gate-qubits gate))
        (expect-equal (reduce #'+ (mapcar #'* bounds (case name
                                                       (:barenco '(2 1 2))
                                                       ((:deutsch :u-theta) '(2))
                                                       (:u2 '(2 2 2 1))
                                                       (t '(1 1 1)))))
                      (gate-error-bound gate))
        (expect-equal (gate-error-bound gate) (gate-error-bound (gate-adjoint gate)))
        (expect-equal (gate-error-bound gate) (gate-error-bound (gate-conjugate gate)))
        (when (member name '(:phase :u-theta :u2 :barenco :deutsch))
          (expect-equal (gate-error-bound gate) (gate-error-bound (controlled-gate gate 2)))))))
  (loop for (name nil number) in *signatures*
        when (zerop number)
          do (expect-equal 0 (gate-error-bound (find-gate name)) :description (format nil "~S" name))))

(deftest largest-changes-reach-the-bounds
    (:suite angle-checks
     :claim "For each gate with one angle, or with all but one 0, some state has a probability that the gate changes by its bound, to 1 part in 1000, so no smaller factor would do. The last angle of :U2 is not there, since only a control shows it")
  (loop with angle = '(:radians 1 1/50)
        for (name angles qubits state)
          in `((:rx (,angle) 1 (1 0)) (:ry (,angle) 1 (1 0)) (:rz (,angle) 1 (1 1))
               (:phase (,angle) 1 (1 1)) (:ising (,angle) 2 (1 0 0 0))
               (:u (,angle 0 0) 1 (1 0)) (:u (0 ,angle 0) 1 (1 1)) (:u (0 0 ,angle) 1 (1 1))
               (:u3 (,angle 0 0) 1 (1 0)) (:u3 (0 ,angle 0) 1 (1 1)) (:u3 (0 0 ,angle) 1 (1 1))
               (:u-theta (,angle) 1 (1 0)) (:u2 (,angle 0 0 0) 1 (1 1)) (:u2 (0 ,angle 0 0) 1 (1 0))
               (:u2 (0 0 ,angle 0) 1 (1 1))
               (:barenco (0 ,angle 0) 2 (1 0 1 0)) (:barenco (0 0 ,angle) 2 (0 0 1 0))
               (:barenco (,angle 0 (:pi 1/2)) 2 (0 0 1 1))
               (:deutsch (,angle) 3 (0 0 0 0 0 0 1 0)))
        for gate = (apply #'find-gate name angles)
        for whole = (map-matrix (gate-map gate) qubits)
        for column = (table (expt 2 qubits) 1 (lambda (i j) (declare (ignore j)) (nth i state)))
        for change = (- 1 (overlap (times (near-matrix name angles) column)
                                   (times (table (expt 2 qubits) (expt 2 qubits)
                                                 (lambda (i j) (near-polynomial (aref whole i j))))
                                          column)))
        do (expect (<= (expt (* 999/1000 (gate-error-bound gate)) 2)
                       change
                       (expt (gate-error-bound gate) 2))
                   (format nil "~S ~S" name angles))))

(deftest turning-back-undoes-a-turn
    (:suite angle-checks :trials 300
     :claim "A gate by angles of any form, then the same gate by the opposite angles in the order that undoes it, is the identity exactly, with a control or none")
  (with-factors ((drawn (any-turns 3)))
    (let* ((operation (first drawn))
           (controls (when (eq :controlled (first operation)) (second operation)))
           (inner (if controls (third operation) operation))
           (qubits (subseq inner 1 (- (length inner) (gate-angle-count (first inner)))))
           (angles (loop for angle in (nthcdr (1+ (length qubits)) inner)
                         ;; With a control a half turn back is not the one there.
                         collect (if (eq :half-turn angle) '(:pi -1) (back angle))))
           (undone (append (list (first inner)) qubits
                           (case (first inner)
                             ((:u :u3) (list (first angles) (third angles) (second angles)))
                             (:u2 (list (third angles) (second angles) (first angles) (fourth angles)))
                             ;; The first angle of :BARENCO says around which axis it turns.
                             (:barenco (cons (back (first angles)) (rest angles)))
                             (t angles)))))
      ;; :DEUTSCH has a factor i that no other angle takes back.
      (unless (eq :deutsch (first inner))
        (let ((both (poly-times (operation-matrix (if controls
                                                      (list :controlled controls undone)
                                                      undone)
                                                  3)
                                (operation-matrix operation 3))))
          (expect (same-matrices-p both (poly-scaled (aref both 0 0) (unit-matrix 8)))
                  (format nil "~S" operation)))))))

(deftest adjoints-undo-turns-with-a-tolerance
    (:suite angle-checks :trials 200
     :claim "A gate by angles of any form, then (:ADJOINT OPERATION), is the identity exactly, phase included, with a control or none, and the bound on the error is the same")
  (with-factors ((drawn (any-turns 3)))
    (let* ((operation (first drawn))
           (undone (list :adjoint operation))
           (both (poly-times (operation-matrix undone 3) (operation-matrix operation 3)))
           (quantum-register (run-quantum-circuit (make-quantum-register 3) (list operation undone))))
      (expect (same-matrices-p both (poly-scaled (aref both 0 0) (unit-matrix 8)))
              (format nil "~S" operation))
      (let ((left (near-polynomial (aref both 0 0))))
        (expect (and (zerop (imagpart left)) (plusp (realpart left))) "no phase is left"))
      (expect-equal (* 2 (quantum-register-error-bound (run-quantum-circuit (make-quantum-register 3) (list operation))))
                    (quantum-register-error-bound quantum-register)))))

(deftest whole-turns-show-with-a-control
    (:suite angle-checks
     :claim "With a control, a turn by A + 2 pi is that by A times -1, and one by A + 4 pi the same as by A, for angles in both forms; without a control all three do the same")
  (flet ((same (a b) (same-matrices-p (operation-matrix a 2) (operation-matrix b 2))))
    (dolist (angle '(1/7 1/2 3/4 1 -1/2 -2/9 0))
      (flet ((turn (angle) `(:controlled (0) (:rx 1 (:pi ,angle 1/100)))))
        (expect (not (same (turn angle) (turn (+ 2 angle)))) (format nil "~A" angle))
        (expect (same (turn angle) (turn (+ 4 angle))) (format nil "~A" angle))
        (expect (equalp (poly-times (operation-matrix (turn (+ 2 angle)) 2)
                                    (operation-matrix '(:z 0) 2))
                        (operation-matrix (turn angle) 2))
                (format nil "~A" angle))))
    (expect (same '(:controlled (0) (:ry 1 (:radians 1 1/100)))
                  '(:controlled (0) (:ry 1 (:radians 13.566370614359172d0 1/100)))))
    (expect (not (same '(:controlled (0) (:ry 1 (:radians 1 1/100)))
                       '(:controlled (0) (:ry 1 (:radians 7.283185307179586d0 1/100)))))))
  (expect (equal-states-p
           (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:rx 0 (:pi 1/7 1/100)))))
           (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 2)
                                                               '((:h 0) (:rx 0 (:pi 15/7 1/100))))))))

(deftest what-an-angle-can-be
    (:suite angle-checks
     :claim "A bare number is refused as inexact without *ANGLE-TOLERANCE* and is an angle in radians with it, a tolerance of its own comes first, a control is taken by the operation and not by a gate made before, and an angle or tolerance that is none is refused as malformed")
  (let ((bare '(:rx 0 1)))
    (expect-equal nil *angle-tolerance*)
    (expect-signals inexact-operation (operation-maps bare 1))
    (expect-signals inexact-operation (operation-maps '(:rx 0 (:pi 1/8)) 1))
    (let ((*angle-tolerance* 1/100))
      (flet ((expect-same (a b)
               (expect (same-matrices-p (operation-matrix a 1) (operation-matrix b 1))
                       (format nil "~S and ~S" a b))))
        (expect-same bare '(:rx 0 (:radians 1 1/100)))
        (expect-same '(:rx 0 (:radians 1)) '(:rx 0 (:radians 1 1/100)))
        (expect-same '(:rx 0 (:pi 1/8)) '(:rx 0 (:pi 1/8 1/100)))
        (expect-same '(:rx 0 (:pi 1/4)) `(:rx 0 (:half-tangent ,(make-root-two-number -1 1)))))
      (expect (not (same-matrices-p (operation-matrix bare 1)
                                    (operation-matrix '(:rx 0 (:radians 1 1/1000000)) 1))))))
  (dolist (tolerance '(0 -1/100 "1/100" #C(1 1)))
    (expect (not (typep (nth-value 1 (ignore-errors (nearest-turn 1 tolerance))) 'inexact-operation)))
    (expect-signals operation-error (nearest-turn 1 tolerance))
    (expect-signals operation-error (operation-maps `(:rx 0 (:pi 1/2 ,tolerance)) 1))
    (expect-signals operation-error (operation-maps `(:rx 0 (:radians 0 ,tolerance)) 1)))
  (dolist (angle `((:pi) (:pi 0.5d0) (:pi 1/2 1/100 1/100) (:radians) (:radians :x 1/100)
                   (:radians #C(1 1) 1/100) (:radians 1 1/100 2) (:half-tangent 1 1/100)
                   (:half-tangent #C(0 1)) (:half-tangent ,(make-root-two-number 0 #C(0 1)))
                   (:degrees 90 1/100) (:pi . 1) #C(1 1) :quarter-turn "1"))
    (let ((condition (nth-value 1 (ignore-errors (operation-maps (list :rx 0 angle) 1)))))
      (expect (typep condition 'operation-error) (format nil "~S is refused" angle))
      (expect (not (typep condition 'inexact-operation)) (format nil "~S is no angle" angle))))
  ;; Only the operation knows that a control comes.
  (let ((turn '(:pi 1/3 1/100)))
    (expect-signals inexact-operation (controlled-gate (find-gate :rx turn)))
    (expect (operation-maps `(:controlled (0) (:rx 1 ,turn)) 2)))
  (dolist (bound '(-1 0.5d0 nil))
    (expect-signals operation-error (make-gate #2A((1 0) (0 1)) :error-bound bound)))
  (expect-equal 1/7 (gate-error-bound (make-gate #2A((1 0) (0 1)) :error-bound 1/7))))

(deftest floats-that-are-no-numbers
    (:suite angle-checks
     :claim "An infinite float is refused as an angle and as a tolerance, on Lisps that make one")
  (let ((infinity #+sbcl sb-ext:double-float-positive-infinity
                  #-sbcl (ignore-errors
                          (reduce #'* (make-list 2 :initial-element most-positive-double-float)))))
    (unless infinity
      (skip-test))
    (expect-signals operation-error (nearest-turn infinity 1/100))
    (expect-signals operation-error (nearest-turn 1 infinity))))

;;; ------------------------------------------------------------------
;;; Quantum registers

(defun near-steps (count prng)
  "A drawn list of steps on COUNT qubits, as those of NOISY-QUANTUM-CIRCUITS, 1 in 4 of them noise
and the others gates by any angle or gates without one."
  (loop repeat (draw (integers 1 8) prng)
        collect (if (zerop (draw (integers 0 3) prng))
                    (destructuring-bind (operation name qubits number) (draw-noise count prng)
                      (list operation
                            (lambda (state) (textbook-noise name qubits number state count))))
                    (destructuring-bind (operation qubits matrix)
                        (if (zerop (draw (integers 0 2) prng))
                            (draw-operation count prng '(:h :x :y :s :sqrt-x :cnot :swap))
                            (draw-any-turn count prng))
                      (list operation
                            (lambda (state)
                              (let ((new (conjugated-by (embedded matrix qubits count) state)))
                                (scaled (/ (realpart (trace-of state)) (realpart (trace-of new)))
                                        new))))))))

(defun near-reference (count steps)
  "The density matrix after STEPS, in double floats, with a trace below 1 when runs are lost."
  (reduce (lambda (state step) (funcall (second step) state)) steps
          :initial-value (table (expt 2 count) (expt 2 count)
                                (lambda (i j) (if (= 0 i j) 1d0 0d0)))))

(defun near-quantum-circuits ()
  "A generator of lists of a number of qubits and steps by any angle, with noise."
  (make-generator (lambda (prng)
                    (let ((count (draw (integers 1 3) prng)))
                      (list count (near-steps count prng))))
                  "noisy quantum circuits by any angle"))

(deftest quantum-registers-are-as-near-as-their-bounds-say
    (:suite angle-checks :trials 250
     :claim "After a drawn noisy quantum circuit with gates by any angle on 1 to 3 qubits, no event along the axes has a probability, and no pure state a weight, that is off by more than QUANTUM-REGISTER-ERROR-BOUND, counting the runs that are lost; and the bound is the sum of those of the gates")
  (with-factors ((quantum-circuit (near-quantum-circuits)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((quantum-register (drawn-quantum-register count steps))
             (bound (quantum-register-error-bound quantum-register))
             (success (exact-float (quantum-register-success-probability quantum-register)))
             (matrix (state-of quantum-register))
             (state (table (expt 2 count) (expt 2 count)
                           (lambda (i j) (* success (exact-float (aref matrix i j))))))
             (change (plus state (scaled -1 (near-reference count steps))))
             (diagonal (loop for index below (expt 2 count) collect (realpart (aref change index index))))
             (vector (draw-vector (expt 2 count) (make-prng seed)))
             (length (realpart (aref (times (dagger vector) vector) 0 0))))
        (observe :bound (float bound 1d0))
        (expect-equal (loop for (operation) in steps
                            for found = (blackfire/quantum-register::%quantum-operation operation count)
                            when (typep found 'gate) sum (gate-error-bound found))
                      bound)
        ;; The events with the largest change are those of all states that gain, or that lose.
        (expect (<= (loop for d in diagonal sum (max d 0)) (+ bound 1d-12)))
        (expect (<= (loop for d in diagonal sum (max (- d) 0)) (+ bound 1d-12)))
        (unless (zerop length)
          (expect (<= (abs (/ (realpart (aref (times (dagger vector) (times change vector)) 0 0))
                              length))
                      (+ bound 1d-12))))))))

(deftest bounds-of-quantum-registers-add-up
    (:suite angle-checks
     :claim "The bound of a new quantum register is 0, that of a quantum circuit is added to it at once or one by one, by a mean or a drawn run, a measurement and samples leave it, a refused quantum circuit does too, and an order and either encoding make no difference")
  (let* ((quantum-circuit '((:h 0) (:rx 1 (:radians 1 1/100)) (:damp 1 3/4) (:cnot 0 1)
                            (:controlled (1) (:ry 0 (:pi 1/7 1/100))) (:t 0)))
         (bounds (loop for operation in quantum-circuit
                       for found = (blackfire/quantum-register::%quantum-operation operation 2)
                       when (typep found 'gate) collect (gate-error-bound found)))
         (sum (reduce #'+ bounds)))
    (expect (< 0 sum 1/100))
    (dolist (arguments '(() (:order (1 0)) (:encoding flat-basis)))
      (let ((quantum-register (apply #'make-quantum-register 2 :seed 7 arguments)))
        (expect-equal 0 (quantum-register-error-bound quantum-register))
        (run-quantum-circuit quantum-register quantum-circuit)
        (expect-equal sum (quantum-register-error-bound quantum-register))
        (dolist (operation quantum-circuit)
          (apply-operation quantum-register operation))
        (expect-equal (* 2 sum) (quantum-register-error-bound quantum-register))
        (sample-quantum-circuit quantum-register quantum-circuit)
        (expect-equal (* 3 sum) (quantum-register-error-bound quantum-register))
        (sample-qubits quantum-register '(0 1) 10)
        (measure-qubits quantum-register '(0))
        (operation-outcomes quantum-register (second quantum-circuit))
        (expect-equal (* 3 sum) (quantum-register-error-bound quantum-register))
        (expect-signals operation-error (run-quantum-circuit quantum-register (append quantum-circuit '((:x 9)))))
        (expect-signals operation-error (run-quantum-circuit quantum-register (append quantum-circuit '((:lose 0 1)))))
        (expect-equal (* 3 sum) (quantum-register-error-bound quantum-register))))))

(deftest states-after-a-rare-result-can-be-farther-off
    (:suite angle-checks
     :claim "In the example of the documentation the bound is below 1/1000, the state after a rare result is off by about 1/10, and yet by no more than twice the bound over the probability of that result, while the probability of both results is within the bound")
  (let* ((quantum-circuit '((:ising 0 1 (:radians 22/10000 1/1000)) (:rx 0 (:radians 11/10000 1/1000))))
         (quantum-register (run-quantum-circuit (make-quantum-register 2) quantum-circuit))
         (bound (quantum-register-error-bound quantum-register))
         (reference (near-reference 2 (loop for (name . arguments) in quantum-circuit
                                            for qubits = (butlast arguments)
                                            for matrix = (near-matrix name (last arguments))
                                            collect (let ((whole (embedded matrix qubits 2)))
                                                      (list nil (lambda (state)
                                                                  (conjugated-by whole state)))))))
         (state (state-of quantum-register)))
    (flet ((after (state) (/ (realpart (marginal state '(0 1) '(1 1) 2))
                             (realpart (marginal state '(0) '(1) 2)))))
      (let ((change (abs (- (after state) (after reference)))))
        (expect (< 0 bound 1/1000))
        (expect (< 9/100 change 11/100))
        (expect (<= change (/ (* 2 bound) (marginal state '(0) '(1) 2))))
        (expect (<= (abs (- (marginal state '(0 1) '(1 1) 2)
                            (realpart (marginal reference '(0 1) '(1 1) 2))))
                    bound))))))

(deftest a-fourier-transform-and-back
    (:suite angle-checks
     :claim "The Fourier transform of 12 qubits with turns to 1/1000000, from a basis state, gives every qubit the odds 1/2 to within the bound, and its inverse takes the quantum register back to that basis state exactly")
  (let* ((count 12)
         (there (loop for i below count
                      append (cons (list :h i)
                                   (loop for j from (1+ i) below count
                                         collect `(:controlled (,j) (:phase ,i (:pi ,(expt 1/2 (- j i))
                                                                                    1/1000000)))))))
         (back (loop for operation in (reverse there)
                     collect (if (eq :h (first operation))
                                 operation
                                 (destructuring-bind (controls (name qubit angle)) (rest operation)
                                   `(:controlled ,controls (,name ,qubit ,(back angle)))))))
         (quantum-register (run-quantum-circuit (make-quantum-register count) '((:x 1) (:x 4) (:x 11))))
         (start (quantum-register-hyperlattice quantum-register)))
    (run-quantum-circuit quantum-register there)
    (expect (< 0 (quantum-register-error-bound quantum-register) (* 66 1/2 1/1000000)))
    (dotimes (qubit count)
      (loop for (probability) in (operation-outcomes quantum-register (list :reset qubit 1))
            do (expect (<= (abs (- (exact-float probability) 1/2)) (quantum-register-error-bound quantum-register)))))
    (run-quantum-circuit quantum-register back)
    (expect (equal-states-p start (quantum-register-hyperlattice quantum-register)))))
