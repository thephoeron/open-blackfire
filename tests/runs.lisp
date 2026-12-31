;;;; tests/runs.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Many noisy runs at once. A run finds each list of bits with its probability in the density
;;; matrix after all the noise, whose trace is the probability that the run doesn't end before.
;;; The matrix is multiplied out without the library.

(defsuite run-checks :parent all
  :documentation "Many noisy runs of one quantum circuit.")

(defun kraus-steps (outcomes)
  "The list of an operation with OUTCOMES, conses (WEIGHT . MATRIX), on a qubit, and of what it does
to a density matrix, as a function of the qubit and the number of qubits."
  (lambda (qubit count)
    (list (list (make-quantum-operation outcomes) qubit)
          (lambda (state)
            (reduce #'plus
                    (loop for (weight . matrix) in outcomes
                          collect (scaled weight (conjugated-by (embedded matrix (list qubit) count)
                                                                state))))))))

(defparameter *kinds-of-operations*
  (list
   ;; A measurement whose outcome nobody keeps.
   (kraus-steps '((1 . #2A((1 0) (0 0))) (1 . #2A((0 0) (0 1)))))
   ;; Two measurements, one of them drawn. The bounds add up to more than 1.
   (kraus-steps '((1/2 . #2A((1 0) (0 0))) (1/2 . #2A((0 0) (0 1)))
                  (1/2 . #2A((1/2 1/2) (1/2 1/2))) (1/2 . #2A((1/2 -1/2) (-1/2 1/2)))))
   ;; A filter that lets |1> through less often, and one that lets only |+> through.
   (kraus-steps '((1 . #2A((1 0) (0 1/2)))))
   (kraus-steps '((1/3 . #2A((1/2 1/2) (1/2 1/2)))))
   ;; Damping, and a run that ends when it fell.
   (kraus-steps '((1 . #2A((1 0) (0 3/5)))))
   ;; A flip that says nothing of the rest.
   (kraus-steps '((1/5 . #2A((0 1) (1 0))) (3/5 . #2A((1 0) (0 1)))))
   (kraus-steps '((1/7 . #2A((0 #C(0 -1)) (#C(0 1) 0))) (6/7 . #2A((1 0) (0 1))))))
  "Operations of other kinds than the noise by name, on one qubit.")

(defun steps-of-all-kinds (max-qubits max-length)
  "A generator of lists of a number of qubits and a list of drawn steps: gates, noise and operations
of other kinds."
  (let ((noisy (noisy-quantum-circuits :max-qubits max-qubits :max-length max-length)))
    (make-generator
     (lambda (prng)
       (destructuring-bind (count steps) (draw noisy prng)
         (list count
               (loop for step in steps
                     collect step
                     when (zerop (draw (integers 0 3) prng))
                       collect (funcall (draw (one-of *kinds-of-operations*) prng)
                                        (draw (integers 0 (1- count)) prng)
                                        count)))))
     "drawn quantum circuits with operations of all kinds")))

(defun state-of-runs (count steps)
  "The density matrix after STEPS on COUNT qubits, whose trace is the part of the runs that get there."
  (let ((state (reference-state count '())))
    (loop for (nil after) in steps
          until (zerop (trace-of state))
          do (setf state (funcall after state)))
    state))

(deftest runs-agree-with-the-density-matrix
    (:suite run-checks :trials 250
     :claim "Of 1000 runs of a drawn quantum circuit with operations of all kinds, as many find each list of bits, and as many end before, as the matrices say, by a binomial tail of 1e-6")
  (with-factors ((quantum-circuit (steps-of-all-kinds 3 10)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((reference (state-of-runs count steps))
             (qubits (draw-qubits (draw (integers 1 count)) count (make-prng seed)))
             (quantum-register (make-quantum-register count :seed seed))
             (before (quantum-register-hyperlattice quantum-register))
             (found (sample-runs quantum-register (mapcar #'first steps) qubits 1000))
             (arrived (reduce #'+ found :key #'cdr)))
        (observe :arrived arrived)
        (expect (agrees-p arrived 1000 (trace-of reference)))
        (dolist (bits (all-bits (length qubits)))
          (expect (agrees-p (loop for (part . number) in found
                                  when (equal bits (coerce part 'list)) sum number)
                            1000
                            (marginal reference qubits bits count))))
        (expect (eq before (quantum-register-hyperlattice quantum-register)))
        (expect-equal 1 (quantum-register-success-probability quantum-register))))))

(deftest runs-without-chance-are-samples
    (:suite run-checks :trials 60
     :claim "Runs of a drawn quantum circuit of gates alone find what samples of its last state find with the same seed, from any state of the quantum register")
  (with-factors ((quantum-circuit (long-quantum-circuits 1 12 40 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((operations (mapcar #'first drawn))
             (half (floor (length operations) 2))
             (qubits (draw-qubits count count (make-prng seed)))
             (quantum-register (run-quantum-circuit (make-quantum-register count :seed seed) (subseq operations 0 half))))
        (expect-equal (sort (mapcar (lambda (part) (coerce (car part) 'list))
                                    (sample-qubits (run-quantum-circuit (make-quantum-register count :seed seed)
                                                                        operations)
                                                   qubits 30))
                            (lambda (a b) (loop for x in a for y in b
                                                unless (= x y) return (< x y))))
                      (mapcar (lambda (part) (coerce (car part) 'list))
                              (sample-runs quantum-register (nthcdr half operations) qubits 30)))))))

(deftest one-seed-the-same-runs
    (:suite run-checks :trials 80
     :claim "The same seed gives the same runs again, and in the other encoding of the state")
  (with-factors ((quantum-circuit (steps-of-all-kinds 4 12)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (flet ((runs (encoding)
               (sample-runs (make-quantum-register count :seed seed :encoding encoding)
                            (mapcar #'first steps)
                            (loop for qubit below count collect qubit)
                            40)))
        (let ((found (runs 'tensor-train)))
          (expect (equalp found (runs 'tensor-train)))
          (expect (equalp found (runs 'flat-basis))))))))

(deftest errors-on-a-long-way
    (:suite run-checks
     :claim "After an X, as many of 3000 runs of 40 flips with the chance 1/40, and of 40 dampings by 9/25 or 199/10000, find 1 as the chances say")
  (let ((quantum-register (make-quantum-register 1 :seed 11)))
    (flet ((ones (quantum-circuit)
             (or (cdr (assoc #*1 (sample-runs quantum-register quantum-circuit '(0) 3000) :test #'equal)) 0)))
      (expect (agrees-p (ones (cons '(:x 0) (loop repeat 40 collect '(:bit-flip 0 1/40))))
                        3000
                        (/ (+ 1 (expt 19/20 40)) 2)))
      (expect (agrees-p (ones (cons '(:x 0) (loop repeat 40 collect '(:damp 0 9/25))))
                        3000
                        (expt 16/25 40)))
      (expect (agrees-p (ones (cons '(:x 0) (loop repeat 40 collect '(:damp 0 199/10000))))
                        3000
                        (expt 9801/10000 40))))))

(deftest wrong-runs-are-refused
    (:suite run-checks
     :claim "Wrong quantum circuits, qubits and numbers are refused, 0 runs find nothing, runs of no qubit are counted, and a quantum circuit that can't happen ends every run")
  (let ((quantum-register (make-quantum-register 2)))
    (dolist (arguments '((((:cnot 0 2)) (0) 1) (() (2) 1) (() (0 0) 1) (() 0 1) (:h (0) 1)
                         (() (0) -1) (() (0) 1/2) (() (0) nil)))
      (expect-signals operation-error (apply #'sample-runs quantum-register arguments)))
    (expect-equal '() (sample-runs quantum-register '((:h 0)) '(0 1) 0))
    (expect (equalp '((#* . 5)) (sample-runs quantum-register '((:h 0)) '() 5)))
    (expect-equal '() (sample-runs quantum-register (list (list (make-quantum-operation
                                                                 '((1 . #2A((0 0) (0 1)))))
                                                                0))
                                   '(0) 9))
    (expect (equalp '((#*00 . 9)) (sample-runs quantum-register '((:depolarize 0 0)) '(0 1) 9)))))
