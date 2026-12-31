;;;; tests/whole-quantum-circuits.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of quantum circuits that the library does in one call. HYPERLATTICES joins gates that
;;; share a qubit there, and passes others on the way, so the quantum circuits here are long, and
;;; many of their gates share a few qubits. On many qubits the reference is a table of the
;;; amplitudes that are not 0, of which a quantum circuit with few Hadamards has few.

(defsuite whole-quantum-circuit-checks :parent all
  :documentation "Long quantum circuits in one call, against whole matrices, amplitudes and single
operations.")

;;; ------------------------------------------------------------------
;;; Drawn quantum circuits

(defparameter *plain-gates*
  '(:x :y :z :s :sdg :cnot :cz :swap :toffoli :fredkin :nand)
  "Gates that take a basis state to one basis state, with a phase.")

(defun draw-shared (count prng names)
  "A drawn operation of one of NAMES on COUNT qubits. Two times in three, one of its qubits is
one of the first two or the last."
  (destructuring-bind (operation qubits matrix) (draw-operation count prng names)
    (let ((shared (draw (list 0 (min 1 (1- count)) (1- count)) prng))
          (place (draw (integers 0 (1- (length qubits))) prng)))
      (if (or (member shared qubits) (zerop (draw (integers 0 2) prng)))
          (list operation qubits matrix)
          (flet ((moved (qubit) (if (eql qubit (nth place qubits)) shared qubit)))
            (list (cons (first operation) (mapcar #'moved (rest operation)))
                  (mapcar #'moved qubits)
                  matrix))))))

(defun long-quantum-circuits (min-qubits max-qubits max-length max-hadamards)
  "A generator of lists of a number of qubits and a list of drawn operations without angles, up to
MAX-LENGTH and with up to MAX-HADAMARDS Hadamards in drawn places."
  (make-generator
   (lambda (prng)
     (let* ((count (draw (integers min-qubits max-qubits) prng))
            (length (draw (integers 1 max-length) prng))
            (places (loop repeat max-hadamards collect (draw (integers 0 (1- length)) prng))))
       (list count
             (loop for k below length
                   collect (draw-shared count prng (if (member k places) '(:h) *plain-gates*))))))
   "drawn long quantum circuits"))

;;; ------------------------------------------------------------------
;;; Amplitudes that are not 0, by the basis state

(defun amplitudes-after (amplitudes matrix qubits count)
  "The table of the amplitudes on COUNT qubits after MATRIX on QUBITS, from the table AMPLITUDES."
  (let ((new (make-hash-table))
        (size (array-dimension matrix 0))
        (choices (all-bits (length qubits))))
    (maphash (lambda (index amplitude)
               (let ((column (position (bits-at index qubits count) choices :test #'equal)))
                 (loop for row below size
                       for bits in choices
                       for entry = (aref matrix row column)
                       unless (zerop entry)
                         do (incf (gethash (with-bits index qubits bits count) new 0)
                                  (* entry amplitude)))))
             amplitudes)
    (maphash (lambda (index amplitude)
               (when (zerop amplitude) (remhash index new)))
             new)
    new))

(defun reference-amplitudes (count drawn)
  "The table of the amplitudes on COUNT qubits after the operations DRAWN, from |0...0>. Each
Hadamard leaves a factor of the root of 2."
  (loop with amplitudes = (let ((table (make-hash-table))) (setf (gethash 0 table) 1) table)
        for (nil qubits matrix) in drawn
        do (setf amplitudes (amplitudes-after amplitudes matrix qubits count))
        finally (return amplitudes)))

;;; ------------------------------------------------------------------
;;; Gates

(deftest long-quantum-circuits-agree-with-whole-matrices
    (:suite whole-quantum-circuit-checks :trials 150
     :claim "A drawn quantum circuit of up to 40 gates on 2 to 4 qubits, many of them on one shared qubit, gives the density matrix that whole matrices give")
  (with-factors ((quantum-circuit (long-quantum-circuits 2 4 40 12)))
    (destructuring-bind (count drawn) quantum-circuit
      (let ((expected (state-of (make-quantum-register count))))
        (loop for (nil qubits matrix) in drawn
              do (setf expected (moved-state expected (embedded matrix qubits count))))
        (observe :length (length drawn))
        (expect (equalp expected
                        (state-of (run-quantum-circuit (make-quantum-register count) (mapcar #'first drawn)))))))))

(deftest long-quantum-circuits-agree-with-amplitudes
    (:suite whole-quantum-circuit-checks :trials 60
     :claim "After a drawn quantum circuit of up to 150 gates on 5 to 70 qubits, with up to 5 Hadamards, each basis state has the probability that the table of amplitudes gives, and these add up to 1")
  (with-factors ((quantum-circuit (long-quantum-circuits 5 70 150 5)))
    (destructuring-bind (count drawn) quantum-circuit
      (let* ((amplitudes (reference-amplitudes count drawn))
             (weights (loop for index being the hash-keys of amplitudes using (hash-value a)
                            collect (cons index (realpart (* a (conjugate a))))))
             (total (reduce #'+ weights :key #'cdr))
             (quantum-register (run-quantum-circuit (make-quantum-register count) (mapcar #'first drawn)))
             (space (quantum-register-hyperlattice quantum-register)))
        (observe :states (length weights))
        (loop for (index . weight) in weights
              for bits = (bits-at index (loop for qubit below count collect qubit) count)
              do (expect-equal (/ weight total) (probability space (basis-event quantum-register bits))))
        (expect-equal 1 (quantum-register-success-probability quantum-register))))))

(deftest a-thousand-qubits
    (:suite whole-quantum-circuit-checks
     :claim "On 1000 qubits GHZ quantum circuits with one control, with each qubit the control of the next, and with all CNOTs undone in between, give 0...0 and 1...1 the probability 1/2 and no cut above 2")
  (let* ((star (loop for q from 1 below 1000 collect (list :cnot 0 q)))
         (chain (loop for q from 1 below 1000 collect (list :cnot (1- q) q))))
    (dolist (quantum-circuit (list (cons '(:h 0) star)
                                   (cons '(:h 0) chain)
                                   (cons '(:h 0) (append star (reverse star) chain))))
      (let* ((quantum-register (run-quantum-circuit (make-quantum-register 1000) quantum-circuit))
             (space (quantum-register-hyperlattice quantum-register)))
        (dolist (bit '(0 1))
          (expect-equal 1/2 (probability space (basis-event quantum-register
                                                            (make-list 1000 :initial-element bit)))))
        (expect-equal 2 (reduce #'max (schmidt-ranks space)))))))

;;; ------------------------------------------------------------------
;;; Operations with several outcomes among them

(defparameter *projections*
  (list (make-quantum-operation '((1 . #2A((1 0) (0 0)))))
        (make-quantum-operation '((1 . #2A((0 0) (0 1))))))
  "The outcomes 0 and 1 of a measurement of one qubit, each as an operation of its own.")

(defun projected-quantum-circuits ()
  "A generator of lists of a number of qubits and a list of operations: gates, noise and, one time
in eight, a projection onto a bit, which may be impossible."
  (let ((noisy (noisy-quantum-circuits :max-length 12)))
    (make-generator
     (lambda (prng)
       (destructuring-bind (count steps) (draw noisy prng)
         (list count
               (loop for (operation) in steps
                     when (zerop (draw (integers 0 7) prng))
                       collect (list (draw *projections* prng)
                                     (draw (integers 0 (1- count)) prng))
                     collect operation))))
     "drawn quantum circuits with projections")))

(defun next-draws (quantum-register)
  "What the generator of QUANTUM-REGISTER draws next."
  (loop repeat 3
        collect (blackfire/quantum-register::%random-below (expt 2 40)
                                                           (blackfire/quantum-register::%generator quantum-register))))

(deftest whole-quantum-circuits-are-their-operations
    (:suite whole-quantum-circuit-checks :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "RUN-QUANTUM-CIRCUIT and SAMPLE-QUANTUM-CIRCUIT do with a drawn quantum circuit, noise and projections among it, what they do with its operations one by one: the same state, success probability and next draws, or a refusal of the same operation after the same draws")
  (with-factors ((quantum-circuit (projected-quantum-circuits)) (seed (integers 0 (1- (expt 2 62)))))
    (destructuring-bind (count operations) quantum-circuit
      (dolist (run (list #'run-quantum-circuit #'sample-quantum-circuit))
        (flet ((refused (quantum-register quantum-circuit)
                 (handler-case (progn (funcall run quantum-register quantum-circuit) nil)
                   (operation-error (condition) (operation-error-operation condition)))))
          (let* ((whole (make-quantum-register count :seed seed))
                 (single (make-quantum-register count :seed seed))
                 (start (quantum-register-hyperlattice whole))
                 (expected (loop for operation in operations
                                   thereis (refused single (list operation))))
                 (found (refused whole operations)))
            (observe :refused (if found 1 0))
            (expect (eq expected found) (format nil "~S is refused, and not ~S" found expected))
            (cond (found
                   (expect (eq start (quantum-register-hyperlattice whole)))
                   (expect-equal 1 (quantum-register-success-probability whole)))
                  (t
                   (expect (equalp (state-of single) (state-of whole)))
                   (expect-equal (quantum-register-success-probability single)
                                 (quantum-register-success-probability whole))))
            (expect-equal (next-draws single) (next-draws whole))))))))
