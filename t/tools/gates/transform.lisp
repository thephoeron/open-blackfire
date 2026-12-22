;;;; transform.lisp -- two ways to apply a gate to a tensor train

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.
;;;;
;;;; A gate is a list of terms, and stands for their sum. A term is a list of
;;;; conses of a qubit and a 2 by 2 matrix, and stands for their tensor product,
;;;; with 1 on every other qubit. Any operator is such a sum.

(in-package #:open-blackfire-gates-evidence)

;;; Vectors of qubits

(defun product-train (vectors)
  "The train of the tensor product of VECTORS, one for each qubit."
  (encode-product 'tensor-train (make-list (length vectors) :initial-element 2) vectors))

(defun octets (train)
  "The length of the stream of TRAIN."
  (let ((count 0))
    (write-basis train (lambda (octet) (declare (ignore octet)) (incf count)))
    count))

(defun largest-cut (train)
  "The largest cut of TRAIN."
  (reduce #'max (cut-sizes train) :initial-value 1))

;;; Gates

(defun one-qubit (matrix q)
  "MATRIX on the qubit Q."
  (list (list (cons q matrix))))

(defun controlled-gate (matrix controls target)
  "MATRIX, a true unitary, on TARGET when all CONTROLS are 1: 1 + P (MATRIX - 1).
Two terms are enough for any number of controls."
  (list '()
        (append (mapcar (lambda (c) (cons c *p1*)) controls)
                (list (cons target (matrix 2 2 (lambda (i j)
                                                 (- (aref matrix i j) (if (= i j) 1 0)))))))))

(defun cnot (control target)
  "The controlled NOT."
  (controlled-gate *x* (list control) target))

(defun toffoli (first second target)
  "The doubly controlled NOT."
  (controlled-gate *x* (list first second) target))

(defun two-qubit (matrix a b)
  "The 4 by 4 MATRIX on the qubits A and B, as at most four terms."
  (loop for i below 2
        nconc (loop for j below 2
                    for block = (matrix 2 2 (lambda (k l) (aref matrix (+ k (* 2 i)) (+ l (* 2 j)))))
                    unless (every #'zerop (make-array 4 :displaced-to block))
                      collect (list (cons a (matrix 2 2 (lambda (k l)
                                                          (if (and (= k i) (= l j)) 1 0))))
                                    (cons b block)))))

;;; With a view of the cores: what an encoding could offer. This reaches into
;;; internals of hyperlattices, which a library must not do.

(defun %transform-core (core matrix)
  "CORE with MATRIX applied to the value of its factor."
  (let* ((d (array-dimension matrix 1))
         (right (floor (array-dimension core 1) d)))
    (matrix (array-dimension core 0) (* right (array-dimension matrix 0))
            (lambda (i j)
              (multiple-value-bind (value k) (floor j right)
                (loop for b below d
                      for m = (aref matrix value b)
                      unless (eql m 0) sum (* m (aref core i (+ k (* b right))))))))))

(defun %apply-term (term train)
  "The product of one-qubit matrices TERM on every vector of TRAIN."
  (hyperlattices/tensor-train::%train
   (factor-dimensions train)
   (loop for core in (hyperlattices/tensor-train::tensor-train-cores train)
         for q from 0
         for matrix = (cdr (assoc q term))
         collect (if matrix (%transform-core core matrix) core))))

(defun %sum-of-trains (trains)
  "The vector-by-vector sum of TRAINS."
  (let ((count (basis-size (first trains))))
    (combine-basis (matrix count (* count (length trains))
                           (lambda (i j) (if (= i (mod j count)) 1 0)))
                   (reduce #'append-bases trains))))

(defun transform-basis (gate train)
  "GATE applied to every vector of TRAIN. For one vector the result is right up
to a factor."
  (let ((images (mapcar (lambda (term) (%apply-term term train)) gate)))
    (if (rest images)
        (canonical-form (%sum-of-trains images))
        (first images))))

;;; With the exported functions alone

(defun tightened (train)
  "The one vector TRAIN, exactly, in a train whose cuts are as small as they can
be, or NIL for the vector 0. The canonical form loses a factor, which two inner
products give back."
  (let ((canonical (canonical-form train)))
    (unless (zerop (basis-size canonical))
      (combine-basis
       (matrix 1 1 (constantly (/ (aref (inner-products canonical train) 0 0)
                                  (aref (inner-products canonical canonical) 0 0))))
       canonical))))

(defun exported-one-qubit (matrix q train)
  "MATRIX on the qubit Q of the one vector TRAIN, by cutting the train on both
sides of Q and joining the parts again."
  (let ((n (length (factor-dimensions train)))
        (left nil)
        (rest train))
    (when (plusp q)
      (multiple-value-setq (left rest) (split-basis train q)))
    (let* ((rows (basis-size rest))
           (new
             (if (= q (1- n))
                 (encode-basis 'tensor-train '(2)
                               (mapcar (lambda (v) (apply-dense matrix v)) (decode-basis rest)))
                 (multiple-value-bind (middle right) (split-basis rest 1)
                   (let* ((size (basis-size right))
                          (values (coerce (mapcar (lambda (v)
                                                    (coerce (apply-dense matrix v) 'simple-vector))
                                                  (decode-basis middle))
                                          'simple-vector)))
                     (combine-basis
                      (matrix rows (* 2 size)
                              (lambda (i j)
                                (multiple-value-bind (value u) (floor j size)
                                  (svref (svref values (+ u (* i size))) value))))
                      (tensor-basis (encode-basis 'tensor-train '(2) '((1 0) (0 1))) right)))))))
      (tightened
       (if left
           (combine-basis (matrix 1 (* rows rows)
                                  (lambda (i j)
                                    (declare (ignore i))
                                    (multiple-value-bind (a b) (floor j rows) (if (= a b) 1 0))))
                          (tensor-basis left new))
           new)))))

(defun %exported-term (term train)
  "The product of one-qubit matrices TERM on the one vector TRAIN, or NIL for 0."
  (reduce (lambda (image step)
            (and image (exported-one-qubit (cdr step) (car step) image)))
          term :initial-value train))

(defun exported-transform (gate train)
  "GATE on the one vector TRAIN with the exported functions of hyperlattices
alone, up to a factor."
  (let ((terms (remove nil (mapcar (lambda (term) (%exported-term term train)) gate))))
    (canonical-form
     (combine-basis (matrix 1 (length terms) (constantly 1)) (reduce #'append-bases terms)))))

;;; Events and states, again with a view of the internals

(defun transform-projection (gate x)
  "The projection onto the image of the range of X under GATE, a unitary up to a
factor. It moves a complement as it moves a range."
  (hyperlattices/projection-hyperlattice::%projection
   (canonical-form (transform-vectors gate (hyperlattices/projection-hyperlattice::%basis x)))
   (hyperlattices/projection-hyperlattice::%complement-p x)))

(defun transform-vectors (gate train)
  "GATE on every vector of TRAIN, exactly."
  (if (zerop (basis-size train))
      train
      (%sum-of-trains (mapcar (lambda (term) (%apply-term term train)) gate))))

(defun transform-state (gate structure)
  "STRUCTURE with its density matrix R changed to U R U* / c, for GATE = U with
U* U = c."
  (let* ((vectors (transform-vectors
                   gate (hyperlattices/projection-hyperlattice::%support structure)))
         (weights (hyperlattices/projection-hyperlattice::%weights structure))
         (trace (trace-of (product weights
                                   (matrix (basis-size vectors) (basis-size vectors)
                                           (let ((p (inner-products vectors vectors)))
                                             (lambda (i j) (aref p i j))))))))
    (hyperlattices/projection-hyperlattice::%with-state structure vectors
                                                        (scaled (/ trace) weights))))
