;;;; tests/photonic.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The cl-falsify suite for the photonic back end.  Run it with
;;;; (asdf:test-system "open-blackfire/back-ends/photonic").
;;;;
;;;; The reference is an ideal state-vector simulator written here, apart
;;;; from the library, with its own gate matrices, so that a wrong matrix in
;;;; the library can't agree with itself.  Exact distributions are compared
;;;; with it to 1e-9; a count in a sampled group is compared with the exact
;;;; probability by the binomial tail beyond it, so a correct library fails
;;;; a prediction at most once in a billion, however rare the outcome.
;;;; The questions about quantum statistics, and their reference, are those of
;;;; tests/quantum-statistics.lisp.
;;;; Property tests run at least 150 trials and ask for a failure
;;;; rate below 1/50.  A pass corroborates; it never proves.

(in-package #:cl-user)

(defpackage #:open-blackfire-photonic-test
  (:use #:cl #:cl-falsify #:blackfire/back-ends/photonic)
  (:shadowing-import-from #:cl-falsify #:observe)
  (:import-from #:blackfire/quantum-register
                #:*angle-tolerance*
                #:quantum-register-error-bound
                #:make-quantum-register
                #:quantum-register-hyperlattice
                #:quantum-register-sampling-bound
                #:run-quantum-circuit)
  (:import-from #:blackfire/samples
                #:all-axes
                #:axes-quantum-circuit
                #:confirm-quantum-register
                #:context-axes
                #:context-counts
                #:context-lost
                #:context-size
                #:fidelity
                #:fidelity-axes
                #:make-sample-context
                #:make-state-samples
                #:sampled-fidelity
                #:sampled-quantum-register)
  (:import-from #:blackfire/noise
                #:noise-map-bound
                #:prepared-quantum-circuit
                #:sampled-quantum-process)
  (:import-from #:hyperlattices
                #:density-matrix
                #:probability
                #:projection-onto)
  (:import-from #:open-blackfire-test
                #:agrees-p
                #:all-bits
                #:axis-operations
                #:counts-vector
                #:expect-right
                #:verdicts-on)
  (:export #:all))

(in-package #:open-blackfire-photonic-test)

(defsuite all :documentation "Every test of the photonic back end.")
(defsuite known-answers :parent all :documentation "Published and hand-worked values.")
(defsuite properties :parent all :documentation "Claims tested on drawn runs.")
(defsuite statistics :parent all :documentation "Sampled groups against exact distributions.")
(defsuite hardening :parent all :documentation "Malformed runs, strangers and misuse.")

(defparameter +tolerance+ 1d-9)

;;; ------------------------------------------------------------------
;;; The ideal reference: state vectors, qubit 0 the most significant bit.

(defun gate (name params)
  "2x2 matrix #2A((a b) (c d)) of a single-qubit gate, rows = output bit."
  (let ((i #C(0d0 1d0)) (r (/ (sqrt 2d0))))
    (flet ((half (k) (/ (float (nth k params) 1d0) 2)))
      (ecase name
        (:id #2A((1 0) (0 1)))
        (:x #2A((0 1) (1 0)))
        (:y (make-array '(2 2) :initial-contents `((0 ,(- i)) (,i 0))))
        (:z #2A((1 0) (0 -1)))
        (:h (make-array '(2 2) :initial-contents `((,r ,r) (,r ,(- r)))))
        (:s (make-array '(2 2) :initial-contents `((1 0) (0 ,i))))
        (:sdg (make-array '(2 2) :initial-contents `((1 0) (0 ,(- i)))))
        (:t (make-array '(2 2) :initial-contents `((1 0) (0 ,(exp (* i (/ pi 4)))))))
        (:tdg (make-array '(2 2) :initial-contents `((1 0) (0 ,(exp (* i (/ pi -4)))))))
        (:rx (make-array '(2 2) :initial-contents `((,(cos (half 0)) ,(* (- i) (sin (half 0))))
                                                  (,(* (- i) (sin (half 0))) ,(cos (half 0))))))
        (:ry (make-array '(2 2) :initial-contents `((,(cos (half 0)) ,(- (sin (half 0))))
                                                  (,(sin (half 0)) ,(cos (half 0))))))
        (:rz (make-array '(2 2) :initial-contents `((,(exp (* (- i) (half 0))) 0)
                                                  (0 ,(exp (* i (half 0)))))))
        (:u3 (let ((c (cos (half 0))) (s (sin (half 0)))
                   (p (float (nth 1 params) 1d0)) (l (float (nth 2 params) 1d0)))
               (make-array '(2 2) :initial-contents `((,c ,(- (* (exp (* i l)) s)))
                                                    (,(* (exp (* i p)) s) ,(* (exp (* i (+ p l))) c))))))))))

(defun bit-of (index qubit n) (ldb (byte 1 (- n 1 qubit)) index))

(defun apply-op (state n op)
  (let* ((size (length state)) (new (make-array size :initial-element 0)))
    (case (first op)
      ((:swap :cz :cnot)
       (destructuring-bind (a b) (rest op)
         (dotimes (k size new)
           (let ((ba (bit-of k a n)) (bb (bit-of k b n)))
             (ecase (first op)
               (:cz (setf (aref new k) (if (= 1 ba bb) (- (aref state k)) (aref state k))))
               (:cnot (let ((j (if (= ba 1) (logxor k (ash 1 (- n 1 b))) k)))
                        (setf (aref new j) (aref state k))))
               (:swap (let ((j (if (= ba bb) k (logxor k (ash 1 (- n 1 a)) (ash 1 (- n 1 b))))))
                        (setf (aref new j) (aref state k)))))))))
      (t (let ((g (gate (first op) (cddr op))) (q (second op)))
           (dotimes (k size new)
             (let* ((b (bit-of k q n)) (k0 (logandc2 k (ash 1 (- n 1 q)))) (k1 (logior k0 (ash 1 (- n 1 q)))))
               (incf (aref new k0) (* (aref g 0 b) (aref state k)))
               (incf (aref new k1) (* (aref g 1 b) (aref state k))))))))))

(defun ideal-distribution (n operations)
  "The ideal probabilities of the basis states, as a vector indexed by the
state read as a binary number, qubit 0 most significant."
  (let ((state (make-array (ash 1 n) :initial-element 0)))
    (setf (aref state 0) 1)
    (dolist (op operations) (setf state (apply-op state n op)))
    (map 'vector (lambda (a) (expt (abs a) 2)) state)))

(defun state-index (bits) (reduce (lambda (acc b) (+ (* 2 acc) b)) bits :initial-value 0))

(defun distance-to-ideal (n operations distribution)
  "Total variation distance between DISTRIBUTION ((BITS . P) ...) and the ideal."
  (let ((ideal (ideal-distribution n operations)) (got (make-array (ash 1 n) :initial-element 0)))
    (dolist (e distribution) (incf (aref got (state-index (car e))) (cdr e)))
    (/ (loop for a across ideal for b across got sum (abs (- a b))) 2)))

;;; ------------------------------------------------------------------
;;; Generators

(defparameter +single+ '(:id :x :y :z :h :s :sdg :t :tdg :rx :ry :rz :u3))

(defun draw-single (n prng)
  (let ((name (draw (one-of +single+) prng)) (q (draw (integers 0 (1- n)) prng)))
    (list* name q (loop repeat (case name ((:rx :ry :rz) 1) (:u3 3) (t 0))
                        collect (draw (floats (- pi) pi) prng)))))

(defun draw-pair (n prng)
  (let* ((a (draw (integers 0 (1- n)) prng)) (b (mod (+ a (draw (integers 1 (1- n)) prng)) n)))
    (list a b)))

(defun runs (&key (max-qubits 3) (max-length 6) (entangling '(0 1)))
  "Runs on 1 to MAX-QUBITS qubits: single-qubit gates and SWAPs, with as
many CZ or CNOT gates as one of ENTANGLING, at random places.  Each value is
(QUBITS OPERATIONS)."
  (make-generator
   (lambda (prng)
     (let* ((n (draw (integers 1 max-qubits) prng))
            (ops (loop repeat (draw (integers 0 max-length) prng)
                       collect (if (and (> n 1) (zerop (draw (integers 0 3) prng)))
                                   (cons :swap (draw-pair n prng))
                                   (draw-single n prng))))
            (k (if (> n 1) (draw (one-of entangling) prng) 0)))
       (dotimes (i k)
         (let ((pos (draw (integers 0 (length ops)) prng))
               (gate (list* (draw (one-of '(:cz :cnot)) prng)
                            (draw-pair n prng))))
           (setf ops (append (subseq ops 0 pos) (list gate) (nthcdr pos ops)))))
       (list n ops)))
   "runs of dual-rail operations"))

(defun probability-of (bits distribution)
  (or (cdr (assoc bits distribution :test #'equal)) 0))

(defun near (a b) (<= (abs (- a b)) +tolerance+))

;;; ------------------------------------------------------------------
;;; Known answers

(deftest operation-names-are-published
    (:suite known-answers
     :claim "The operations a run may hold are the thirteen single-qubit gates, SWAP, CZ and CNOT")
  (expect-equal '(:id :x :y :z :h :s :sdg :t :tdg :rx :ry :rz :u3 :swap :cz :cnot) (operation-names)))

(deftest bell-pair-from-cnot
    (:suite known-answers
     :claim "H on qubit 0 then CNOT 0 1 gives |00> and |11> with probability 1/2 each, accepted with probability 1/9 (Ralph, Langford, Bell and White 2002)")
  (multiple-value-bind (d success) (exact-basis-distribution (make-photonic-sample-source 2) '((:h 0) (:cnot 0 1)))
    (expect (near 1/2 (probability-of #*00 d)) "P(00) = 1/2")
    (expect (near 1/2 (probability-of #*11 d)) "P(11) = 1/2")
    (expect (near 0 (+ (probability-of #*01 d) (probability-of #*10 d))) "P(01) + P(10) = 0")
    (expect (near 1/9 success) "accepted with probability 1/9")))

(deftest cz-acts-on-basis-states
    (:suite known-answers
     :claim "CZ leaves each two-qubit basis state as it is, accepted with probability 1/9, and H CZ H on the target is CNOT")
  (dolist (input '((0 0) (0 1) (1 0) (1 1)))
    (let ((prep (loop for b in input for q from 0 when (= b 1) collect (list :x q))))
      (multiple-value-bind (d success) (exact-basis-distribution (make-photonic-sample-source 2)
                                                                 (append prep '((:cz 0 1))))
        (expect (near 1 (probability-of (coerce input 'bit-vector) d)) (format nil "CZ keeps ~A" input))
        (expect (near 1/9 success) (format nil "CZ on ~A accepted with probability 1/9" input)))
      (let ((d (exact-basis-distribution (make-photonic-sample-source 2)
                                         (append prep '((:h 1) (:cz 0 1) (:h 1))))))
        (expect (near 1 (probability-of (coerce (list (first input) (logxor (first input) (second input))) 'bit-vector) d))
                (format nil "H CZ H flips the target of ~A when the control is 1" input))))))

(deftest single-qubit-known-values
    (:suite known-answers
     :claim "On one qubit: X gives |1>, H gives 1/2, RY(pi/3) gives |1> with probability sin^2(pi/6) = 1/4, all accepted every time")
  (let ((s (make-photonic-sample-source 1)))
    (expect (near 1 (probability-of #*1 (exact-basis-distribution s '((:x 0))))))
    (expect (near 1/2 (probability-of #*1 (exact-basis-distribution s '((:h 0))))))
    (multiple-value-bind (d success) (exact-basis-distribution s `((:ry 0 ,(/ pi 3))))
      (expect (near 1/4 (probability-of #*1 d)))
      (expect (near 1 success)))))

(deftest swap-moves-a-qubit
    (:suite known-answers
     :claim "X on qubit 0 then SWAP 0 1 gives |01>, every time")
  (multiple-value-bind (d success) (exact-basis-distribution (make-photonic-sample-source 2) '((:x 0) (:swap 0 1)))
    (expect (near 1 (probability-of #*01 d)))
    (expect (near 1 success))))

(deftest cz-cascades-go-wrong
    (:suite known-answers
     :claim "Two postselected CZ gates in one run, selected once at the end, give wrong answers: H 0, CNOT 0 1, CNOT 0 1 should give |00> and |10> with 1/2 each, and the compiled network gives a distribution at least 0.1 away.  This is why a run may hold one CZ or CNOT")
  (let* ((ops '((:h 0) (:cnot 0 1) (:cnot 0 1)))
         (u (blackfire/back-ends/photonic::%compile-run 2 ops))
         (raw (cl-photonic/photons:output-distribution u (cl-photonic/photons:make-fock-state 8 '(0 2))))
         (table '()) (success 0))
    (dolist (e raw)
      (let ((bits (decode-pattern (car e) 2)))
        (when bits
          (incf success (cdr e))
          (push (cons bits (cdr e)) table))))
    (let ((conditional (mapcar (lambda (e) (cons (car e) (/ (cdr e) success))) table)))
      (observe :distance (distance-to-ideal 2 ops conditional))
      (expect (> (distance-to-ideal 2 ops conditional) 1/10) "the cascade is far from the ideal"))
    (expect-signals photonic-operation-error (operations-unitary 2 ops))))

;;; ------------------------------------------------------------------
;;; Properties

(deftest exact-matches-ideal
    (:suite properties :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "For a run of single-qubit gates and SWAPs with at most one CZ or CNOT on 1 to 3 qubits, the exact accepted distribution is within 1e-9 of the ideal state vector's, accepted with probability 1 without an entangling gate and 1/9 with one")
  (with-factors ((run (runs)))
    (destructuring-bind (n ops) run
      (multiple-value-bind (d success) (exact-basis-distribution (make-photonic-sample-source n) ops)
        (observe :entangling (count-if (lambda (op) (member (first op) '(:cz :cnot))) ops))
        (expect (<= (distance-to-ideal n ops d) +tolerance+) "matches the ideal")
        (expect (near (if (find-if (lambda (op) (member (first op) '(:cz :cnot))) ops) 1/9 1) success)
                "accepted with the predicted probability")))))

(deftest cz-between-random-gates
    (:suite properties :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "CZ or CNOT between random U3 gates on both qubits, before and after, matches the ideal state vector within 1e-9, so a wrong phase anywhere in the gate shows")
  (with-factors ((gate (one-of '(:cz :cnot))) (control (integers 0 1))
                 (angles (list-of (floats (- pi) pi) :min-length 12 :max-length 12)))
    (let* ((target (- 1 control))
           (ops `((:u3 0 ,@(subseq angles 0 3)) (:u3 1 ,@(subseq angles 3 6))
                  (,gate ,control ,target)
                  (:u3 0 ,@(subseq angles 6 9)) (:u3 1 ,@(subseq angles 9 12)))))
      (multiple-value-bind (d success) (exact-basis-distribution (make-photonic-sample-source 2) ops)
        (observe :distance (distance-to-ideal 2 ops d))
        (expect (<= (distance-to-ideal 2 ops d) +tolerance+) "matches the ideal")
        (expect (near 1/9 success) "accepted with probability 1/9")))))

(deftest gates-of-one-qubit-are-operations
    (:suite properties
     :claim "In place of a name a run can have a gate of one qubit itself: 40 gates with drawn rational numbers and with the root of 2 change a qubit as the quantum register says, to 1e-9, alone and before and after a CNOT. What is measured along other axes than x, y and z needs them. A gate of two qubits and noise are refused")
  (let ((prng (make-prng 20270203)))
    (loop repeat 40
          do (flet ((drawn-gate ()
                      (let ((a (complex (draw (integers -5 5) prng) (draw (integers -5 5) prng)))
                            (b (complex (draw (integers 1 5) prng) (draw (integers -5 5) prng))))
                        ;; The second row makes it a multiple of a unitary matrix.
                        (blackfire/quantum-register:make-gate (make-array '(2 2) :initial-contents (list (list a b) (list (- (conjugate b)) (conjugate a))))))))
               (let ((operations (list (list (drawn-gate) 0) '(:t 0) (list (drawn-gate) 0) '(:cnot 0 1) (list (drawn-gate) 1) (list (drawn-gate) 0)
                                       (list (blackfire/quantum-register:find-operation :h) 1))))
                 (let* ((quantum-register (blackfire/quantum-register:run-quantum-circuit (blackfire/quantum-register:make-quantum-register 2) operations))
                        (state (hyperlattices:density-matrix (blackfire/quantum-register:quantum-register-hyperlattice quantum-register))))
                   (loop for (bits . probability) in (exact-basis-distribution (make-photonic-sample-source 2) operations)
                         for number = (+ (* 2 (aref bits 0)) (aref bits 1))
                         do (let ((entry (aref state number number)))
                              (expect (near (+ (hyperlattices:exact-rational-part entry) (* (sqrt 2d0) (hyperlattices:exact-root-part entry))) probability)))))))))
  (dolist (wrong (list (list (blackfire/quantum-register:find-operation :cnot) 0 1)
                       (list (blackfire/quantum-register:find-operation :bit-flip 1/10) 0)
                       (list (blackfire/quantum-register:find-operation :h))))
    (expect-signals photonic-operation-error (operations-unitary 2 (list wrong)))))

(deftest compiled-runs-are-unitary
    (:suite properties :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "OPERATIONS-UNITARY returns a unitary on 2n modes plus two per entangling gate")
  (with-factors ((run (runs)))
    (destructuring-bind (n ops) run
      (multiple-value-bind (u modes ancillas) (operations-unitary n ops)
        (expect (cl-photonic/matrices:unitaryp u) "unitary")
        (expect (= modes (+ (* 2 n) ancillas)))
        (expect (= ancillas (* 2 (count-if (lambda (op) (member (first op) '(:cz :cnot))) ops))))))))

(deftest decoding-patterns
    (:suite properties :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "A pattern with one photon in each qubit's pair and nothing elsewhere decodes to its basis state; moving a photon into another qubit's pair, losing it, or putting one in an extra mode gives NIL")
  (with-factors ((n (integers 1 5)) (extra (integers 0 4)))
    ;; A photon has another pair to go to with 2 qubits or more, and another mode with extra ones.
    (let* ((spoil (draw (one-of (append '(:none :lose)
                                        (when (> n 1) '(:bunch))
                                        (when (plusp extra) '(:extra))))))
           (bits (coerce (loop repeat n collect (draw (integers 0 1))) 'bit-vector))
           (pattern (append (loop for b across bits append (if (zerop b) '(1 0) '(0 1)))
                            (make-list extra :initial-element 0))))
      (observe :spoil spoil)
      (ecase spoil
        (:none (expect (equal bits (decode-pattern pattern n))))
        (:bunch (let ((from (* 2 (draw (integers 0 (1- n))))))
                  (setf pattern (copy-list pattern))
                  (let ((src (if (= 1 (nth from pattern)) from (1+ from)))
                        (dst (mod (+ from 2) (* 2 n))))
                    (decf (nth src pattern)) (incf (nth dst pattern)))
                  (expect (null (decode-pattern pattern n)))))
        (:lose (let ((q (* 2 (draw (integers 0 (1- n))))))
                 (setf pattern (copy-list pattern) (nth q pattern) 0 (nth (1+ q) pattern) 0)
                 (expect (null (decode-pattern pattern n)))))
        (:extra (setf pattern (copy-list pattern))
                (incf (nth (+ (* 2 n) (draw (integers 0 (1- extra)))) pattern))
                (expect (null (decode-pattern pattern n))))))))

(deftest seeded-groups-replay
    (:suite properties :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "Two sample groups taken with the same UNIFORM sequence are the same, pattern for pattern")
  (with-factors ((run (runs :max-qubits 2 :max-length 3)) (seed (integers 0 (1- (expt 2 62)))) (count (integers 0 40)))
    (destructuring-bind (n ops) run
      (flet ((group () (let ((p (make-prng seed)))
                         (take-sample-group (make-photonic-sample-source n) ops count
                                            :uniform (lambda () (prng-float p))))))
        (let ((a (group)) (b (group)))
          (expect-equal (mapcar #'sample-pattern (sample-group-samples a))
                        (mapcar #'sample-pattern (sample-group-samples b)))
          (expect (= count (sample-group-runs a) (length (sample-group-samples a))))
          (expect (= (sample-group-accepted a) (count-if #'sample-basis-state (sample-group-samples a))))
          (expect (= (sample-group-accepted a) (reduce #'+ (mapcar #'cdr (sample-group-frequencies a)))))
          (expect (= (sample-group-acceptance-rate a)
                     (if (zerop count) 0 (/ (sample-group-accepted a) count)))
                  "the acceptance rate is accepted over runs"))))))

;;; ------------------------------------------------------------------
;;; The quantum register of BLACKFIRE/QUANTUM-REGISTER, which is exact

(defun quantum-register-distribution (n quantum-circuit)
  "The exact probabilities of the basis states of N qubits after QUANTUM-CIRCUIT on a quantum
register, as a vector indexed as IDEAL-DISTRIBUTION is."
  (let ((state (density-matrix (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register n) quantum-circuit)))))
    (coerce (loop for k below (expt 2 n) collect (aref state k k)) 'vector)))

(defun draw-exact-single (n prng)
  "A list of a drawn exact gate on one of N qubits as the quantum register takes it, and as the
back end takes it, with its angles in radians."
  (let* ((name (draw (one-of '(:id :x :y :z :h :s :sdg :rx :ry :rz :u3)) prng))
         (q (draw (integers 0 (1- n)) prng))
         (tangents (loop repeat (case name ((:rx :ry :rz) 1) (:u3 3) (t 0))
                         collect (/ (draw (integers -12 12) prng) (draw (integers 1 6) prng)))))
    (list (list* name q (loop for tangent in tangents collect (list :half-tangent tangent)))
          (list* name q (loop for tangent in tangents
                              collect (* 2 (atan (coerce tangent 'double-float))))))))

(defun shared-quantum-circuits (&key (max-qubits 3) (max-length 6))
  "A generator of lists of a number of qubits, a quantum circuit for the quantum register and the
same one for the back end, with SWAPs and at most one CZ or CNOT."
  (make-generator
   (lambda (prng)
     (let* ((n (draw (integers 1 max-qubits) prng))
            (pairs (loop repeat (draw (integers 0 max-length) prng)
                         collect (if (and (> n 1) (zerop (draw (integers 0 3) prng)))
                                     (let ((swap (cons :swap (draw-pair n prng)))) (list swap swap))
                                     (draw-exact-single n prng))))
            (place (draw (integers 0 (length pairs)) prng))
            (gate (when (> n 1)
                    (let ((gate (cons (draw (one-of '(:cz :cnot)) prng) (draw-pair n prng))))
                      (list (list gate gate)))))
            (all (append (subseq pairs 0 place) gate (nthcdr place pairs))))
       (list n (mapcar #'first all) (mapcar #'second all))))
   "quantum circuits for the quantum register and the back end"))

(deftest quantum-register-agrees-with-the-back-end
    (:suite properties :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "For a drawn quantum circuit of exact gates with at most one CZ or CNOT, the quantum register's exact probabilities are within 1e-9 of the back end's accepted distribution")
  (with-factors ((quantum-circuit (shared-quantum-circuits)))
    (destructuring-bind (n exact radians) quantum-circuit
      (let ((expected (quantum-register-distribution n exact))
            (got (exact-basis-distribution (make-photonic-sample-source n) radians)))
        (observe :length (length exact))
        (expect (<= (loop for k below (expt 2 n)
                          for bits = (coerce (loop for q below n collect (bit-of k q n)) 'bit-vector)
                          maximize (abs (- (aref expected k) (probability-of bits got))))
                    +tolerance+))))))

;;; ------------------------------------------------------------------
;;; Statistics

(deftest groups-agree-with-exact
    (:suite statistics :trials 40
     :claim "In a group of 1800 runs, the accepted runs agree with 1/9 when there is one CZ or CNOT, and each basis state's count agrees with its exact probability, by binomial tails of 1e-6")
  (with-factors ((run (runs :max-qubits 3 :max-length 4 :entangling '(1))) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (n ops) run
      (let* ((source (make-photonic-sample-source n))
             (p (make-prng seed))
             (group (take-sample-group source ops 1800 :uniform (lambda () (prng-float p))))
             (accepted (sample-group-accepted group))
             (exact (exact-basis-distribution source ops)))
        (observe :accepted accepted)
        (expect (if (find-if (lambda (op) (member (first op) '(:cz :cnot))) ops)
                    (agrees-p accepted 1800 1/9)
                    (= accepted 1800))
                "the accepted fraction agrees with the success probability")
        (when (plusp accepted)
          (dolist (e exact)
            (let ((k (or (cdr (assoc (car e) (sample-group-frequencies group) :test #'equal)) 0)))
              (expect (agrees-p k accepted (cdr e))
                      (format nil "~A: ~D of ~D, exact ~,4F" (car e) k accepted (cdr e))))))))))

(deftest one-quantum-circuit-runs-on-both
    (:suite properties :trials 160 :evidence (:max-failure-rate 1/40)
     :claim "With *ANGLE-TOLERANCE* the quantum register takes the quantum circuit of the back end as it stands, with its angles in radians as floats, and its probabilities are within the bound of the quantum register and 1e-9 of the back end's")
  (with-factors ((quantum-circuit (shared-quantum-circuits)) (tolerance (one-of '(1/50 1/1000 1/100000000))))
    (destructuring-bind (n exact radians) quantum-circuit
      (declare (ignore exact))
      (let* ((*angle-tolerance* tolerance)
             (quantum-register (run-quantum-circuit (make-quantum-register n) radians))
             (state (density-matrix (quantum-register-hyperlattice quantum-register)))
             (got (exact-basis-distribution (make-photonic-sample-source n) radians)))
        (observe :bound (float (quantum-register-error-bound quantum-register) 1d0))
        (loop for k below (expt 2 n)
              for bits = (coerce (loop for q below n collect (bit-of k q n)) 'bit-vector)
              do (expect (<= (abs (- (aref state k k) (probability-of bits got)))
                             (+ (quantum-register-error-bound quantum-register) +tolerance+))))))))

(deftest samples-agree-with-the-quantum-register
    (:suite statistics :trials 12
     :claim "In a group of 600 runs of a quantum circuit on 1 or 2 qubits, each basis state's count among the accepted samples agrees with the quantum register's exact probability, by a binomial tail of 1e-6")
  (with-factors ((quantum-circuit (shared-quantum-circuits :max-qubits 2 :max-length 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (n exact radians) quantum-circuit
      (let* ((p (make-prng seed))
             (group (take-sample-group (make-photonic-sample-source n) radians 600
                                       :uniform (lambda () (prng-float p))))
             (accepted (sample-group-accepted group))
             (expected (quantum-register-distribution n exact)))
        (observe :accepted accepted)
        (when (plusp accepted)
          (loop for k below (expt 2 n)
                for bits = (coerce (loop for q below n collect (bit-of k q n)) 'bit-vector)
                for count = (or (cdr (assoc bits (sample-group-frequencies group) :test #'equal)) 0)
                do (expect (agrees-p count accepted (aref expected k))
                           (format nil "~A: ~D of ~D, exact ~A" bits count accepted
                                   (aref expected k)))))))))

;;; ------------------------------------------------------------------
;;; Devices

(deftest groups-give-a-state-and-confirm-one
    (:suite statistics
     :claim "The counts of sample groups of a Bell pair, along the nine settings of two qubits, are contexts of BLACKFIRE/SAMPLES as they are: they give a quantum register whose Bell state has a probability within the bound of 1, and the settings along x and along z confirm the one that a quantum register makes")
  (let* ((source (make-photonic-sample-source 2))
         (bell '((:h 0) (:cnot 0 1)))
         (numbers (make-prng 20261230))
         (contexts (loop for axes in (all-axes 2)
                         for group = (take-sample-group source (append bell (axes-quantum-circuit axes)) 2000
                                                        :uniform (lambda () (prng-float numbers)))
                         collect (make-sample-context axes (sample-group-frequencies group))))
         (quantum-register (sampled-quantum-register (make-state-samples contexts)))
         (state (quantum-register-hyperlattice quantum-register))
         (bound (quantum-register-sampling-bound quantum-register)))
    (observe :bound (float bound))
    (expect (< bound 2/3))
    (expect (<= (- 1 bound) (probability state (projection-onto state '((1 0 0 1)))) 1))
    (expect (< (confirm-quantum-register (run-quantum-circuit (make-quantum-register 2) bell)
                                         (list (first contexts) (first (last contexts))))
               2/5))))

(defun process-contexts-of-cz (settings runs uniform)
  "What the CZ of the back end does to each prepared state of SETTINGS in RUNS runs, as contexts with their lost runs, drawn by UNIFORM."
  (loop with source = (make-photonic-sample-source 2)
        for (first second third fourth) in settings
        for before = (list first second)
        for after = (list third fourth)
        append (loop for bits in (all-bits 2)
                     collect (process-context-of-group
                              before after bits
                              (take-sample-group source (append (prepared-quantum-circuit before bits) '((:cz 0 1)) (axes-quantum-circuit after)) runs :uniform uniform)))))

(deftest cz-is-found-with-its-lost-runs
    (:suite statistics
     :claim "From sample groups of the back end alone, its CZ is found as a process that gets through in 1 of 9 runs and does a CZ then. How often it gets through, and its fidelity to CZ, are within their bounds of 1/9, from the 9 settings that the fidelity needs and from all 81. From the runs that were accepted alone the fidelity is 1, as if none was lost")
  ;; This seed is never exchanged for another.
  (let* ((numbers (make-prng 20270162))
         (uniform (lambda () (prng-float numbers)))
         (cz '(:cz 0 1))
         (contexts (process-contexts-of-cz (fidelity-axes cz) 400 uniform)))
    (expect-equal 9 (length (fidelity-axes cz)))
    (expect-equal (* 36 400) (loop for context in contexts sum (+ (context-size context) (loop for (nil . lost) in (context-lost context) sum lost))))
    (multiple-value-bind (fidelity bound through through-bound) (sampled-fidelity (make-state-samples contexts) cz)
      (observe :fidelity (float fidelity))
      (observe :through (float through))
      (expect (<= (abs (- fidelity 1/9)) bound))
      (expect (< bound 1/20))
      (expect (<= (abs (- through 1/9)) through-bound 1/40)))
    (expect (< 99/100 (sampled-fidelity (make-state-samples (loop for context in contexts
                                                                  collect (make-sample-context (context-axes context) (context-counts context))))
                                        cz)))
    (let ((process (sampled-quantum-process (make-state-samples (process-contexts-of-cz (all-axes 4) 100 uniform)))))
      (multiple-value-bind (fidelity through) (fidelity process cz)
        (observe :fidelity-of-the-process (float fidelity))
        (observe :through-the-process (float through))
        (expect (<= (abs (- through 1/9)) (* 2 (noise-map-bound process))))
        (expect (< (abs (- through 1/9)) 1/40))
        (expect (< 4/5 (/ fidelity through)))))))

(deftest photonic-programs-follow-quantum-statistics
    (:suite statistics
     :claim "After each operation of a program with one CNOT, the accepted runs of the photonic back end are not refused by any of the four questions about quantum statistics, along all settings of x, y and z. This takes all runs to be lost alike: a back end whose losses depend on the result is not what it refutes")
  (let* ((program '((:h 0) (:cnot 0 1) (:t 1) (:h 1) (:s 0) (:h 0)))
         (source (make-photonic-sample-source 2))
         ;; This seed is never exchanged for another: see tests/quantum-statistics.lisp.
         (prng (make-prng 20270161))
         (uniform (lambda () (/ (draw (integers 0 (1- (expt 2 52))) prng) (float (expt 2 52) 1d0)))))
    (expect-right (verdicts-on (lambda (program step axes runs)
                                 (counts-vector (sample-group-frequencies
                                                 (take-sample-group source (append (subseq program 0 step) (axis-operations axes)) runs :uniform uniform))
                                                2))
                               2 program :runs 3000)
                  "the photonic back end")))

(deftest larger-devices-and-threshold-detection
    (:suite known-answers
     :claim "A device with more modes than a run needs gives the same answers, its extra modes kept empty, and threshold detection gives the same answers on a Bell pair")
  (let* ((device (cl-photonic/devices:make-simulated-device (cl-photonic/hardware:make-processor 9)))
         (wide (make-photonic-sample-source 2 :device device))
         (threshold (make-photonic-sample-source 2 :detection :threshold))
         (ops '((:h 0) (:cnot 0 1))))
    (dolist (source (list wide threshold))
      (multiple-value-bind (d success) (exact-basis-distribution source ops)
        (expect (near 1/2 (probability-of #*00 d)))
        (expect (near 1/2 (probability-of #*11 d)))
        (expect (near 1/9 success))))
    (let ((g (take-sample-group wide ops 20 :uniform (let ((p (make-prng 1))) (lambda () (prng-float p))))))
      (expect (every (lambda (s) (= 9 (length (sample-pattern s)))) (sample-group-samples g)) "patterns cover all 9 modes")
      (expect (< (sample-group-programming-distance g) 1d-6) "the ideal processor is programmed to the run")
      (expect (eq :number-resolving (sample-group-detection g)))
      (expect (stringp (sample-group-device-name g))))
    (expect (eq :threshold (sample-group-detection (take-sample-group threshold ops 0))))
    (let ((g (take-sample-group threshold ops 30)))
      (expect (= 30 (length (sample-group-samples g))) "a group taken with the default random state has its runs")
      (expect (= (sample-group-accepted g) (reduce #'+ (mapcar #'cdr (sample-group-frequencies g))))))
    (expect (eq device (sample-source-device wide)))
    (expect (= 2 (sample-source-qubits wide)))
    (expect (eq :threshold (sample-source-detection threshold)))
    (expect (= 0 (sample-group-acceptance-rate (take-sample-group threshold ops 0))) "no runs, rate 0")))

;;; ------------------------------------------------------------------
;;; Hardening

(defparameter +bad-runs+
  '(((:frob 0) "an unknown operation")
    ((:x) "a gate without its qubit")
    ((:x 0 1) "a gate with an extra argument")
    ((:rx 0) "a rotation without its angle")
    ((:rx 0 "pi") "a parameter that isn't real")
    ((:x 2) "a qubit past the last")
    ((:x -1) "a negative qubit")
    ((:x 1/2) "a qubit that isn't an integer")
    ((:cz 1 1) "a two-qubit gate on one qubit twice")
    ((:swap 0) "SWAP with one qubit")
    (:x "an operation that isn't a list")
    ((:x . 0) "a dotted operation"))
  "Malformed operations, each in a run on 2 qubits.")

(deftest malformed-runs-are-refused
    (:suite hardening
     :claim "Every malformed operation, a run that isn't a proper list, and a run with two entangling gates signal PHOTONIC-OPERATION-ERROR, from compiling and from sampling alike")
  (dolist (entry +bad-runs+)
    (destructuring-bind (op description) entry
      (expect-signals photonic-operation-error (operations-unitary 2 (list op)) :description description)
      (expect-signals photonic-operation-error (take-sample-group (make-photonic-sample-source 2) (list op) 1)
                      :description description)))
  (expect-signals photonic-operation-error (operations-unitary 2 '((:x 0) . (:x 1))))
  (expect-signals photonic-operation-error (operations-unitary 2 :not-a-run))
  (expect-signals photonic-operation-error (operations-unitary 0 '()))
  (expect-signals photonic-operation-error (operations-unitary 2 '((:cz 0 1) (:cnot 1 0))))
  (expect-signals photonic-operation-error (operations-unitary 2 '((:cz 0 1)) :modes 5))
  (expect-signals photonic-operation-error (operations-unitary 2 '() :modes "6"))
  (let ((c (handler-case (operations-unitary 2 '((:frob 0))) (photonic-operation-error (c) c))))
    (expect-equal '(:frob 0) (photonic-operation-error-operation c))
    (expect (stringp (photonic-operation-error-reason c)))
    (expect (search "Photonic back end refused" (princ-to-string c)))))

(deftest strangers-are-refused
    (:suite hardening
     :claim "Bad sources, run counts, devices and patterns signal PHOTONIC-OPERATION-ERROR")
  (dolist (q '(0 -1 33 1.5 nil "2"))
    (expect-signals photonic-operation-error (make-photonic-sample-source q) :description (format nil "~S qubits" q)))
  (expect-signals photonic-operation-error (make-photonic-sample-source 1 :device :quix))
  (expect-signals photonic-operation-error (make-photonic-sample-source 1 :detection :photographic))
  (expect-signals photonic-operation-error (take-sample-group :source '() 1))
  (expect-signals photonic-operation-error (take-sample-group (make-photonic-sample-source 1) '() -1))
  (expect-signals photonic-operation-error (exact-basis-distribution 'source '()))
  (expect-signals photonic-operation-error (process-context-of-group '(:z) '(:z) '(0) 'group))
  (expect-signals photonic-operation-error (process-context-of-group '(:z) '(:z) 0 (take-sample-group (make-photonic-sample-source 1) '() 1)))
  (expect-signals photonic-operation-error
                  (take-sample-group (make-photonic-sample-source 2 :device (cl-photonic/devices:make-simulated-device
                                                                             (cl-photonic/hardware:make-processor 4)))
                                     '((:cnot 0 1)) 1))
  (dolist (p '((1 0 0) (1 0 -1 0) (1 0 0 . 1) :pattern))
    (expect-signals photonic-operation-error (decode-pattern p 2) :description (format nil "pattern ~S" p))))
