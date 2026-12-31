;;;; src/runs.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Many noisy runs of one quantum circuit. Most of them have no error for a long way, and those
;;;; are in the same state, so they go on together as a group. A run leaves its group when it has
;;;; another outcome.
;;;;
;;;; Often a group needs no state to find out who leaves. The probabilities of a flip are the
;;;; same in every state. Those of damping are not, but none is above the rate, so a draw against
;;;; the rate comes first, and only for the few runs that pass it does the state decide. The
;;;; outcomes of the others are gates or, like gates, maps that go into one call with their
;;;; neighbours.

(in-package #:blackfire/quantum-register)

(defclass choice ()
  ((usual :initarg :usual :reader choice-usual
          :documentation "The outcome of the runs that stay, a cons (WEIGHT . MAP), or NIL when only
the state tells how likely each outcome is.")
   (others :initarg :others :reader choice-others
           :documentation "The other outcomes, or all of them when there is no usual one.")
   (bounds :initarg :bounds :reader choice-bounds
           :documentation "The list of a bound on the probability of each of the others.")
   (lost :initarg :lost :reader choice-lost
         :documentation "The probability, in every state, that the run ends here.")
   (known-p :initarg :known-p :reader choice-known-p
            :documentation "True when each bound is the probability, in every state."))
  (:documentation "What the runs in one state can do at an operation."))

(defun %size-bound (number)
  "An exact number that the absolute value of NUMBER is not above, and that it is for a real or an
imaginary number."
  (let ((p (exact-rational-part number))
        (q (exact-root-part number)))
    (flet ((size (x) (exact-product (exact-sign x) x)))
      (exact-sum (size (make-root-two-number (realpart p) (realpart q)))
                 (size (make-root-two-number (imagpart p) (imagpart q)))))))

(defun %probability-bound (weight matrix)
  "A bound on WEIGHT times the squared length of MATRIX times a unit vector: the largest sum of a
row times the largest sum of a column, in absolute values."
  (let ((size (array-dimension matrix 0)))
    (flet ((largest-sum (function)
             (%largest (loop for i below size
                             collect (%sum (loop for j below size
                                                 collect (%size-bound (funcall function i j))))))))
      (exact-product weight
                     (exact-product (largest-sum (lambda (i j) (aref matrix i j)))
                                    (largest-sum (lambda (i j) (aref matrix j i))))))))

(defun %certain-sum-p (outcomes)
  "True when the probabilities of OUTCOMES, conses (WEIGHT . MATRIX), add up to 1 in every state."
  (let ((squares (%weighted-squares outcomes)))
    (%same-matrix-p squares (%unit-matrix (array-dimension squares 0)))))

(defun %without (position list)
  "LIST without the element at POSITION."
  (append (subseq list 0 position) (nthcdr (1+ position) list)))

(defun %choice-of (step)
  "The CHOICE at STEP."
  (let* ((maps (step-maps step))
         (weights (mapcar #'car maps))
         (factors (loop for (nil . map) in maps collect (unitary-factor map)))
         (known-p (notany #'null factors))
         (matrices (if known-p
                       '()
                       (loop for (nil . map) in maps
                             collect (%terms-matrix (linear-map-terms map)
                                                    (length (step-qubits step))))))
         (bounds (if known-p
                     (mapcar #'exact-product weights factors)
                     (mapcar #'%probability-bound weights matrices)))
         (usual (position (%largest bounds) bounds :test #'exact-equal-p))
         (others (%without usual bounds)))
    (if (or known-p
            (and (not (exact-less-p 1 (%sum others)))
                 (%certain-sum-p (mapcar #'cons weights matrices))))
        (make-instance 'choice
                       :usual (nth usual maps) :others (%without usual maps) :bounds others
                       :lost (if known-p (exact-difference 1 (%sum bounds)) 0)
                       :known-p known-p)
        (make-instance 'choice :usual nil :others maps :bounds '() :lost 0 :known-p nil))))

(defun %numbers-that-leave (number choice generator)
  "For each of the others of CHOICE how many of NUMBER runs come up for it, as a list, and how many
end."
  (let* ((parts (append (choice-bounds choice) (list (choice-lost choice))))
         (all (%sum parts))
         (leaving (%draws-below number all generator))
         (numbers (if (zerop leaving)
                      (mapcar (constantly 0) parts)
                      (%shares leaving
                               (loop for part in parts collect (exact-quotient part all))
                               generator))))
    (values (butlast numbers) (first (last numbers)))))

(defun %group-runs (hyperlattice steps number generator function)
  "Take NUMBER runs through STEPS, conses (CHOICE . FACTORS), from the state of HYPERLATTICE. Call
FUNCTION with each last state and the number of runs that end in it."
  ;; A group is a state, the maps that it has not been through yet, the last one first, the steps
  ;; after those, and a number of runs. Runs that leave a group go to their end before it goes on,
  ;; so there are only as many states at a time as one run has errors, but for a few.
  (let ((groups (list (list hyperlattice '() steps number))))
    (loop
      while groups
      do (destructuring-bind (state waiting steps number) (pop groups)
           (labels ((present ()
                      (when waiting
                        (setf state (values (transform-in-turn (reverse waiting) state))
                              waiting '()))
                      state)
                    (after (map factors)
                      "The present state after MAP on FACTORS, and the trace. The state is NIL when
that is 0."
                      (handler-case (transform-in-turn (list (cons map factors)) (present))
                        ;; FACTORS are those of the state, so only one that goes to 0 is refused.
                        (hyperlattice-error () (values nil 0))))
                    (usual-case (choice factors)
                      "The groups that leave."
                      (multiple-value-bind (numbers lost)
                          (%numbers-that-leave number choice generator)
                        (decf number lost)
                        (prog1 (loop for (weight . map) in (choice-others choice)
                                     for bound in (choice-bounds choice)
                                     for up in numbers
                                     unless (zerop up)
                                       append (multiple-value-bind (new trace) (after map factors)
                                                (let ((leaving
                                                        (if (choice-known-p choice)
                                                            up
                                                            (%draws-below up
                                                                          (exact-quotient
                                                                           (exact-product weight trace)
                                                                           bound)
                                                                          generator))))
                                                  (decf number leaving)
                                                  (unless (zerop leaving)
                                                    (list (cons new leaving))))))
                          (push (cons (cdr (choice-usual choice)) factors) waiting))))
                    (open-case (choice factors)
                      "All groups that go on."
                      (let* ((outcomes (loop for (weight . map) in (choice-others choice)
                                             collect (multiple-value-bind (new trace)
                                                         (after map factors)
                                                       (cons new (exact-product weight trace)))))
                             (chances (mapcar #'cdr outcomes))
                             (numbers (%shares number
                                               (append chances (list (exact-difference 1 (%sum chances))))
                                               generator)))
                        (setf number 0)
                        (loop for (new) in outcomes
                              for leaving in numbers
                              unless (zerop leaving) collect (cons new leaving)))))
             (loop for ((choice . factors) . later) on steps
                   until (zerop number)
                   do (let ((leaving (if (choice-usual choice)
                                         (usual-case choice factors)
                                         (open-case choice factors))))
                        (when leaving
                          (unless (zerop number)
                            (push (list state waiting later number) groups)
                            (setf number 0))
                          (loop for (new . number) in leaving
                                do (push (list new '() later number) groups)))))
             (unless (zerop number)
               (funcall function (present) number)))))))

(defgeneric sample-runs (quantum-register quantum-circuit qubits number)
  (:documentation "What NUMBER runs of the list QUANTUM-CIRCUIT find, each from the present state of
QUANTUM-REGISTER and with outcomes of its own for each operation that has several, when the qubits
in the list QUBITS are measured at the end, along z: a fresh list of conses (BITS . COUNT), with the
bits that came out, as a bit vector in the order of QUBITS, and how many runs found them. The counts
add up to NUMBER, or to less when an operation such as :LOSE ended some runs. The state of
QUANTUM-REGISTER stays as it is. Runs in one state share the work."))

(defmethod sample-runs ((quantum-register quantum-register) quantum-circuit qubits number)
  "Measure each group at its end."
  (%check-measured quantum-register qubits)
  (unless (typep number '(integer 0))
    (%refuse number "a number of runs is an integer from 0"))
  (let ((counts (make-hash-table :test 'equal))
        (steps (loop for step in (%quantum-register-steps quantum-circuit quantum-register)
                     collect (cons (%choice-of step) (step-qubits step)))))
    (unless (zerop number)
      (%group-runs (quantum-register-hyperlattice quantum-register) steps number (%generator quantum-register)
                   (lambda (hyperlattice number)
                     (loop for (bits . count) in (%samples quantum-register hyperlattice qubits number)
                           do (incf (gethash bits counts 0) count)))))
    (sort (loop for bits being the hash-keys of counts using (hash-value count)
                collect (cons bits count))
          (lambda (first second)
            (let ((place (mismatch first second)))
              (and place (< (sbit first place) (sbit second place)))))
          :key #'car)))
