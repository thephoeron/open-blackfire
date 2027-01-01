;;;; src/quantum-register.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A quantum register of qubits. It holds a projection hyperlattice with a state, on one
;;;; factor of dimension 2 for each qubit, and is none itself: a gate gives a new
;;;; hyperlattice, with the new state in its encoding, and leaves the old one as it
;;;; was, while the quantum register stays the same object. Events, probabilities and the
;;;; hyperjoin are those of HYPERLATTICES.
;;;;
;;;; An operation with several outcomes takes the state to a set of states, each with a
;;;; probability. OPERATION-OUTCOMES returns the set, RUN-QUANTUM-CIRCUIT goes on with the mean of
;;;; it, and SAMPLE-QUANTUM-CIRCUIT with one member, drawn.

(in-package #:blackfire/quantum-register)

(defgeneric quantum-register-qubits (quantum-register)
  (:documentation "The number of qubits of QUANTUM-REGISTER."))

(defgeneric quantum-register-hyperlattice (quantum-register)
  (:documentation "The structure of HYPERLATTICES that holds the events and the present state of
QUANTUM-REGISTER: a PROJECTION-QUANTUM-HYPERLATTICE, or a ROOT-TWO-QUANTUM-HYPERLATTICE after a gate
such as T. Both are quantum hyperlattices with the same events. No later operation changes it."))

(defgeneric quantum-register-order (quantum-register)
  (:documentation "A fresh list of the qubits of QUANTUM-REGISTER, in the order of the factors of
its hyperlattice. It is 0, 1, 2 and so on unless MAKE-QUANTUM-REGISTER was given another."))

(defgeneric quantum-register-seed (quantum-register)
  (:documentation "The integer that the chances of QUANTUM-REGISTER come from. A quantum register
that is made with it, and does the same, has the same outcomes."))

(defgeneric quantum-register-success-probability (quantum-register)
  (:documentation "The probability that a run gets as far as QUANTUM-REGISTER has. It is 1 until an
operation such as :LOSE, whose outcomes add up to less than 1, and the state is that of the
runs that got here."))

(defgeneric quantum-register-error-bound (quantum-register)
  (:documentation "The most that the probability of anything that a run finds can be off, because its
gates stand for others: the sum of the GATE-ERROR-BOUNDs of all gates so far. It is 0 when every gate
was exact. It is about a whole run, with all that was drawn or measured on the way. A probability P(E)
in a state that belongs to a result with the probability P can be off by twice the bound over P."))

(defgeneric quantum-register-sampling-bound (quantum-register)
  (:documentation "The most that the trace distance between the state that QUANTUM-REGISTER began with and the true one
can be, because it was found from a finite number of samples, and as the second value the chance that this is
wrong. Noise that was found from samples adds its own part to both, each time that it is done, and its chance once. Both are 0
for a quantum register that MAKE-QUANTUM-REGISTER made and that had no such noise. No probability is off by more, before and
after any operation, for whole runs, and 1 says nothing. A probability in a state that belongs to a result with the probability P
can be off by twice the bound over P. It stands apart from QUANTUM-REGISTER-ERROR-BOUND, which is never wrong. What a
run finds is off by the sum of the two at most."))

(defgeneric apply-operation (quantum-register operation)
  (:documentation "Change the state of QUANTUM-REGISTER by OPERATION, and return QUANTUM-REGISTER.
When OPERATION has several outcomes, the new state is their mean. Signals an OPERATION-ERROR, and
changes nothing, when OPERATION is malformed or not exact."))

(defgeneric run-quantum-circuit (quantum-register quantum-circuit)
  (:documentation "Change the state of QUANTUM-REGISTER by each operation of the list
QUANTUM-CIRCUIT, from the first to the last, and return QUANTUM-REGISTER. When an operation has
several outcomes, the state goes to their mean, as when nobody knows which one it was. All are
checked before the first is applied, so an OPERATION-ERROR leaves QUANTUM-REGISTER as it was."))

(defgeneric sample-quantum-circuit (quantum-register quantum-circuit)
  (:documentation "Change the state of QUANTUM-REGISTER by each operation of the list
QUANTUM-CIRCUIT, as RUN-QUANTUM-CIRCUIT does, but draw one outcome of each operation that has
several. Return QUANTUM-REGISTER. An OPERATION-ERROR leaves its state as it was."))

(defgeneric operation-outcomes (quantum-register operation)
  (:documentation "What OPERATION can do to QUANTUM-REGISTER, which stays as it is: a fresh list of
conses (PROBABILITY . HYPERLATTICE), one for each outcome that can happen, with the state
after it. The probabilities add up to 1, or to less for an operation such as :LOSE."))

(defgeneric measure-qubits (quantum-register qubits)
  (:documentation "Measure the qubits in the list QUBITS, along z. Return their bits, as a bit
vector in the order of QUBITS, and the probability that these had. The state of QUANTUM-REGISTER
becomes the one that belongs to them."))

(defgeneric sample-qubits (quantum-register qubits number)
  (:documentation "What NUMBER measurements of the qubits in the list QUBITS find, along z, each of
them in the present state of QUANTUM-REGISTER: a fresh list of conses (BITS . COUNT), with the bits
that came out, as a bit vector in the order of QUBITS, and how many times they did. The state of
QUANTUM-REGISTER stays as it is, so this is what as many runs of one quantum circuit without drawn
noise find, for the work of one."))

(defclass quantum-register ()
  ((qubits :initarg :qubits :reader quantum-register-qubits
           :documentation "The number of qubits.")
   (hyperlattice :initarg :hyperlattice :reader quantum-register-hyperlattice
                 :documentation "The projection hyperlattice with the present state.")
   (places :initarg :places :reader %quantum-register-places
           :documentation "The vector of the number of the factor that holds each qubit, or NIL when that
is the number of the qubit.")
   (success-probability :initform 1 :reader quantum-register-success-probability
                        :documentation "The probability that a run gets this far.")
   (error-bound :initform 0 :reader quantum-register-error-bound
                :documentation "The sum of the bounds on the errors of the gates so far.")
   (sampling-bound :initform '(0 . 0)
                   :documentation "The cons of the bound on the error of a state that samples gave, and of the
chance that it is wrong.")
   (sources :initform '()
            :documentation "The %OPERATION-SOURCES of the operations so far, each once.")
   (seed :initarg :seed
         :documentation "The integer that seeds the generator, or NIL before anyone needs it.")
   (generator :initform nil
              :documentation "The generator, or NIL before the first draw."))
  (:documentation "A quantum register of qubits, numbered from 0. Make instances with
MAKE-QUANTUM-REGISTER."))

(defmethod print-object ((quantum-register quantum-register) stream)
  "Print the number of qubits."
  (print-unreadable-object (quantum-register stream :type t :identity t)
    (format stream "of ~D qubit~:P" (quantum-register-qubits quantum-register))))

(defmethod quantum-register-seed ((quantum-register quantum-register))
  "The seed that was given, or a new one that is kept from now on."
  (with-slots (seed) quantum-register
    (or seed (setf seed (%fresh-seed)))))

(defmethod quantum-register-sampling-bound ((quantum-register quantum-register))
  "The bound, rounded up to a millionth when it is no whole number of them, and the sum of the chances."
  (with-slots (sampling-bound sources) quantum-register
    (values (min 1 (/ (ceiling (* 1000000 (car sampling-bound))) 1000000))
            (min 1 (reduce #'+ sources :key #'car :initial-value (cdr sampling-bound))))))

(defgeneric %operation-sampling-bound (operation)
  (:documentation "The most that OPERATION, a quantum operation that was found from samples, changes the probability of anything that a
run finds, because the samples were finite. It is 0 for all others.")
  (:method (operation)
    "No samples, no such error."
    (declare (ignore operation))
    0))

(defgeneric %operation-sources (operation)
  (:documentation "A list of one cons (CHANCE) for each set of samples that OPERATION was found from: the chance that what it says about its error is
wrong. The same cons stands for the same samples, so that a chance counts once however often they are used.")
  (:method (operation)
    "No samples."
    (declare (ignore operation))
    '()))

(defun %bound-after (bound more)
  "What BOUND, on the trace distance from the true state, is after an operation whose %OPERATION-SAMPLING-BOUND is MORE. The operation makes no distance
larger. What it does in place of the true one differs by MORE on a state, and by up to MORE (1 + 2 BOUND) on what is that far from one, as it is when
the samples fit no noise. It is rounded up to 18 decimal digits, so that long programs keep short numbers."
  (if (zerop more)
      bound
      (/ (ceiling (* (expt 10 18) (+ bound (* more (+ 1 (* 2 bound)))))) (expt 10 18))))

(defmethod quantum-register-order ((quantum-register quantum-register))
  "Sort the qubits by their factors."
  (let ((places (%quantum-register-places quantum-register))
        (order (loop for qubit below (quantum-register-qubits quantum-register) collect qubit)))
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

(defun %factors-of (quantum-register qubits)
  "The list of the factors that hold the list QUBITS."
  (let ((places (%quantum-register-places quantum-register)))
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

(defun make-quantum-register (qubits &key seed order (encoding 'tensor-train))
  "A quantum register of QUBITS qubits, all in the state |0>. SEED, an integer from 0 and below
2^8192, decides what SAMPLE-QUANTUM-CIRCUIT and MEASURE-QUBITS draw. Without it the quantum register
has a new one. ORDER, a list of all the qubits, is the order of the factors of the hyperlattice, 0,
1, 2 and so on without it. It changes how large the state is, and no probability. ENCODING is the
name of the encoding that HYPERLATTICES keeps the state in: TENSOR-TRAIN, or FLAT-BASIS for deep
quantum circuits on up to about 25 qubits. It changes the time that things take, and nothing else."
  (%check-count qubits)
  (when seed
    (%check-seed seed))
  (when order
    (%check-order order qubits))
  (let ((space (make-projection-hyperlattice (make-list qubits :initial-element 2)
                                             :encoding encoding)))
    (make-instance 'quantum-register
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

(defun %quantum-register-in (quantum-register hyperlattice bound chance)
  "Give the new QUANTUM-REGISTER the state of HYPERLATTICE, that samples gave with the sampling
BOUND, wrong with the CHANCE, and return it."
  (setf (slot-value quantum-register 'hyperlattice) hyperlattice
        (slot-value quantum-register 'sampling-bound) (cons bound chance))
  quantum-register)

(defun %take-state (quantum-register other seed)
  "Give the new QUANTUM-REGISTER the qubits of the quantum register OTHER, its present state and its
bounds, and SEED, which can be NIL, and return it."
  (dolist (name '(qubits hyperlattice places success-probability error-bound sampling-bound sources))
    (setf (slot-value quantum-register name) (slot-value other name)))
  (setf (slot-value quantum-register 'seed) seed)
  quantum-register)

(defun %copied-quantum-register (quantum-register)
  "A new quantum register in the present state of QUANTUM-REGISTER, with the seed 0."
  (make-instance 'quantum-register
                 :qubits (quantum-register-qubits quantum-register)
                 :hyperlattice (quantum-register-hyperlattice quantum-register)
                 :places (%quantum-register-places quantum-register)
                 :seed 0))

(defun %started-quantum-register (quantum-register)
  "A new quantum register with every qubit in the state |0>, the order and the encoding of
QUANTUM-REGISTER, and the seed 0."
  (let ((new (%copied-quantum-register quantum-register))
        (space (quantum-register-hyperlattice quantum-register)))
    (setf (slot-value new 'hyperlattice)
          (make-projection-quantum-hyperlattice
           space
           (product-vector space (make-list (quantum-register-qubits quantum-register) :initial-element '(1 0)))))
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

(defun %one-drawn (probabilities quantum-register)
  "The position of one of PROBABILITIES, drawn, and their sum, which is not 0."
  (let ((total (%sum probabilities)))
    (values (%draw (loop for probability in probabilities
                         collect (exact-quotient probability total))
                   (%generator quantum-register))
            total)))

(defun %drawn (hyperlattice maps quantum-register)
  "One of the outcomes of MAPS, drawn, and the sum of their probabilities. The outcome is NIL
when that is 0."
  (let ((outcomes (%outcomes hyperlattice maps)))
    (if outcomes
        (multiple-value-bind (position total) (%one-drawn (mapcar #'car outcomes) quantum-register)
          (values (cdr (nth position outcomes)) total))
        (values nil 0))))

;;; Outcomes that don't depend on the state, as conses (WEIGHT . MAP)

(defun %certain (maps)
  "The only one of MAPS, or NIL when there are more."
  (if (rest maps) nil (first maps)))

(defun %drawn-ahead (maps quantum-register)
  "One of MAPS, drawn, when each has the same probability in every state, as those of flips
have. Otherwise NIL. The weight makes the probability that of all MAPS."
  (let ((factors (loop for (nil . map) in maps collect (unitary-factor map))))
    (when (notany #'null factors)
      (multiple-value-bind (position total)
          (%one-drawn (loop for (weight) in maps
                            for factor in factors
                            collect (exact-product weight factor))
                      quantum-register)
        (cons (exact-quotient total (nth position factors)) (cdr (nth position maps)))))))

;;; Quantum circuits

(defclass quantum-circuit-step ()
  ((operation :initarg :operation :reader step-operation
              :documentation "The operation, as the quantum circuit has it.")
   (qubits :initarg :qubits :accessor step-qubits
           :documentation "The list of the qubits that it names, or that of the factors of a quantum
register that hold them.")
   (maps :initarg :maps :accessor step-maps
         :documentation "The outcomes that are left, as a list of conses (WEIGHT . MAP), each on those
qubits only.")
   (error-bound :initarg :error-bound :reader step-error-bound
                :documentation "The GATE-ERROR-BOUND of a gate, and 0 for noise.")
   (found :initarg :found :reader %step-found
          :documentation "The QUANTUM-OPERATION, which can come from samples."))
  (:documentation "An operation of a quantum circuit, checked."))

(defun %quantum-circuit-steps (quantum-circuit count)
  "The QUANTUM-CIRCUIT-STEPs of QUANTUM-CIRCUIT on COUNT qubits. Signals an OPERATION-ERROR when an
operation is malformed or not exact."
  (unless (%proper-list-p quantum-circuit)
    (%refuse quantum-circuit "a quantum circuit is a list of operations"))
  (loop for operation in quantum-circuit
        collect (multiple-value-bind (found qubits) (%quantum-operation operation count)
                  (make-instance 'quantum-circuit-step
                                 :operation operation
                                 :qubits qubits
                                 :maps (quantum-operation-maps found)
                                 :error-bound (if (typep found 'gate)
                                                  (gate-error-bound found)
                                                  0)
                                 :found found))))

(defun %quantum-register-steps (quantum-circuit quantum-register)
  "The QUANTUM-CIRCUIT-STEPs of QUANTUM-CIRCUIT on QUANTUM-REGISTER, with factors in place of
qubits."
  (let ((steps (%quantum-circuit-steps quantum-circuit (quantum-register-qubits quantum-register))))
    (when (%quantum-register-places quantum-register)
      (dolist (step steps)
        (setf (step-qubits step) (%factors-of quantum-register (step-qubits step)))))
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

(defun %advance (quantum-register quantum-circuit settle choose)
  "Change the state of QUANTUM-REGISTER by QUANTUM-CIRCUIT. SETTLE takes the outcomes of an
operation, conses (WEIGHT . MAP), and returns the one to go on with when it needs no state for that,
or NIL. Otherwise CHOOSE takes the present hyperlattice and the outcomes, and returns the state to
go on with, or NIL when nothing can happen, and the sum of the probabilities. All settled operations
between two others are done in one call. Check every operation first, and set the state once."
  (let* ((count (quantum-register-qubits quantum-register))
         (steps (%quantum-register-steps quantum-circuit quantum-register))
         (hyperlattice (quantum-register-hyperlattice quantum-register))
         (success (quantum-register-success-probability quantum-register))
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
    (setf (slot-value quantum-register 'hyperlattice) hyperlattice
          (slot-value quantum-register 'success-probability) success)
    (incf (slot-value quantum-register 'error-bound) (reduce #'+ steps :key #'step-error-bound))
    (with-slots (sampling-bound sources) quantum-register
      (dolist (step steps)
        (let ((found (%step-found step)))
          (setf sampling-bound (cons (%bound-after (car sampling-bound) (%operation-sampling-bound found))
                                     (cdr sampling-bound)))
          (dolist (source (%operation-sources found))
            (pushnew source sources :test #'eq)))))
    quantum-register))

(defmethod run-quantum-circuit ((quantum-register quantum-register) quantum-circuit)
  "Go on with the mean."
  (%advance quantum-register quantum-circuit #'%certain #'%mean))

(defmethod sample-quantum-circuit ((quantum-register quantum-register) quantum-circuit)
  "Go on with one outcome."
  (%advance quantum-register quantum-circuit
            (lambda (maps) (or (%certain maps) (%drawn-ahead maps quantum-register)))
            (lambda (hyperlattice maps) (%drawn hyperlattice maps quantum-register))))

(defmethod operation-outcomes ((quantum-register quantum-register) operation)
  "One state for each linear map."
  (let ((count (quantum-register-qubits quantum-register)))
    (multiple-value-bind (found qubits) (%quantum-operation operation count)
      (%outcomes (quantum-register-hyperlattice quantum-register)
                 (%placed-maps (quantum-operation-maps found)
                               (%factors-of quantum-register qubits)
                               count)))))

(defmethod apply-operation ((quantum-register quantum-register) operation)
  "A quantum circuit of one operation."
  (run-quantum-circuit quantum-register (list operation)))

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

(defun %measured (quantum-register hyperlattice factors)
  "The bits of the qubits in FACTORS, a list in increasing order, drawn in the state of HYPERLATTICE, with their
probability and the state that belongs to them."
  (let* ((probability 1)
         (found (draw-values hyperlattice factors 1
                             (lambda (number probabilities)
                               (declare (ignore number))
                               (let ((bit (%draw probabilities (%generator quantum-register))))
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

(defun %check-measured (quantum-register qubits)
  "Signal an error unless QUBITS is a list of different qubits of QUANTUM-REGISTER."
  (unless (%proper-list-p qubits)
    (%refuse qubits "the qubits to measure are a list"))
  (%check-qubits qubits qubits (quantum-register-qubits quantum-register)))

(defmethod measure-qubits ((quantum-register quantum-register) qubits)
  "Draw the bits of qubits in increasing order together, and set the state once."
  (%check-measured quantum-register qubits)
  (let* ((hyperlattice (quantum-register-hyperlattice quantum-register))
         (factors (%factors-of quantum-register qubits))
         ;; Without an order of its own, a quantum register draws the bits in the order of QUBITS.
         (runs (cond ((null qubits) '())
                     ((%quantum-register-places quantum-register) (list (sort (copy-list factors) #'<)))
                     (t (%ascending-runs qubits))))
         (found '())
         (product 1))
    (dolist (run runs)
      (multiple-value-bind (bits probability new) (%measured quantum-register hyperlattice run)
        (push bits found)
        (setf product (exact-product product probability)
              hyperlattice new)))
    (setf (slot-value quantum-register 'hyperlattice) hyperlattice)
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

(defun %samples (quantum-register hyperlattice qubits number)
  "What NUMBER measurements of the list QUBITS of QUANTUM-REGISTER find in the state of
HYPERLATTICE, as SAMPLE-QUBITS returns it."
  (cond ((zerop number) '())
        ((null qubits) (list (cons (%bit-vector '()) number)))
        (t (let* ((factors (%factors-of quantum-register qubits))
                  (sorted (sort (copy-list factors) #'<))
                  (in-order (%in-order-of factors sorted)))
             (loop for (bits . count) in (draw-values hyperlattice
                                                      sorted
                                                      number
                                                      (lambda (number probabilities)
                                                        (%shares number probabilities
                                                                 (%generator quantum-register))))
                   collect (cons (funcall in-order bits) count))))))

(defmethod sample-qubits ((quantum-register quantum-register) qubits number)
  "Measurements that find the same share the work."
  (%check-measured quantum-register qubits)
  (unless (typep number '(integer 0))
    (%refuse number "a number of measurements is an integer from 0"))
  (%samples quantum-register (quantum-register-hyperlattice quantum-register) qubits number))
