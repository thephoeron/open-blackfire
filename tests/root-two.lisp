;;;; tests/root-two.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of T, its inverse, controlled Hadamard, and all that the root of 2 reaches from there. The
;;; reference is whole matrices again, whose entries are polynomials in x = e^(i pi/4), with
;;; x^4 = -1: a list of 4 rationals, the coefficients of 1, x, x^2 = i and x^3. The library keeps
;;; p + q r instead, for the root r = x - x^3 of 2.

(defsuite root-two-checks :parent all
  :documentation "Gates, noise, measurements and samples with the root of 2, against whole matrices.")

;;; ------------------------------------------------------------------
;;; The reference

(defun poly (number)
  "The polynomial for NUMBER, an exact number of the library, or NUMBER if it is a polynomial."
  (if (listp number)
      number
      (let ((p (exact-rational-part number))
            (q (exact-root-part number)))
        (list (realpart p)
              (+ (realpart q) (imagpart q))
              (imagpart p)
              (- (imagpart q) (realpart q))))))

(defun poly+ (a b)
  "The sum of A and B, polynomials or numbers."
  (mapcar #'+ (poly a) (poly b)))

(defun poly* (a b)
  "The product of A and B, polynomials or numbers."
  (let ((product (list 0 0 0 0)))
    (loop for x in (poly a)
          for i from 0
          unless (zerop x)
            do (loop for y in (poly b)
                     for j from 0
                     do (multiple-value-bind (turns power) (floor (+ i j) 4)
                          (incf (nth power product) (if (oddp turns) (- (* x y)) (* x y))))))
    product))

(defun poly-conjugate (a)
  "The complex conjugate of A, a polynomial or a number: 1/x is -x^3."
  (destructuring-bind (a0 a1 a2 a3) (poly a)
    (list a0 (- a3) (- a2) (- a1))))

(defun poly= (a b)
  "True if A and B, polynomials or numbers, are equal."
  (every #'= (poly a) (poly b)))

(defun poly-value (a)
  "A double near A, the polynomial for a real number."
  (destructuring-bind (a0 a1 a2 a3) (poly a)
    (declare (ignore a2))
    (+ (float a0 1d0) (/ (float (- a1 a3) 1d0) (sqrt 2d0)))))

(defun poly-sum (function count)
  "The sum of the values of FUNCTION on the integers below COUNT."
  (loop with sum = (poly 0)
        for k below count
        do (setf sum (poly+ sum (funcall function k)))
        finally (return sum)))

(defun poly-times (a b)
  "The matrix product A B."
  (table (array-dimension a 0) (array-dimension b 1)
         (lambda (i j)
           (poly-sum (lambda (k) (poly* (aref a i k) (aref b k j))) (array-dimension b 0)))))

(defun poly-dagger (a)
  "The conjugate transpose of A."
  (table (array-dimension a 1) (array-dimension a 0)
         (lambda (i j) (poly-conjugate (aref a j i)))))

(defun poly-scaled (number a)
  "NUMBER times the matrix A."
  (table (array-dimension a 0) (array-dimension a 1)
         (lambda (i j) (poly* number (aref a i j)))))

(defun poly-plus (a b)
  "The matrix A + B."
  (table (array-dimension a 0) (array-dimension a 1)
         (lambda (i j) (poly+ (aref a i j) (aref b i j)))))

(defun poly-trace (a)
  "The sum of the diagonal of A."
  (poly-sum (lambda (i) (aref a i i)) (array-dimension a 0)))

(defun same-matrices-p (a b)
  "True if the matrices A and B, of polynomials or numbers, are equal."
  (and (equal (array-dimensions a) (array-dimensions b))
       (loop for k below (array-total-size a)
             always (poly= (row-major-aref a k) (row-major-aref b k)))))

(defun map-matrix (map count)
  "The matrix of the linear map MAP of COUNT qubits, summed from its terms."
  (let ((size (expt 2 count))
        (terms (linear-map-terms map)))
    (table size size
           (lambda (i j)
             (reduce #'poly+
                     (loop for term in terms
                           collect (reduce #'poly*
                                           (loop for qubit below count
                                                 for a = (bit-at i qubit count)
                                                 for b = (bit-at j qubit count)
                                                 for part = (assoc qubit term)
                                                 collect (cond (part (aref (cdr part) a b))
                                                               ((= a b) 1)
                                                               (t 0)))))
                     :initial-value 0)))))

;;; ------------------------------------------------------------------
;;; Drawn steps
;;;
;;; A step is a list of an operation and of a function that takes a density matrix to the one after
;;; it, whose trace is smaller when runs are lost.

(defparameter *x* '(0 1 0 0)
  "The polynomial for e^(i pi/4).")

(defparameter *half-root* '(0 1/2 0 -1/2)
  "The polynomial for 1 over the root of 2.")

(defun root-two-matrix (name)
  "The unitary matrix of the gate NAME, T, its inverse, Hadamard or that with a control."
  (ecase name
    (:t (rows '(1 0) (list 0 *x*)))
    (:tdg (rows '(1 0) (list 0 (poly-conjugate *x*))))
    (:h (poly-scaled *half-root* (rows '(1 1) '(1 -1))))
    (:ch (controlled (root-two-matrix :h)))))

(defun outcomes-step (operation outcomes qubits count)
  "The step of OPERATION with OUTCOMES, conses (WEIGHT . MATRIX), on QUBITS among COUNT."
  (let ((whole (loop for (weight . matrix) in outcomes
                     collect (cons weight (embedded matrix qubits count)))))
    (list operation
          (lambda (state)
            (reduce #'poly-plus
                    (loop for (weight . matrix) in whole
                          collect (poly-scaled weight
                                               (poly-times matrix
                                                           (poly-times state
                                                                       (poly-dagger matrix))))))))))

(defun draw-root-two-gate (count prng)
  "A step of a gate on COUNT qubits, half of them T, its inverse, or Hadamard with or without a
control, and others with controls."
  (let ((controls (if (and (< 1 count) (zerop (draw (integers 0 3) prng))) 1 0)))
    (destructuring-bind (operation qubits matrix)
        (if (zerop (draw (integers 0 1) prng))
            (let* ((name (draw (one-of (if (< 1 (- count controls)) '(:t :tdg :h :ch) '(:t :tdg :h)))
                               prng))
                   (qubits (draw-qubits (if (eq :ch name) 2 1) (- count controls) prng)))
              (list (cons name qubits) qubits (root-two-matrix name)))
            (draw-operation (- count controls) prng (remove :h (mapcar #'first *signatures*))))
      (if (zerop controls)
          (outcomes-step operation (list (cons 1 matrix)) qubits count)
          (let ((all (cons (1- count) qubits)))
            (outcomes-step (list :controlled (list (1- count)) operation)
                           (list (cons 1 (controlled matrix))) all count))))))

(defparameter *root* (make-root-two-number 0 1)
  "The root of 2, as the library has it.")

(defparameter *kinds-with-the-root*
  (let* ((half (exact-quotient *root* 2))
         (turned (make-root-two-number 0 #C(1/4 1/4))) ; e^(i pi/4) / 2
         (back (exact-conjugate turned)))
    (list
     ;; A measurement along the axis between x and y.
     (list (cons 1 (rows (list 1/2 back) (list turned 1/2)))
           (cons 1 (rows (list 1/2 (exact-product -1 back)) (list (exact-product -1 turned) 1/2))))
     ;; Flips with the chance 2^(1/2) - 1.
     (list (cons (exact-difference *root* 1) #2A((0 1) (1 0)))
           (cons (exact-difference 2 *root*) #2A((1 0) (0 1))))
     ;; A filter that lets |1> through half of the time, and one that lets only one state through.
     (list (cons 1 (rows '(1 0) (list 0 half))))
     (list (cons 1/3 (rows (list 1/2 back) (list turned 1/2))))
     ;; Damping and a flip of the phase, some of the time.
     (list (cons half #2A((1 0) (0 1)))
           (cons (exact-difference 1 half) #2A((0 1) (0 0)))
           (cons (exact-difference 1 half) #2A((1 0) (0 0))))))
  "Lists of the outcomes of operations on one qubit, with the root of 2 in weights or matrices.")

(defun draw-root-two-noise (count prng &optional lossless)
  "A step of noise on one of COUNT qubits. No run is lost if LOSSLESS."
  (let* ((qubits (list (draw (integers 0 (1- count)) prng)))
         (chance (draw (one-of '(0 1/7 1/2 1)) prng))
         (kind (draw (integers 0 (if lossless 5 7)) prng))
         (name (nth kind '(:damp :bit-flip :reset))))
    (flet ((named (&rest outcomes)
             (outcomes-step (append (list name) qubits (list chance)) outcomes qubits count))
           (one-of-the-kinds (number)
             (let ((outcomes (nth number *kinds-with-the-root*)))
               (outcomes-step (cons (make-quantum-operation outcomes) qubits)
                              outcomes qubits count))))
      (ecase kind
        (0 (let ((chance (draw (one-of '(1/2 7/8 1 9/25)) prng)))
             (outcomes-step (append (list name) qubits (list chance))
                            (list (cons 1 (rows '(1 0)
                                                (list 0 (ecase chance
                                                          (1/2 *half-root*)
                                                          (7/8 (poly* 1/2 *half-root*))
                                                          (1 0)
                                                          (9/25 4/5)))))
                                  (cons chance #2A((0 1) (0 0))))
                            qubits count)))
        (1 (named (cons (- 1 chance) #2A((1 0) (0 1))) (cons chance #2A((0 1) (1 0)))))
        (2 (named (cons (- 1 chance) #2A((1 0) (0 1)))
                  (cons chance #2A((1 0) (0 0))) (cons chance #2A((0 1) (0 0)))))
        (3 (one-of-the-kinds 0))
        (4 (one-of-the-kinds 1))
        (5 (one-of-the-kinds 4))
        (6 (one-of-the-kinds 2))
        (7 (one-of-the-kinds 3))))))

(defun root-two-quantum-circuits (&key (max-qubits 3) (max-length 8) (noise 1/3) lossless)
  "A generator of lists of a number of qubits and a list of steps, the part NOISE of them noise."
  (make-generator
   (lambda (prng)
     (let ((count (draw (integers 1 max-qubits) prng)))
       (list count
             (loop repeat (draw (integers 0 max-length) prng)
                   collect (if (< (draw (integers 0 11) prng) (* 12 noise))
                               (draw-root-two-noise count prng lossless)
                               (draw-root-two-gate count prng))))))
   "drawn quantum circuits with the root of 2"))

(defun root-two-reference (count steps)
  "The density matrix after STEPS on COUNT qubits that start as |0...0>, with the trace that is left."
  (let ((state (table (expt 2 count) (expt 2 count) (lambda (i j) (poly (if (= 0 i j) 1 0))))))
    (loop for (nil after) in steps
          do (setf state (funcall after state)))
    state))

(defun poly-marginal (state qubits bits count)
  "What the diagonal of STATE has for BITS on QUBITS."
  (poly-sum (lambda (index)
              (if (equal bits (bits-at index qubits count)) (aref state index index) 0))
            (expt 2 count)))

(defun holds-p (quantum-register reference)
  "True if QUANTUM-REGISTER has the state REFERENCE, scaled to the trace 1, and its trace as the
success probability."
  (let ((trace (poly-trace reference)))
    (and (poly= trace (quantum-register-success-probability quantum-register))
         (same-matrices-p reference (poly-scaled trace (state-of quantum-register))))))

(defun possible-p (reference)
  "True unless the trace of REFERENCE is 0."
  (not (poly= 0 (poly-trace reference))))

;;; ------------------------------------------------------------------
;;; Gates

(deftest gates-with-the-root-of-2
    (:suite root-two-checks
     :claim "T, its inverse and Hadamard with a control have their textbook matrices, phase included, and their classes; T twice is S, 8 times is 1, and the adjoint of T is its inverse; gates are made once")
  (loop for (name class qubits) in '((:t diagonal-gate 1) (:tdg diagonal-gate 1) (:ch gate 2))
        for gate = (find-gate name)
        do (expect (same-matrices-p (root-two-matrix name) (map-matrix (gate-map gate) qubits))
                   (format nil "~S" name))
           (expect-equal class (class-name-of gate))
           ;; The gate by name was made when the library was loaded, this one now.
           (let ((matrix (map-matrix (gate-map gate) qubits)))
             (expect-equal class
                           (class-name-of
                            (make-gate (table (expt 2 qubits) (expt 2 qubits)
                                              (lambda (i j) (library-number (aref matrix i j))))))))
           (expect-equal qubits (gate-qubits gate))
           (expect-equal 0 (gate-angle-count name))
           (expect (eq gate (find-gate name)))
           (expect-equal 1 (car (first (quantum-operation-maps gate)))))
  (let ((tee (root-two-matrix :t)))
    (expect (same-matrices-p (root-two-matrix :tdg)
                             (map-matrix (gate-map (gate-adjoint (find-gate :t))) 1)))
    (expect (same-matrices-p (textbook-matrix :s '()) (poly-times tee tee))))
  (let ((start '((:h 0) (:cnot 0 1))))
    (flet ((space-after (&rest operations)
             (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 2) (append start operations)))))
      (expect (equal-states-p (space-after '(:s 0)) (space-after '(:t 0) '(:t 1))))
      (expect (equal-states-p (space-after) (apply #'space-after (loop repeat 8 collect '(:t 1)))))
      (expect (equal-states-p (space-after) (space-after '(:ch 0 1) '(:t 1) '(:tdg 1) '(:ch 0 1))))
      (expect (not (equal-states-p (space-after) (space-after '(:t 1)))))))
  (expect (typep (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0))))
                 'root-two-quantum-hyperlattice)))

(deftest made-gates-with-the-root-of-2
    (:suite root-two-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "MAKE-GATE of the matrix of a drawn quantum circuit has that matrix, GATE-ADJOINT the adjoint one, both of one class, and CONTROLLED-GATE the unitary matrix with 1 before it, whatever exact multiple was given")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-qubits 2 :max-length 5 :noise 0))
                 (scale (one-of (list 1 3 *root* (make-root-two-number 1 1)
                                      (make-root-two-number 3 -2)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((whole (reduce (lambda (product step)
                              ;; The matrix of a gate, from what it does to the terms |i><0|.
                              (poly-times (gate-step-matrix (first step) count) product))
                            steps :initial-value (unit-matrix (expt 2 count))))
             (given (table (expt 2 count) (expt 2 count)
                           (lambda (i j) (library-number (poly* scale (aref whole i j))))))
             (gate (make-gate given)))
        (observe :class (class-name-of gate))
        (expect (same-matrices-p given (map-matrix (gate-map gate) count)))
        (expect (same-matrices-p (poly-dagger given)
                                 (map-matrix (gate-map (gate-adjoint gate)) count)))
        (expect-equal (class-name-of gate) (class-name-of (gate-adjoint gate)))
        (let ((controlled (controlled-gate gate)))
          (expect-equal (class-name-of gate) (class-name-of controlled))
          (expect (same-matrices-p (controlled whole)
                                   (map-matrix (gate-map controlled) (1+ count)))))))))

(defun library-number (a)
  "The polynomial A as an exact number of the library."
  (destructuring-bind (a0 a1 a2 a3) a
    ;; a1 x + a3 x^3 is ((a1 - a3) + i (a1 + a3)) r / 2.
    (make-root-two-number (complex a0 a2) (complex (/ (- a1 a3) 2) (/ (+ a1 a3) 2)))))

(defun gate-step-matrix (operation count)
  "The unitary matrix of OPERATION, a gate of the reference by name, with a control or without, on
COUNT qubits."
  (if (eq :controlled (first operation))
      (destructuring-bind (controls inner) (rest operation)
        (let ((matrix (gate-step-matrix inner count)))
          ;; The control is a qubit that INNER leaves alone.
          (table (expt 2 count) (expt 2 count)
                 (lambda (i j)
                   (if (= 1 (bit-at i (first controls) count))
                       (aref matrix i j)
                       (if (= i j) 1 0))))))
      (let* ((name (first operation))
             (signature (assoc name *signatures*))
             (qubits (if (member name '(:t :tdg :h :ch))
                         (rest operation)
                         (subseq (rest operation) 0 (second signature)))))
        (embedded (if (member name '(:t :tdg :h :ch))
                      (root-two-matrix name)
                      (textbook-matrix name (mapcar #'cosine-and-sine
                                                    (nthcdr (length qubits) (rest operation)))))
                  qubits count))))

(defun cosine-and-sine (angle)
  "The cons of the cosine and the sine of half of ANGLE, an argument that DRAW-OPERATION made. It is
rational for those."
  (if (eq :half-turn angle)
      '(0 . 1)
      (let* ((square (/ (+ 1 (expt (second angle) 2))))
             (cosine (/ (isqrt (numerator square)) (isqrt (denominator square)))))
        (cons cosine (* cosine (second angle))))))

(deftest which-gates-take-a-control
    (:suite root-two-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "The root of a drawn number p + q r is found when it is the square of such a number, and is that number or its negative, whichever is not below 0; numbers that are no squares have none")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))))
    (let ((prng (make-prng seed)))
      (flet ((drawn ()
               (make-root-two-number (/ (draw (integers -9 9) prng) (draw (integers 1 5) prng))
                                     (/ (draw (integers -9 9) prng) (draw (integers 1 5) prng)))))
        (let* ((x (drawn))
               (square (exact-product x x))
               (root (blackfire/quantum-register::%exact-root square)))
          (expect root)
          (expect (not (minusp (exact-sign root))))
          (expect (or (exact-equal-p x root) (exact-equal-p (exact-product -1 x) root)))
          ;; 3 and 1 + r are no squares, so 3 or 1 + r times a square is none. The norm of 1 + r is -1.
          (unless (exact-equal-p 0 x)
            (dolist (factor (list 3 5 6 (make-root-two-number 1 1) (make-root-two-number 2 1)))
              (expect-equal nil (blackfire/quantum-register::%exact-root (exact-product factor square))))))))))

;;; ------------------------------------------------------------------
;;; States

(deftest root-two-quantum-circuits-agree-with-whole-matrices
    (:suite root-two-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "A drawn quantum circuit with T, controlled Hadamard and noise takes a quantum register to the density matrix that whole matrices give, and its success probability to the trace, in both encodings, in a drawn order of the qubits, all at once and one by one")
  (with-factors ((quantum-circuit (root-two-quantum-circuits)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let ((reference (root-two-reference count steps))
            (operations (mapcar #'first steps))
            (order (draw-order count (make-prng seed))))
        (observe :possible (possible-p reference))
        (when (possible-p reference)
          (expect (holds-p (run-quantum-circuit (make-quantum-register count) operations) reference))
          (expect (holds-p (run-quantum-circuit (make-quantum-register count :encoding 'flat-basis) operations)
                           reference))
          (expect (holds-p (reduce #'apply-operation operations :initial-value (make-quantum-register count))
                           reference))
          (let ((quantum-register (run-quantum-circuit (make-quantum-register count :order order) operations)))
            (expect (holds-p quantum-register (state-in-order reference order)))))))))

(deftest root-two-outcomes-are-images
    (:suite root-two-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "OPERATION-OUTCOMES of drawn noise after a drawn quantum circuit with T gives probabilities that add up to what the matrices say, and states whose mean is theirs")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-length 5 :lossless t))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((step (draw-root-two-noise count (make-prng seed)))
             (quantum-register (run-quantum-circuit (make-quantum-register count) (mapcar #'first steps)))
             (after (funcall (second step) (root-two-reference count steps)))
             (outcomes (operation-outcomes quantum-register (first step))))
        (observe :outcomes (length outcomes))
        (expect (poly= (poly-trace after) (reduce #'poly+ outcomes :key #'car :initial-value 0)))
        (when outcomes
          (expect (same-matrices-p after
                                   (reduce #'poly-plus
                                           (loop for (probability . hyperlattice) in outcomes
                                                 collect (poly-scaled probability
                                                                      (density-matrix
                                                                       hyperlattice)))))))))))

(deftest measuring-with-the-root-of-2
    (:suite root-two-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "MEASURE-QUBITS after a drawn quantum circuit with T returns bits with the true probability of them, leaves the state projected onto them, and finds them again with probability 1, in a drawn order of the qubits")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-length 6 :lossless t))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((prng (make-prng seed))
             (reference (root-two-reference count steps))
             (order (draw-order count prng))
             (quantum-register (run-quantum-circuit (make-quantum-register count :seed seed
                                                                                 :order (if (evenp seed) nil order))
                                                    (mapcar #'first steps)))
             (qubits (draw-qubits (draw (integers 1 count) prng) count prng)))
        (multiple-value-bind (found probability) (measure-qubits quantum-register qubits)
          (let ((bits (coerce found 'list)))
            (observe :root (typep probability 'root-two-number))
            (expect (plusp (exact-sign probability)))
            (expect (poly= (poly-marginal reference qubits bits count) probability))
            (let ((projected (table (expt 2 count) (expt 2 count)
                                    (lambda (i j)
                                      (if (and (equal bits (bits-at i qubits count))
                                               (equal bits (bits-at j qubits count)))
                                          (aref reference i j)
                                          0)))))
              (expect (same-matrices-p (if (evenp seed) projected (state-in-order projected order))
                                       (poly-scaled probability (state-of quantum-register)))))
            (multiple-value-bind (again certain) (measure-qubits quantum-register (reverse qubits))
              (expect-equal (reverse bits) (coerce again 'list))
              (expect-equal 1 certain))))))))

;;; ------------------------------------------------------------------
;;; What is drawn

(deftest root-two-samples-agree
    (:suite root-two-checks :trials 100
     :claim "Of 1000 samples of the mean state after a drawn quantum circuit with T, of 1000 runs with noise of their own, and of 150 runs one by one, as many find each list of bits as its true probability says, by a binomial tail of 1e-6")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-qubits 2 :max-length 7 :lossless t))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((reference (root-two-reference count steps))
             (operations (mapcar #'first steps))
             (qubits (draw-qubits count count (make-prng seed)))
             (samples (sample-qubits (run-quantum-circuit (make-quantum-register count :seed seed) operations)
                                     qubits 1000))
             (runs (sample-runs (make-quantum-register count :seed (1+ seed)) operations qubits 1000))
             (single (loop for k below 150
                           for quantum-register = (sample-quantum-circuit (make-quantum-register count :seed (+ 2 k seed))
                                                                          operations)
                           collect (cons (measure-qubits quantum-register qubits) 1))))
        (observe :root (some (lambda (bits)
                               (typep (library-number (poly-marginal reference qubits bits count))
                                      'root-two-number))
                             (all-bits count)))
        (loop for (found number) in (list (list samples 1000) (list runs 1000) (list single 150))
              do (expect-equal number (reduce #'+ found :key #'cdr))
                 (dolist (bits (all-bits count))
                   (expect (agrees-p (loop for (part . times) in found
                                           when (equal bits (coerce part 'list)) sum times)
                                     number
                                     (poly-value (poly-marginal reference qubits bits count))))))))))

(deftest root-two-runs-that-end
    (:suite root-two-checks :trials 100
     :claim "Of 1000 runs of a drawn quantum circuit with T and operations that lose runs, as many arrive, and as many find each list of bits, as the matrices say")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-length 8 :noise 1/2))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((reference (root-two-reference count steps))
             (qubits (loop for qubit below count collect qubit))
             (found (sample-runs (make-quantum-register count :seed seed) (mapcar #'first steps) qubits 1000)))
        (expect (agrees-p (reduce #'+ found :key #'cdr) 1000 (poly-value (poly-trace reference))))
        (dolist (bits (all-bits count))
          (expect (agrees-p (loop for (part . number) in found
                                  when (equal bits (coerce part 'list)) sum number)
                            1000
                            (poly-value (poly-marginal reference qubits bits count)))))))))

(deftest one-seed-one-run-with-the-root-of-2
    (:suite root-two-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "With one seed, a run, samples, runs and a measurement after a drawn quantum circuit with T are the same in both encodings")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-qubits 4 :max-length 10 :lossless t))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let ((qubits (draw-qubits count count (make-prng seed)))
            (operations (mapcar #'first steps)))
        (destructuring-bind (flat train)
            (loop for encoding in '(flat-basis tensor-train)
                  for quantum-register = (make-quantum-register count :seed seed :encoding encoding)
                  collect (list (sample-runs quantum-register operations qubits 30)
                                (sample-qubits (sample-quantum-circuit quantum-register operations) qubits 30)
                                (multiple-value-list (measure-qubits quantum-register qubits))
                                (state-of quantum-register)))
          (expect (equalp (first flat) (first train)))
          (expect (equalp (second flat) (second train)))
          (expect (equalp (first (third flat)) (first (third train))))
          (expect (exact-equal-p (second (third flat)) (second (third train))))
          (expect (same-matrices-p (fourth flat) (fourth train))))))))

(deftest a-t-that-is-undone-changes-no-draw
    (:suite root-two-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "A quantum circuit without the root of 2 gives with one seed the same outcomes, samples and success probability, all of them rational, when T and its inverse come first on each qubit")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-length 8)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((qubits (loop for qubit below count collect qubit))
             (operations (mapcar #'first steps))
             (undone (append (loop for qubit in qubits
                                   collect (list :h qubit)
                                   collect (list :t qubit)
                                   collect (list :tdg qubit)
                                   collect (list :h qubit))
                             operations)))
        (destructuring-bind (plain other)
            (loop for quantum-circuit in (list operations undone)
                  for quantum-register = (sample-quantum-circuit (make-quantum-register count :seed seed) quantum-circuit)
                  collect (list (quantum-register-hyperlattice quantum-register)
                                (quantum-register-success-probability quantum-register)
                                (sample-qubits quantum-register qubits 50)
                                (multiple-value-list (measure-qubits quantum-register qubits))))
          (expect (equal-states-p (first plain) (first other)))
          (expect (equalp (rest plain) (rest other))))))))

(deftest draws-with-the-root-of-2-are-exact
    (:suite root-two-checks :trials 60
     :claim "The position that is drawn from probabilities with the root of 2 comes as often as they say. Next to a draw whose digits are known, probabilities that differ from it only after 40 to 90 of them decide it as they should")
  (with-factors ((seed (integers 0 (1- (expt 2 62)))) (digits (integers 40 90)))
    (let* ((generator (blackfire/quantum-register::%seeded-generator seed))
           (weights (loop repeat 4
                          collect (make-root-two-number (draw (integers 3 9)) (draw (integers -2 9)))))
           (sum (reduce #'exact-sum weights))
           (probabilities (loop for weight in weights collect (exact-quotient weight sum)))
           (counts (make-array 4 :initial-element 0)))
      (loop repeat 1000
            do (incf (aref counts (blackfire/quantum-register::%draw probabilities generator))))
      (loop for probability in probabilities
            for count across counts
            do (expect (agrees-p count 1000 (poly-value probability)))))
    (flet ((drawn (chance)
             (blackfire/quantum-register::%draw (list chance (exact-difference 1 chance))
                                                (blackfire/quantum-register::%seeded-generator seed)))
           (below-p (chance)
             (= 1 (blackfire/quantum-register::%draws-below 1 chance
                                                            (blackfire/quantum-register::%seeded-generator seed)))))
      (let* ((ahead (blackfire/quantum-register::%seeded-generator seed))
             (number (loop repeat 4
                           for number = (cl-isaac:rand-bits ahead 32)
                             then (+ (* number (expt 2 32)) (cl-isaac:rand-bits ahead 32))
                           finally (return (/ number (expt 2 128)))))
             ;; (3 - 2 r)^k is near 6^-k, and irrational.
             (little (loop with power = 1
                           repeat (floor digits 5/2)
                           do (setf power (exact-product power (make-root-two-number 3 -2)))
                           finally (return power))))
        (expect-equal 0 (drawn (exact-sum number little)))
        (expect-equal 1 (drawn (exact-difference number little)))
        (expect (below-p (exact-sum number little)))
        (expect (not (below-p (exact-difference number little))))))))

;;; ------------------------------------------------------------------
;;; Known answers

(deftest known-answers-with-the-root-of-2
    (:suite root-two-checks
     :claim "|+> after T is found as |+> again with the probability 1/2 + r/4, damping by 1/2 leaves |1> half of the time, controlled Hadamard takes |1> to |+>, and one seed gives the samples that are written down here")
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 1 :seed 1) '((:h 0) (:t 0) (:h 0)))))
    (multiple-value-bind (bits probability) (measure-qubits quantum-register '(0))
      (expect (exact-equal-p probability (if (= 0 (sbit bits 0))
                                             (make-root-two-number 1/2 1/4)
                                             (make-root-two-number 1/2 -1/4))))))
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0) (:h 0)))))
    (expect (exact-equal-p (make-root-two-number 1/2 1/4)
                           (probability (quantum-register-hyperlattice quantum-register)
                                        (basis-event quantum-register '(0))))))
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 2) '((:x 0) (:ch 0 1) (:damp 0 1/2)))))
    (loop for bits in '((0 0) (0 1) (1 0) (1 1))
          do (expect-equal 1/4 (probability (quantum-register-hyperlattice quantum-register)
                                            (basis-event quantum-register bits)))))
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 2 :seed 42)
                                               '((:h 0) (:t 0) (:h 0) (:ch 0 1) (:t 1) (:h 1)))))
    (expect (equalp *known-samples* (sample-qubits quantum-register '(0 1) 1000)))))

(defparameter *known-samples* '((#*00 . 416) (#*01 . 441) (#*10 . 115) (#*11 . 28))
  "What 1000 samples with the seed 42 find in the last example of known answers.")

(deftest many-qubits-with-t
    (:suite root-two-checks
     :claim "On 999 qubits, a GHZ state with T on each qubit, and all else undone, finds |0> with the probability 1/2 + r/4, as 999 times 45 degrees is 45 degrees less than a whole turn. On 64 qubits with T on each between two layers of Hadamards, the probability of no 1 is that of one qubit to the 64")
  (let* ((chain (loop for q from 1 below 999 collect (list :cnot (1- q) q)))
         (quantum-register (run-quantum-circuit (make-quantum-register 999)
                                                (append '((:h 0)) chain
                                                        (loop for q below 999 collect (list :t q))
                                                        (reverse chain) '((:h 0)))))
         (space (quantum-register-hyperlattice quantum-register)))
    (expect-equal 1 (reduce #'max (schmidt-ranks space)))
    (expect (exact-equal-p (make-root-two-number 1/2 1/4)
                           (probability space
                                        (basis-event quantum-register (make-list 999 :initial-element 0))))))
  (let* ((layer (loop for q below 64 collect (list :h q)))
         (quantum-register (run-quantum-circuit (make-quantum-register 64)
                                                (append layer (loop for q below 64 collect (list :t q)) layer))))
    (expect (exact-equal-p (loop with product = 1
                                 repeat 64
                                 do (setf product (exact-product product
                                                                 (make-root-two-number 1/2 1/4)))
                                 finally (return product))
                           (probability (quantum-register-hyperlattice quantum-register)
                                        (basis-event quantum-register (make-list 64 :initial-element 0)))))))

;;; ------------------------------------------------------------------
;;; Refusals

(deftest refusals-with-the-root-of-2
    (:suite root-two-checks
     :claim "Matrices and weights with the root of 2 are refused where others are: no multiple of a unitary matrix, a float among them, a weight that is negative or not real, probabilities above 1; and a gate over another root takes no control")
  (let ((r *root*))
    (dolist (matrix (list (rows (list r 0) '(0 1)) (rows (list r r) (list r r)) (rows (list r 0) '(0 0))
                          (rows (list r 0) '(0 "one"))))
      (let ((condition (handler-case (progn (make-gate matrix) nil) (operation-error (c) c))))
        (expect (and condition (not (typep condition 'inexact-operation))) (format nil "~S" matrix))))
    (expect-signals inexact-operation (make-gate (rows (list r 0) '(0 1.4))))
    (expect-equal 'identity-gate (class-name-of (make-gate (rows (list r 0) (list 0 r)))))
    (expect-equal 'permutation-gate (class-name-of (make-gate (rows (list 0 r) (list r 0)))))
    (expect-equal 'monomial-gate
                  (class-name-of (make-gate (rows (list 0 r) (list (exact-product -1 r) 0)))))
    (loop for (weight matrix) in (list (list (exact-product -1 r) (unit-matrix 2))
                                       (list (exact-product #C(0 1) r) (unit-matrix 2))
                                       (list r (unit-matrix 2))
                                       (list (make-root-two-number 0 1/2) (rows (list r r) '(0 0))))
          for condition = (handler-case (progn (make-quantum-operation (list (cons weight matrix))) nil)
                            (operation-error (c) c))
          do (expect (and condition (not (typep condition 'inexact-operation)))
                     (format nil "~S ~S" weight matrix)))
    ;; A negative weight is refused also where another outcome is certain.
    (expect-signals operation-error
        (make-quantum-operation (list (cons 1 (unit-matrix 2))
                                      (cons (exact-product -1 r) (rows '(1 0) '(0 0))))))
    ;; 1 + r^2 = 3 has no exact root.
    (expect-signals inexact-operation
        (controlled-gate (make-gate (rows (list 1 r) (list (exact-product -1 r) 1)))))
    (dolist (operation '((:t) (:t 0 1) (:t 3) (:tdg 0 0) (:ch 0) (:ch 1 1)
                         (:controlled (0) (:damp 1 1/2))))
      (expect-signals operation-error (operation-maps operation 3)))))
