;;;; src/register.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A register of qubits. It holds a projection hyperlattice with a state, on one
;;;; factor of dimension 2 for each qubit, and is none itself: a gate gives a new
;;;; hyperlattice, with the new state in its encoding, and leaves the old one as it
;;;; was, while the register stays the same object. Events, probabilities and the
;;;; hyperjoin are those of HYPERLATTICES.
;;;;
;;;; An operation with several outcomes takes the state to a set of states, each with a
;;;; probability. OPERATION-OUTCOMES returns the set, RUN-CIRCUIT goes on with the mean of
;;;; it, and SAMPLE-CIRCUIT with one member, drawn.

(in-package #:blackfire/register)

(defgeneric register-qubits (register)
  (:documentation "The number of qubits of REGISTER."))

(defgeneric register-hyperlattice (register)
  (:documentation "The structure of HYPERLATTICES that holds the events and the present state of
REGISTER: a PROJECTION-QUANTUM-HYPERLATTICE, or a ROOT-TWO-QUANTUM-HYPERLATTICE after a gate such
as T. Both are quantum hyperlattices with the same events. No later operation changes it."))

(defgeneric register-order (register)
  (:documentation "A fresh list of the qubits of REGISTER, in the order of the factors of its
hyperlattice. It is 0, 1, 2 and so on unless MAKE-REGISTER was given another."))

(defgeneric register-seed (register)
  (:documentation "The integer that the chances of REGISTER come from. A register that is made
with it, and does the same, has the same outcomes."))

(defgeneric register-success-probability (register)
  (:documentation "The probability that a run gets as far as REGISTER has. It is 1 until an
operation such as :LOSE, whose outcomes add up to less than 1, and the state is that of the
runs that got here."))

(defgeneric register-error-bound (register)
  (:documentation "The most that the probability of anything that a run finds can be off, because its
gates stand for others: the sum of the GATE-ERROR-BOUNDs of all gates so far. It is 0 when every gate
was exact. It is about a whole run, with all that was drawn or measured on the way. A probability P(E)
in a state that belongs to a result with the probability P can be off by twice the bound over P."))

(defgeneric register-sampling-bound (register)
  (:documentation "The most that the trace distance between the state that REGISTER began with and the true one can be,
because it was found from a finite number of samples, and as the second value the chance that this is wrong. Both are 0
for a register that MAKE-REGISTER made. No probability is off by more, before and after any operation, for whole runs.
A probability in a state that belongs to a result with the probability P can be off by twice the bound over P. It stands
apart from REGISTER-ERROR-BOUND, which is never wrong. What a run finds is off by the sum of the two at most."))

(defgeneric apply-operation (register operation)
  (:documentation "Change the state of REGISTER by OPERATION, and return REGISTER. When OPERATION
has several outcomes, the new state is their mean. Signals an OPERATION-ERROR, and changes
nothing, when OPERATION is malformed or not exact."))

(defgeneric run-circuit (register circuit)
  (:documentation "Change the state of REGISTER by each operation of the list CIRCUIT, from the
first to the last, and return REGISTER. When an operation has several outcomes, the state
goes to their mean, as when nobody knows which one it was. All are checked before the first
is applied, so an OPERATION-ERROR leaves REGISTER as it was."))

(defgeneric sample-circuit (register circuit)
  (:documentation "Change the state of REGISTER by each operation of the list CIRCUIT, as
RUN-CIRCUIT does, but draw one outcome of each operation that has several. Return REGISTER.
An OPERATION-ERROR leaves its state as it was."))

(defgeneric operation-outcomes (register operation)
  (:documentation "What OPERATION can do to REGISTER, which stays as it is: a fresh list of
conses (PROBABILITY . HYPERLATTICE), one for each outcome that can happen, with the state
after it. The probabilities add up to 1, or to less for an operation such as :LOSE."))

(defgeneric measure-qubits (register qubits)
  (:documentation "Measure the qubits in the list QUBITS, along z. Return their bits, as a bit
vector in the order of QUBITS, and the probability that these had. The state of REGISTER
becomes the one that belongs to them."))

(defgeneric sample-qubits (register qubits number)
  (:documentation "What NUMBER measurements of the qubits in the list QUBITS find, along z, each of
them in the present state of REGISTER: a fresh list of conses (BITS . COUNT), with the bits that
came out, as a bit vector in the order of QUBITS, and how many times they did. The state of
REGISTER stays as it is, so this is what as many runs of one circuit without drawn noise find,
for the work of one."))

(defclass register ()
  ((qubits :initarg :qubits :reader register-qubits
           :documentation "The number of qubits.")
   (hyperlattice :initarg :hyperlattice :reader register-hyperlattice
                 :documentation "The projection hyperlattice with the present state.")
   (places :initarg :places :reader %register-places
           :documentation "The vector of the number of the factor that holds each qubit, or NIL when that
is the number of the qubit.")
   (success-probability :initform 1 :reader register-success-probability
                        :documentation "The probability that a run gets this far.")
   (error-bound :initform 0 :reader register-error-bound
                :documentation "The sum of the bounds on the errors of the gates so far.")
   (sampling-bound :initform '(0 . 0)
                   :documentation "The cons of the bound on the error of a state that samples gave, and of the
chance that it is wrong.")
   (seed :initarg :seed
         :documentation "The integer that seeds the generator, or NIL before anyone needs it.")
   (generator :initform nil
              :documentation "The generator, or NIL before the first draw."))
  (:documentation "A register of qubits, numbered from 0. Make instances with
MAKE-REGISTER."))

(defmethod print-object ((register register) stream)
  "Print the number of qubits."
  (print-unreadable-object (register stream :type t :identity t)
    (format stream "of ~D qubit~:P" (register-qubits register))))

(defmethod register-seed ((register register))
  "The seed that was given, or a new one that is kept from now on."
  (with-slots (seed) register
    (or seed (setf seed (%fresh-seed)))))

(defmethod register-sampling-bound ((register register))
  "Both parts of the cons."
  (with-slots (sampling-bound) register
    (values (car sampling-bound) (cdr sampling-bound))))

(defmethod register-order ((register register))
  "Sort the qubits by their factors."
  (let ((places (%register-places register))
        (order (loop for qubit below (register-qubits register) collect qubit)))
    (if places
        (sort order #'< :key (lambda (qubit) (svref places qubit)))
        order)))

(defun %places (order)
  "The vector of the place of each qubit in the list ORDER."
  (let ((places (make-array (length order))))
    (loop for qubit in order
          for place from 0
          do (setf (svref places qubit) place))
    places))

(defun %factors-of (register qubits)
  "The list of the factors that hold the list QUBITS."
  (let ((places (%register-places register)))
    (if places
        (loop for qubit in qubits collect (svref places qubit))
        qubits)))

(defun %check-order (order count)
  "Signal an error unless ORDER is a list of all COUNT qubits."
  (unless (%proper-list-p order)
    (%refuse order "an order of the qubits is a list"))
  (%check-qubits order order count)
  (unless (= count (length order))
    (%refuse order "an order of ~D qubit~:P names each of them" count)))

(defun make-register (qubits &key seed order (encoding 'tensor-train))
  "A register of QUBITS qubits, all in the state |0>. SEED, an integer from 0 and below
2^8192, decides what SAMPLE-CIRCUIT and MEASURE-QUBITS draw. Without it the register has a
new one. ORDER, a list of all the qubits, is the order of the factors of the hyperlattice, 0, 1, 2
and so on without it. It changes how large the state is, and no probability. ENCODING is the name of
the encoding that HYPERLATTICES keeps the state in: TENSOR-TRAIN, or FLAT-BASIS for deep circuits on
up to about 25 qubits. It changes the time that things take, and nothing else."
  (%check-count qubits)
  (when seed
    (%check-seed seed))
  (when order
    (%check-order order qubits))
  (let ((space (make-projection-hyperlattice (make-list qubits :initial-element 2)
                                             :encoding encoding)))
    (make-instance 'register
                   :qubits qubits
                   :seed seed
                   :places (if (loop for qubit in order
                                      for place from 0
                                      always (= qubit place))
                                nil
                                (%places order))
                   :hyperlattice (make-projection-quantum-hyperlattice
                                  space
                                  (product-vector space (make-list qubits
                                                                   :initial-element '(1 0)))))))

(defun %register-in (register hyperlattice bound chance)
  "Give the new REGISTER the state of HYPERLATTICE, that samples gave with the sampling BOUND, wrong with the
CHANCE, and return it."
  (setf (slot-value register 'hyperlattice) hyperlattice
        (slot-value register 'sampling-bound) (cons bound chance))
  register)

(defun %take-state (register other seed)
  "Give the new REGISTER the qubits of the register OTHER, its present state and its bounds, and SEED, which can be
NIL, and return it."
  (dolist (name '(qubits hyperlattice places success-probability error-bound sampling-bound))
    (setf (slot-value register name) (slot-value other name)))
  (setf (slot-value register 'seed) seed)
  register)

(defun %copied-register (register)
  "A new register in the present state of REGISTER, with the seed 0."
  (make-instance 'register
                 :qubits (register-qubits register)
                 :hyperlattice (register-hyperlattice register)
                 :places (%register-places register)
                 :seed 0))

(defun %started-register (register)
  "A new register with every qubit in the state |0>, the order and the encoding of REGISTER, and the seed 0."
  (let ((new (%copied-register register))
        (space (register-hyperlattice register)))
    (setf (slot-value new 'hyperlattice)
          (make-projection-quantum-hyperlattice
           space
           (product-vector space (make-list (register-qubits register) :initial-element '(1 0)))))
    new))

;;; Outcomes, as a list of conses (PROBABILITY . HYPERLATTICE)

(defun %outcome (hyperlattice weight map)
  "The state of HYPERLATTICE after MAP, and the probability of this outcome, for its WEIGHT. The
state is NIL when the probability is 0."
  (multiple-value-bind (new trace)
      (handler-case (transform map hyperlattice)
        ;; MAP is on the factors of HYPERLATTICE, so only a state that goes to 0 is refused.
        (hyperlattice-error () (values nil 0)))
    (values new (exact-product weight trace))))

(defun %outcomes (hyperlattice maps)
  "The outcomes that can happen, for MAPS, a list of conses (WEIGHT . MAP)."
  (loop for (weight . map) in maps
        for (new probability) = (multiple-value-list (%outcome hyperlattice weight map))
        when new collect (cons probability new)))

(defun %mean (hyperlattice maps)
  "The mean of the outcomes of MAPS, and the sum of their probabilities. The mean is NIL when
that is 0."
  (let ((mean nil)
        (total 0))
    (loop for (probability . new) in (%outcomes hyperlattice maps)
          do (setf total (exact-sum total probability)
                   mean (if mean
                            (mix-states new mean (exact-quotient probability total))
                            new)))
    (values mean total)))

(defun %one-drawn (probabilities register)
  "The position of one of PROBABILITIES, drawn, and their sum, which is not 0."
  (let ((total (%sum probabilities)))
    (values (%draw (loop for probability in probabilities
                         collect (exact-quotient probability total))
                   (%generator register))
            total)))

(defun %drawn (hyperlattice maps register)
  "One of the outcomes of MAPS, drawn, and the sum of their probabilities. The outcome is NIL
when that is 0."
  (let ((outcomes (%outcomes hyperlattice maps)))
    (if outcomes
        (multiple-value-bind (position total) (%one-drawn (mapcar #'car outcomes) register)
          (values (cdr (nth position outcomes)) total))
        (values nil 0))))

;;; Outcomes that don't depend on the state, as conses (WEIGHT . MAP)

(defun %certain (maps)
  "The only one of MAPS, or NIL when there are more."
  (if (rest maps) nil (first maps)))

(defun %drawn-ahead (maps register)
  "One of MAPS, drawn, when each has the same probability in every state, as those of flips
have. Otherwise NIL. The weight makes the probability that of all MAPS."
  (let ((factors (loop for (nil . map) in maps collect (unitary-factor map))))
    (when (notany #'null factors)
      (multiple-value-bind (position total)
          (%one-drawn (loop for (weight) in maps
                            for factor in factors
                            collect (exact-product weight factor))
                      register)
        (cons (exact-quotient total (nth position factors)) (cdr (nth position maps)))))))

;;; Circuits

(defclass circuit-step ()
  ((operation :initarg :operation :reader step-operation
              :documentation "The operation, as the circuit has it.")
   (qubits :initarg :qubits :accessor step-qubits
           :documentation "The list of the qubits that it names, or that of the factors of a register
that hold them.")
   (maps :initarg :maps :accessor step-maps
         :documentation "The outcomes that are left, as a list of conses (WEIGHT . MAP), each on those
qubits only.")
   (error-bound :initarg :error-bound :reader step-error-bound
                :documentation "The GATE-ERROR-BOUND of a gate, and 0 for noise."))
  (:documentation "An operation of a circuit, checked."))

(defun %circuit-steps (circuit count)
  "The CIRCUIT-STEPs of CIRCUIT on COUNT qubits. Signals an OPERATION-ERROR when an operation is
malformed or not exact."
  (unless (%proper-list-p circuit)
    (%refuse circuit "a circuit is a list of operations"))
  (loop for operation in circuit
        collect (multiple-value-bind (found qubits) (%quantum-operation operation count)
                  (make-instance 'circuit-step
                                 :operation operation
                                 :qubits qubits
                                 :maps (quantum-operation-maps found)
                                 :error-bound (if (typep found 'gate)
                                                  (gate-error-bound found)
                                                  0)))))

(defun %register-steps (circuit register)
  "The CIRCUIT-STEPs of CIRCUIT on REGISTER, with factors in place of qubits."
  (let ((steps (%circuit-steps circuit (register-qubits register))))
    (when (%register-places register)
      (dolist (step steps)
        (setf (step-qubits step) (%factors-of register (step-qubits step)))))
    steps))

(defun %never-fails-p (step)
  "True when the only outcome left of STEP can happen in every state."
  (unitary-factor (cdr (first (step-maps step)))))

(defun %after-all (hyperlattice steps)
  "The state of HYPERLATTICE after STEPS, which have one outcome left each, and the probability of
all of them. The state is NIL when that is 0."
  (multiple-value-bind (new trace)
      (handler-case (transform-in-turn (loop for step in steps
                                             collect (cons (cdr (first (step-maps step)))
                                                           (step-qubits step)))
                                       hyperlattice)
        ;; The maps are on the factors of HYPERLATTICE, so only a state that goes to 0 is refused.
        (hyperlattice-error () (values nil 0)))
    (values new (reduce #'exact-product steps :key (lambda (step) (car (first (step-maps step))))
                                             :initial-value trace))))

(defun %impossible-step (hyperlattice steps)
  "The first of STEPS, which have one outcome left each, that takes the state of HYPERLATTICE to 0."
  (dolist (step steps)
    (setf hyperlattice (or (%after-all hyperlattice (list step))
                           (return step)))))

(defun %advance (register circuit settle choose)
  "Change the state of REGISTER by CIRCUIT. SETTLE takes the outcomes of an operation, conses
(WEIGHT . MAP), and returns the one to go on with when it needs no state for that, or NIL.
Otherwise CHOOSE takes the present hyperlattice and the outcomes, and returns the state to go on
with, or NIL when nothing can happen, and the sum of the probabilities. All settled operations
between two others are done in one call. Check every operation first, and set the state once."
  (let* ((count (register-qubits register))
         (steps (%register-steps circuit register))
         (hyperlattice (register-hyperlattice register))
         (success (register-success-probability register))
         (settled '())
         (safe t))
    (labels ((go-on (new probability impossible)
               (unless new
                 (%refuse (step-operation (funcall impossible))
                          "no outcome of it can happen in the state before it"))
               (setf hyperlattice new
                     success (exact-product success probability)))
             (catch-up ()
               (when settled
                 (let ((run (reverse settled)))
                   (multiple-value-bind (new probability) (%after-all hyperlattice run)
                     (go-on new probability (lambda () (%impossible-step hyperlattice run))))
                   (setf settled '()
                         safe t)))))
      (dolist (step steps)
        (let ((maps (step-maps step)))
          ;; Nothing is drawn for a run that has ended before.
          (when (and (rest maps) (not safe))
            (catch-up))
          (let ((one (funcall settle maps)))
            (cond (one
                   (setf (step-maps step) (list one)
                         safe (and safe (%never-fails-p step)))
                   (push step settled))
                  (t
                   (catch-up)
                   (multiple-value-bind (new probability)
                       (funcall choose hyperlattice (%placed-maps maps (step-qubits step) count))
                     (go-on new probability (lambda () step))))))))
      (catch-up))
    (setf (slot-value register 'hyperlattice) hyperlattice
          (slot-value register 'success-probability) success)
    (incf (slot-value register 'error-bound) (reduce #'+ steps :key #'step-error-bound))
    register))

(defmethod run-circuit ((register register) circuit)
  "Go on with the mean."
  (%advance register circuit #'%certain #'%mean))

(defmethod sample-circuit ((register register) circuit)
  "Go on with one outcome."
  (%advance register circuit
            (lambda (maps) (or (%certain maps) (%drawn-ahead maps register)))
            (lambda (hyperlattice maps) (%drawn hyperlattice maps register))))

(defmethod operation-outcomes ((register register) operation)
  "One state for each linear map."
  (let ((count (register-qubits register)))
    (multiple-value-bind (found qubits) (%quantum-operation operation count)
      (%outcomes (register-hyperlattice register)
                 (%placed-maps (quantum-operation-maps found)
                               (%factors-of register qubits)
                               count)))))

(defmethod apply-operation ((register register) operation)
  "A circuit of one operation."
  (run-circuit register (list operation)))

;;; Measurement

(defparameter *is-0* (%tabulated 2 2 (lambda (i j) (if (= 0 i j) 1 0)))
  "The projection onto |0>.")

(defparameter *found*
  (loop for matrix in (list *is-0* *is-1*)
        collect (make-linear-map 2 (list (list (cons 0 matrix)))))
  "What finding the bit 0, and the bit 1, does to a qubit.")

(defun %ascending-runs (qubits)
  "The list QUBITS as lists that follow one another, each in increasing order."
  (let ((runs '()))
    (dolist (qubit qubits (reverse (mapcar #'reverse runs)))
      (if (and runs (< (first (first runs)) qubit))
          (push qubit (first runs))
          (push (list qubit) runs)))))

(defun %measured (register hyperlattice factors)
  "The bits of the qubits in FACTORS, a list in increasing order, drawn in the state of HYPERLATTICE, with their
probability and the state that belongs to them."
  (let* ((probability 1)
         (found (draw-values hyperlattice factors 1
                             (lambda (number probabilities)
                               (declare (ignore number))
                               (let ((bit (%draw probabilities (%generator register))))
                                 (setf probability (exact-product probability
                                                                (nth bit probabilities)))
                                 (list (- 1 bit) bit)))))
         (bits (car (first found))))
    (values bits
            probability
            (values (transform-in-turn (loop for factor in factors
                                             for bit in bits
                                             collect (list (nth bit *found*) factor))
                                       hyperlattice)))))

(defun %check-measured (register qubits)
  "Signal an error unless QUBITS is a list of different qubits of REGISTER."
  (unless (%proper-list-p qubits)
    (%refuse qubits "the qubits to measure are a list"))
  (%check-qubits qubits qubits (register-qubits register)))

(defmethod measure-qubits ((register register) qubits)
  "Draw the bits of qubits in increasing order together, and set the state once."
  (%check-measured register qubits)
  (let* ((hyperlattice (register-hyperlattice register))
         (factors (%factors-of register qubits))
         ;; Without an order of its own, a register draws the bits in the order of QUBITS.
         (runs (cond ((null qubits) '())
                     ((%register-places register) (list (sort (copy-list factors) #'<)))
                     (t (%ascending-runs qubits))))
         (found '())
         (product 1))
    (dolist (run runs)
      (multiple-value-bind (bits probability new) (%measured register hyperlattice run)
        (push bits found)
        (setf product (exact-product product probability)
              hyperlattice new)))
    (setf (slot-value register 'hyperlattice) hyperlattice)
    (values (funcall (%in-order-of factors (reduce #'append runs :from-end t))
                     (reduce #'append (reverse found) :from-end t))
            product)))

(defun %bit-vector (bits)
  "The list BITS as a simple bit vector."
  (make-array (length bits) :element-type 'bit :initial-contents bits))

(defun %in-order-of (factors drawn)
  "A function that takes a list of bits, one for each of the list DRAWN, to the bit vector in the
order of the list FACTORS, which holds the same numbers."
  (let ((places (make-hash-table)))
    (loop for factor in drawn
          for place from 0
          do (setf (gethash factor places) place))
    (lambda (bits)
      (let ((all (%bit-vector bits)))
        (%bit-vector (loop for factor in factors collect (sbit all (gethash factor places))))))))

(defun %samples (register hyperlattice qubits number)
  "What NUMBER measurements of the list QUBITS of REGISTER find in the state of HYPERLATTICE, as
SAMPLE-QUBITS returns it."
  (cond ((zerop number) '())
        ((null qubits) (list (cons (%bit-vector '()) number)))
        (t (let* ((factors (%factors-of register qubits))
                  (sorted (sort (copy-list factors) #'<))
                  (in-order (%in-order-of factors sorted)))
             (loop for (bits . count) in (draw-values hyperlattice
                                                      sorted
                                                      number
                                                      (lambda (number probabilities)
                                                        (%shares number probabilities
                                                                 (%generator register))))
                   collect (cons (funcall in-order bits) count))))))

(defmethod sample-qubits ((register register) qubits number)
  "Measurements that find the same share the work."
  (%check-measured register qubits)
  (unless (typep number '(integer 0))
    (%refuse number "a number of measurements is an integer from 0"))
  (%samples register (register-hyperlattice register) qubits number))
