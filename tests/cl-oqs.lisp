;;;; tests/cl-oqs.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A second opinion on the one matrix of noise, on the Choi matrix, and on fidelities. CL-OQS makes it from the same outcomes with code of its own. This is a test system by
;;;; itself, OPEN-BLACKFIRE/TEST/CL-OQS, so that nobody needs CL-OQS for the other tests.

(in-package #:cl-user)

(defpackage #:open-blackfire-oqs-test
  (:use #:cl #:cl-falsify)
  (:import-from #:open-blackfire-test
                #:draw-noisy-operations
                #:embedded
                #:times)
  (:import-from #:blackfire/samples
                #:fidelity)
  (:import-from #:blackfire/noise
                #:average-gate-fidelity
                #:compose-noise-maps
                #:make-noise-map
                #:make-quantum-process
                #:noise-map-matrix
                #:noise-maps-equal-p
                #:quantum-circuit-noise-map
                #:quantum-process-choi-matrix)
  (:export #:all))

(in-package #:open-blackfire-oqs-test)

(defsuite all :documentation "Noise maps of OPEN-BLACKFIRE and quantum channels of CL-OQS.")

(defun channel-of (noise-map)
  "The quantum channel of CL-OQS with the outcomes of NOISE-MAP, whose numbers are all rational."
  (cl-oqs:make-quantum-channel (blackfire/noise::%outcomes noise-map)))

(defun rational-operations (count length prng)
  "Drawn operations as DRAW-NOISY-OPERATIONS returns them, without those that need the root of 2 in their matrix, which CL-OQS doesn't have."
  (loop for operations = (draw-noisy-operations count length prng)
        unless (some (lambda (operation) (member (first operation) '(:t :tdg))) operations)
          return operations))

(deftest both-libraries-have-the-same-matrix
    (:suite all :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "For drawn gates and noise on 1 or 2 qubits CL-OQS makes the same matrix from the outcomes of a noise map, exactly, and the noise map of the outcomes that CL-OQS finds is equal to the first. Two after one another are the same in both too")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (first (quantum-circuit-noise-map (rational-operations count 3 prng) count))
           (second (quantum-circuit-noise-map (rational-operations count 3 prng) count)))
      (expect (equalp (noise-map-matrix first) (cl-oqs:quantum-channel-matrix (channel-of first))))
      (expect (noise-maps-equal-p first (make-noise-map (cl-oqs:quantum-channel-kraus (channel-of first)))))
      (expect (equalp (noise-map-matrix (compose-noise-maps first second))
                      (cl-oqs:quantum-channel-matrix (cl-oqs:compose-channels (channel-of first) (channel-of second))))))))

(defparameter *exact-gates*
  '(:x #2A((0 1) (1 0)) :y #2A((0 #C(0 -1)) (#C(0 1) 0)) :z #2A((1 0) (0 -1)) :s #2A((1 0) (0 #C(0 1)))
    :cnot #2A((1 0 0 0) (0 1 0 0) (0 0 0 1) (0 0 1 0)))
  "The matrices of some gates, unitary ones in complex rationals, as CL-OQS takes the target of a fidelity.")

(deftest both-libraries-have-the-same-fidelities
    (:suite all :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "For drawn rational processes on 1 or 2 qubits, half of which lose runs, and drawn gates, CL-OQS has the same Choi matrix, times the dimension, and the same fidelity and average fidelity, exactly")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)) (loss-p (booleans)))
    (let* ((prng (make-prng seed))
           (operations (append (rational-operations count 3 prng)
                               (when loss-p (list (list (make-noise-map '((1 . #2A((1 0) (0 1/2))))) 0)))))
           (gates (loop repeat (draw (integers 1 3) prng)
                        collect (draw (one-of (list '(:x 0) '(:s 0) '(:y 0) (if (= 2 count) '(:cnot 1 0) '(:z 0)))) prng)))
           (process (make-quantum-process (quantum-circuit-noise-map operations count)))
           (target (reduce (lambda (before gate) (times (embedded (getf *exact-gates* (first gate)) (rest gate) count) before))
                           gates :initial-value (embedded #2A((1 0) (0 1)) '(0) count)))
           (half (expt 2 count))
           (choi (quantum-process-choi-matrix process))
           (other (cl-oqs:quantum-channel-choi (channel-of process))))
      ;; CL-OQS has the qubits after the channel first.
      (flet ((turned (number) (multiple-value-bind (k i) (floor number half) (+ (* half i) k))))
        (expect (loop for row below (* half half)
                      always (loop for column below (* half half)
                                   always (= (aref other (turned row) (turned column)) (* half (aref choi row column)))))))
      (expect-equal (cl-oqs:process-fidelity (channel-of process) target) (values (fidelity process gates)))
      (expect-equal (cl-oqs:average-fidelity (channel-of process) target) (average-gate-fidelity process gates)))))
