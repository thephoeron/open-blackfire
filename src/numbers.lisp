;;;; src/numbers.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The exact numbers of gates, chances and probabilities are p + q r, for the root r of 2 and
;;;; complex rationals p and q. HYPERLATTICES has the functions on them, and returns a number of
;;;; Common Lisp wherever q is 0. Here is what the quantum register needs on top of those.

(in-package #:blackfire/quantum-register)

(defun %zero-p (number)
  "True for the exact number 0."
  (exact-equal-p 0 number))

(defun %one-p (number)
  "True for the exact number 1."
  (exact-equal-p 1 number))

(defun %real-p (number)
  "True when the exact NUMBER is real."
  (and (rationalp (exact-rational-part number))
       (rationalp (exact-root-part number))))

(defun %sum (numbers)
  "The sum of the list NUMBERS of exact numbers."
  (reduce #'exact-sum numbers :initial-value 0))

(defun %largest (numbers)
  "The largest of the list NUMBERS of real exact numbers."
  (reduce (lambda (x y) (if (exact-less-p x y) y x)) numbers))

(defun %position-of-one (numbers)
  "The position of the first 1 in the list NUMBERS, or NIL."
  (position-if #'%one-p numbers))

(defun %rational-root (number)
  "The root of the rational NUMBER, 0 or more, or NIL if it is not rational."
  (let ((root (/ (isqrt (numerator number)) (isqrt (denominator number)))))
    (and (= number (* root root)) root)))

(defun %exact-root (number)
  "The root of the exact NUMBER, 0 or more, or NIL if it is no exact number. When (x + y r)^2 is
p + q r, then x^2 + 2 y^2 = p and 2 x y = q, so x^2 is (p + n)/2 or (p - n)/2 for the root n of
p^2 - 2 q^2."
  (let ((p (exact-rational-part number))
        (q (exact-root-part number)))
    (if (zerop q)
        (or (%rational-root p)
            (let ((y (%rational-root (/ p 2))))
              (and y (make-root-two-number 0 y))))
        (let* ((square (- (* p p) (* 2 q q)))
               (n (and (not (minusp square)) (%rational-root square))))
          (when n
            (loop for candidate in (list (/ (+ p n) 2) (/ (- p n) 2))
                  for x = (and (plusp candidate) (%rational-root candidate))
                  when x
                    return (let ((root (make-root-two-number x (/ q 2 x))))
                             (exact-product (exact-sign root) root))))))))
