;;;; src/samples/bounds.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Roots, logarithms and chances that are rounded up, all in rationals, so that every bound on what samples
;;;; leave open is one, and is the same on every Lisp.

(in-package #:blackfire/samples)

(defun %check-chance (chance)
  "Signal an error unless CHANCE is a rational between 0 and 1."
  (unless (and (rationalp chance) (< 0 chance 1))
    (%refuse chance "the chance that a bound is wrong is a rational above 0 and below 1")))

(defun %up (number)
  "The rational NUMBER, 0 or more, to 128 significant binary digits, and not below it."
  (if (zerop number)
      0
      ;; Shifts and no powers, since CMUCL refuses a power of 2 above the 10,000th.
      (let ((shift (- 128 (- (integer-length (numerator number))
                             (integer-length (denominator number))))))
        (if (minusp shift)
            (ash (ceiling number (ash 1 (- shift))) (- shift))
            (/ (ceiling (* number (ash 1 shift))) (ash 1 shift))))))

(defun %root-above (number)
  "A rational that is above the root of the rational NUMBER, 0 or more, by less than 2^-62."
  (/ (1+ (isqrt (ceiling (* number (expt 2 128))))) (expt 2 64)))

(defun %small-logarithm-above (number)
  "A rational that the logarithm of the rational NUMBER, from 1 to 2, is not above, and by less than 2^-60
at that. It is 2 (Z + Z^3/3 + Z^5/5 ...) for Z = (NUMBER - 1)/(NUMBER + 1), at most 1/3."
  (let* ((z (/ (1- number) (1+ number)))
         (square (%up (* z z))))
    (loop with sum = 0
          for power = (%up z) then (%up (* power square))
          for k from 1 to 39 by 2
          do (setf sum (%up (+ sum (/ power k))))
          ;; What is left is below a geometric series.
          finally (return (%up (* 2 (+ sum (/ power (* 41 (- 1 square))))))))))

(defun %logarithm-above (number)
  "A rational that the natural logarithm of the rational NUMBER, 1 or more, is not above, by little."
  (let* ((digits (1- (integer-length (floor number))))
         (rest (/ number (ash 1 digits))))
    (%up (+ (* digits (%small-logarithm-above 2)) (%small-logarithm-above rest)))))

(defun %as-shown (bound)
  "The rational BOUND, rounded up to a millionth, and at most 1, as every distance is."
  (min 1 (/ (ceiling (* bound 1000000)) 1000000)))

;;; Failures

(defun %power-above (number exponent)
  "NUMBER, from 0 to 1, to the EXPONENT, rounded up."
  (loop with result = 1
        do (when (oddp exponent)
             (setf result (%up (* result number))))
           (setf exponent (ash exponent -1))
           (when (zerop exponent)
             (return result))
           (setf number (%up (* number number)))))

(defun %choices (number total)
  "How many sets of NUMBER members TOTAL things have."
  (loop with choices = 1
        for k from 1 to (min number (- total number))
        do (setf choices (/ (* choices (- total k -1)) k))
        finally (return choices)))

(defun %few-failures (failures size rate choices)
  "A rational that the chance of at most FAILURES failures in SIZE samples is not above, when each fails with the
chance RATE, above FAILURES/SIZE and below 1. CHOICES is the number of sets of FAILURES samples."
  ;; From the largest term down, in units of 2^-256, each rounded up. Each is less than the one before by a
  ;; factor P/Q that only gets smaller, so what is left is below a geometric series.
  (loop with unit = (expt 2 256)
        with sum = 0
        with term = (ceiling (* unit choices
                                (%power-above rate failures)
                                (%power-above (- 1 rate) (- size failures))))
        for k from failures downto 0
        for p = (* k (- (denominator rate) (numerator rate)))
        for q = (* (- size k -1) (numerator rate))
        for rest = (ceiling (* term p) (- q p))
        do (incf sum term)
           (setf term (ceiling (* term p) q))
        when (< (ash rest 110) sum)
          return (/ (+ sum rest) unit)
        finally (return (/ sum unit))))

(defun %failure-bound (failures size chance)
  "A rational that the chance of a failure is not above, when FAILURES of SIZE samples failed, but with
the CHANCE that the samples were unlucky. The least such multiple of 2^-24, by the binomial distribution."
  (loop with scale = (expt 2 24)
        with choices = (%choices failures size)
        with low = (floor (* failures scale) size)
        with high = scale
        while (> (- high low) 1)
        do (let ((middle (floor (+ low high) 2)))
             (if (<= (%few-failures failures size (/ middle scale) choices) chance)
                 (setf high middle)
                 (setf low middle)))
        finally (return (/ high scale))))
