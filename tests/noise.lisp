;;;; tests/noise.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of noise, of measurement, and of what is drawn. The reference is what each noise
;;; does to a density matrix, by whole matrices and partial traces, and not by the lists of
;;; matrices that the library has. For depolarizing it is the other way to say it: the
;;; qubits are replaced by fully mixed ones, with the chance that belongs to it.

(defsuite noise-checks :parent all
  :documentation "Operations with several outcomes, and measurement.")

;;; ------------------------------------------------------------------
;;; The reference

(defun plus (a b)
  "The matrix A + B."
  (table (array-dimension a 0) (array-dimension a 1)
         (lambda (i j) (+ (aref a i j) (aref b i j)))))

(defun trace-of (a)
  "The sum of the diagonal of A."
  (loop for i below (array-dimension a 0) sum (aref a i i)))

(defun conjugated-by (matrix state)
  "MATRIX STATE MATRIX*, with whatever trace it has."
  (times matrix (times state (dagger matrix))))

(defun with-bits (index qubits bits count)
  "INDEX, a basis state of COUNT qubits, with BITS on QUBITS."
  (loop for qubit in qubits
        for bit in bits
        do (setf (ldb (byte 1 (- count 1 qubit)) index) bit))
  index)

(defun bits-at (index qubits count)
  "The bits of QUBITS in the basis state INDEX of COUNT qubits."
  (loop for qubit in qubits collect (bit-at index qubit count)))

(defun all-bits (number)
  "Every list of NUMBER bits."
  (loop for index below (expt 2 number)
        collect (loop for qubit below number collect (bit-at index qubit number))))

(defun replaced (state qubits count diagonal)
  "STATE on COUNT qubits after QUBITS are thrown away and new ones come in their place, whose
density matrix has the function DIAGONAL of their bits on its diagonal, and 0 off it."
  (table (expt 2 count) (expt 2 count)
         (lambda (i j)
           (let ((bits (bits-at i qubits count)))
             (if (equal bits (bits-at j qubits count))
                 (* (funcall diagonal bits)
                    (loop for old in (all-bits (length qubits))
                          sum (aref state (with-bits i qubits old count)
                                    (with-bits j qubits old count))))
                 0)))))

(defun textbook-noise (name qubits number state count)
  "The density matrix after the noise NAME with the chance or rate NUMBER on QUBITS, for STATE
on COUNT qubits. The trace is less than that of STATE when runs are lost."
  (flet ((mixed (chance other)
           (plus (scaled (- 1 chance) state) (scaled chance other)))
         (pauli (gate)
           (conjugated-by (embedded (textbook-matrix gate '()) qubits count) state)))
    (ecase name
      (:bit-flip (mixed number (pauli :x)))
      (:phase-flip (mixed number (pauli :z)))
      (:bit-phase-flip (mixed number (pauli :y)))
      (:depolarize (let ((size (expt 4 (length qubits))))
                     (mixed (/ (* size number) (1- size))
                            (replaced state qubits count
                                      (constantly (/ (expt 2 (length qubits))))))))
      (:reset (mixed number (replaced state qubits count
                                      (lambda (bits) (if (equal '(0) bits) 1 0)))))
      ;; Entries between 0 and 1 shrink by the root of 1 - rate, those of 1 by 1 - rate.
      (:damp (let ((root (rational-root (- 1 number))))
               (table (expt 2 count) (expt 2 count)
                      (lambda (i j)
                        (let ((a (bit-at i (first qubits) count))
                              (b (bit-at j (first qubits) count))
                              (entry (aref state i j)))
                          (cond ((= 1 a b) (* (- 1 number) entry))
                                ((/= a b) (* root entry))
                                (t (+ entry
                                      (* number
                                         (aref state (with-bits i qubits '(1) count)
                                               (with-bits j qubits '(1) count)))))))))))
      (:lose (scaled (- 1 number) state)))))

(defun rational-root (number)
  "The root of NUMBER, which is the square of a rational with a numerator and a denominator
below 100."
  (loop for denominator from 1 below 100
        do (loop for numerator from 0 to denominator
                 when (= number (expt (/ numerator denominator) 2))
                   do (return-from rational-root (/ numerator denominator))))
  (error "~S has no such root." number))

;;; ------------------------------------------------------------------
;;; Drawn noise

(defparameter *noise*
  '((:bit-flip 1) (:phase-flip 1) (:bit-phase-flip 1) (:depolarize 1) (:depolarize 2)
    (:reset 1) (:damp 1) (:lose 1))
  "Each noise with its number of qubits, as the documentation says.")

(defun draw-noise (count prng)
  "Drawn noise on COUNT qubits: a list of the operation, its name, its qubits and its number."
  (destructuring-bind (name arity)
      (draw (one-of (remove count *noise* :key #'second :test #'<)) prng)
    (let ((qubits (draw-qubits arity count prng))
          (number (case name
                    (:damp (draw (one-of '(0 9/25 16/25 3/4 5/9 24/25 1)) prng))
                    (:lose (draw (one-of '(0 1/10 1/3 7/8)) prng))
                    (t (draw (one-of '(0 1/100 1/7 1/2 3/4 15/16 1)) prng)))))
      (list (append (list name) qubits (list number)) name qubits number))))

(defun noisy-quantum-circuits (&key (max-qubits 3) (max-length 6) lossless)
  "A generator of lists of a number of qubits and a list of steps, half of them noise. A step is
a list of an operation and a function that takes a density matrix to the one after it."
  (make-generator
   (lambda (prng)
     (let ((count (draw (integers 1 max-qubits) prng)))
       (list count
             (loop repeat (draw (integers 0 max-length) prng)
                   collect (if (zerop (draw (integers 0 1) prng))
                               (destructuring-bind (operation qubits matrix)
                                   (draw-operation count prng)
                                 (list operation
                                       (lambda (state)
                                         (let ((new (conjugated-by (embedded matrix qubits count)
                                                                   state)))
                                           (scaled (/ (trace-of state) (trace-of new)) new)))))
                               (destructuring-bind (operation name qubits number)
                                   (loop for noise = (draw-noise count prng)
                                         unless (and lossless (eq :lose (second noise)))
                                           return noise)
                                 (list operation
                                       (lambda (state)
                                         (textbook-noise name qubits number state count)))))))))
   "drawn noisy quantum circuits"))

(defun reference-state (count steps)
  "The density matrix after STEPS on COUNT qubits that start as |0...0>."
  (reduce (lambda (state step) (funcall (second step) state)) steps
          :initial-value (table (expt 2 count) (expt 2 count)
                                (lambda (i j) (if (= 0 i j) 1 0)))))

(defun drawn-quantum-register (count steps &rest arguments)
  "A quantum register on COUNT qubits after the mean of STEPS, made with ARGUMENTS."
  (run-quantum-circuit (apply #'make-quantum-register count arguments) (mapcar #'first steps)))

(defun marginal (state qubits bits count)
  "The probability of BITS on QUBITS in the density matrix STATE."
  (loop for index below (expt 2 count)
        when (equal bits (bits-at index qubits count)) sum (aref state index index)))

;;; ------------------------------------------------------------------
;;; The mean and the set

(deftest noise-agrees-with-whole-matrices
    (:suite noise-checks :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "A drawn quantum circuit of gates and noise takes a quantum register to the density matrix that whole matrices and partial traces give, and QUANTUM-REGISTER-SUCCESS-PROBABILITY is its trace before it is scaled to 1")
  (with-factors ((quantum-circuit (noisy-quantum-circuits)))
    (destructuring-bind (count steps) quantum-circuit
      (let ((quantum-register (drawn-quantum-register count steps))
            (state (reference-state count steps)))
        (observe :steps (length steps))
        (expect-equal (trace-of state) (quantum-register-success-probability quantum-register))
        (expect (equalp (scaled (/ (trace-of state)) state) (state-of quantum-register))
                "the states are equal")))))

(deftest every-noise-for-every-chance
    (:suite noise-checks
     :claim "Each noise has the textbook's effect on 1 and 2 qubits of a Bell pair with a third one, for the chances 0, 1/3 and 1, or the rates 0, 5/9 and 1, and the names are those documented")
  (expect-equal (remove-duplicates (mapcar #'first *noise*)) (noise-names))
  (let ((start '((:h 0) (:cnot 0 1) (:ry 2 (:half-tangent 1/2)) (:s 0))))
    (loop for (name arity) in *noise*
          do (dolist (number (case name (:damp '(0 5/9 1)) (:lose '(0 1/3)) (t '(0 1/3 1))))
               (dolist (qubits (if (= 1 arity) '((0) (2)) '((0 1) (2 0))))
                 (let* ((quantum-register (run-quantum-circuit (make-quantum-register 3) start))
                        (state (textbook-noise name qubits number (state-of quantum-register) 3)))
                   (apply-operation quantum-register (append (list name) qubits (list number)))
                   (expect (equalp (scaled (/ (trace-of state)) state) (state-of quantum-register))
                           (format nil "~S on ~S by ~S" name qubits number))
                   (expect-equal (trace-of state) (quantum-register-success-probability quantum-register))))))))

(deftest outcomes-are-the-images-of-the-maps
    (:suite noise-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "OPERATION-OUTCOMES gives a state K R K*, scaled, with the probability W tr(K R K*), for each map of OPERATION-MAPS that can happen; their mean is what APPLY-OPERATION gives; and the quantum register stays as it was")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-length 3))
                 (noisep (one-of '(t t nil))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((prng (make-prng (draw (integers 0 (1- (expt 2 62))))))
             (quantum-register (drawn-quantum-register count steps))
             (before (quantum-register-hyperlattice quantum-register))
             (state (state-of quantum-register))
             (operation (first (if noisep (draw-noise count prng) (draw-operation count prng))))
             (outcomes (operation-outcomes quantum-register operation))
             (images (loop for (weight . map) in (operation-maps operation count)
                           for image = (scaled weight (conjugated-by (whole-matrix map count) state))
                           unless (zerop (trace-of image)) collect image)))
        (expect-equal (mapcar #'trace-of images) (mapcar #'car outcomes))
        (loop for image in images
              for (probability . hyperlattice) in outcomes
              do (expect (equalp image (scaled probability (density-matrix hyperlattice)))
                         (format nil "~S" operation)))
        (expect (eq before (quantum-register-hyperlattice quantum-register)))
        (expect-equal 1 (quantum-register-success-probability (make-quantum-register count)))
        (let ((mean (reduce #'plus images))
              (success (quantum-register-success-probability quantum-register)))
          (apply-operation quantum-register operation)
          (expect (equalp mean (scaled (trace-of mean) (state-of quantum-register))))
          (expect-equal (* success (trace-of mean)) (quantum-register-success-probability quantum-register)))))))

(deftest outcomes-of-known-operations
    (:suite noise-checks
     :claim "A gate has one outcome of probability 1; a flip with chance 16/25 has two, with the mean of purity 337/625; measuring half a Bell pair has two of 1/2; and a CZ that works one time in nine has one of 1/9")
  (let ((bell (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))))
        (measurement (make-quantum-operation '((1 . #2A((1 0) (0 0))) (1 . #2A((0 0) (0 1))))))
        (cz (make-quantum-operation '((1/9 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 -1)))))))
    (flet ((probabilities (quantum-register operation)
             (mapcar #'car (operation-outcomes quantum-register operation))))
      (expect-equal '(1) (probabilities bell '(:h 1)))
      (expect-equal '(9/25 16/25) (probabilities (make-quantum-register 1) '(:bit-flip 0 16/25)))
      (expect-equal '(1/2 1/2) (probabilities bell (list measurement 0)))
      (expect-equal '(1) (probabilities (make-quantum-register 1) (list measurement 0)))
      (expect-equal '(1/9) (probabilities bell (list cz 0 1))))
    (expect-equal 337/625
                  (purity (quantum-register-hyperlattice
                           (apply-operation (make-quantum-register 1) '(:bit-flip 0 16/25)))))
    (loop for ((nil . hyperlattice) bits) in (mapcar #'list
                                                     (operation-outcomes bell (list measurement 0))
                                                     '((0 0) (1 1)))
          do (expect-equal 1 (probability hyperlattice (basis-event bell bits))))
    (run-quantum-circuit bell (list (list cz 0 1) (list cz 1 0)))
    (expect-equal 1/81 (quantum-register-success-probability bell))
    (expect (equalp (scaled 1/2 (rows '(1 0 0 1) '(0 0 0 0) '(0 0 0 0) '(1 0 0 1)))
                    (state-of bell)))))

;;; ------------------------------------------------------------------
;;; Making operations

(defun determinant (a)
  "The determinant of the square matrix A, along its first row."
  (let ((size (array-dimension a 0)))
    (if (zerop size)
        1
        (loop for column below size
              sum (* (if (evenp column) 1 -1)
                     (aref a 0 column)
                     (determinant (table (1- size) (1- size)
                                         (lambda (i j)
                                           (aref a (1+ i) (if (< j column) j (1+ j)))))))))))

(defun no-negative-eigenvalue-p (a)
  "True if every determinant of some rows of A and the same columns is 0 or more."
  (let ((size (array-dimension a 0)))
    (loop for set from 1 below (expt 2 size)
          for kept = (loop for k below size when (logbitp k set) collect k)
          always (<= 0 (determinant (table (length kept) (length kept)
                                           (lambda (i j) (aref a (nth i kept) (nth j kept)))))))))

(deftest operations-add-up-to-one-at-most
    (:suite noise-checks :trials 400 :evidence (:max-failure-rate 1/50)
     :claim "MAKE-QUANTUM-OPERATION takes drawn outcomes on 1 or 2 qubits exactly when 1 less the sum of W K* K has no determinant of rows and the same columns below 0")
  (with-factors ((qubits (integers 1 2))
                 (number (integers 1 3))
                 (scale (one-of '(1/2 1/4 1/8 1/16 1/32))))
    (let* ((size (expt 2 qubits))
           (outcomes (loop repeat number
                           collect (cons (* scale (draw (one-of '(1 1/2 1/3))))
                                         (table size size
                                                (lambda (i j)
                                                  (declare (ignore i j))
                                                  (if (zerop (draw (integers 0 1)))
                                                      0
                                                      (complex (draw (integers -1 1))
                                                               (draw (integers -1 1)))))))))
           (sum (reduce #'plus (loop for (weight . matrix) in outcomes
                                     collect (scaled weight (times (dagger matrix) matrix)))))
           (possible (no-negative-eigenvalue-p (plus (unit-matrix size) (scaled -1 sum))))
           (made (handler-case (make-quantum-operation outcomes) (operation-error () nil))))
      (observe :possible possible)
      (if (zerop (trace-of sum))
          (expect (null made) "nothing can happen")
          (expect-equal possible (and made t)))
      (when made
        (expect-equal qubits (quantum-operation-qubits made))
        (expect (equalp sum
                        (reduce #'plus
                                (loop for (weight . map) in (quantum-operation-maps made)
                                      for matrix = (whole-matrix map qubits)
                                      collect (scaled weight (times (dagger matrix) matrix))))))))))

(deftest a-certain-outcome-is-a-gate
    (:suite noise-checks
     :claim "GATE is a subclass of QUANTUM-OPERATION; one outcome that is certain makes a gate of its class, phase included; noise with chance 0 is the identity gate and a flip with chance 1 is X; and a gate has one map, of weight 1 over its UNITARY-FACTOR")
  (expect (subtypep 'gate 'quantum-operation))
  (expect (not (subtypep 'quantum-operation 'gate)))
  (flet ((made (&rest outcomes) (class-name-of (make-quantum-operation outcomes))))
    (expect-equal 'gate (made '(1/2 . #2A((1 1) (1 -1)))))
    (expect-equal 'permutation-gate (made '(0 . #2A((1 0) (0 0))) '(1 . #2A((0 1) (1 0)))))
    (expect-equal 'diagonal-gate (made '(1/4 . #2A((-2 0) (0 -2))) '(1 . #2A((0 0) (0 0)))))
    (expect-equal 'quantum-operation (made '(1/4 . #2A((1 1) (1 -1)))))
    (expect-equal 'quantum-operation (made '(1 . #2A((1 0) (0 0))))))
  (dolist (name (noise-names))
    (expect-equal 'identity-gate (class-name-of (find-operation name 0))))
  (expect-equal 'permutation-gate (class-name-of (find-operation :bit-flip 1)))
  (expect (equalp (whole-matrix (cdr (first (operation-maps '(:controlled (0) (:bit-phase-flip 1 1)) 2))) 2)
                  (controlled (textbook-matrix :y '())))
          "a flip that is certain can have a control")
  (dolist (gate (list (find-gate :h) (find-gate :sqrt-x) (gate-adjoint (find-gate :u3 0 0 :half-turn))
                      (controlled-gate (find-gate :y) 2)))
    (expect-equal 1 (length (quantum-operation-maps gate)))
    (destructuring-bind ((weight . map)) (quantum-operation-maps gate)
      (expect (eq map (gate-map gate)))
      (expect-equal 1 (* weight (unitary-factor map)))
      (expect-equal (gate-qubits gate) (quantum-operation-qubits gate))
      (expect (eq gate (find-operation gate)))))
  (expect (search "on 1 qubit, 2 outcomes" (prin1-to-string (find-operation :bit-flip 1/2)))))

(defmethod operation-parameter-count ((name (eql 'biased)))
  "Two chances."
  2)

(defmethod find-operation ((name (eql 'biased)) &rest parameters)
  "X with the first chance, and Z with the second."
  (destructuring-bind (x z) parameters
    (make-quantum-operation (list (cons (- 1 x z) (unit-matrix 2))
                                  (cons x (textbook-matrix :x '()))
                                  (cons z (textbook-matrix :z '()))))))

(deftest one-method-adds-noise
    (:suite noise-checks
     :claim "Noise that a method on FIND-OPERATION adds works in a quantum circuit by its name and as an object, and so does a gate that a method on FIND-GATE adds")
  (let ((by-name (run-quantum-circuit (make-quantum-register 2) '((:h 1) (biased 1 1/5 3/10))))
        (by-object (run-quantum-circuit (make-quantum-register 2) (list '(:h 1) (list (find-operation 'biased 1/5 3/10) 1)))))
    (expect (equalp (state-of by-name) (state-of by-object)))
    (expect (equalp (rows '(1/2 1/5 0 0) '(1/5 1/2 0 0) '(0 0 0 0) '(0 0 0 0)) (state-of by-name))))
  (expect (typep (find-operation 'mixer) 'gate))
  (expect (not (member 'biased (noise-names)))))

(deftest one-mean-two-lists
    (:suite noise-checks
     :claim "Z with chance 1/2 and -Z with chance 1/2 have one mean, and different ones with a control, which is why noise takes no control")
  (flet ((operation (z)
           (make-quantum-operation (list (cons 1/2 (unit-matrix (array-dimension z 0))) (cons 1/2 z))))
         (after (operation &rest qubits)
           (run-quantum-circuit (make-quantum-register 2) (list '(:h 0) '(:ry 1 (:half-tangent 1/2)) (cons operation qubits)))))
    (let ((z (textbook-matrix :z '()))
          (minus-z (scaled -1 (textbook-matrix :z '()))))
      (expect (equalp (state-of (after (operation z) 1)) (state-of (after (operation minus-z) 1))))
      (expect (not (equalp (state-of (after (operation (controlled z)) 0 1))
                           (state-of (after (operation (controlled minus-z)) 0 1))))))))

(defparameter *malformed-noise*
  '((:bit-flip) (:bit-flip 0) (:bit-flip 1/2) (:bit-flip 0 1 1/2) (:bit-flip 0 3/2) (:reset 0 -1/2)
    (:damp 0 2) (:lose 0 1) (:depolarize 0 1 2 1/2) (:depolarize 0 0 1/2) (:phase-flip 3 1/2)
    (:bit-flip 0 :often) (:bit-flip 0 #C(1 1)) (:controlled (0) (:bit-flip 1 1/2))
    (:controlled (0) (:lose 1 1/2)))
  "Noise that is malformed on 3 qubits.")

(deftest wrong-noise-is-refused
    (:suite noise-checks
     :claim "Malformed noise signals an OPERATION-ERROR about the operation, a float or a rate without an exact root signals INEXACT-OPERATION, and MAKE-QUANTUM-OPERATION refuses what is no list of outcomes")
  (dolist (operation *malformed-noise*)
    (let ((condition (handler-case (progn (operation-maps operation 3) nil)
                       (operation-error (c) c))))
      (expect condition (format nil "~S is refused" operation))
      (expect (not (typep condition 'inexact-operation)) (format nil "~S is not inexact" operation))
      (expect-equal operation (operation-error-operation condition))))
  (dolist (operation '((:bit-flip 0 0.5) (:depolarize 0 1 1d-3) (:damp 0 1/3) (:lose 0 0.0)))
    (expect-signals inexact-operation (operation-maps operation 3)
                    :description (format nil "~S is inexact" operation)))
  (dolist (outcomes (list '() 1 '(1) '((1 . 1)) '((1 . #2A((1 0) (0 1))) . 2)
                          '((-1 . #2A((1 0) (0 0)))) '((0 . #2A((1 0) (0 1))))
                          '((1 . #2A((0 0) (0 0)))) '((#C(0 1) . #2A((1 0) (0 0))))
                          '((1 . #2A((1 0) (0 1))) (1/100 . #2A((0 1) (1 0))))
                          (list (cons 1/2 (unit-matrix 2)) (cons 1/2 (unit-matrix 4)))))
    (let ((condition (handler-case (progn (make-quantum-operation outcomes) nil)
                       (operation-error (c) c))))
      (expect (and condition (not (typep condition 'inexact-operation))) (format nil "~S" outcomes))))
  (dolist (outcomes '(((0.5 . #2A((1 0) (0 1)))) ((1 . #2A((0.5 0) (0 0))))))
    (expect-signals inexact-operation (make-quantum-operation outcomes)))
  (dolist (call (list '(:depolarize 1/2 3) '(:depolarize) '(:reset 1/2 1/2) '(:frob 1/2)
                      (list (find-operation :reset 1/2) 1/2)))
    (expect-signals operation-error (apply #'find-operation call)
                    :description (format nil "~S" call)))
  (dolist (seed (list -1 1/2 1.0 "7" (expt 2 8192)))
    (expect-signals operation-error (make-quantum-register 1 :seed seed))))

(deftest impossible-outcomes-change-nothing
    (:suite noise-checks
     :claim "A quantum circuit that asks for an outcome of probability 0 is refused by RUN-QUANTUM-CIRCUIT and SAMPLE-QUANTUM-CIRCUIT, and leaves the state and the success probability as they were")
  (let* ((is-1 (make-quantum-operation '((1 . #2A((0 0) (0 1))))))
         (two (make-quantum-operation '((1/2 . #2A((0 0) (0 1))) (1/2 . #2A((0 1) (0 0))))))
         (quantum-register (run-quantum-circuit (make-quantum-register 2 :seed 5) '((:h 1) (:lose 1 1/2))))
         (before (quantum-register-hyperlattice quantum-register)))
    (dolist (run (list #'run-quantum-circuit #'sample-quantum-circuit))
      (dolist (operation (list (list is-1 0) (list two 0)))
        (expect-signals operation-error (funcall run quantum-register (list '(:x 1) operation)))
        (expect (eq before (quantum-register-hyperlattice quantum-register)))
        (expect-equal 1/2 (quantum-register-success-probability quantum-register))
        (expect-equal '() (operation-outcomes quantum-register operation))))
    (dolist (qubits '((2) (0 0) 0 (0 . 1) (:x)))
      (expect-signals operation-error (measure-qubits quantum-register qubits)
                      :description (format nil "~S" qubits)))
    (expect (eq before (quantum-register-hyperlattice quantum-register)))))

;;; ------------------------------------------------------------------
;;; Measurement

(deftest measuring-projects-the-state
    (:suite noise-checks :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "MEASURE-QUBITS returns bits with the probability that the density matrix gives them, leaves the state projected onto them, and finds them again with probability 1")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-length 5)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((quantum-register (drawn-quantum-register count steps :seed seed))
             (state (state-of quantum-register))
             (success (quantum-register-success-probability quantum-register))
             (qubits (draw-qubits (draw (integers 1 count)) count (make-prng seed))))
        (multiple-value-bind (bits probability) (measure-qubits quantum-register qubits)
          (let ((bits (coerce bits 'list)))
            (observe :bits (length bits))
            (expect (plusp probability))
            (expect-equal (marginal state qubits bits count) probability)
            (expect (equalp (table (expt 2 count) (expt 2 count)
                                   (lambda (i j)
                                     (if (and (equal bits (bits-at i qubits count))
                                              (equal bits (bits-at j qubits count)))
                                         (/ (aref state i j) probability)
                                         0)))
                            (state-of quantum-register)))
            (expect-equal success (quantum-register-success-probability quantum-register))
            (multiple-value-bind (again certain) (measure-qubits quantum-register (reverse qubits))
              (expect-equal (reverse bits) (coerce again 'list))
              (expect-equal 1 certain))))))))

(deftest teleported-states-arrive
    (:suite noise-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "A drawn state of one qubit arrives on another, through a Bell pair, two measured bits and the gates that they ask for")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))))
    (let* ((prng (make-prng seed))
           (gates (loop repeat 4 collect (first (draw-operation 1 prng))))
           (quantum-register (run-quantum-circuit (make-quantum-register 3 :seed seed)
                                                  (append gates '((:h 1) (:cnot 1 2) (:cnot 0 1) (:h 0)))))
           (bits (measure-qubits quantum-register '(0 1))))
      (observe :bits (coerce bits 'list))
      (when (= 1 (sbit bits 1)) (apply-operation quantum-register '(:x 2)))
      (when (= 1 (sbit bits 0)) (apply-operation quantum-register '(:z 2)))
      (expect (equalp (state-of (run-quantum-circuit (make-quantum-register 1) gates))
                      (density-matrix (reduced-state (quantum-register-hyperlattice quantum-register) '(2))))))))

(deftest many-qubits-are-measured
    (:suite noise-checks
     :claim "All 64 bits of a GHZ state agree, with probability 1/2, and are there again with probability 1; measuring no qubit gives no bits; and the bits are in the order that was asked for")
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 64 :seed 1)
                                               (cons '(:h 0) (loop for i below 63 collect (list :cnot i (1+ i)))))))
    (multiple-value-bind (bits probability) (measure-qubits quantum-register (loop for i below 64 collect i))
      (expect-equal 64 (length bits))
      (expect-equal 1 (length (remove-duplicates bits)))
      (expect-equal 1/2 probability)
      (expect-equal (list bits 1)
                    (multiple-value-list
                     (measure-qubits quantum-register (loop for i below 64 collect i))))))
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 3) '((:x 1)))))
    (expect-equal '(#*100 1) (multiple-value-list (measure-qubits quantum-register '(1 0 2))))
    (expect-equal '(#*001 1) (multiple-value-list (measure-qubits quantum-register '(2 0 1))))
    (expect-equal '(#* 1) (multiple-value-list (measure-qubits quantum-register '())))
    (expect (typep (measure-qubits quantum-register '(0)) 'simple-bit-vector))))

;;; ------------------------------------------------------------------
;;; What is drawn

(deftest samples-agree-with-the-mean
    (:suite noise-checks :trials 60
     :claim "In 400 runs of a drawn noisy quantum circuit by SAMPLE-QUANTUM-CIRCUIT, all qubits measured, each basis state's count agrees with its probability in the mean state, by a binomial tail of 1e-6")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 2 :max-length 5))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((state (state-of (drawn-quantum-register count steps)))
             (operations (mapcar #'first steps))
             (qubits (loop for qubit below count collect qubit))
             (counts (make-hash-table :test #'equal)))
        (loop for k below 400
              for quantum-register = (sample-quantum-circuit (make-quantum-register count :seed (+ seed k)) operations)
              do (incf (gethash (coerce (measure-qubits quantum-register qubits) 'list) counts 0)))
        (dolist (bits (all-bits count))
          (let ((probability (marginal state qubits bits count))
                (seen (gethash bits counts 0)))
            (expect (agrees-p seen 400 probability)
                    (format nil "~S: ~D of 400 for ~S" bits seen probability))))))))

(deftest samples-are-outcomes
    (:suite noise-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "SAMPLE-QUANTUM-CIRCUIT leaves a pure state pure, unlike the mean, with the state and the success probability that one of OPERATION-OUTCOMES and the sum of them give, and the outcomes come as often as they say")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))))
    (let* ((prng (make-prng seed))
           (count (draw (integers 1 2) prng))
           (gates (loop repeat 4 collect (first (draw-operation count prng))))
           (noise (first (draw-noise count prng)))
           (outcomes (operation-outcomes (run-quantum-circuit (make-quantum-register count) gates) noise))
           (total (reduce #'+ outcomes :key #'car))
           (counts (make-array (length outcomes) :initial-element 0)))
      (observe :outcomes (length outcomes))
      (loop for k below 100
            for quantum-register = (sample-quantum-circuit (make-quantum-register count :seed (+ seed k))
                                                           (append gates (list noise)))
            for position = (position-if (lambda (outcome)
                                          (equal-states-p (cdr outcome)
                                                          (quantum-register-hyperlattice quantum-register)))
                                        outcomes)
            do (expect position "the state is one of the outcomes")
               (when position (incf (aref counts position)))
               (expect-equal 1 (purity (quantum-register-hyperlattice quantum-register)))
               (expect-equal total (quantum-register-success-probability quantum-register)))
      ;; Two outcomes can hold one state, so add up the probabilities for each state.
      (loop for (nil . hyperlattice) in outcomes
            for position from 0
            for probability = (loop for (probability . other) in outcomes
                                    when (equal-states-p other hyperlattice) sum probability)
            when (= position (position hyperlattice outcomes :key #'cdr :test #'equal-states-p))
              do (expect (agrees-p (aref counts position) 100 (/ probability total)))))))

(deftest samples-of-one-state
    (:suite noise-checks :trials 100
     :claim "In 400 samples of drawn qubits in a drawn mean state, each list of bits comes as often as the density matrix says, by a binomial tail of 1e-6, those of probability 0 never do, no list is there twice, and the state stays")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-length 6)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((quantum-register (drawn-quantum-register count steps :seed seed))
             (before (quantum-register-hyperlattice quantum-register))
             (state (state-of quantum-register))
             (success (quantum-register-success-probability quantum-register))
             (qubits (draw-qubits (draw (integers 1 count)) count (make-prng seed)))
             (found (sample-qubits quantum-register qubits 400)))
        (observe :lists (length found))
        (expect-equal 400 (reduce #'+ found :key #'cdr))
        (dolist (bits (all-bits (length qubits)))
          (let ((all (remove bits found :key (lambda (part) (coerce (car part) 'list))
                                        :test-not #'equal)))
            (expect (<= (length all) 1))
            (expect (agrees-p (reduce #'+ all :key #'cdr) 400 (marginal state qubits bits count)))))
        (expect (eq before (quantum-register-hyperlattice quantum-register)))
        (expect-equal success (quantum-register-success-probability quantum-register))))))

(deftest samples-of-many-qubits
    (:suite noise-checks
     :claim "Samples of a GHZ state of 2000 qubits have equal bits, those of qubits that are all 1 or 0 say so in the order that was asked for, no qubits give an empty list and no samples none, one seed gives the samples that are written down here, and what is no number is refused")
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 2000 :seed 3)
                                               (cons '(:h 0) (loop for q from 1 below 2000 collect (list :cnot 0 q))))))
    (dolist (qubits (list (loop for q below 2000 collect q) '(1999 0 7)))
      (let ((found (sample-qubits quantum-register qubits 1000)))
        (expect-equal 2 (length found))
        (loop for (bits . count) in found
              do (expect-equal (length qubits) (length bits))
                 (expect-equal 1 (length (remove-duplicates bits)))
                 (expect (agrees-p count 1000 1/2))))))
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 3 :seed 1) '((:x 1)))))
    (expect-equal '((#*100 . 7)) (sample-qubits quantum-register '(1 0 2) 7))
    (expect-equal '((#*001 . 1)) (sample-qubits quantum-register '(2 0 1) 1))
    (expect-equal '((#* . 5)) (sample-qubits quantum-register '() 5))
    (expect-equal '() (sample-qubits quantum-register '(0) 0))
    (expect (typep (car (first (sample-qubits quantum-register '(0) 1))) 'simple-bit-vector))
    (dolist (qubits '((3) (0 0) 0 (0 . 1)))
      (expect-signals operation-error (sample-qubits quantum-register qubits 1)))
    (dolist (number '(-1 1/2 1.0 nil))
      (expect-signals operation-error (sample-qubits quantum-register '(0) number)))))

(deftest a-draw-stops-where-it-differs
    (:suite noise-checks :trials 60
     :claim "A draw against a chance that agrees with it in its first 32 or 64 bits is decided by the bits after them, and a chance of 0 or 1 draws nothing")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))) (words (integers 1 2)))
    (flet ((generator () (blackfire/quantum-register::%seeded-generator seed)))
      (let* ((ahead (generator))
             (drawn (loop repeat (1+ words) collect (cl-isaac:rand-bits ahead 32)))
             (number (reduce (lambda (sum word) (+ (* sum (expt 2 32)) word)) drawn))
             (whole (expt 2 (* 32 (1+ words)))))
        (expect-equal 1 (blackfire/quantum-register::%draws-below 1 (/ (1+ number) whole) (generator)))
        (when (plusp number)
          (expect-equal 0 (blackfire/quantum-register::%draws-below 1 (/ (- number 1/2) whole) (generator))))
        (let ((generator (generator)))
          (expect-equal 0 (blackfire/quantum-register::%draws-below 9 0 generator))
          (expect-equal 9 (blackfire/quantum-register::%draws-below 9 1 generator))
          (expect-equal (first drawn) (cl-isaac:rand-bits generator 32)))))))

(deftest one-seed-one-run
    (:suite noise-checks
     :claim "A seed gives the same bits on every Lisp, which are written down here; a quantum register without one says which it has; and another seed gives other bits")
  (flet ((bits (seed &optional (count 32))
           (let ((qubits (loop for qubit below count collect qubit)))
             (measure-qubits (run-quantum-circuit (make-quantum-register count :seed seed)
                                                  (loop for qubit in qubits collect (list :h qubit)))
                             qubits))))
    (expect-equal "10011000111101001111011000010101" (format nil "~{~D~}" (coerce (bits 42) 'list)))
    (expect-equal "11000001001110010110011100100000" (format nil "~{~D~}" (coerce (bits (expt 3 200)) 'list)))
    (expect (not (equal (bits 0) (bits (expt 2 8191)))) "the highest bit of a seed counts")
    (let* ((quantum-register (run-quantum-circuit (make-quantum-register 40) (loop for qubit below 40 collect (list :h qubit))))
           (found (measure-qubits quantum-register (loop for qubit below 40 collect qubit))))
      (expect-equal found (bits (quantum-register-seed quantum-register) 40))
      (expect (not (= (quantum-register-seed quantum-register) (quantum-register-seed (make-quantum-register 40))))))
    (expect-equal 42 (quantum-register-seed (make-quantum-register 1 :seed 42)))
    (let ((quantum-circuit '((:h 0) (:bit-flip 0 1/3) (:damp 0 9/25) (:h 1) (:depolarize 0 1 1/2) (:h 0) (:reset 1 1/2))))
      (expect-equal "01 00 01 00 00 10 10 10 00 00 01 00"
                    (format nil "~{~A~^ ~}"
                            (loop with quantum-register = (make-quantum-register 2 :seed 7)
                                  repeat 12
                                  do (sample-quantum-circuit quantum-register quantum-circuit)
                                  collect (format nil "~{~D~}" (coerce (measure-qubits quantum-register '(0 1)) 'list))))))))

(deftest draws-are-exact
    (:suite noise-checks :trials 60
     :claim "The position that is drawn from probabilities with a large denominator comes as often as they say, by a binomial tail of 1e-6, and one of probability 0 never comes")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))) (length (integers 1 5)))
    (let* ((generator (blackfire/quantum-register::%seeded-generator seed))
           (weights (cons 0 (loop repeat length collect (/ (draw (integers 1 1000)) (draw (integers 1 1000))))))
           (probabilities (loop with sum = (reduce #'+ weights) for weight in weights collect (/ weight sum)))
           (counts (make-array (length probabilities) :initial-element 0)))
      (loop repeat 500 do (incf (aref counts (blackfire/quantum-register::%draw probabilities generator))))
      (loop for probability in probabilities
            for count across counts
            do (expect (agrees-p count 500 probability) (format nil "~D of 500 for ~S" count probability)))
      (expect-equal 0 (aref counts 0)))))
