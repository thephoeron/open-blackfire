;;;; tests/encodings.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Quantum registers that keep their state in the encoding FLAT-BASIS of HYPERLATTICES.

(defsuite encoding-checks :parent all
  :documentation "Quantum registers in either encoding, and deep quantum circuits.")

(deftest flat-quantum-registers-agree-with-whole-matrices
    (:suite encoding-checks :trials 200
     :claim "After a drawn quantum circuit with noise, a flat quantum register holds the density matrix that whole matrices give, in the usual order of the qubits or a drawn one")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 4)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let* ((order (draw-order count (make-prng seed)))
             (reference (reference-state count steps))
             (state (scaled (/ (trace-of reference)) reference)))
        (expect (equalp state (state-of (drawn-quantum-register count steps :encoding 'flat-basis))))
        (expect (equalp (state-in-order state order)
                        (state-of (drawn-quantum-register count steps :encoding 'flat-basis
                                                                      :order order))))))))

(deftest one-seed-one-run-in-either-encoding
    (:suite encoding-checks :trials 200
     :claim "With one seed, a noisy run of a drawn quantum circuit on 1 to 6 qubits ends in the same state in both encodings, 50 samples find the same, a measurement finds the same bits with the same probability, and it leaves the same state")
  (with-factors ((quantum-circuit (noisy-quantum-circuits :max-qubits 6 :max-length 25))
                 (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count steps) quantum-circuit
      (let ((qubits (draw-qubits (draw (integers 1 count)) count (make-prng seed))))
        (destructuring-bind (flat train)
            (loop for encoding in '(flat-basis tensor-train)
                  collect (let ((quantum-register (sample-quantum-circuit
                                                   (make-quantum-register count :seed seed :encoding encoding)
                                                   (mapcar #'first steps))))
                            (list (state-of quantum-register)
                                  (quantum-register-success-probability quantum-register)
                                  (sample-qubits quantum-register qubits 50)
                                  (multiple-value-list (measure-qubits quantum-register qubits))
                                  (state-of quantum-register))))
          (loop for a in flat
                for b in train
                do (expect (equalp a b))))))))

(deftest deep-quantum-circuits-agree-with-amplitudes
    (:suite encoding-checks :trials 25
     :claim "A quantum circuit of 300 to 600 drawn gates on 8 to 12 qubits, 40 of them Hadamards, gives a flat quantum register the probabilities that the table of amplitudes gives")
  (with-factors ((count (integers 8 12)) (length (integers 300 600))
                 (seed (integers 0 (1- (expt 2 62)))))
    (let* ((prng (make-prng seed))
           (places (loop repeat 40 collect (draw (integers 0 (1- length)) prng)))
           (drawn (loop for k below length
                        collect (draw-operation count prng
                                                (if (member k places) '(:h) *plain-gates*))))
           (amplitudes (reference-amplitudes count drawn))
           (total (loop for a being the hash-values of amplitudes
                        sum (realpart (* a (conjugate a)))))
           (quantum-register (run-quantum-circuit (make-quantum-register count :encoding 'flat-basis)
                                                  (mapcar #'first drawn)))
           (all (loop for qubit below count collect qubit)))
      (observe :states (hash-table-count amplitudes))
      ;; TOTAL draws, of which each list of bits gets its share.
      (expect-equal (loop for index in (sort (loop for index being the hash-keys of amplitudes
                                                   collect index)
                                             #'<)
                          for a = (gethash index amplitudes)
                          collect (cons (bits-at index all count) (/ (* a (conjugate a)) total)))
                    (let ((common (* total (expt 2 80))))
                      (loop for (bits . number)
                              in (hyperlattices:draw-values
                                  (quantum-register-hyperlattice quantum-register) all common
                                  (lambda (number probabilities)
                                    (loop for p in probabilities collect (* number p))))
                            collect (cons bits (/ number common))))))))

(deftest encodings-that-are-none
    (:suite encoding-checks
     :claim "A name of no encoding is refused, and so are more qubits than a flat state can have")
  (expect-signals error (make-quantum-register 2 :encoding 'no-such-name))
  (expect-signals error (make-quantum-register 2 :encoding nil))
  (expect-signals hyperlattices:hyperlattice-error (make-quantum-register 40 :encoding 'flat-basis)))
