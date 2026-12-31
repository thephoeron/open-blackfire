;;;; tests/states.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of what docs/states.md claims about its example states. The tool examples.lisp checks the
;;; numbers on the page, on SBCL. Here the claims are tested on every Lisp, for drawn states where they
;;; are general, and the other forms of a state are worked out from its density matrix, where the
;;; page mostly works them out from probabilities.

(defsuite state-checks :parent all
  :documentation "The claims about the example states of docs/states.md.")

;;; ------------------------------------------------------------------
;;; States, events and exact numbers

(defun state-from (count quantum-circuit)
  "The hyperlattice with the state of COUNT qubits after QUANTUM-CIRCUIT."
  (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register count) quantum-circuit)))

(defun event-of (&rest vectors)
  "The event of qubits that the VECTORS span."
  (projection-onto (make-projection-hyperlattice
                    (make-list (1- (integer-length (length (first vectors)))) :initial-element 2))
                   vectors))

(defun exact-total (numbers)
  "The sum of the exact NUMBERS."
  (reduce #'exact-sum numbers :initial-value 0))

(defun entry (state row column)
  "The entry of the density matrix of STATE at ROW and COLUMN."
  (aref (density-matrix state) row column))

(defun qubit-quantum-circuits (names)
  "A generator of quantum circuits on one qubit, of gates with NAMES, turns by exact angles if NAMES
has :TURN, and noise if it has :NOISE."
  (make-generator
   (lambda (prng)
     (loop repeat (draw (integers 0 7) prng)
           collect (let ((name (draw (one-of names) prng)))
                     (case name
                       (:turn (list (draw (one-of '(:rx :ry :rz)) prng) 0
                                    (list :half-tangent (/ (draw (integers -5 5) prng)
                                                           (draw (integers 1 5) prng)))))
                       (:noise (list (draw (one-of '(:bit-flip :phase-flip :depolarize)) prng) 0
                                     (/ (draw (integers 0 6) prng) 6)))
                       (t (list name 0))))))
   "drawn quantum circuits on one qubit"))

(defun axis-means (state)
  "The means of the qubit STATE along x, y and z, from its density matrix."
  (let ((off (entry state 0 1)))
    (list (exact-sum off (exact-conjugate off))
          (exact-product #C(0 1) (exact-difference off (exact-conjugate off)))
          (exact-difference (entry state 0 0) (entry state 1 1)))))

(defun wigner-values (state)
  "The four values (1 + a z + b x + a b y) / 4 of a discrete Wigner function of the qubit STATE, for the
signs a and b."
  (destructuring-bind (x y z) (axis-means state)
    (loop for (a b) in '((1 1) (1 -1) (-1 1) (-1 -1))
          collect (exact-quotient (exact-total (list 1 (exact-product a z) (exact-product b x)
                                                     (exact-product (* a b) y)))
                                  4))))

(defun negative-exact-p (number)
  "True when the exact NUMBER is below 0."
  (minusp (exact-sign number)))

;;; ------------------------------------------------------------------
;;; One qubit

(deftest one-qubit-forms-hold-the-same
    (:suite state-checks :trials 150
     :claim "For any qubit, pure or mixed, the means along the axes are those of the probabilities, the density matrix follows from D alone, and pairs of the values of the Wigner function are the probabilities along each axis")
  (with-factors ((quantum-circuit (qubit-quantum-circuits '(:h :t :s :turn :turn :noise))))
    (let* ((state (state-from 1 quantum-circuit))
           (means (axis-means state))
           (values (wigner-values state))
           (zero (event-of '(1 0)))
           (d+ (decoherence state zero (event-of '(1 1))))
           (d- (decoherence state zero (event-of '(1 -1)))))
      (loop for mean in means
            for vector in '((1 1) (1 #C(0 1)) (1 0))
            ;; The two values in which the sign of the axis is 1, by their places.
            for (one other) in '((0 2) (0 3) (0 1))
            for probability = (probability state (event-of vector))
            do (expect (exact-equal-p mean (exact-difference (exact-product 2 probability) 1)))
               (expect (exact-equal-p probability (exact-sum (nth one values) (nth other values)))))
      (expect (exact-equal-p (entry state 0 0) (exact-sum d+ d-)))
      (expect (exact-equal-p (entry state 0 1) (exact-difference d+ d-))))))

(deftest negative-wigner-values-mark-more-than-stabilizer-states
    (:suite state-checks :trials 150
     :claim "Clifford gates and flips never take a qubit to a state with a negative value of the Wigner function, and T does, down to 1/4 - 2^(1/2)/4")
  (with-factors ((quantum-circuit (qubit-quantum-circuits '(:h :s :sdg :x :y :z :noise))))
    (expect (notany #'negative-exact-p (wigner-values (state-from 1 quantum-circuit)))))
  (expect (exact-equal-p (make-root-two-number 1/4 -1/4)
                         (second (wigner-values (state-from 1 '((:h 0) (:t 0))))))))

(deftest d-and-wigner-mark-different-states
    (:suite state-checks
     :claim "D between |0> and |+> is complex for the two states along y and not for their mixture, though all have the same counts along z and x, and no Wigner value of the three is negative")
  (loop for (quantum-circuit value) in '((((:h 0) (:s 0)) #C(1/4 -1/4))
                                         (((:h 0) (:sdg 0)) #C(1/4 1/4))
                                         (((:h 0) (:s 0) (:phase-flip 0 1/2)) 1/4))
        for state = (state-from 1 quantum-circuit)
        do (expect-equal value (decoherence state (event-of '(1 0)) (event-of '(1 1))))
           (expect-equal '(1/2 1/2) (list (probability state (event-of '(1 0)))
                                          (probability state (event-of '(1 1)))))
           (expect (notany #'negative-exact-p (wigner-values state)))))

(deftest no-state-is-sure-of-two-directions
    (:suite state-checks
     :claim "A finite lattice with the events |0>, |1>, |+> and |-> has a state that is sure of |0> and of |+>, and the quantum register gives |+> the probability 1/2 when it is sure of |0>")
  (let ((finite (make-quantum-lattice
                 (horizontal-lattice 2)
                 '((:bottom . 0) (1 . 1) (-1 . 0) (2 . 1) (-2 . 0) (:top . 1))))
        (state (state-from 1 '())))
    (expect-equal '(1 1) (list (probability finite 1) (probability finite 2)))
    (expect-equal '(1 1/2) (list (probability state (event-of '(1 0)))
                                 (probability state (event-of '(1 1)))))))

;;; ------------------------------------------------------------------
;;; Two qubits

(defparameter *bell-pair* '((:h 0) (:cnot 0 1))
  "The quantum circuit of the Bell state |00> + |11>.")

(deftest bell-states-and-their-mixture
    (:suite state-checks
     :claim "The Bell states |00> + |11> and |00> - |11> and their mixture have the same counts along z and are all in the join of |00> and |11>, and D between |00> and the first tells the three apart")
  (loop for (more d rank) in '((() 1/2 1) (((:z 0)) 0 1) (((:phase-flip 0 1/2)) 1/4 2))
        for state = (state-from 2 (append *bell-pair* more))
        for (e00 e11 phi) = (list (event-of '(1 0 0 0)) (event-of '(0 0 0 1)) (event-of '(1 0 0 1)))
        do (expect-equal '(1/2 1/2) (list (probability state e00) (probability state e11)))
           (expect-equal d (decoherence state e00 phi))
           (expect-equal rank (projection-rank (state-support state)))
           (expect (in-join-p state (state-support state) e00 e11))))

(defun noisy-pair (p)
  "The quantum circuit of a Bell pair that one of the 15 pairs of errors strikes with the chance P."
  (append *bell-pair* `((:depolarize 0 1 ,p))))

(defun partly-transposed-mean (state)
  "The mean of the event |01> - |10> in the density matrix of STATE with the second qubit transposed."
  ;; The entries at 01, 10 and 10, 01 come from 00, 11 and 11, 00.
  (/ (- (+ (entry state 1 1) (entry state 2 2)) (+ (entry state 0 3) (entry state 3 0))) 2))

(defparameter *six-products*
  (make-projection-quantum-hyperlattice
   (make-projection-hyperlattice '(2 2))
   '((1/6 1 0 0 0) (1/6 0 0 0 1) (1/6 1 1 1 1) (1/6 1 -1 -1 1)
     (1/6 1 #C(0 -1) #C(0 1) 1) (1/6 1 #C(0 1) #C(0 -1) 1)))
  "An even mixture of |00>, |11>, |++>, |-->, and |+i> with |-i> in both ways.")

(defun rationals-to (limit)
  "A generator of rationals from 0 to LIMIT, the ends among them more often than others."
  (make-generator (lambda (prng)
                    (let ((denominator (draw (integers 1 16) prng)))
                      (* limit (/ (draw (integers 0 denominator) prng) denominator))))
                  "drawn rationals"))

(deftest noise-breaks-entanglement-at-five-eighths
    (:suite state-checks :trials 60
     :claim "A Bell pair under noise with the chance p has a negative number in its transposed matrix just when p < 5/8. At 5/8 it is a mixture of six products, and above that a mixture of this one and of even noise. Its least certain event is everything for any p above 0")
  (with-factors ((p (rationals-to 15/16)))
    (let ((state (state-from 2 (noisy-pair p))))
      (expect-equal (- (* 4/5 p) 1/2) (partly-transposed-mean state))
      (expect-equal (if (zerop p) 1 4) (projection-rank (state-support state)))
      (when (<= 5/8 p)
        ;; All of the way from 5/8 to 15/16, where the noise is even.
        (let ((weight (/ (- 15/16 p) (- 15/16 5/8))))
          (expect (equal-states-p state
                                  (mix-states *six-products* (state-from 2 (noisy-pair 15/16))
                                              weight))))))))

(defun mean-of-products (quantum-circuit first second)
  "The mean of the product of the results +1 and -1 of two qubits after QUANTUM-CIRCUIT, along the
directions FIRST and SECOND times pi from z to x."
  (let ((state (state-from 2 (append quantum-circuit `((:ry 0 (:pi ,(- first))) (:ry 1 (:pi ,(- second))))))))
    (exact-total (loop for sign in '(1 -1 -1 1)
                       for k from 0
                       collect (exact-product sign (entry state k k))))))

(defun sum-of-four (quantum-circuit)
  "The sum of the test of Clauser, Horne, Shimony and Holt for two qubits after QUANTUM-CIRCUIT."
  (exact-total (loop for (first second sign) in '((0 1/4 1) (0 -1/4 1) (1/2 1/4 1) (1/2 -1/4 -1))
                     collect (exact-product sign (mean-of-products quantum-circuit first second)))))

(deftest a-bell-pair-does-more-than-a-plan
    (:suite state-checks :trials 40
     :claim "The sum of the test of Clauser, Horne, Shimony and Holt is 2 at most for results that are settled beforehand and for qubits that never met, and 2 2^(1/2) (1 - 16 p / 15) for a Bell pair under noise with the chance p")
  (expect-equal 2 (loop for bits below 16
                        maximize (flet ((sign (k) (if (logbitp k bits) 1 -1)))
                                   (- (+ (* (sign 0) (sign 2)) (* (sign 0) (sign 3))
                                         (* (sign 1) (sign 2)))
                                      (* (sign 1) (sign 3))))))
  (with-factors ((p (rationals-to 15/16))
                 (first (qubit-quantum-circuits '(:h :t :turn :noise)))
                 (second (qubit-quantum-circuits '(:h :t :turn :noise))))
    (expect (exact-equal-p (make-root-two-number 0 (* 2 (- 1 (* 16/15 p))))
                           (sum-of-four (noisy-pair p))))
    (let ((apart (sum-of-four (append first
                                      (loop for (name nil . more) in second
                                            collect (list* name 1 more))))))
      (expect (not (negative-exact-p (exact-difference 2 apart))))
      (expect (not (negative-exact-p (exact-sum 2 apart)))))))

(defparameter *nine-bases*
  '(((0 0 0 1) (0 0 1 0) (1 1 0 0) (1 -1 0 0)) ((0 0 0 1) (0 1 0 0) (1 0 1 0) (1 0 -1 0))
    ((1 -1 1 -1) (1 -1 -1 1) (1 1 0 0) (0 0 1 1)) ((1 -1 1 -1) (1 1 1 1) (1 0 -1 0) (0 1 0 -1))
    ((0 0 1 0) (0 1 0 0) (1 0 0 1) (1 0 0 -1)) ((1 -1 -1 1) (1 1 1 1) (1 0 0 -1) (0 1 -1 0))
    ((1 1 -1 1) (1 1 1 -1) (1 -1 0 0) (0 0 1 1)) ((1 1 -1 1) (-1 1 1 1) (1 0 1 0) (0 1 0 -1))
    ((1 1 1 -1) (-1 1 1 1) (1 0 0 1) (0 1 -1 0)))
  "The nine bases of 18 vectors of Cabello, Estebaranz and Garcia-Alcaine.")

(defun one-yes-in-each-p (bases)
  "True when some choice of members has exactly one in each of BASES, found by trying them all."
  (labels ((search-from (left yes no)
             (or (null left)
                 (loop for vector in (first left)
                       for others = (remove vector (first left) :test #'equal)
                       thereis (and (not (member vector no :test #'equal))
                                    (null (intersection others yes :test #'equal))
                                    (search-from (rest left) (cons vector yes)
                                                 (append others no)))))))
    (search-from bases '() '())))

(deftest eighteen-rays-have-probabilities-and-no-answers
    (:suite state-checks :trials 60
     :claim "The 18 vectors are nine bases with each vector in two of them, no choice has one vector of each basis, though one has for any eight of the bases, and the probabilities in a drawn state add up to 1 in each")
  (let ((vectors (reduce #'append *nine-bases*)))
    (expect-equal 18 (length (remove-duplicates vectors :test #'equal)))
    (dolist (vector vectors)
      (expect-equal 2 (count vector vectors :test #'equal)))
    (dolist (basis *nine-bases*)
      (loop for (vector . others) on basis
            do (dolist (other others)
                 (expect-equal 0 (reduce #'+ (mapcar #'* vector other)))))
      (expect (one-yes-in-each-p (remove basis *nine-bases*))))
    (expect (not (one-yes-in-each-p *nine-bases*))))
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-qubits 2 :max-length 6 :lossless t)))
    (destructuring-bind (count steps) quantum-circuit
      (let ((state (state-from 2 (append (mapcar #'first steps) (when (= 1 count) '((:h 1)))))))
        (dolist (basis *nine-bases*)
          (expect (exact-equal-p 1 (exact-total (loop for vector in basis
                                                      collect (probability state (event-of vector)))))))))))

;;; ------------------------------------------------------------------
;;; Many qubits

(defun ghz-quantum-circuit (count)
  "The quantum circuit of a GHZ state on COUNT qubits."
  (cons '(:h 0) (loop for q from 1 below count collect (list :cnot (1- q) q))))

(defun w-quantum-circuit (count)
  "The quantum circuit of a W state on COUNT qubits, a power of 2."
  (labels ((share (low high)
             (let ((middle (floor (+ low high) 2)))
               (when (< low middle)
                 (append (list (list :ch low middle) (list :cnot middle low))
                         (share low middle)
                         (share middle high))))))
    (cons '(:x 0) (share 0 count))))

(defun grid-quantum-circuit (rows columns)
  "The quantum circuit of a cluster state on a grid of ROWS by COLUMNS qubits."
  (append (loop for q below (* rows columns) collect (list :h q))
          (loop for row below rows
                nconc (loop for column below columns
                            for q = (+ (* row columns) column)
                            when (< (1+ column) columns) collect (list :cz q (1+ q))
                            when (< (1+ row) rows) collect (list :cz q (+ q columns))))))

(deftest two-qubits-of-w-and-ghz
    (:suite state-checks
     :claim "Any two qubits of a W state have the span of |00> and |01> + |10> as their least certain event, whose only product is |00>, and two of a GHZ state are an even mixture of |00> and |11>")
  (let ((three `((:ry 0 (:half-tangent ,*root*)) (:ch 0 1) (:cnot 1 2) (:cnot 0 1) (:x 0))))
    (loop for (count quantum-circuit) in (list (list 3 three) (list 4 (w-quantum-circuit 4)) (list 8 (w-quantum-circuit 8)))
          for state = (state-from count quantum-circuit)
          ;; All of the vector is on the lists of bits with a single 1.
          do (expect (exact-equal-p 1 (probability state
                                                   (event-of (loop for bits below (expt 2 count)
                                                                   collect (if (= 1 (logcount bits)) 1 0))))))
             (loop for first below count
                   do (loop for second from (1+ first) below count
                            for pair = (reduced-state state (list first second))
                            do (expect-equal '((1 0 0 0) (0 1 1 0))
                                             (projection-basis (state-support pair)))))))
  ;; A vector (a b b 0) is a product just when its determinant a 0 - b b is 0.
  (let ((mixture (state-from 2 (append *bell-pair* '((:phase-flip 0 1/2))))))
    (loop for count from 3 to 5
          do (expect (equal-states-p mixture
                                     (reduced-state (state-from count (ghz-quantum-circuit count))
                                                    (list 0 (1- count))))))))

(deftest cuts-of-the-example-states
    (:suite state-checks
     :claim "GHZ, W and line cluster states have cuts of 2 on 4 to 64 qubits, and a cluster state on a grid of 2 rows or more has a largest cut of 2 to the number of its columns")
  (dolist (count '(4 16 64))
    (dolist (quantum-circuit (list (ghz-quantum-circuit count) (w-quantum-circuit count) (grid-quantum-circuit 1 count)))
      (expect (every (lambda (cut) (= 2 cut)) (schmidt-ranks (state-from count quantum-circuit))))))
  (loop for (rows columns) in '((2 2) (2 3) (2 4) (3 2) (3 3) (4 2) (3 4))
        do (expect-equal (expt 2 columns)
                         (reduce #'max (schmidt-ranks (state-from (* rows columns)
                                                                  (grid-quantum-circuit rows columns)))))))

(defun nodes-by-qubit (vector)
  "How many nodes the decision diagram of VECTOR, a list of exact numbers, has for each qubit. Two parts
share a node when one is a multiple of the other."
  (flet ((multiples-p (first second)
           ;; A nonzero entry of the one, at the same place in the other, gives the factor.
           (let ((place (position-if-not (lambda (x) (exact-equal-p 0 x)) first)))
             (every (lambda (x y)
                      (exact-equal-p (exact-product x (nth place second))
                                     (exact-product y (nth place first))))
                    first second)))
         (zero-p (part) (every (lambda (x) (exact-equal-p 0 x)) part)))
    (loop for size = (length vector) then (/ size 2)
          while (< 1 size)
          collect (length (remove-duplicates
                           (remove-if #'zero-p
                                      (loop for start from 0 below (length vector) by size
                                            collect (subseq vector start (+ start size))))
                           :test #'multiples-p)))))

(defun vector-of (state)
  "The vector of the pure STATE up to a factor, as a list."
  (let* ((matrix (density-matrix state))
         (size (array-dimension matrix 0))
         (column (loop for j below size
                       unless (exact-equal-p 0 (aref matrix j j)) return j)))
    (loop for i below size collect (aref matrix i column))))

(deftest cuts-are-never-above-the-nodes
    (:suite state-checks :trials 60
     :claim "After a drawn quantum circuit with T, no cut of the state is above the number of nodes of its decision diagram at the same place")
  (with-factors ((quantum-circuit (root-two-quantum-circuits :max-qubits 4 :max-length 12 :noise 0)))
    (destructuring-bind (count steps) quantum-circuit
      ;; One qubit has no cut, so it gets another one beside it.
      (let* ((state (state-from (max 2 count) (mapcar #'first steps)))
             (cuts (schmidt-ranks state))
             (nodes (rest (nodes-by-qubit (vector-of state)))))
        (observe :smaller (and (some #'< cuts nodes) t))
        (expect-equal (length cuts) (length nodes))
        (expect (every #'<= cuts nodes))))))

(defun two-products-quantum-circuit (count)
  "The quantum circuit of |0>(a + b) + |1>(a - b) for two products a and b of COUNT - 1 qubits."
  (append '((:h 0))
          (loop for q from 1 below count
                for tangent in '(1/2 1/3 2/3 1/4 3/4)
                collect (list :ry q (list :half-tangent tangent))
                collect (list :controlled '(0)
                              (list :ry q (list :half-tangent
                                                (/ (* 2 tangent) (- 1 (* tangent tangent)))))))
          '((:h 0))))

(deftest a-sum-of-two-products-needs-every-node
    (:suite state-checks :trials 25
     :claim "The sum and the difference of two products have cuts of 2, and a decision diagram with every node that there can be, in any drawn order of the qubits")
  (with-factors ((count (integers 3 6)) (seed (integers 0 (1- (expt 2 62)))))
    (let ((state (quantum-register-hyperlattice
                  (run-quantum-circuit (make-quantum-register count
                                                              :order (draw-qubits count count (make-prng seed)))
                                       (two-products-quantum-circuit count)))))
      (expect (every (lambda (cut) (= 2 cut)) (schmidt-ranks state)))
      (expect-equal (loop for k below count collect (expt 2 k))
                    (nodes-by-qubit (vector-of state))))))

(deftest pairs-far-apart-and-in-order
    (:suite state-checks
     :claim "Bell pairs with the partners half the quantum register apart have a middle cut of 2 to the number of pairs, with as many nodes there, and in the order of the pairs every cut is 2 or 1. SUGGEST-ORDER finds such an order for 5 pairs")
  (loop for count from 1 to 5
        for quantum-circuit = (loop for q below count
                                    collect (list :h q)
                                    collect (list :cnot q (+ q count)))
        for state = (state-from (* 2 count) quantum-circuit)
        do (expect-equal (expt 2 count) (nth (1- count) (schmidt-ranks state)))
           (expect-equal (expt 2 count) (nth count (nodes-by-qubit (vector-of state))))
           (loop for order in (list (loop for q below count collect q collect (+ q count))
                                    ;; Fewer pairs promise too little for it to leave the usual order.
                                    (when (= 5 count) (suggest-order quantum-circuit 10)))
                 when order
                   do (expect (every (lambda (cut) (<= cut 2))
                                     (schmidt-ranks
                                      (quantum-register-hyperlattice
                                       (run-quantum-circuit (make-quantum-register (* 2 count) :order order)
                                                            quantum-circuit))))))))

(deftest noise-on-every-qubit-of-ghz
    (:suite state-checks :trials 30
     :claim "A GHZ state on n qubits with a bit flip on each, with any chance between 0 and 1, has the rank 2^(n - 1)")
  (with-factors ((count (integers 1 6)) (numerator (integers 1 6)))
    (let ((chance (/ numerator 7)))
      (expect-equal (expt 2 (1- count))
                    (projection-rank
                     (state-support
                      (state-from count (append (ghz-quantum-circuit count)
                                                (loop for q below count
                                                      collect (list :bit-flip q chance))))))))))
