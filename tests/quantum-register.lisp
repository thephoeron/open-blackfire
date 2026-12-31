;;;; tests/quantum-register.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of BLACKFIRE/QUANTUM-REGISTER. The reference is written here, apart from the
;;; library: whole matrices multiplied out, with each gate's matrix as textbooks give
;;; it, so that a wrong matrix in the library can't agree with itself. The library
;;; takes an angle A by the tangent of A/2. The reference takes the cosine and the sine
;;; of A/2, for angles where both are rational, and then every gate but Hadamard is
;;; the exact unitary matrix, with its phase.

(defsuite quantum-register-checks :parent all
  :documentation "The quantum register and its gates, against whole matrices.")

;;; ------------------------------------------------------------------
;;; Whole matrices, with qubit 0 the leftmost bit

(defun table (rows columns function)
  "The ROWS by COLUMNS array of the values of FUNCTION on a row and a column."
  (let ((m (make-array (list rows columns))))
    (dotimes (i rows m)
      (dotimes (j columns)
        (setf (aref m i j) (funcall function i j))))))

(defun rows (&rest rows)
  "The matrix with the lists ROWS."
  (make-array (list (length rows) (length (first rows))) :initial-contents rows))

(defun times (a b)
  "The matrix product A B."
  (table (array-dimension a 0) (array-dimension b 1)
         (lambda (i j)
           (loop for k below (array-dimension b 0)
                 sum (* (aref a i k) (aref b k j))))))

(defun dagger (a)
  "The conjugate transpose of A."
  (table (array-dimension a 1) (array-dimension a 0)
         (lambda (i j) (conjugate (aref a j i)))))

(defun scaled (number a)
  "NUMBER times A."
  (table (array-dimension a 0) (array-dimension a 1)
         (lambda (i j) (* number (aref a i j)))))

(defun unit-matrix (size)
  "The matrix 1 of SIZE rows."
  (table size size (lambda (i j) (if (= i j) 1 0))))

(defun bit-at (index qubit count)
  "The bit of QUBIT, one of COUNT, in the basis state INDEX."
  (ldb (byte 1 (- count 1 qubit)) index))

(defun embedded (matrix qubits count)
  "MATRIX, on the list QUBITS, as a whole matrix on COUNT qubits: an entry is the entry
of MATRIX for the bits of QUBITS, when all other bits agree, and 0 when they don't."
  (flet ((inner (index)
           (reduce (lambda (sum qubit) (+ (* 2 sum) (bit-at index qubit count)))
                   qubits :initial-value 0)))
    (table (expt 2 count) (expt 2 count)
           (lambda (i j)
             (if (loop for qubit below count
                       always (or (member qubit qubits)
                                  (= (bit-at i qubit count) (bit-at j qubit count))))
                 (aref matrix (inner i) (inner j))
                 0)))))

(defun whole-matrix (map count)
  "The matrix of the linear map MAP of COUNT qubits, summed from its terms."
  (table (expt 2 count) (expt 2 count)
         (lambda (i j)
           (loop for term in (linear-map-terms map)
                 sum (loop with product = 1
                           for qubit below count
                           for a = (bit-at i qubit count)
                           for b = (bit-at j qubit count)
                           for part = (assoc qubit term)
                           do (setf product (* product (cond (part (aref (cdr part) a b))
                                                             ((= a b) 1)
                                                             (t 0))))
                           finally (return product))))))

;;; ------------------------------------------------------------------
;;; Textbook matrices

(defun controlled (matrix &optional (controls 1))
  "MATRIX with CONTROLS controls before it."
  (let* ((size (array-dimension matrix 0))
         (whole (* size (expt 2 controls)))
         (from (- whole size)))
    (table whole whole
           (lambda (i j)
             (if (and (>= i from) (>= j from))
                 (aref matrix (- i from) (- j from))
                 (if (= i j) 1 0))))))

(defun moves (&rest images)
  "The matrix that takes the basis state J to the J-th of IMAGES."
  (table (length images) (length images)
         (lambda (i j) (if (= i (nth j images)) 1 0))))

(defun cosine-of (angle)
  "cos A, for ANGLE, the cons of the cosine and the sine of A/2."
  (- (expt (car angle) 2) (expt (cdr angle) 2)))

(defun sine-of (angle)
  "sin A, for ANGLE, the cons of the cosine and the sine of A/2."
  (* 2 (car angle) (cdr angle)))

(defun phase-of (angle)
  "exp(i A), for ANGLE, the cons of the cosine and the sine of A/2."
  (+ (cosine-of angle) (* #C(0 1) (sine-of angle))))

(defun textbook-matrix (name angles)
  "The unitary matrix of the gate NAME, for ANGLES as conses of the cosine and the sine of
half of each. For :H it is the root of 2 times the unitary matrix."
  (let* ((i #C(0 1))
         (angle (first angles))
         (c (car angle))
         (s (cdr angle)))
    (ecase name
      (:id (rows '(1 0) '(0 1)))
      (:x (rows '(0 1) '(1 0)))
      (:y (rows (list 0 (- i)) (list i 0)))
      (:z (rows '(1 0) '(0 -1)))
      (:h (rows '(1 1) '(1 -1)))
      (:s (rows '(1 0) (list 0 i)))
      (:sdg (rows '(1 0) (list 0 (- i))))
      (:sqrt-x (scaled 1/2 (rows (list (+ 1 i) (- 1 i)) (list (- 1 i) (+ 1 i)))))
      (:phase (rows '(1 0) (list 0 (phase-of angle))))
      (:rx (rows (list c (* -1 i s)) (list (* -1 i s) c)))
      (:ry (rows (list c (- s)) (list s c)))
      (:rz (rows (list (- c (* i s)) 0) (list 0 (+ c (* i s)))))
      (:u (times (textbook-matrix :rz (list (second angles)))
                 (times (textbook-matrix :ry (list angle)) (textbook-matrix :rz (list (third angles))))))
      (:u3 (let ((phi (phase-of (second angles)))
                 (lam (phase-of (third angles))))
             (rows (list c (* -1 lam s)) (list (* phi s) (* phi lam c)))))
      (:u-theta (rows (list (cosine-of angle) (sine-of angle))
                      (list (- (sine-of angle)) (cosine-of angle))))
      (:u2 (let ((phi (phase-of angle))
                 (cos (cosine-of (second angles)))
                 (sin (sine-of (second angles)))
                 (psi (phase-of (third angles))))
             (scaled (phase-of (fourth angles))
                     (times (rows (list (/ phi) 0) (list 0 phi))
                            (times (rows (list cos (- sin)) (list sin cos))
                                   (rows (list (/ psi) 0) (list 0 psi)))))))
      (:swap (moves 0 2 1 3))
      (:sqrt-swap (rows '(1 0 0 0)
                        (list 0 (/ (+ 1 i) 2) (/ (- 1 i) 2) 0)
                        (list 0 (/ (- 1 i) 2) (/ (+ 1 i) 2) 0)
                        '(0 0 0 1)))
      (:ising (let ((other (* -1 i s)))
                (rows (list c 0 0 other) (list 0 c other 0)
                      (list 0 other c 0) (list other 0 0 c))))
      (:cnot (moves 0 1 3 2))
      (:cz (rows '(1 0 0 0) '(0 1 0 0) '(0 0 1 0) '(0 0 0 -1)))
      (:barenco (let ((phi (phase-of angle))
                      (alpha (phase-of (second angles)))
                      (cos (cosine-of (third angles)))
                      (sin (sine-of (third angles))))
                  (controlled (rows (list (* alpha cos) (* -1 i alpha (/ phi) sin))
                                    (list (* -1 i alpha phi sin) (* alpha cos))))))
      (:toffoli (moves 0 1 2 3 4 5 7 6))
      (:fredkin (moves 0 1 2 3 4 6 5 7))
      (:nand (moves 1 0 3 2 5 4 6 7))
      (:deutsch (let ((cos (cosine-of angle))
                      (sin (sine-of angle)))
                  (controlled (rows (list (* i cos) sin) (list sin (* i cos))) 2))))))

(defparameter *signatures*
  '((:id 1 0) (:x 1 0) (:y 1 0) (:z 1 0) (:h 1 0) (:s 1 0) (:sdg 1 0) (:sqrt-x 1 0)
    (:phase 1 1) (:rx 1 1) (:ry 1 1) (:rz 1 1) (:u 1 3) (:u3 1 3)
    (:u-theta 1 1) (:u2 1 4)
    (:swap 2 0) (:sqrt-swap 2 0) (:ising 2 1) (:cnot 2 0) (:cz 2 0) (:barenco 2 3)
    (:toffoli 3 0) (:fredkin 3 0) (:nand 3 0) (:deutsch 3 1))
  "Each gate with complex rational entries, with its number of qubits and of angles, as the
documentation says. Those with the root of 2 are in root-two.lisp.")

;;; ------------------------------------------------------------------
;;; Drawn operations
;;;
;;; A drawn operation is a list of an operation, its qubits in order, and its matrix on
;;; them as TEXTBOOK-MATRIX gives it.

(defun draw-angle (prng)
  "The cosine and the sine of half an angle above -pi and up to pi, as a cons of
rationals."
  (let ((m (/ (draw (integers -6 7) prng) 7)))
    (cons (/ (- 1 (* m m)) (+ 1 (* m m)))
          (/ (* 2 m) (+ 1 (* m m))))))

(defun angle-argument (angle)
  "ANGLE, as an operation takes it. A half turn has no tangent."
  (destructuring-bind (c . s) angle
    (if (zerop c) :half-turn (list :half-tangent (/ s c)))))

(defun draw-qubits (number count prng)
  "A list of NUMBER different qubits below COUNT."
  (loop with qubits = '()
        until (= number (length qubits))
        do (pushnew (draw (integers 0 (1- count)) prng) qubits)
        finally (return qubits)))

(defun draw-operation (count prng &optional names)
  "A drawn operation on COUNT qubits, of one of NAMES if given."
  (destructuring-bind (name arity number)
      (draw (one-of (remove-if (lambda (signature)
                                 (or (> (second signature) count)
                                     (and names (not (member (first signature) names)))))
                               *signatures*))
            prng)
    (let ((qubits (draw-qubits arity count prng))
          (angles (loop repeat number
                        collect (draw-angle prng))))
      (list (append (list name) qubits (mapcar #'angle-argument angles))
            qubits
            (textbook-matrix name angles)))))

(defun draw-controlled (count prng)
  "A drawn operation on COUNT qubits, 2 or more, with one control or more, whose matrix is
rational."
  (destructuring-bind (operation qubits matrix)
      (draw-operation (1- count) prng (remove :h (mapcar #'first *signatures*)))
    ;; Move the operation to a drawn set of qubits, with at least one left over.
    (let* ((places (draw-qubits count count prng))
           (moved (mapcar (lambda (qubit) (nth qubit places)) qubits))
           (left (set-difference places moved))
           (controls (subseq left 0 (draw (integers 1 (length left)) prng))))
      (list (list :controlled controls
                  (append (list (first operation)) moved
                          (nthcdr (1+ (length qubits)) operation)))
            (append controls moved)
            (controlled matrix (length controls))))))

(defun operations-on (count &key controlled)
  "A generator of drawn operations on COUNT qubits, all with controls if CONTROLLED."
  (make-generator (lambda (prng)
                    (if controlled (draw-controlled count prng) (draw-operation count prng)))
                  "drawn operations"))

(defun quantum-circuits (&key (max-qubits 4) (max-length 10))
  "A generator of lists of a number of qubits and a list of drawn operations on them."
  (make-generator (lambda (prng)
                    (let ((count (draw (integers 1 max-qubits) prng)))
                      (list count
                            (loop repeat (draw (integers 0 max-length) prng)
                                  collect (if (and (> count 1)
                                                   (zerop (draw (integers 0 3) prng)))
                                              (draw-controlled count prng)
                                              (draw-operation count prng))))))
                  "drawn quantum circuits"))

(defun positive-multiple-p (a b)
  "True if the matrix A is a positive rational times the matrix B."
  (let* ((k (position-if-not #'zerop (make-array (array-total-size b) :displaced-to b)))
         (ratio (/ (row-major-aref a k) (row-major-aref b k))))
    (and (rationalp ratio) (plusp ratio) (equalp a (scaled ratio b)))))

(defun moved-state (state matrix)
  "MATRIX STATE MATRIX*, with trace 1."
  (let ((image (times matrix (times state (dagger matrix)))))
    (scaled (/ (loop for i below (array-dimension image 0) sum (aref image i i))) image)))

(defun state-of (quantum-register)
  "The density matrix of QUANTUM-REGISTER."
  (density-matrix (quantum-register-hyperlattice quantum-register)))

(defun basis-event (quantum-register bits)
  "The event that QUANTUM-REGISTER is in the basis state BITS, a list."
  (let ((space (quantum-register-hyperlattice quantum-register)))
    (projection-onto space (product-vector space (loop for bit in bits
                                                       collect (if (= bit 1) '(0 1) '(1 0)))))))

;;; ------------------------------------------------------------------
;;; Known answers

(deftest quantum-register-package-api
    (:suite quantum-register-checks
     :claim "BLACKFIRE/QUANTUM-REGISTER exports the names its documentation lists, each with a docstring, and none is a name that HYPERLATTICES exports")
  (let ((names '()))
    (do-external-symbols (symbol "BLACKFIRE/QUANTUM-REGISTER") (push symbol names))
    (expect-equal '("*ANGLE-TOLERANCE*" "APPLY-OPERATION" "CONTROLLED-GATE" "DIAGONAL-GATE" "FIND-GATE"
                    "FIND-OPERATION" "GATE" "GATE-ADJOINT" "GATE-ANGLE-COUNT" "GATE-CONJUGATE"
                    "GATE-ERROR-BOUND" "GATE-MAP" "GATE-NAMES" "GATE-QUBITS" "IDENTITY-GATE" "INEXACT-OPERATION" "MAKE-GATE"
                    "MAKE-QUANTUM-OPERATION" "MAKE-QUANTUM-REGISTER" "MEASURE-QUBITS" "MONOMIAL-GATE"
                    "NEAREST-TURN" "NOISE-NAMES" "OPERATION-ERROR" "OPERATION-ERROR-OPERATION"
                    "OPERATION-ERROR-REASON" "OPERATION-MAPS" "OPERATION-OUTCOMES"
                    "OPERATION-PARAMETER-COUNT" "PERMUTATION-GATE" "QUANTUM-OPERATION"
                    "QUANTUM-OPERATION-MAPS" "QUANTUM-OPERATION-QUBITS" "QUANTUM-REGISTER"
                    "QUANTUM-REGISTER-ERROR-BOUND" "QUANTUM-REGISTER-HYPERLATTICE" "QUANTUM-REGISTER-ORDER" "QUANTUM-REGISTER-QUBITS" "QUANTUM-REGISTER-SAMPLING-BOUND" "QUANTUM-REGISTER-SEED"
                    "QUANTUM-REGISTER-SUCCESS-PROBABILITY" "RUN-QUANTUM-CIRCUIT" "SAMPLE-QUANTUM-CIRCUIT"
                    "SAMPLE-QUBITS" "SAMPLE-RUNS" "SUGGEST-ORDER")
                  (sort (mapcar #'symbol-name names) #'string<))
    (dolist (name '(apply-operation controlled-gate find-gate gate-adjoint gate-conjugate gate-angle-count
                    gate-names make-gate make-quantum-register operation-maps
                    quantum-register-hyperlattice quantum-register-qubits run-quantum-circuit find-operation
                    make-quantum-operation measure-qubits noise-names operation-outcomes
                    operation-parameter-count quantum-register-seed quantum-register-success-probability
                    sample-quantum-circuit sample-qubits sample-runs quantum-register-order suggest-order
                    nearest-turn quantum-register-error-bound quantum-register-sampling-bound))
      (expect (documentation name 'function) (format nil "~S has a docstring" name)))
    (expect (documentation '*angle-tolerance* 'variable) "*ANGLE-TOLERANCE* has a docstring")
    (dolist (name '(gate monomial-gate diagonal-gate permutation-gate identity-gate quantum-register
                    quantum-operation))
      (expect (documentation name 'type) (format nil "~S has a docstring" name)))
    (dolist (symbol names)
      (expect (not (eq :external (nth-value 1 (find-symbol (symbol-name symbol) "HYPERLATTICES"))))
              (format nil "~S is no name of HYPERLATTICES" symbol))))
  (expect (documentation (find-package "BLACKFIRE/QUANTUM-REGISTER") t) "the package has a docstring"))

(deftest quantum-register-starts-at-zero
    (:suite quantum-register-checks
     :claim "A new quantum register of n qubits is in the state |0...0>, for n from 1 to 4, and has n qubits")
  (loop for count from 1 to 4
        do (let ((quantum-register (make-quantum-register count)))
             (expect-equal count (quantum-register-qubits quantum-register))
             (expect (equalp (table (expt 2 count) (expt 2 count)
                                    (lambda (i j) (if (= 0 i j) 1 0)))
                             (state-of quantum-register))
                     (format nil "~D qubits start at |0...0>" count))))
  (expect (search "3 qubits" (prin1-to-string (make-quantum-register 3))) "it prints its size")
  (expect (search "1 qubit" (prin1-to-string (make-quantum-register 1))) "and in the singular"))

(deftest gates-have-textbook-matrices
    (:suite quantum-register-checks
     :claim "Every gate, for angles 0, a quarter turn, a half turn and two others, has a positive multiple of its textbook matrix, phase included, and the names are those documented")
  (expect-equal '(:id :x :y :z :h :s :sdg :t :tdg :sqrt-x :phase :rx :ry :rz :u :u3 :u-theta :u2
                  :swap :sqrt-swap :ising :cnot :cz :ch :barenco :toffoli :fredkin :nand :deutsch)
                (gate-names))
  (expect-equal '(:t :tdg :ch) (remove-if (lambda (name) (assoc name *signatures*)) (gate-names)))
  (loop for (name arity number) in *signatures*
        do (dolist (angles (if (zerop number)
                               '(())
                               '(((1 . 0) (1 . 0) (1 . 0) (1 . 0))
                                 ((3/5 . 4/5) (5/13 . -12/13) (1 . 0) (4/5 . 3/5))
                                 ((0 . 1) (3/5 . 4/5) (0 . 1) (1 . 0))
                                 ((4/5 . -3/5) (0 . 1) (5/13 . 12/13) (0 . 1)))))
             (let* ((angles (subseq angles 0 number))
                    (qubits (loop for qubit below arity collect qubit))
                    (operation (append (list name) qubits (mapcar #'angle-argument angles)))
                    (maps (operation-maps operation arity)))
               (expect-equal 1 (length maps))
               (expect (positive-multiple-p (whole-matrix (cdr (first maps)) arity)
                                            (textbook-matrix name angles))
                       (format nil "~S" operation)))))
  (expect (equalp (whole-matrix (cdr (first (operation-maps '(:rx 0 0) 1))) 1) (unit-matrix 2))
          "the angle 0 is accepted as a number"))

(deftest quarter-turns-are-phases
    (:suite quantum-register-checks
     :claim "A phase by the angle with tan(A/2) = 1 is S, by a half turn it is Z, and by -1 it is the inverse of S")
  (flet ((matrix (operation)
           (whole-matrix (cdr (first (operation-maps operation 1))) 1)))
    (expect (equalp (matrix '(:s 0)) (matrix '(:phase 0 (:half-tangent 1)))))
    (expect (equalp (matrix '(:z 0)) (matrix '(:phase 0 :half-turn))))
    (expect (equalp (matrix '(:sdg 0)) (matrix '(:phase 0 (:half-tangent -1)))))))

(deftest controls-say-the-same-in-every-way
    (:suite quantum-register-checks
     :claim "X with two controls at once, one inside the other, and by name is one map, and so are SWAP with a control and FREDKIN")
  (flet ((matrix (operation)
           (whole-matrix (cdr (first (operation-maps operation 3))) 3)))
    (let ((toffoli (matrix '(:toffoli 0 1 2))))
      (expect (equalp toffoli (matrix '(:controlled (0 1) (:x 2)))))
      (expect (equalp toffoli (matrix '(:controlled (1) (:controlled (0) (:x 2))))))
      (expect (equalp toffoli (matrix '(:controlled (1) (:cnot 0 2))))))
    (expect (equalp (matrix '(:fredkin 0 1 2)) (matrix '(:controlled (0) (:swap 2 1)))))))

(deftest bell-state-by-quantum-circuit
    (:suite quantum-register-checks
     :claim "H and CNOT give |00> + |11>: probability 1/2 for 00 and 11, each qubit alone in the state 1/2, D(00, Phi+) = 1/2, and the state in the hyperjoin of 00 and 11")
  (let* ((quantum-register (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))))
         (space (quantum-register-hyperlattice quantum-register))
         (e00 (basis-event quantum-register '(0 0)))
         (e11 (basis-event quantum-register '(1 1)))
         (bell (projection-onto space '((1 0 0 1)))))
    (expect-equal '(1/2 0 0 1/2)
                  (loop for bits in '((0 0) (0 1) (1 0) (1 1))
                        collect (probability space (basis-event quantum-register bits))))
    (expect-equal 1 (probability space bell))
    (expect-equal 1/2 (decoherence space e00 bell))
    (expect (in-join-p space bell e00 e11) "the Bell event is in the hyperjoin of 00 and 11")
    (dolist (qubit '(0 1))
      (expect (equalp #2A((1/2 0) (0 1/2)) (density-matrix (reduced-state space (list qubit))))))))

(deftest two-roots-make-the-gate
    (:suite quantum-register-checks
     :claim "Two roots of X are X, two roots of SWAP are SWAP, S twice is Z, and H X H is Z, on a state that shows it")
  (let ((prepared '((:ry 0 (:half-tangent 1/3)) (:rx 1 (:half-tangent 2/5)) (:cnot 0 1)
                    (:phase 1 (:half-tangent 1/4)))))
    (flet ((state (&rest operations)
             (state-of (run-quantum-circuit (make-quantum-register 2) (append prepared operations)))))
      (expect (equalp (state '(:x 1)) (state '(:sqrt-x 1) '(:sqrt-x 1))))
      (expect (not (equalp (state '(:x 1)) (state '(:sqrt-x 1)))))
      (expect (equalp (state '(:swap 0 1)) (state '(:sqrt-swap 0 1) '(:sqrt-swap 0 1))))
      (expect (equalp (state '(:z 0)) (state '(:s 0) '(:s 0))))
      (expect (equalp (state '(:z 1)) (state '(:h 1) '(:x 1) '(:h 1)))))))

(deftest sixty-four-qubits
    (:suite quantum-register-checks
     :claim "On 64 qubits the GHZ quantum circuit gives 0...0 and 1...1 the probability 1/2 and no cut above 2, Bernstein-Vazirani finds its hidden bits with certainty, and X with 63 controls has a map of two terms that flips its target")
  (let* ((ghz (run-quantum-circuit (make-quantum-register 64)
                                   (cons '(:h 0) (loop for q below 63 collect (list :cnot q (1+ q))))))
         (space (quantum-register-hyperlattice ghz)))
    (expect-equal 1/2 (probability space (basis-event ghz (make-list 64 :initial-element 0))))
    (expect-equal 1/2 (probability space (basis-event ghz (make-list 64 :initial-element 1))))
    (expect-equal 2 (reduce #'max (schmidt-ranks space))))
  (let* ((hidden (loop for q below 63 collect (if (zerop (mod (* q q) 3)) 1 0)))
         (all (loop for q below 63 collect (list :h q)))
         (quantum-register (run-quantum-circuit (make-quantum-register 64)
                                                (append all '((:x 63) (:h 63))
                                                        (loop for bit in hidden
                                                              for q from 0
                                                              when (= bit 1) collect (list :cnot q 63))
                                                        all '((:h 63))))))
    (expect-equal 1 (probability (quantum-register-hyperlattice quantum-register)
                                 (basis-event quantum-register (append hidden '(1))))))
  (let* ((controls (loop for q below 63 collect q))
         (operation (list :controlled controls '(:x 63)))
         (quantum-register (run-quantum-circuit (make-quantum-register 64) (loop for q in controls collect (list :x q)))))
    (expect-equal 2 (length (linear-map-terms (cdr (first (operation-maps operation 64))))))
    (apply-operation quantum-register operation)
    (expect-equal 1 (probability (quantum-register-hyperlattice quantum-register)
                                 (basis-event quantum-register (make-list 64 :initial-element 1))))))

(deftest quantum-register-stays-and-hyperlattice-is-new
    (:suite quantum-register-checks
     :claim "An operation returns the same quantum register, gives it a new hyperlattice, and leaves the state of the old one as it was; an empty quantum circuit changes nothing")
  (let* ((quantum-register (make-quantum-register 2))
         (before (quantum-register-hyperlattice quantum-register)))
    (expect (eq quantum-register (run-quantum-circuit quantum-register '())) "the empty quantum circuit returns the quantum register")
    (expect (eq before (quantum-register-hyperlattice quantum-register)) "and leaves its hyperlattice")
    (expect (eq quantum-register (apply-operation quantum-register '(:x 0))) "an operation returns the quantum register")
    (expect-equal 1 (probability (quantum-register-hyperlattice quantum-register) (basis-event quantum-register '(1 0))))
    (expect-equal 1 (probability before (basis-event quantum-register '(0 0))))))

;;; ------------------------------------------------------------------
;;; Refusals

(defparameter *malformed*
  '(((:frob 0) "no gate of that name")
    (:x "no list")
    (() "the empty list")
    ((:x . 0) "a dotted list")
    ((:x) "no qubit")
    ((:x 0 1) "a qubit too many")
    ((:rx 0) "no angle")
    ((:x 3) "a qubit past the last")
    ((:x -1) "a negative qubit")
    ((:x 1/2) "half a qubit")
    ((:cnot 1 1) "one qubit twice")
    ((:toffoli 0 1 0) "one qubit twice among three")
    ((:rx 0 :pi) "no angle of that name")
    ((:rx 0 (:half-tangent 0.5)) "a tangent that is a float")
    ((:rx 0 (:half-tangent)) "no tangent")
    ((:rx 0 (:tangent 1/2)) "another word for it")
    ((:rx 0 (:half-tangent . 1)) "a dotted angle")
    ((:controlled (0)) "nothing to control")
    ((:controlled () (:x 1)) "no control")
    ((:controlled 0 (:x 1)) "a control that is no list")
    ((:controlled (1) (:x 1)) "a control that is the target")
    ((:controlled (0 0) (:x 1)) "one control twice")
    ((:controlled (7) (:x 1)) "a control past the last")
    ((:controlled (0) (:frob 1)) "no gate under the control")
    ((:adjoint) "nothing to undo")
    ((:adjoint (:x 0) (:x 1)) "two operations to undo")
    ((:adjoint :x) "no operation to undo")
    ((:adjoint (:x 3)) "a qubit past the last, to undo")
    ((:adjoint (:reset 0 1/2)) "noise to undo")
    ((:conjugate (:reset 0 1/2)) "noise to conjugate")
    ((:conjugate) "nothing to conjugate")
    ((:adjoint (:controlled (0) (:x 0))) "a control that is the target, to undo"))
  "Malformed operations on 3 qubits, with what is wrong.")

(defparameter *inexact*
  '((:rx 0 1) (:ry 0 0.5) (:rz 0 1/3) (:phase 0 -2d0)
    (:controlled (0) (:ry 1 (:half-tangent 2))) (:controlled (0 2) (:rx 1 (:half-tangent 1/2)))
    (:controlled (0) (:rx 1 1)) (:adjoint (:rx 0 1))
    (:adjoint (:controlled (0) (:ry 1 (:half-tangent 2)))))
  "Operations on 3 qubits that no exact matrix gives.")

(deftest malformed-operations-are-refused
    (:suite quantum-register-checks
     :claim "Every malformed operation signals an OPERATION-ERROR that is no INEXACT-OPERATION, every inexact one signals INEXACT-OPERATION, and both name the operation and say why")
  (loop for (operation description) in *malformed*
        for condition = (handler-case (progn (operation-maps operation 3) nil)
                          (operation-error (c) c))
        do (expect condition (format nil "~S is refused: ~A" operation description))
           (expect (not (typep condition 'inexact-operation))
                   (format nil "~S is malformed and not inexact" operation)))
  (dolist (operation *inexact*)
    (expect-signals inexact-operation (operation-maps operation 3)
                    :description (format nil "~S is refused" operation)))
  (let ((condition (handler-case (operation-maps '(:rx 0 1) 1) (operation-error (c) c))))
    (expect-equal '(:rx 0 1) (operation-error-operation condition))
    (expect (search (operation-error-reason condition) (princ-to-string condition))))
  (dolist (count '(0 -1 1/2 "2" nil))
    (expect-signals operation-error (make-quantum-register count))
    (expect-signals operation-error (operation-maps '(:x 0) count))))

(deftest refused-quantum-circuits-change-nothing
    (:suite quantum-register-checks
     :claim "A quantum circuit with a malformed or inexact operation anywhere, or that is no list, leaves the quantum register as it was")
  (let* ((quantum-register (run-quantum-circuit (make-quantum-register 2) '((:h 0))))
         (before (quantum-register-hyperlattice quantum-register)))
    (dolist (quantum-circuit '(((:x 0) (:rx 0 1)) ((:x 0) (:x 1) (:x 2)) ((:x 0) . (:x 1)) :x))
      (expect-signals operation-error (run-quantum-circuit quantum-register quantum-circuit))
      (expect (eq before (quantum-register-hyperlattice quantum-register)) (format nil "~S" quantum-circuit)))
    (expect-signals operation-error (apply-operation quantum-register '(:x 2)))
    (expect (eq before (quantum-register-hyperlattice quantum-register)))))

;;; ------------------------------------------------------------------
;;; Drawn cases

(deftest maps-are-the-textbook-matrices
    (:suite quantum-register-checks :trials 250 :evidence (:max-failure-rate 1/50)
     :claim "The map of a drawn gate on drawn qubits of 3 is a positive multiple of its textbook matrix on them, and its weight times K* K is 1")
  (with-factors ((drawn (operations-on 3)))
    (destructuring-bind (operation qubits matrix) drawn
      (destructuring-bind ((weight . map)) (operation-maps operation 3)
        (let ((whole (whole-matrix map 3)))
          (expect (positive-multiple-p whole (embedded matrix qubits 3)) (format nil "~S" operation))
          (expect (equalp (unit-matrix 8) (scaled weight (times (dagger whole) whole)))
                  "the weight belongs to the map"))))))

(deftest controlled-maps-are-exact
    (:suite quantum-register-checks :trials 250 :evidence (:max-failure-rate 1/50)
     :claim "The map of a drawn gate with 1 to 3 controls on 4 qubits is its textbook matrix, not only a multiple of it, with the weight 1")
  (with-factors ((drawn (operations-on 4 :controlled t)))
    (destructuring-bind (operation qubits matrix) drawn
      (destructuring-bind ((weight . map)) (operation-maps operation 4)
        (observe :controls (length (second operation)))
        (expect-equal 1 weight)
        (expect (equalp (whole-matrix map 4) (embedded matrix qubits 4))
                (format nil "~S" operation))))))

(deftest adjoint-operations-undo-exactly
    (:suite quantum-register-checks :trials 250 :evidence (:max-failure-rate 1/50)
     :claim "The map of (:ADJOINT OPERATION) is the conjugate transpose of the textbook matrix, for a drawn gate with 1 to 3 controls on 4 qubits. It is the same map with the controls outside, and twice it is that of OPERATION")
  (with-factors ((drawn (operations-on 4 :controlled t)))
    (destructuring-bind ((name controls inner) qubits matrix) drawn
      (flet ((whole (operation)
               (whole-matrix (cdr (first (operation-maps operation 4))) 4)))
        (let ((operation (list name controls inner)))
          (expect (equalp (embedded (dagger matrix) qubits 4) (whole (list :adjoint operation)))
                  (format nil "~S" operation))
          (expect (equalp (whole (list :adjoint operation))
                          (whole (list :controlled controls (list :adjoint inner))))
                  "the controls can stand inside or outside")
          (expect (equalp (whole operation) (whole (list :adjoint (list :adjoint operation))))
                  "undone twice"))))))

(deftest conjugate-operations-are-conjugate
    (:suite quantum-register-checks :trials 250 :evidence (:max-failure-rate 1/50)
     :claim "The map of (:CONJUGATE OPERATION) has the complex conjugate of each entry of the textbook matrix, for a drawn gate with 1 to 3 controls on 4 qubits, with the controls inside or outside. It is that of (:ADJOINT OPERATION) only when the matrix is symmetric")
  (with-factors ((drawn (operations-on 4 :controlled t)))
    (destructuring-bind ((name controls inner) qubits matrix) drawn
      (flet ((whole (operation)
               (whole-matrix (cdr (first (operation-maps operation 4))) 4)))
        (let* ((operation (list name controls inner))
               (size (array-dimension matrix 0))
               (symmetric (equalp matrix (table size size (lambda (i j) (aref matrix j i)))))
               (found (whole (list :conjugate operation))))
          (observe :symmetric symmetric)
          (expect (equalp (embedded (table size size (lambda (i j) (conjugate (aref matrix i j))))
                                    qubits 4)
                          found)
                  (format nil "~S" operation))
          (expect (equalp found (whole (list :controlled controls (list :conjugate inner))))
                  "the controls can stand inside or outside")
          (expect-equal symmetric (equalp found (whole (list :adjoint operation)))))))))

(deftest controls-need-an-exact-root
    (:suite quantum-register-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "A turn with tan(A/2) = p/q takes a control exactly when p^2 + q^2 is a square or twice a square, and is refused as inexact otherwise")
  (with-factors ((p (integers -24 24)) (q (integers 1 24)) (name (one-of '(:rx :ry :rz))))
    (let* ((operation `(:controlled (0) (,name 1 (:half-tangent ,(/ p q)))))
           (sum (+ (* p p) (* q q)))
           (exact (or (= sum (expt (isqrt sum) 2))
                      (= sum (* 2 (expt (isqrt (floor sum 2)) 2))))))
      (observe :exact exact)
      (if exact
          (expect-equal 1 (car (first (operation-maps operation 2))))
          (expect-signals inexact-operation (operation-maps operation 2))))))

(deftest quantum-circuits-agree-with-whole-matrices
    (:suite quantum-register-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "A drawn quantum circuit of up to 10 operations on 1 to 4 qubits gives the density matrix that whole matrices give, all at once and one by one")
  (with-factors ((quantum-circuit (quantum-circuits)))
    (destructuring-bind (count drawn) quantum-circuit
      (let ((expected (state-of (make-quantum-register count)))
            (stepwise (make-quantum-register count)))
        (loop for (operation qubits matrix) in drawn
              do (setf expected (moved-state expected (embedded matrix qubits count)))
                 (apply-operation stepwise operation))
        (observe :length (length drawn))
        (expect (equalp expected (state-of stepwise)) "one by one")
        (expect (equalp expected
                        (state-of (run-quantum-circuit (make-quantum-register count) (mapcar #'first drawn))))
                "all at once")))))

(defun opposite (angle)
  "The angle -A, for the angle A. A half turn is its own."
  (if (consp angle) (list :half-tangent (- (second angle))) angle))

(defun supplement (angle)
  "The angle that is a half turn less the angle A."
  (cond ((eq :half-turn angle) 0)
        ((zerop (second angle)) :half-turn)
        (t (list :half-tangent (/ (second angle))))))

(defun inverse (operation)
  "A list of operations that undoes OPERATION, its phase included."
  (destructuring-bind (name . arguments) operation
    (case name
      (:controlled (destructuring-bind (controls inner) arguments
                     (loop for undone in (inverse inner)
                           collect (list :controlled controls undone))))
      (:s (list (cons :sdg arguments)))
      (:sdg (list (cons :s arguments)))
      ((:phase :rx :ry :rz :ising)
       (let ((angle (first (last arguments))))
         ;; A half turn has to be made three more times: two make -1.
         (if (eq :half-turn angle)
             (list operation operation operation)
             (list (append (butlast operation) (list (opposite angle)))))))
      ((:sqrt-x :sqrt-swap) (list operation operation operation))
      (:u (destructuring-bind (qubit theta phi lam) arguments
            (append (inverse (list :rz qubit phi)) (inverse (list :ry qubit theta)) (inverse (list :rz qubit lam)))))
      (:u3 (destructuring-bind (qubit theta phi lam) arguments
             (list (list :u3 qubit theta (supplement lam) (supplement phi)))))
      (:u-theta (list (list :u-theta (first arguments) (opposite (second arguments)))))
      (:u2 (destructuring-bind (qubit phi theta psi alpha) arguments
             (list (list* :u2 qubit (mapcar #'opposite (list psi theta phi alpha))))))
      (:barenco (destructuring-bind (control target phi alpha theta) arguments
                  (list (list :barenco control target phi (opposite alpha) (opposite theta)))))
      (:deutsch (list (append (butlast operation)
                              (list (supplement (first (last arguments)))))))
      (:nand (list (list :x (third arguments)) (cons :toffoli arguments)))
      (t (list operation)))))

(deftest quantum-circuits-can-be-undone
    (:suite quantum-register-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "After a drawn quantum circuit, the inverse of each of its operations in reverse order brings the quantum register back to |0...0>")
  (with-factors ((quantum-circuit (quantum-circuits)))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((quantum-circuit (mapcar #'first drawn))
             (quantum-register (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
        (observe :length (length quantum-circuit))
        (run-quantum-circuit quantum-register (mapcan #'inverse (reverse quantum-circuit)))
        (expect (equal-states-p (quantum-register-hyperlattice quantum-register)
                                (quantum-register-hyperlattice (make-quantum-register count))))))))

(deftest gates-keep-purity-and-probability
    (:suite quantum-register-checks :trials 150 :evidence (:max-failure-rate 1/50)
     :claim "After a drawn quantum circuit the state is still pure, and an event moved by the maps of one more operation has the probability in the new state that it had in the old one")
  (with-factors ((quantum-circuit (quantum-circuits :max-qubits 3 :max-length 5))
                 (bits (list-of (integers 0 1) :min-length 3 :max-length 3)))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((quantum-register (run-quantum-circuit (make-quantum-register count) (mapcar #'first drawn)))
             (event (basis-event quantum-register (subseq bits 0 count)))
             (before (probability (quantum-register-hyperlattice quantum-register) event))
             (operation (first (draw-operation count (make-prng (reduce #'+ bits)))))
             (map (cdr (first (operation-maps operation count)))))
        (apply-operation quantum-register operation)
        (expect-equal 1 (purity (quantum-register-hyperlattice quantum-register)))
        (expect-equal before (probability (quantum-register-hyperlattice quantum-register)
                                          (transform map event)))))))
