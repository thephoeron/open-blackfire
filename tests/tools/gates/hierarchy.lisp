;;;; hierarchy.lisp -- what gates get from the types of hyperlattices 2.0.0, and what is missing

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(load (merge-pathnames "start.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(defparameter *qubit* (make-projection-hyperlattice 2) "One qubit.")
(defparameter *pair* (make-projection-hyperlattice '(2 2)) "Two qubits.")
(defparameter *bell* (make-projection-quantum-hyperlattice *pair* '((1 1 0 0 1)))
  "Two qubits in |00> + |11>.")

(defun ray (space &rest vector)
  "The projection onto VECTOR."
  (projection-onto space (list vector)))

(defun answer (function &rest arguments)
  "The value of FUNCTION on ARGUMENTS, or the name of the condition it signals."
  (handler-case (apply function arguments)
    (error (condition) (type-of condition))))

(section "V. The types of a quantum register, and what they answer")

(dolist (structure (list *pair* *bell* (meet-lattice *bell*)))
  (report "~(~A~)" (type-of structure))
  (report "  is a ~{~(~A~)~^, ~}"
          (remove-if-not (lambda (type) (typep structure type))
                         '(poset hyperlattice strong-hyperlattice lattice orthomodular-hyperlattice
                           orthomodular-lattice quantum-hyperlattice decoherence-quantum-hyperlattice
                           decoherence-quantum-lattice projection-structure finite-hyperstructure))))
(let ((event (ray *pair* 1 0 0 0)) (phi (ray *pair* 1 0 0 1)))
  (report "speaks of given events: s ~A, D ~A, conditional D ~A" (answer #'probability *bell* event)
          (answer #'decoherence *bell* event phi)
          (answer #'conditional-quasiprobability *bell* event phi))
  (report "goes through every event: elements ~(~A~), homomorphism-p ~(~A~)" (answer #'elements *bell*)
          (answer #'homomorphism-p *bell* *bell* #'identity))
  (report "bounded-p ~A, but complements ~(~A~), since BOTTOM and TOP give no second value: ~A ~A"
          (bounded-p *bell*) (answer #'complements *bell* event)
          (nth-value 1 (bottom *bell*)) (nth-value 1 (top *bell*)))
  (report "metaclass of its class: ~(~A~)" (class-name (class-of (class-of *bell*)))))
(let ((flipped (transform-state (one-qubit *x* 0) *bell*)))
  (report "a gate gives a new structure, ~(~A~), and leaves the old: s(|00>) ~A, was ~A"
          (type-of flipped) (probability flipped (ray *pair* 1 0 0 0))
          (probability *bell* (ray *pair* 1 0 0 0))))

(section "W. A homomorphism need not be a gate")

(defun shear (x)
  "The image of the range of the one-qubit event X under [[1, 1], [0, 1]]."
  (projection-onto *qubit* (mapcar (lambda (v) (apply-dense #2A((1 1) (0 1)) v))
                                   (projection-basis x))))

(defun drawn-event ()
  "An event of one qubit: 0, 1 or a drawn ray."
  (case (random 6 *random*)
    (0 (bottom *qubit*))
    (1 (top *qubit*))
    (t (apply #'ray *qubit* (random-vector 2)))))

(report "[[1, 1], [0, 1]] on drawn events of one qubit:")
(let ((inside 0))
  (report "  keeps the meet and the hyperjoin, 400 times: ~A"
          (every-sample-p 400
            (lambda ()
              (let ((x (drawn-event)) (y (drawn-event)) (z (drawn-event)))
                (when (in-join-p *qubit* z x y) (incf inside))
                (and (equal-elements-p *qubit* (shear (meet *qubit* x y))
                                       (meet *qubit* (shear x) (shear y)))
                     (eq (in-join-p *qubit* z x y)
                         (in-join-p *qubit* (shear z) (shear x) (shear y))))))))
  (report "  (z was in x v y in ~D of them)" inside))
(let ((zero (ray *qubit* 1 0)) (one (ray *qubit* 0 1)))
  (report "  keeps |0> and |1> orthogonal: ~A" (orthogonal-p *qubit* (shear zero) (shear one))))

(defparameter *axes* '((0 1) (1 0) (1 1) (1 -1) (1 #C(0 1)) (1 #C(0 -1)))
  "The six rays of a qubit along three axes.")

(let* ((lattice (meet-lattice *qubit*))
       (events (list* (bottom *qubit*) (top *qubit*)
                      (mapcar (lambda (v) (apply #'ray *qubit* v)) *axes*)))
       (names (loop for nil in events for k from 0 collect k)))
  (flet ((name (event) (position-if (lambda (e) (equal-elements-p lattice e event)) events)))
    (let ((finite (superposition-hyperlattice
                   (make-orthomodular-lattice
                    (make-lattice names
                                  (lambda (a b) (name (join lattice (nth a events) (nth b events))))
                                  (lambda (a b) (name (meet lattice (nth a events) (nth b events)))))
                    (lambda (a) (name (orthocomplement lattice (nth a events))))))))
      (report "the six rays along three axes, with 0 and 1, are a finite ~(~A~)" (type-of finite))
      (report "  homomorphism-p holds for H, S and X: ~A"
              (loop for matrix in (list *h* *s* *x*)
                    always (let ((gate (one-qubit matrix 0)))
                             (homomorphism-p finite finite
                                             (lambda (a)
                                               (name (transform-projection gate (nth a events))))))))
      (report "  and for the map that only swaps |0> and |+>, which breaks the complement: ~A"
              (homomorphism-p finite finite
                              (lambda (a) (case a (3 4) (4 3) (t a))))))))

(section "X. Which maps are gates: c with U* U = c, found without the whole matrix")

(defun operator-train (matrices n)
  "The tensor product of MATRICES, an alist by qubit, as a vector on N factors of
dimension 4."
  (encode-product 'tensor-train (make-list n :initial-element 4)
                  (loop for q below n
                        for m = (or (cdr (assoc q matrices)) *id*)
                        collect (list (aref m 0 0) (aref m 0 1) (aref m 1 0) (aref m 1 1)))))

(defun gate-factor (gate n)
  "The c > 0 with U* U = c for the operator GATE on N qubits, or NIL. U* U is a sum
of one product for each pair of terms, kept as a train and compared with 1."
  (let* ((terms (loop for first in gate
                      nconc (loop for second in gate
                                  collect (loop for q in (union (mapcar #'car first)
                                                                (mapcar #'car second))
                                                collect (cons q (product
                                                                 (dagger (or (cdr (assoc q first)) *id*))
                                                                 (or (cdr (assoc q second)) *id*)))))))
         (one (operator-train '() n))
         (square (%sum-of-trains (mapcar (lambda (term) (operator-train term n)) terms)))
         (c (/ (aref (inner-products one square) 0 0) (aref (inner-products one one) 0 0))))
    ;; The parts of SQUARE and ONE agree when the rest has length 0.
    (let ((rest (combine-basis (matrix 1 2 (lambda (i j) (declare (ignore i)) (if (zerop j) 1 (- c))))
                               (append-bases square one))))
      (and (zerop (aref (inner-products rest rest) 0 0))
           (rationalp c) (plusp c)
           c))))

(defun drawn-operator (n)
  "One or two terms on N qubits with drawn small entries, or a gate."
  (case (random 4 *random*)
    (0 (one-qubit (matrix 2 2 (lambda (i j) (declare (ignore i j)) (random-entry 1))) (random n *random*)))
    (1 (loop repeat 2
             collect (list (cons (random n *random*)
                                 (matrix 2 2 (lambda (i j) (declare (ignore i j)) (random-entry 1)))))))
    (2 (let ((c (random n *random*)))
         (controlled-gate (elt (list *x* *z* *s*) (random 3 *random*)) (list c) (mod (1+ c) n))))
    (t (one-qubit (elt (list *h* *s* #2A((#C(1 1) 1) (-1 #C(1 -1)))) (random 3 *random*))
                  (random n *random*)))))

(let ((gates 0))
  (report "agrees with the whole matrix on 200 drawn operators on 3 qubits: ~A"
          (every-sample-p 200
            (lambda ()
              (let* ((u (drawn-operator 3)) (c (gate-factor u 3)))
                (when c (incf gates))
                (eql c (unit-factor (dense-operator u 3)))))))
  (report "  of these, ~D were gates" gates))
(flet ((timed (gate)
         (let* ((start (get-internal-run-time)) (c (gate-factor gate 64)))
           (list c (/ (- (get-internal-run-time) start) 1000.0 (/ internal-time-units-per-second 1000000))))))
  (report "on 64 qubits, c and milliseconds: H ~{~A, ~,1F~}; CNOT of the first and the last ~{~A, ~,1F~}"
          (timed (one-qubit *h* 31)) (timed (cnot 0 63)))
  (report "  X with 63 controls ~{~A, ~,1F~}; a projection ~{~A, ~,1F~}"
          (timed (controlled-gate *x* (loop for q below 63 collect q) 63))
          (timed (one-qubit *p1* 31))))

(section "Y. One function for gates and for outcomes")

(defun outcome-weight (operator state n)
  "tr(K R K*) for the OPERATOR K, by whole matrices."
  (let ((k (dense-operator operator n)))
    (trace-of (product k (product (density-matrix state) (dagger k))))))

(defun drawn-mixture ()
  "Two qubits in a drawn mixture of two vectors."
  (make-projection-quantum-hyperlattice
   *pair* (list (cons 1/3 (random-vector 4)) (cons 2/3 (random-vector 4)))))

(report "K R K* / tr(K R K*), for K = |1><1| on a qubit, is CONDITIONAL-STATE, on 60 drawn mixtures: ~A"
        (every-sample-p 60
          (lambda ()
            (let* ((state (drawn-mixture)) (q (random 2 *random*)) (one (ray *qubit* 0 1))
                   (event (if (zerop q)
                              (tensor-product one (top *qubit*))
                              (tensor-product (top *qubit*) one))))
              (or (zerop (probability state event))
                  (equalp (density-matrix (transform-state (one-qubit *p1* q) state))
                          (density-matrix (conditional-state state event))))))))
(report "  and its weight is the probability of the event: ~A"
        (every-sample-p 60
          (lambda ()
            (let ((state (drawn-mixture)))
              (= (outcome-weight (one-qubit *p1* 0) state 2)
                 (probability state (tensor-product (ray *qubit* 0 1) (top *qubit*))))))))
(report "for a gate the weight is c, on 60 drawn mixtures, H, S and the turn with c = 3: ~A"
        (every-sample-p 60
          (lambda ()
            (let ((gate (one-qubit (elt (list *h* *s* #2A((#C(1 1) 1) (-1 #C(1 -1))))
                                        (random 3 *random*))
                                   (random 2 *random*))))
              (= (outcome-weight gate (drawn-mixture) 2) (gate-factor gate 2))))))
;; The product X H, and H, on the first of two qubits: Hadamard, then a flip
;; with the chance 1/10. The 1/2 is 1/c, and no root of 1/10 is needed.
(let ((operation (list (cons 9/20 (one-qubit *h* 0)) (cons 1/20 (one-qubit (product *x* *h*) 0)))))
  (flet ((sum (function)
           (let ((sum (matrix 4 4 (constantly 0))))
             (loop for (w . k) in operation
                   for part = (scaled w (funcall function (dense-operator k 2)))
                   do (dotimes (i 16)
                        (incf (row-major-aref sum i) (row-major-aref part i))))
             sum)))
    (report "Hadamard, then a flip with chance 1/10, as weights and matrices: the sum of w K* K is 1: ~A"
            (equalp (sum (lambda (k) (product (dagger k) k)))
                    (matrix 4 4 (lambda (i j) (if (= i j) 1 0)))))
    (report "  and the outcomes have weights that add to 1, and the right mean, on 60 drawn mixtures: ~A"
            (every-sample-p 60
              (lambda ()
                (let* ((state (drawn-mixture)) (r (density-matrix state))
                       (weights (loop for (w . k) in operation collect (* w (outcome-weight k state 2))))
                       (parts (loop for (nil . k) in operation
                                    collect (density-matrix (transform-state k state)))))
                  (and (= 1 (reduce #'+ weights))
                       (equalp (sum (lambda (k) (product k (product r (dagger k)))))
                               (matrix 4 4 (lambda (i j)
                                             (loop for w in weights for part in parts
                                                   sum (* w (aref part i j)))))))))))))

(report "the same method serves the lattice of the span: ~(~A~)"
        (type-of (transform-state (one-qubit *h* 0) (meet-lattice *bell*))))
