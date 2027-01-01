;;;; tests/binomial.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Whether a count agrees with a probability. The suite of the photonic back end uses
;;; AGREES-P too.

(defparameter +chance+ 1/1000000000
  "The chance, at most, that a count is taken for wrong when it is right. One run of the suites asks about 5,000 counts, with new seeds each time.")

(defun binomial-term (count total p)
  "The chance of exactly COUNT of TOTAL when each has chance P, a double."
  (cond ((<= p 0) (if (zerop count) 1d0 0d0))
        ((>= p 1) (if (= count total) 1d0 0d0))
        (t (exp (+ (loop for i from 1 to (min count (- total count))
                         sum (log (/ (float (+ (- total i) 1) 1d0) i)))
                   (* count (log p))
                   (* (- total count) (log (- 1 p))))))))

(defun binomial-tail (count total p)
  "The chance that a count is as far from its mean TOTAL P as COUNT, or
farther, on the same side, but for terms below 1e-30."
  (let* ((p (float p 1d0))
         (up (>= count (* total p)))
         (term (binomial-term count total p)))
    ;; Each term is worked out from the one before it: BINOMIAL-TERM takes as long as all of them.
    (loop for k = count then (if up (1+ k) (1- k))
          sum term
          until (or (<= term 1d-30) (= k (if up total 0)))
          do (setf term (if up
                            (/ (* term (- total k) p) (* (1+ k) (- 1 p)))
                            (/ (* term k (- 1 p)) (* (- total k -1) p)))))))

(defun agrees-p (count total p)
  "True unless COUNT of TOTAL is so far from the probability P that chance
puts it there less than once in a billion.  P may be off by 1e-14, from
rounding."
  (let ((off (if (>= count (* total p)) 1d-14 -1d-14)))
    (>= (binomial-tail count total (min 1 (max 0 (+ p off)))) (/ +chance+ 2))))

(deftest binomial-tails
    (:suite known-answers
     :claim "BINOMIAL-TAIL agrees with exact sums of binomial terms, and AGREES-P accepts rare outcomes that a Wilson interval refuses")
  (flet ((tail (count total p)
           (flet ((term (k)
                    (* (/ (loop with x = 1 for i below k do (setf x (* x (- total i))) finally (return x))
                          (loop with x = 1 for i from 1 to k do (setf x (* x i)) finally (return x)))
                       (expt p k) (expt (- 1 p) (- total k)))))
             (if (>= count (* total p))
                 (loop for k from count to total sum (term k))
                 (loop for k from 0 to count sum (term k))))))
    (dolist (case '((0 40 1/9) (4 40 1/9) (5 40 1/9) (17 40 1/9) (40 40 1/2) (0 1 1/2) (48 60 24/25) (60 60 24/25)))
      (destructuring-bind (count total p) case
        (let ((exact (tail count total p)))
          (expect (<= (abs (- (binomial-tail count total p) exact)) (* 1d-9 exact))
                  (format nil "~D of ~D at ~A" count total p))))))
  (expect (= 1 (binomial-tail 0 30 0)))
  (expect (= 0 (binomial-tail 1 30 0)))
  (expect (= 1 (binomial-tail 30 30 1)))
  (expect (agrees-p 1 215 0.000174d0) "1 of 215 at 0.000174")
  (expect (not (agrees-p 1 1800 0)) "an impossible outcome, seen once")
  (expect (not (agrees-p 1799 1800 1)) "a certain outcome, missed once")
  (expect (agrees-p 200 1800 1/9))
  (expect (not (agrees-p 290 1800 1/9)))
  (expect (not (agrees-p 118 1800 1/9))))
