;;;; src/samples/bounds.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Roots, logarithms and chances that are rounded up, all in rationals, so that every bound on what samples
;;;; leave open is one, and is the same on every Lisp.

(in-package #:blackfire/samples)

(defun %check-chance (chance)
  "Signal an error unless CHANCE is a rational between 0 and 1."
  (unless (and (rationalp chance) (< 0 chance 1))
    (%refuse chance "the chance that a bound is wrong is a rational above 0 and below 1")))

(defun %check-options (options &rest known)
  "Signal an error when the property list OPTIONS has a key that is not one of KNOWN. The generic functions let all keys through, so that a later one breaks no method, and each method looks at what it was given.
As everywhere in Common Lisp, :ALLOW-OTHER-KEYS is always known, and when its first value is true nothing is refused."
  (unless (getf options :allow-other-keys)
    (loop for (key) on options by #'cddr
          do (unless (or (eq :allow-other-keys key) (member key known))
               (%refuse key "it is no option here: these are ~{~S~^, ~}" known)))))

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

(defun %in-millionths (number)
  "The rational NUMBER, rounded up to a millionth."
  (/ (ceiling (* number 1000000)) 1000000))

(defun %as-shown (bound)
  "The rational BOUND, rounded up to a millionth, and at most 1, as every distance is."
  (min 1 (/ (ceiling (* bound 1000000)) 1000000)))

;;; Failures. A rate is a number of units of 2^-24, and all is in integers, since fractions of this
;;; size take most of their time to be reduced.

(defconstant +rate-bits+ 24
  "The binary digits after the point of the chance of a failure.")

(defun %shortened (number shift)
  "NUMBER times 2^SHIFT as an integer of 128 binary digits at most, not below it, times a power of 2, and the
exponent of that."
  (let ((extra (- (integer-length number) 128)))
    (if (plusp extra)
        (values (- (ash (- number) (- extra))) (+ shift extra))
        (values number shift))))

(defun %power-above (number exponent)
  "The integer NUMBER to the EXPONENT, rounded up, as %SHORTENED returns it."
  (let ((result 1)
        (result-shift 0)
        (shift 0))
    (loop
      (when (oddp exponent)
        (multiple-value-setq (result result-shift)
          (%shortened (* result number) (+ result-shift shift))))
      (setf exponent (ash exponent -1))
      (when (zerop exponent)
        (return (values result result-shift)))
      (multiple-value-setq (number shift)
        (%shortened (* number number) (* 2 shift))))))

(defun %choices (number total)
  "How many sets of NUMBER members TOTAL things have."
  (loop with choices = 1
        for k from 1 to (min number (- total number))
        do (setf choices (floor (* choices (- total k -1)) k))
        finally (return choices)))

(defun %few-failures-p (failures size rate choices chance)
  "True when the chance of at most FAILURES failures in SIZE samples is proved not to be above CHANCE. Each sample fails
with the chance RATE, above FAILURES/SIZE and below 1, in units of 2^-24. CHOICES is the number of sets of FAILURES samples."
  ;; From the largest term down, in units of 2^-256, each rounded up. Each is less than the one before by a
  ;; factor P/Q that only gets smaller, so what is left is below a geometric series.
  (multiple-value-bind (failed failed-shift) (%power-above rate failures)
    (multiple-value-bind (passed passed-shift)
        (%power-above (- (ash 1 +rate-bits+) rate) (- size failures))
      (loop with limit = (floor (* chance (ash 1 256)))
            with sum = 0
            ;; The negative of a floor of the negative rounds up.
            with term = (- (ash (- (* choices failed passed))
                                (+ 256 failed-shift passed-shift (- (* +rate-bits+ size)))))
            for k from failures downto 0
            for p = (* k (- (ash 1 +rate-bits+) rate))
            for q = (* (- size k -1) rate)
            do (incf sum term)
            when (> sum limit)
              return nil
            do (let ((rest (ceiling (* term p) (- q p))))
                 (when (< (ash rest 60) sum)
                   (return (<= (+ sum rest) limit))))
               (setf term (ceiling (* term p) q))
            finally (return t)))))

(defun %failure-bound (failures size chance)
  "A rational that the chance of a failure is not above, when FAILURES of SIZE samples failed, but with
the CHANCE that the samples were unlucky. The least such multiple of 2^-24, by the binomial distribution, but for a
part in 2^60 of the CHANCE."
  (loop with scale = (ash 1 +rate-bits+)
        with choices = (%choices failures size)
        with low = (floor (* failures scale) size)
        with high = scale
        while (> (- high low) 1)
        do (let ((middle (floor (+ low high) 2)))
             (if (%few-failures-p failures size middle choices chance)
                 (setf high middle)
                 (setf low middle)))
        finally (return (/ high scale))))
