;;;; tests/order.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of quantum registers with an order of their own, and of the orders that the library
;;; suggests. A quantum register with the order (2 0 1) has qubit 2 in its first factor, so it is a
;;; quantum register in the usual order for a quantum circuit that calls that qubit 0. The reference
;;; is the whole matrix for that quantum circuit.

(defsuite order-checks :parent all
  :documentation "Quantum registers with an order of their own, and suggested orders.")

(defun renamed (qubits order)
  "The list QUBITS, each as its place in the list ORDER."
  (loop for qubit in qubits collect (position qubit order)))

(defun draw-order (count prng)
  "All COUNT qubits in a drawn order."
  (draw-qubits count count prng))

(defun state-in-order (state order)
  "The density matrix STATE, of qubits in the usual order, with its factors in ORDER."
  (let* ((count (length order))
         (all (loop for qubit below count collect qubit)))
    (flet ((usual (index)
             (with-bits 0 order (bits-at index all count) count)))
      (table (expt 2 count) (expt 2 count)
             (lambda (i j) (aref state (usual i) (usual j)))))))

(deftest an-order-renames-the-factors
    (:suite order-checks :trials 200
     :claim "After a drawn quantum circuit with noise, a quantum register in a drawn order holds the density matrix that whole matrices give, with its factors in that order, and the same probability of getting there")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((order (draw-order count (make-prng seed)))
             (plain (drawn-quantum-register count steps))
             (quantum-register (drawn-quantum-register count steps :order order)))
        (observe :order order)
        (expect-equal order (quantum-register-order quantum-register))
        (expect (equalp (state-in-order (state-of plain) order) (state-of quantum-register)))
        (let ((reference (reference-state count steps)))
          (expect (equalp (scaled (/ (trace-of reference)) (state-in-order reference order))
                          (state-of quantum-register))))
        (expect-equal (quantum-register-success-probability plain)
                      (quantum-register-success-probability quantum-register))))))

(deftest an-order-keeps-draws-and-outcomes
    (:suite order-checks :trials 150
     :claim "With one seed, a drawn noisy run has the same outcomes in any order, and OPERATION-OUTCOMES lists the same states, with the factors in that order")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((order (draw-order count (make-prng seed)))
             (operations (mapcar #'first steps))
             (plain (make-quantum-register count :seed seed))
             (quantum-register (make-quantum-register count :seed seed :order order)))
        (flet ((same-p (a b)
                 (equalp (state-in-order (density-matrix a) order) (density-matrix b))))
          (dolist (operation operations)
            (let ((expected (operation-outcomes plain operation))
                  (found (operation-outcomes quantum-register operation)))
              (expect-equal (mapcar #'car expected) (mapcar #'car found))
              (expect (every #'same-p (mapcar #'cdr expected) (mapcar #'cdr found)))))
          (sample-quantum-circuit plain operations)
          (sample-quantum-circuit quantum-register operations)
          (expect (same-p (quantum-register-hyperlattice plain) (quantum-register-hyperlattice quantum-register)))
          (expect-equal (quantum-register-success-probability plain)
                        (quantum-register-success-probability quantum-register)))))))

(deftest bits-belong-to-their-qubits-in-any-order
    (:suite order-checks :trials 200
     :claim "In a drawn order, the bits of a basis state on up to 40 qubits are found on their qubits, in the order that they are asked for, with probability 1, and by samples too")
  (with-factors ((count (integers 1 40)) (seed (integers 0 (1- (expt 2 62)))))
    (let* ((prng (make-prng seed))
           (order (draw-order count prng))
           (bits (loop repeat count collect (draw (integers 0 1) prng)))
           (qubits (draw-qubits (draw (integers 1 count) prng) count prng))
           (expected (loop for qubit in qubits collect (nth qubit bits)))
           (quantum-register (run-quantum-circuit (make-quantum-register count :order order)
                                                  (loop for bit in bits
                                                        for qubit from 0
                                                        when (= 1 bit) collect (list :x qubit)))))
      (expect-equal (list (cons expected 7))
                    (loop for (found . number) in (sample-qubits quantum-register qubits 7)
                          collect (cons (coerce found 'list) number)))
      (multiple-value-bind (found probability) (measure-qubits quantum-register qubits)
        (expect-equal expected (coerce found 'list))
        (expect-equal 1 probability)))))

(deftest measuring-in-any-order
    (:suite order-checks :trials 150
     :claim "In a drawn order, bits come out with the probability that the density matrix gives them, the state that they leave gives them again with certainty, and 400 samples agree with the matrix by a binomial tail of 1e-6")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((prng (make-prng seed))
             (order (draw-order count prng))
             (state (state-of (drawn-quantum-register count steps)))
             (quantum-register (drawn-quantum-register count steps :order order :seed seed))
             (qubits (draw-qubits (draw (integers 1 count) prng) count prng))
             (samples (sample-qubits quantum-register qubits 400)))
        (dolist (bits (all-bits (length qubits)))
          (expect (agrees-p (loop for (found . number) in samples
                                  when (equal bits (coerce found 'list)) sum number)
                            400
                            (marginal state qubits bits count))))
        (multiple-value-bind (bits probability) (measure-qubits quantum-register qubits)
          (expect-equal (marginal state qubits (coerce bits 'list) count) probability)
          (multiple-value-bind (again certain) (measure-qubits quantum-register (reverse qubits))
            (expect-equal (reverse bits) again)
            (expect-equal 1 certain)))))))

(deftest orders-are-lists-of-all-qubits
    (:suite order-checks
     :claim "MAKE-QUANTUM-REGISTER refuses an order that is no list, misses a qubit, names one twice or names one that is not there, and the order without the argument is 0, 1, 2")
  (dolist (order '(:up #(0 1 2) (0 1) (0 1 1) (0 1 3) (0 1 2 0) (0 1 -1) (0 1 . 2) (0 1 2.0)))
    (expect-signals operation-error (make-quantum-register 3 :order order)))
  (expect-equal '(0 1 2) (quantum-register-order (make-quantum-register 3)))
  (expect-equal '(0 1 2) (quantum-register-order (make-quantum-register 3 :order '(0 1 2))))
  (expect-equal '(1 2 0) (quantum-register-order (make-quantum-register 3 :order '(1 2 0)))))

;;; ------------------------------------------------------------------
;;; Suggested orders

(defun largest-cut (quantum-circuit count &optional order)
  "The largest cut of a quantum register of COUNT qubits in ORDER after QUANTUM-CIRCUIT."
  (reduce #'max (schmidt-ranks (quantum-register-hyperlattice
                                (run-quantum-circuit (make-quantum-register count :order order) quantum-circuit)))))

(deftest cuts-are-within-their-bounds
    (:suite order-checks :trials 200
     :claim "After a drawn quantum circuit of up to 25 gates on 2 to 8 qubits, in a drawn order, no cut is above the bound that the search for an order uses")
  (with-factors ((quantum-circuit (long-quantum-circuits 2 8 25 6)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((order (draw-order count (make-prng seed)))
             (operations (mapcar #'first drawn))
             (bounds (blackfire/quantum-register::%cut-bounds
                      order
                      (blackfire/quantum-register::%links
                       (blackfire/quantum-register::%quantum-circuit-steps operations count) count)))
             (ranks (schmidt-ranks (quantum-register-hyperlattice
                                    (run-quantum-circuit (make-quantum-register count :order order) operations)))))
        (observe :largest (reduce #'max ranks))
        (expect-equal (length bounds) (length ranks))
        (expect (every #'<= ranks bounds))))))

(deftest two-operations-reach-the-bound
    (:suite order-checks
     :claim "A swap, and two CNOTs one way and the other, take the cut between two Bell pairs to 4, which is the bound for them, and one CNOT takes it to 2, which is the bound for that")
  (loop for (cut . operations) in '((4 (:swap 1 2)) (4 (:cnot 1 2) (:cnot 2 1)) (2 (:cnot 1 2)))
        for quantum-circuit = (append '((:h 0) (:cnot 0 1) (:h 2) (:cnot 2 3)) operations)
        for links = (blackfire/quantum-register::%links
                     (blackfire/quantum-register::%quantum-circuit-steps quantum-circuit 4) 4)
        do (expect-equal (list 2 cut 2) (blackfire/quantum-register::%cut-bounds '(0 1 2 3) links))
           (expect-equal cut (largest-cut quantum-circuit 4))))

(deftest the-best-place-is-the-best
    (:suite order-checks :trials 200
     :claim "The place that the search finds for one qubit among the others has the least sum of bounds of all places")
  (with-factors ((quantum-circuit (long-quantum-circuits 2 9 30 0)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((order (draw-order count (make-prng seed)))
             (links (blackfire/quantum-register::%links
                     (blackfire/quantum-register::%quantum-circuit-steps (mapcar #'first drawn) count) count))
             (qubit (first order))
             (others (rest order))
             (costs (loop for place to (length others)
                          collect (reduce #'+ (blackfire/quantum-register::%cut-bounds
                                               (append (subseq others 0 place)
                                                       (list qubit)
                                                       (nthcdr place others))
                                               links)))))
        (multiple-value-bind (place cost) (blackfire/quantum-register::%best-place qubit others links)
          (expect-equal (reduce #'min costs) cost)
          (expect-equal cost (nth place costs)))))))

(deftest suggestions-are-orders
    (:suite order-checks :trials 150
     :claim "For a drawn quantum circuit on 1 to 20 qubits SUGGEST-ORDER returns each qubit once, a quantum register in that order gives the same samples of a quantum circuit without chance, and the promise is either the usual order's or at most a quarter of it")
  (with-factors ((quantum-circuit (long-quantum-circuits 1 20 40 0)))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((operations (mapcar #'first drawn))
             (order (suggest-order operations count))
             (all (loop for qubit below count collect qubit))
             (links (blackfire/quantum-register::%links
                     (blackfire/quantum-register::%quantum-circuit-steps operations count) count)))
        (flet ((found (&optional order)
                 (sample-qubits (run-quantum-circuit (make-quantum-register count :order order) operations) all 1))
               (promise (order)
                 (reduce #'+ (blackfire/quantum-register::%cut-bounds order links))))
          (observe :new (not (equal all order)))
          (expect-equal all (sort (copy-list order) #'<))
          (expect (equalp (found) (found order)))
          (expect (or (equal all order)
                      (<= (* 4 (promise order)) (promise all)))))))))

(deftest known-orders-are-found
    (:suite order-checks
     :claim "20 Bell pairs with partners 20 apart and a chain of 200 CNOTs in a drawn order get an order with no cut above 2, and quantum circuits that are small already keep the usual order")
  (let ((pairs (loop for k below 20 collect (list :h k) collect (list :cnot k (+ k 20))))
        (usual (loop for q below 40 collect q)))
    (expect-equal 2 (largest-cut pairs 40 (suggest-order pairs 40)))
    (let* ((names (draw-order 200 (make-prng 4)))
           (chain (cons (list :h (first names))
                        (loop for (a b) on names while b collect (list :cnot a b)))))
      (expect-equal 2 (largest-cut chain 200 (suggest-order chain 200))))
    (dolist (quantum-circuit (list '()
                                   '((:h 0) (:x 39))
                                   (loop for q from 1 below 40 collect (list :cnot (1- q) q))
                                   '((:cz 0 39) (:cz 39 0) (:depolarize 3 1/10))))
      (expect-equal usual (suggest-order quantum-circuit 40)))
    (expect-equal '(0) (suggest-order '((:h 0)) 1))))

(deftest wrong-quantum-circuits-get-no-order
    (:suite order-checks
     :claim "SUGGEST-ORDER refuses what RUN-QUANTUM-CIRCUIT refuses, and a number of qubits that is none")
  (dolist (quantum-circuit '(((:cnot 0 3)) ((:warp 0)) ((:rx 0 1)) :all ((:cnot 0 1) (:h))))
    (expect-signals operation-error (suggest-order quantum-circuit 3)))
  (dolist (count '(0 -1 1/2 nil))
    (expect-signals operation-error (suggest-order '() count))))
