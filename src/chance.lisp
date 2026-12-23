;;;; src/chance.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Drawing an outcome. The probabilities are rationals, so a random integer below their
;;;; common denominator decides exactly. The integers come from ISAAC-32 of CL-ISAAC, which
;;;; gives one sequence for one seed on every Lisp.

(in-package #:blackfire/register)

(defconstant +seed-bits+ (* 32 256)
  "The number of bits that ISAAC-32 is seeded with.")

(defun %fresh-seed ()
  "An integer below 2^256, from two. The first differs from call to call, but some Lisps start
with the same *RANDOM-STATE* every time. The second differs from one start to the next, but
may come from a slow clock."
  (let ((bound (expt 2 256)))
    (logxor (random bound) (random bound (make-random-state t)))))

(defun %check-seed (seed)
  "Signal an error unless SEED is an integer that seeds a generator."
  (unless (typep seed `(unsigned-byte ,+seed-bits+))
    (%refuse seed "a seed is an integer from 0 and below 2^~D" +seed-bits+)))

(defun %seeded-generator (seed)
  "A context of ISAAC-32, seeded with the bits of SEED, the lowest 32 first."
  (let ((context (make-isaac-ctx)))
    (dotimes (k 256 (scramble context))
      (setf (aref (isaac-ctx-randrsl context) k) (ldb (byte 32 (* 32 k)) seed)))))

(defun %generator (register)
  "The generator of REGISTER, made when it is first needed."
  (with-slots (generator) register
    (or generator (setf generator (%seeded-generator (register-seed register))))))

(defun %random-below (bound generator)
  "An integer from 0 and below BOUND, each as likely. Draw as many bits as BOUND - 1 has, and
draw again when they make a number that is too large."
  (loop with bits = (integer-length (1- bound))
        for number = (rand-bits generator bits)
        when (< number bound) return number))

(defun %draw (probabilities generator)
  "The position of one of PROBABILITIES, a list of rationals that add up to 1, each as likely as
it says. Nothing is drawn from GENERATOR when one of them is 1."
  (or (position 1 probabilities)
      (loop with denominator = (reduce #'lcm probabilities :key #'denominator)
            with number = (%random-below denominator generator)
            for probability in probabilities
            for position from 0
            do (decf number (* denominator probability))
            when (minusp number) return position)))
