;;;; src/samples/layout.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; How the qubits are entangled, as far as samples show. Two qubits depend on each other when the mean of the product of
;;;; their bits, as signs, is not the product of the means, and three when the mean of their product has a part that pairs
;;;; don't explain. Three are needed: in a cluster state nearly all pairs look independent. The squares of these parts are
;;;; the weights of a graph, and an embedding of the graph puts the qubits on a line, so that large weights join
;;;; neighbors: the places are those of the second eigenvector of its Laplacian. Moves of single qubits then make the sum of
;;;; the weights times the distances smaller.
;;;;
;;;; All of this is a guess. Samples can miss a weak link, and four qubits or more can depend on each other when no three do.

(in-package #:blackfire/samples)

(defgeneric sampled-order (samples)
  (:documentation "An order for MAKE-QUANTUM-REGISTER that SAMPLES suggest: a fresh list of all qubits, with those near
each other that seem to depend on each other. It is a guess. For a quantum circuit that is known, SUGGEST-ORDER is the
better source. SAMPLES should have settings in which any three qubits have all 27 choices of their
axes. Some hundreds of drawn settings, with few samples along each, have nearly all."))

(defgeneric sampled-groups (samples &key chance)
  (:documentation "The groups of qubits that seem to be independent of each other, a fresh list of lists: qubits are joined
when a product of two or three bits differs more from what smaller products say than chance explains. CHANCE is about that of
joining any that are independent. It is a guess, and can miss a weak link. SAMPLED-QUANTUM-REGISTER with other samples
and these GROUPS says how far it can be trusted."))

(defclass bit-columns ()
  ((axes :initarg :axes :reader columns-axes
         :documentation "The vector of the axis of each qubit.")
   (bits :initarg :bits :reader columns-bits
         :documentation "The vector of an integer for each qubit, whose binary digits are its bits in all samples.")
   (size :initarg :size :reader columns-size
         :documentation "The number of samples."))
  (:documentation "The samples of a context, qubit by qubit, so that one operation on integers takes all samples."))

(defun %bit-columns (context)
  "The BIT-COLUMNS of CONTEXT."
  (let* ((axes (coerce (%context-axes context) 'simple-vector))
         (bits (make-array (length axes) :initial-element 0))
         (place 0))
    ;; Equal samples follow each other, as a run of ones.
    (loop for (sample . count) in (%context-counts context)
          for run = (1- (ash 1 count))
          do (dotimes (qubit (length axes))
               (when (= 1 (sbit sample qubit))
                 (setf (svref bits qubit) (logior (svref bits qubit) (ash run place)))))
             (incf place count))
    (make-instance 'bit-columns :axes axes :bits bits :size place)))

(defun %axes-number (axes)
  "A number for the list AXES."
  (reduce (lambda (number axis) (+ (* 3 number) (position axis '(:x :y :z)))) axes :initial-value 0))

(defun %product-means (columns qubits)
  "A vector of the mean of the product of the bits of the list QUBITS, as signs, for each number of their axes, and one of the
number of samples in COLUMNS that show it. A mean is NIL when none do."
  (let* ((length (expt 3 (length qubits)))
         (sums (make-array length :initial-element 0))
         (sizes (make-array length :initial-element 0)))
    (dolist (column columns)
      (let ((number (%axes-number (loop for qubit in qubits collect (svref (columns-axes column) qubit))))
            (parities (loop with parities = 0
                            for qubit in qubits
                            do (setf parities (logxor parities (svref (columns-bits column) qubit)))
                            finally (return parities))))
        (incf (svref sums number) (- (columns-size column) (* 2 (logcount parities))))
        (incf (svref sizes number) (columns-size column))))
    (values (map 'simple-vector (lambda (sum size) (if (zerop size) nil (/ sum size))) sums sizes)
            sizes)))

(defun %map-dependences (function samples)
  "Call FUNCTION with each two and three qubits, as a list, and with the part of the mean of their product that smaller
products don't explain and the number of samples behind it, for all axes that SAMPLES show. Signal an error when there are others than x, y and z."
  (%check-plain-axes samples "a guess of what depends on what")
  (let* ((count (%samples-qubits samples))
         (columns (mapcar #'%bit-columns (%samples-contexts samples)))
         (singles (coerce (loop for a below count collect (%product-means columns (list a))) 'simple-vector))
         (pairs (make-array (list count count))))
    (dotimes (a count)
      (loop for b from (1+ a) below count
            do (multiple-value-bind (means sizes) (%product-means columns (list a b))
                 (setf (aref pairs a b) means)
                 (dotimes (number 9)
                   (multiple-value-bind (i j) (floor number 3)
                     (when (svref means number)
                       (funcall function (list a b)
                                (- (svref means number)
                                   (* (svref (svref singles a) i) (svref (svref singles b) j)))
                                (svref sizes number))))))))
    (dotimes (a count)
      (loop for b from (1+ a) below count
            do (loop for c from (1+ b) below count
                     do (multiple-value-bind (means sizes) (%product-means columns (list a b c))
                          (dotimes (number 27)
                            (when (svref means number)
                              (let* ((i (floor number 9))
                                     (j (mod (floor number 3) 3))
                                     (k (mod number 3))
                                     (x (svref (svref singles a) i))
                                     (y (svref (svref singles b) j))
                                     (z (svref (svref singles c) k)))
                                (funcall function (list a b c)
                                         (- (+ (svref means number) (* 2 x y z))
                                            (* x (svref (aref pairs b c) (+ (* 3 j) k)))
                                            (* y (svref (aref pairs a c) (+ (* 3 i) k)))
                                            (* z (svref (aref pairs a b) (+ (* 3 i) j))))
                                         (svref sizes number)))))))))))

(defun %weights (samples)
  "The matrix of the weights between qubits, in units of 2^-48: the sums of the squares of the parts of %MAP-DEPENDENCES, less
what chance alone puts there, and 0 where that is more."
  (let* ((count (%samples-qubits samples))
         (twos (make-array (list count count) :initial-element 0))
         (threes (make-array (list count count) :initial-element 0))
         (weights (make-array (list count count) :initial-element 0)))
    (%map-dependences (lambda (qubits part size)
                        (let ((sums (if (rest (rest qubits)) threes twos))
                              (square (round (* (- (* part part) (/ size)) +unit+))))
                          (loop for (a . others) on qubits
                                do (dolist (b others)
                                     (incf (aref sums a b) square)
                                     (incf (aref sums b a) square)))))
                      samples)
    (dotimes (i (* count count) weights)
      (setf (row-major-aref weights i)
            (+ (max 0 (row-major-aref twos i)) (max 0 (row-major-aref threes i)))))))

(defun %embedded-order (weights)
  "The qubits by their places on a line, those of the second eigenvector of the Laplacian of the matrix WEIGHTS."
  (let* ((count (array-dimension weights 0))
         (laplacian (make-array (list count count) :initial-element 0)))
    (dotimes (i count)
      (dotimes (j count)
        (unless (= i j)
          (decf (aref laplacian i j) (aref weights i j))
          (incf (aref laplacian i i) (aref weights i j)))))
    (let ((places (cdr (nth (- count 2) (%eigenpairs laplacian)))))
      (stable-sort (loop for qubit below count collect qubit) #'<
                   :key (lambda (qubit) (realpart (svref places qubit)))))))

(defun %line-cost (order weights)
  "The sum of WEIGHTS times the distances in ORDER."
  (loop for (a . others) on order
        sum (loop for b in others
                  for distance from 1
                  sum (* distance (aref weights a b)))))

(defun %shortened-order (order weights)
  "ORDER with one qubit after another moved to where %LINE-COST is least, until no move makes it less."
  (loop with least = (%line-cost order weights)
        do (let ((before least))
             (dolist (qubit (copy-list order))
               (let ((others (remove qubit order)))
                 (loop for place from 0 to (length others)
                       for new = (append (subseq others 0 place) (list qubit) (nthcdr place others))
                       for cost = (%line-cost new weights)
                       when (< cost least)
                         do (setf order new
                                  least cost))))
             (when (= least before)
               (return order)))))

(defmethod sampled-order ((samples state-samples))
  "Embed the graph, and move the qubits. Of an order and its reverse, take the one that begins with the lower number."
  (let ((count (%samples-qubits samples)))
    (if (< count 3)
        (loop for qubit below count collect qubit)
        (let* ((weights (%weights samples))
               (order (%shortened-order (%embedded-order weights) weights)))
          (if (< (first order) (first (last order))) order (reverse order))))))

(defmethod sampled-groups ((samples state-samples) &key (chance 1/1000))
  "A part of a mean over N samples has a spread of about the root of 1/N at most, when the qubits are independent."
  (%check-chance chance)
  (let ((found '())
        (number 0))
    (%map-dependences (lambda (qubits part size)
                        (incf number)
                        (push (cons (* part part size) qubits) found))
                      samples)
    (let ((least (* 2 (%logarithm-above (/ (* 2 (max 1 number)) chance)))))
      (%joined-groups (loop for (square . qubits) in found
                            when (> square least) collect qubits)
                      (%samples-qubits samples)))))
