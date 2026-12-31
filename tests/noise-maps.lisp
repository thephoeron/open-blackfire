;;;; tests/noise-maps.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the one matrix of noise. A quantum register does not use it, so what the register does to states is the reference, and
;;; that has its own tests in noise.lisp.

(defun exact-image (matrix state)
  "The density matrix after noise with the one MATRIX, for STATE before it."
  (let ((size (array-dimension state 0)))
    (table size size
           (lambda (i j)
             (let ((sum 0))
               (dotimes (k (* size size) sum)
                 (setf sum (exact-sum sum (exact-product (aref matrix (+ (* size i) j) k) (row-major-aref state k))))))))))

(defun same-entries-p (a b)
  "True if the matrices A and B of exact numbers are equal."
  (and (equal (array-dimensions a) (array-dimensions b))
       (loop for k below (array-total-size a)
             always (exact-equal-p (row-major-aref a k) (row-major-aref b k)))))

(defun draw-noisy-operations (count length prng)
  "Up to LENGTH drawn operations on COUNT qubits: gates, some with the root of 2, and noise that loses no run."
  (loop repeat (draw (integers 1 length) prng)
        collect (case (draw (integers 0 4) prng)
                  (0 (list (draw (one-of '(:h :t :tdg)) prng) (draw (integers 0 (1- count)) prng)))
                  ((1 2) (first (draw-operation count prng)))
                  (t (loop for noise = (draw-noise count prng)
                           unless (eq :lose (second noise)) return (first noise))))))

(defun keeps-the-trace-p (matrix)
  "True if the one MATRIX of noise leaves the trace of every state as it is, exactly."
  (let* ((size (array-dimension matrix 0))
         (dimension (isqrt size)))
    (dotimes (column size t)
      (let ((sum 0))
        (dotimes (i dimension)
          (setf sum (exact-sum sum (aref matrix (* i (1+ dimension)) column))))
        (unless (exact-equal-p sum (if (zerop (mod column (1+ dimension))) 1 0))
          (return nil))))))

(deftest one-matrix-does-what-the-noise-does
    (:suite measured-noise-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "The matrix of NOISE-MAP-MATRIX, for up to 4 drawn operations on 1 or 2 qubits, takes a drawn density matrix to the one that a quantum register has after the same operations, exactly, with roots of 2 too, and keeps the trace. The noise map of that matrix is equal to the first, does the same to the state, and is no gate")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (before (draw-noisy-operations count 3 prng))
           (operations (draw-noisy-operations count 4 prng))
           (noise-map (quantum-circuit-noise-map operations count))
           (matrix (noise-map-matrix noise-map))
           (state (state-of (run-quantum-circuit (make-quantum-register count) before)))
           (after (state-of (run-quantum-circuit (make-quantum-register count) (append before operations))))
           (again (make-noise-map matrix)))
      (observe :length (length operations))
      (expect (same-entries-p after (exact-image matrix state)) "the matrix")
      (expect (keeps-the-trace-p matrix) "the trace")
      (expect (noise-maps-equal-p noise-map again) "the matrix of its outcomes")
      (expect (same-entries-p after (state-of (run-quantum-circuit (make-quantum-register count)
                                                                   (append before (list (cons again (all-qubits count)))))))
              "its outcomes")
      (expect (not (typep again 'gate)))
      (expect (<= (length (quantum-operation-maps again)) (expt 4 count)) "no more outcomes than needed"))))

(deftest matrices-of-all-noises
    (:suite measured-noise-checks
     :claim "The matrix of each noise by name is known: damping by 9/25 has 9/25 in the corner, 4/5 for the entries beside the diagonal and 16/25 for |1>. Each noise takes four states that span all others to those that a quantum register has, and the lost runs of :LOSE are missing in the trace")
  (expect (equalp #2A((1 0 0 9/25) (0 4/5 0 0) (0 0 4/5 0) (0 0 0 16/25))
                  (noise-map-matrix (make-noise-map '(:damp 9/25)))))
  (dolist (noise '((:bit-flip 1/7) (:phase-flip 1/7) (:bit-phase-flip 1/7) (:depolarize 1/7) (:reset 1/7) (:damp 9/25) (:lose 1/7)
                   (:depolarize 1/7 2)))
    (let* ((noise-map (make-noise-map noise))
           (count (quantum-operation-qubits noise-map))
           (matrix (noise-map-matrix noise-map)))
      (dolist (before (if (= 1 count)
                          '(() ((:x 0)) ((:ry 0 (:half-tangent 1/2))) ((:rx 0 (:half-tangent 1/2))))
                          '(() ((:ry 0 (:half-tangent 1/2)) (:cnot 0 1) (:rx 1 (:half-tangent 1/3))))))
        (let ((quantum-register (run-quantum-circuit (make-quantum-register count) before))
              (state (state-of (run-quantum-circuit (make-quantum-register count) before))))
          (apply-operation quantum-register (cons noise-map (all-qubits count)))
          (expect (same-entries-p (exact-image matrix state)
                                  (scaled (quantum-register-success-probability quantum-register) (state-of quantum-register)))
                  (format nil "~S" noise)))))))

(deftest wrong-matrices-are-refused
    (:suite measured-noise-checks
     :claim "A matrix that is that of no noise, inexact, or of a wrong size signals an OPERATION-ERROR: exchanging rows and columns of a state, more than all runs, damping that brings back more than it takes, and a negative chance")
  (flet ((changed (row column number)
           (let ((matrix (noise-map-matrix (make-noise-map '(:damp 9/25)))))
             (setf (aref matrix row column) number)
             matrix)))
    (dolist (matrix (list #2A((1 0 0 0) (0 0 1 0) (0 1 0 0) (0 0 0 1)) (scaled 2 (unit-matrix 4)) (changed 3 3 0) (changed 0 3 1/2) (changed 0 3 -1/2)
                          (changed 0 1 1/2) (changed 0 0 #C(1 1)) (scaled 0 (unit-matrix 4)) (unit-matrix 2) (unit-matrix 8) (unit-matrix 3)
                          (unit-matrix 1) (make-array '(4 2) :initial-element 0) #(1 0 0 1)))
      (expect-signals operation-error (make-noise-map matrix) :description (format nil "~S" matrix)))
    (expect-signals inexact-operation (make-noise-map (changed 0 3 0.36d0)))
    (dolist (options '((:bound -1) (:bound 0.1) (:chance 1) (:chance -1/2) (:bound "1")))
      (expect-signals operation-error (apply #'make-noise-map '(:damp 9/25) options) :description (format nil "~S" options)))
    (dolist (arguments '((((:h 0)) 4) (((:h 1)) 1) (:h 1) (((:rx 0 (:radians 1 1/100))) 1) (((:x 0) (:lose 0 1)) 1)))
      (expect-signals operation-error (apply #'quantum-circuit-noise-map arguments) :description (format nil "~S" arguments)))
    (let ((one (make-noise-map '(:damp 9/25)))
          (two (make-noise-map '(:depolarize 1/3 2))))
      (expect-signals operation-error (noise-maps-equal-p one two))
      (expect-signals operation-error (noise-map-distance one two))
      (expect-signals operation-error (compose-noise-maps one two))
      (expect-signals operation-error (compose-noise-maps one '(:damp 9/25))))))

(defun bell-pairs-after (noise-map)
  "The density matrix that NOISE-MAP leaves of Bell pairs, one half of each untouched and first."
  (let ((count (quantum-operation-qubits noise-map)))
    (state-of (run-quantum-circuit (make-quantum-register (* 2 count))
                                   (append (loop for qubit below count
                                                 collect (list :h qubit) collect (list :cnot qubit (+ count qubit)))
                                           (list (cons noise-map (loop for qubit below count collect (+ count qubit)))))))))

(deftest noise-maps-are-composed-and-compared
    (:suite measured-noise-checks :trials 40 :evidence (:max-failure-rate 1/12)
     :claim "COMPOSE-NOISE-MAPS does what the operations of all do in that order. NOISE-MAP-DISTANCE is not below the trace distance of the states that both leave of Bell pairs, and not above it times the dimension, but for a millionth, and it is 0 for the same noise")
  (with-factors ((count (integers 1 2)) (seed (integers 0 1000000)))
    (let* ((prng (make-prng seed))
           (parts (loop repeat 3 collect (draw-noisy-operations count 2 prng)))
           (maps (loop for part in parts collect (quantum-circuit-noise-map part count))))
      (expect (noise-maps-equal-p (apply #'compose-noise-maps maps)
                                  (quantum-circuit-noise-map (reduce #'append parts) count)))
      (expect-equal 0 (noise-map-distance (first maps) (make-noise-map (noise-map-matrix (first maps)))))
      (let ((distance (trace-distance (as-floats (bell-pairs-after (first maps))) (as-floats (bell-pairs-after (second maps)))))
            (bound (noise-map-distance (first maps) (second maps))))
        (expect (<= (- distance 1d-9) bound) "a bound")
        (expect (<= bound (+ (* (expt 2 count) distance) 2d-6)) "that is not far off"))))
  (let ((flip (make-noise-map '(:bit-flip 1/10)))
        (damp (make-noise-map '(:damp 9/25))))
    (expect (not (noise-maps-equal-p (compose-noise-maps flip damp) (compose-noise-maps damp flip))) "the order counts")
    ;; The states are apart by 1/10, and the matrices by the root of 8 times that.
    (expect-equal 141422/1000000 (noise-map-distance flip (make-noise-map (unit-matrix 4))))))

(deftest bounds-of-noise-add-up
    (:suite measured-noise-checks
     :claim "Noise with the bound T on N qubits takes a bound B of a quantum register to B + D T (1 + 2 B), D = 2^N, each time that it is done, and its chance counts once. A composed noise map has the bound B + D T (1 + 2 B) for B of what was before. What it does to a part of its qubits keeps both. A quantum register that was sampled, a run that is drawn, and a copy as a quantum system have the bound too")
  (let ((one (make-noise-map '(:damp 9/25) :bound 1/100 :chance 1/1000))
        (two (make-noise-map '(:depolarize 1/9 2) :bound 1/200 :chance 1/500)))
    (flet ((after (bound noise-map)
             (+ bound (* (expt 2 (quantum-operation-qubits noise-map)) (noise-map-bound noise-map) (+ 1 (* 2 bound)))))
           (bounds (quantum-register) (multiple-value-list (quantum-register-sampling-bound quantum-register)))
           (up (number) (/ (ceiling (* number 1000000)) 1000000)))
      (expect-values '(1/100 1/1000) (noise-map-bound one))
      (expect-values '(0 0) (noise-map-bound (make-noise-map '(:damp 9/25))))
      (expect-values '(0 0) (noise-map-bound (make-noise-map one :bound 0)))
      (let ((expected (list (up (after (after (after 0 one) one) two)) 3/1000))
            (quantum-circuit (list '(:h 0) (list one 0) (list one 1) (list two 1 0) '(:h 1))))
        (expect-equal expected (bounds (run-quantum-circuit (make-quantum-register 2) quantum-circuit)))
        (expect-equal expected (bounds (sample-quantum-circuit (make-quantum-register 2 :seed 3) quantum-circuit)))
        (expect-equal expected (multiple-value-list (noise-map-bound (quantum-circuit-noise-map quantum-circuit 2))))
        (let ((system (make-virtual-quantum-system (run-quantum-circuit (make-quantum-register 2) quantum-circuit))))
          (expect-equal expected (bounds system))
          (apply-operation system (list one 0))
          (expect-equal 3/1000 (second (bounds system)) :description "the copy knows which chances it has")))
      (expect-values (list (up (after 1/200 two)) 1/500) (noise-map-bound (compose-noise-maps two two)))
      (let ((samples (exact-samples 1 '((:x 0)) :least 1000)))
        (multiple-value-bind (bound chance) (quantum-register-sampling-bound (sampled-quantum-register samples))
          (expect-equal (list (up (after bound one)) (+ chance 1/1000))
                        (bounds (apply-operation (sampled-quantum-register samples) (list one 0))))))
      (expect-equal '(1 1/1000)
                    (bounds (run-quantum-circuit (make-quantum-register 1) (loop repeat 50 collect (list one 0))))
                    :description "1 says nothing")
      ;; A gate on one of the two qubits of a part has that part's bound for the one.
      (let ((system (make-virtual-quantum-system 2 :noise (make-noise-model :parts (list (list two 0 1))))))
        (funcall (phi:quantum-chaotic #'phi:h) system 0)
        (expect-equal (list 1/100 1/500) (bounds system))))))
