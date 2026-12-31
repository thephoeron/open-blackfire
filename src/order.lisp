;;;; src/order.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; An order of the qubits for a quantum circuit. The state of a quantum register is a tensor
;;;; train, and only an operation that reaches across a cut makes the cut larger, by no more than
;;;; the terms that its linear map has. So the product of the terms of all the operations across a
;;;; cut bounds the cut, as does the number of basis states on either side of it. The order here is
;;;; searched for by that bound alone, before any operation is done.

(in-package #:blackfire/quantum-register)

(defclass link ()
  ((qubits :initarg :qubits :reader link-qubits
           :documentation "The list of the qubits that the operations share.")
   (weight :initarg :weight :accessor link-weight
           :documentation "The binary logarithm of the most that they multiply a cut by, rounded up."))
  (:documentation "Operations on the same two qubits or more, with none in between that reaches from
one of them to another qubit. They are as good as one operation."))

(defun %step-weight (step)
  "The binary logarithm of the most terms that a map of STEP has, rounded up."
  (loop for (nil . map) in (step-maps step)
        maximize (integer-length (1- (length (linear-map-terms map))))))

(defun %links (steps count)
  "The LINKs of STEPS, a list of QUANTUM-CIRCUIT-STEPs on COUNT qubits."
  (let ((last (make-array count :initial-element nil))
        (links '()))
    (dolist (step steps links)
      (let ((qubits (step-qubits step))
            (weight (%step-weight step)))
        (when (rest qubits)
          (let ((link (svref last (first qubits))))
            (if (and link (every (lambda (qubit) (eq link (svref last qubit))) qubits))
                ;; An operator on K qubits has at most 4 to the K/2 terms across a cut.
                (setf (link-weight link) (min (+ weight (link-weight link))
                                              (* 2 (floor (length (link-qubits link)) 2))))
                (let ((new (make-instance 'link :qubits qubits :weight weight)))
                  (push new links)
                  (dolist (qubit qubits)
                    (setf (svref last qubit) new))))))))))

(defun %cut-bounds (order links)
  "A list of the bounds that LINKS give for the cuts of a train in ORDER, from the left."
  (let* ((count (length order))
         (places (%places order))
         (changes (make-array count :initial-element 0)))
    (dolist (link links)
      (let ((at (loop for qubit in (link-qubits link) collect (svref places qubit))))
        (incf (svref changes (reduce #'min at)) (link-weight link))
        (decf (svref changes (reduce #'max at)) (link-weight link))))
    (loop for place from 0 below (1- count)
          for across = (svref changes place) then (+ across (svref changes place))
          collect (expt 2 (min across (1+ place) (- count 1 place))))))

(defun %best-place (qubit others links)
  "The number of the list OTHERS to put before QUBIT, for the least sum of the bounds of the cuts, and
that sum."
  ;; A cut to the left of QUBIT is that of an order with QUBIT at the end, and a cut to the right
  ;; is that of one with QUBIT at the start.
  (loop with to-the-left = (%cut-bounds (append others (list qubit)) links)
        with to-the-right = (%cut-bounds (cons qubit others) links)
        with best = 0
        with least = (reduce #'+ to-the-right)
        with sum = least
        for left in to-the-left
        for right in to-the-right
        for place from 1
        do (incf sum (- left right))
           (when (< sum least)
             (setf best place
                   least sum))
        finally (return (values best least))))

(defun %neighbours (links count)
  "A vector with a list of conses (QUBIT . WEIGHT) for each of COUNT qubits: the qubits that it
shares LINKS with."
  (let ((neighbours (make-array count :initial-element '())))
    (dolist (link links neighbours)
      (dolist (a (link-qubits link))
        (dolist (b (link-qubits link))
          (unless (= a b)
            (let ((known (assoc b (svref neighbours a))))
              (if known
                  (incf (cdr known) (link-weight link))
                  (push (cons b (link-weight link)) (svref neighbours a))))))))))

(defun %order-from (start neighbours)
  "An order that begins with START, and goes on with the qubit that leaves the least weight across
the cut, by the vector NEIGHBOURS."
  (let* ((count (length neighbours))
         (left (loop for qubit below count collect qubit))
         ;; What taking each qubit adds to the weight across the cut.
         (changes (map 'simple-vector (lambda (shared) (reduce #'+ shared :key #'cdr)) neighbours)))
    (loop for qubit = start
            then (let ((best (first left)))
                   (dolist (other (rest left) best)
                     (when (< (svref changes other) (svref changes best))
                       (setf best other))))
          collect qubit
          do (setf left (delete qubit left))
             (loop for (other . weight) in (svref neighbours qubit)
                   do (decf (svref changes other) (* 2 weight)))
          while left)))

(defun %with-moved-qubits (order links)
  "ORDER with one qubit after another moved to the best place for it, until none has a better one."
  (loop with cost = (reduce #'+ (%cut-bounds order links))
        do (let ((before cost))
             (dolist (qubit (copy-list order))
               (let ((others (remove qubit order)))
                 (multiple-value-bind (place new) (%best-place qubit others links)
                   (when (< new cost)
                     (setf cost new
                           order (append (subseq others 0 place)
                                         (list qubit)
                                         (nthcdr place others)))))))
             (when (= cost before)
               (return (values order cost))))))

(defun %first-qubits (neighbours)
  "The qubits to start an order with, those that share the least first, by the vector NEIGHBOURS.
There are fewer than all of them when an order from each would take long."
  (let* ((count (length neighbours))
         (qubits (loop for qubit below count collect qubit))
         (sorted (stable-sort qubits #'<
                              :key (lambda (qubit)
                                     (reduce #'+ (svref neighbours qubit) :key #'cdr)))))
    (subseq sorted 0 (min count (max 1 (floor (expt 10 8) (* count count)))))))

(defun %found-order (links count enough)
  "The best order that was found for COUNT qubits that share LINKS, and the sum of the bounds of its
cuts. The search ends when that is ENOUGH or less."
  (let* ((neighbours (%neighbours links count))
         (orders (loop for qubit in (%first-qubits neighbours)
                       for order = (%order-from qubit neighbours)
                       for cost = (reduce #'+ (%cut-bounds order links))
                       collect (cons cost order)
                       until (<= cost enough)))
         (sorted (stable-sort orders #'< :key #'car)))
    (if (<= (car (first sorted)) enough)
        (values (cdr (first sorted)) (car (first sorted)))
        ;; Moves take longer than a first order, and gain most from the best of those.
        (loop with best = nil
              with least = nil
              repeat 10
              for (nil . order) in sorted
              do (multiple-value-bind (new cost) (%with-moved-qubits order links)
                   (when (or (null least) (< cost least))
                     (setf best new
                           least cost)))
              finally (return (values best least))))))

(defun suggest-order (quantum-circuit qubits)
  "An order for MAKE-QUANTUM-REGISTER that keeps the state small in QUANTUM-CIRCUIT, on QUBITS
qubits: a fresh list of their numbers. It is the order 0, 1, 2 and so on when no other was found
that promises to be at least 4 times smaller. The promise is a bound, worked out from the operations
alone."
  (%check-count qubits)
  (let* ((links (%links (%quantum-circuit-steps quantum-circuit qubits) qubits))
         (present (loop for qubit below qubits collect qubit))
         (cost (reduce #'+ (%cut-bounds present links)))
         (enough (* 4 qubits)))
    (if (<= cost enough)
        present
        (multiple-value-bind (order new) (%found-order links qubits enough)
          (if (<= (* 4 new) cost) order present)))))
