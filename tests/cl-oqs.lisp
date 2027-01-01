;;;; tests/cl-oqs.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A second opinion on the one matrix of noise. CL-OQS makes it from the same outcomes with code of its own. This is a test system by
;;;; itself, OPEN-BLACKFIRE/TEST/CL-OQS, so that nobody needs CL-OQS for the other tests.

(in-package #:cl-user)

(defpackage #:open-blackfire-oqs-test
  (:use #:cl #:cl-falsify)
  (:import-from #:open-blackfire-test
                #:draw-noisy-operations)
  (:import-from #:blackfire/noise
                #:compose-noise-maps
                #:make-noise-map
                #:noise-map-matrix
                #:noise-maps-equal-p
                #:quantum-circuit-noise-map)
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
