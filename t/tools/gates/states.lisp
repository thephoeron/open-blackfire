;;;; states.lisp -- example states, and what each representation shows of them

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(load (merge-pathnames "start.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(defparameter *qubit* (make-projection-hyperlattice 2) "One qubit.")
(defparameter *pair* (make-projection-hyperlattice '(2 2)) "Two qubits.")
(defparameter *three* (make-projection-hyperlattice '(2 2 2)) "Three qubits.")

(defun ray (space &rest vector) "The projection onto VECTOR." (projection-onto space (list vector)))
(defun state (space &rest parts) "SPACE with the mixture PARTS." (make-projection-quantum-hyperlattice space parts))

(defun bloch (state)
  "The Bloch vector of the one-qubit STATE."
  (mapcar (lambda (v) (1- (* 2 (probability state (apply #'ray *qubit* v))))) '((1 1) (1 #C(0 1)) (1 0))))

(defun wigner (state)
  "A discrete Wigner function of the one-qubit STATE: (1 + (-1)^a z + (-1)^b x + (-1)^(a+b) y)/4."
  (destructuring-bind (x y z) (bloch state)
    (loop for a below 2 nconc (loop for b below 2
                                    collect (/ (+ 1 (* (expt -1 a) z) (* (expt -1 b) x) (* (expt -1 (+ a b)) y)) 4)))))

(section "P. One qubit")

(let ((zero (ray *qubit* 1 0)) (plus (ray *qubit* 1 1)))
  (loop for (name . s) in (list (cons "|+i>" (state *qubit* '(1 1 #C(0 1))))
                                (cons "|-i>" (state *qubit* '(1 1 #C(0 -1))))
                                (cons "half |0>, half |1>" (state *qubit* '(1/2 1 0) '(1/2 0 1)))
                                (cons "half |+>, half |->" (state *qubit* '(1/2 1 1) '(1/2 1 -1)))
                                (cons "2|0> + |1>" (state *qubit* '(1 2 1))))
        do (report "~20A Bloch ~A, D(0, +) = ~A, Wigner ~A, purity ~A"
                   name (bloch s) (decoherence s zero plus) (wigner s) (purity s)))
  (report "2|0> + |1> has D(1, -) = ~A"
          (decoherence (state *qubit* '(1 2 1)) (ray *qubit* 0 1) (ray *qubit* 1 -1)))
  (report "D is the density matrix read in two bases, so for one qubit it holds nothing more: ~A"
          (every-sample-p 40
            (lambda ()
              (let* ((s (state *qubit* (cons 1 (random-vector 2)))) (r (density-matrix s))
                     (d (loop for b in (list plus (ray *qubit* 1 -1)) sum (decoherence s zero b))))
                (and (= d (aref r 0 0))
                     (= (- (decoherence s zero plus) (decoherence s zero (ray *qubit* 1 -1))) (aref r 0 1)))))))
  (report "a state sure of both |0> and |+> is refused: a density matrix with s(0) = 1 is |0><0|, and then s(+) = ~A"
          (probability (state *qubit* '(1 1 0)) plus))
  ;; the atoms 1 and -1 are |0> and |1>, and 2 and -2 are |+> and |->
  (let ((finite (make-quantum-lattice
                 (horizontal-lattice 2)
                 '((:bottom . 0) (1 . 1) (-1 . 0) (2 . 1) (-2 . 0) (:top . 1)))))
    (report "the finite ~(~A~) of these two axes accepts it: s(0) = ~A and s(+) = ~A"
            (type-of finite) (probability finite 1) (probability finite 2))))

(section "Q. Bell state, and the mixture with the same counts along z")

(let* ((bell (state *pair* '(1 1 0 0 1))) (mixed (state *pair* '(1/2 1 0 0 0) '(1/2 0 0 0 1)))
       (e00 (ray *pair* 1 0 0 0)) (e11 (ray *pair* 0 0 0 1)) (phi (ray *pair* 1 0 0 1)))
  (loop for (name s) in `(("Bell" ,bell) ("mixture" ,mixed))
        do (report "~8A z counts ~A, D(00, Phi+) = ~A, s(Phi+) = ~A, purity ~A, least sure event of rank ~D"
                   name (mapcar (lambda (e) (probability s e)) (list e00 e11))
                   (decoherence s e00 phi) (probability s phi) (purity s)
                   (projection-rank (state-support s))))
  (report "the ray of the Bell state is in |00> v |11>: ~A; so is the plane of the mixture, which is their span: ~A"
          (in-join-p *pair* (state-support bell) e00 e11) (in-join-p *pair* (state-support mixed) e00 e11))
  (report "but |00> - |11> gives the same answer, so the join says that it is a superposition, not which: ~A"
          (in-join-p *pair* (ray *pair* 1 0 0 -1) e00 e11)))

(section "R. Werner states: w of the Bell state |01> - |10>, the rest even noise")

(defun werner (w)
  "The density matrix of weight W."
  (let ((bell (outer '(0 1 -1 0))))
    (matrix 4 4 (lambda (i j) (+ (* w (aref bell i j)) (if (= i j) (/ (- 1 w) 4) 0))))))

(defun transposed-part (r)
  "The matrix R with its second qubit transposed."
  (matrix 4 4 (lambda (i j) (aref r (+ (* 2 (floor i 2)) (mod j 2)) (+ (* 2 (floor j 2)) (mod i 2))))))

(dolist (w '(0 1/4 1/3 1/2 7/10 3/4 1))
  (let* ((s (make-projection-quantum-hyperlattice *pair* (werner w))) (v '(1 0 0 1))
         (r (transposed-part (density-matrix s))))
    (report "w = ~4A rank of the least sure event ~D, value of the transposed matrix on |00> + |11> ~6A so ~A"
            w (projection-rank (state-support s))
            (/ (inner v (apply-dense r v)) 2)
            (if (minusp (/ (inner v (apply-dense r v)) 2)) "entangled" "not shown entangled"))))
(report "the least sure event is the whole space for every w < 1, so order and join say nothing here")

(section "S. GHZ and W")

(let* ((ghz (state *three* '(1 1 0 0 0 0 0 0 1))) (w (state *three* '(1 0 1 1 0 1 0 0 0))))
  (loop for (name s) in `(("GHZ" ,ghz) ("W" ,w))
        do (report "~4A cuts ~A, two of the qubits: ~S" name (schmidt-ranks s)
                   (density-matrix (reduced-state s '(0 1)))))
  (let ((support (state-support (reduced-state w '(0 1)))))
    (report "two qubits of W: the least sure event is spanned by ~A" (projection-basis support))
    ;; a |00> + b (|01> + |10>) is a product only when its determinant -b^2 is 0
    (report "  the vector a|00> + b(|01> + |10>) has determinant -b^2, so |00> is the only product vector in it,")
    (report "  and one product vector can't span a plane: the pair is entangled, by its events alone"))
  (let ((support (state-support (reduced-state ghz '(0 1)))))
    (report "two qubits of GHZ: spanned by ~A, both products, and the state is a mixture of them"
            (projection-basis support)))
  (flet ((others (state)
           ;; the last two qubits, once the first is found in |0>
           (let ((event (tensor-product (ray *qubit* 1 0) (top *pair*))))
             (projection-basis
              (state-support (reduced-state (conditional-state state event) '(1 2)))))))
    (report "after one qubit of GHZ is found in |0>, the others are ~S" (others ghz))
    (report "after one qubit of W is found in |0>, the others are ~S, still entangled" (others w))))

(section "T. Eighteen rays of two qubits that no assignment of yes and no fits")

;;; A. Cabello, J. M. Estebaranz and G. Garcia-Alcaine, Phys. Lett. A 212 (1996) 183.

(let* ((bases '(((0 0 0 1) (0 0 1 0) (1 1 0 0) (1 -1 0 0)) ((0 0 0 1) (0 1 0 0) (1 0 1 0) (1 0 -1 0))
                ((1 -1 1 -1) (1 -1 -1 1) (1 1 0 0) (0 0 1 1)) ((1 -1 1 -1) (1 1 1 1) (1 0 -1 0) (0 1 0 -1))
                ((0 0 1 0) (0 1 0 0) (1 0 0 1) (1 0 0 -1)) ((1 -1 -1 1) (1 1 1 1) (1 0 0 -1) (0 1 -1 0))
                ((1 1 -1 1) (1 1 1 -1) (1 -1 0 0) (0 0 1 1)) ((1 1 -1 1) (-1 1 1 1) (1 0 1 0) (0 1 0 -1))
                ((1 1 1 -1) (-1 1 1 1) (1 0 0 1) (0 1 -1 0))))
       (index (make-projection-index *pair*))
       (places (loop for basis in bases
                     collect (loop for v in basis
                                   collect (values (store-element index (apply #'ray *pair* v))))))
       (s (state *pair* (cons 1 (random-vector 4)))))
  (report "~D rays stored, ~D bases, each of orthogonal rays: ~A" (cardinality index) (length bases)
          (loop for basis in bases
                always (loop for (a . more) on basis
                             always (every (lambda (b) (zerop (inner a b))) more))))
  (report "each ray is in exactly two of the bases: ~A, so the yes answers would be even in number, and 9 bases need 9"
          (loop for k below 18 always (= 2 (count k (reduce #'append places)))))
  (report "a drawn state gives every basis the sum 1: ~A"
          (loop for basis in bases
                always (= 1 (loop for v in basis sum (probability s (apply #'ray *pair* v))))))
  (report "no map to 0 and 1 with one 1 in each basis, over all choices: ~A"
          (labels ((search-from (left yes no)
                     (or (null left)
                         (some (lambda (k)
                                 (let ((others (remove k (first left))))
                                   (and (not (member k no)) (notany (lambda (o) (member o yes)) others)
                                        (search-from (rest left) (cons k yes) (append others no)))))
                               (first left)))))
            (not (search-from places '() '())))))

(section "U. Room, for states of n qubits")

(defun after (n gates)
  "The train of N qubits after GATES on |0...0>."
  (reduce (lambda (v g) (transform-basis g v)) gates
          :initial-value (product-train (make-list n :initial-element '(1 0)))))

(defun plus-all (n) "H on each of N qubits." (loop for q below n collect (one-qubit *h* q)))
(defun links (pairs) "CZ on each of PAIRS." (loop for (a b) in pairs collect (controlled-gate *z* (list a) b)))

(flet ((show (name n train stabilizer)
         (report "~34A ~3D ~12A ~12A ~14A ~4D ~8D" name n (if (> n 30) (format nil "2^~D" n) (expt 2 n))
                 (if (> n 15) (format nil "2^~D" (* 2 n)) (expt 4 n))
                 (if stabilizer (+ (* 2 n n) n) "none") (reduce #'max (cut-sizes train)) (octets train))))
  (report "state                             qubits  numbers in  in the density stabilizer  largest  octets of")
  (report "                                          the vector  matrix         tableau, bits   cut    the train")
  (dolist (n '(12 64))
    (show "GHZ" n (after n (cons (one-qubit *h* 0) (loop for q below (1- n) collect (cnot q (1+ q))))) t)
    (show "W" n
          (canonical-form
           (combine-basis (matrix 1 n (constantly 1))
                          (reduce #'append-bases
                                  (loop for k below n
                                        collect (product-train
                                                 (loop for q below n
                                                       collect (if (= q k) '(0 1) '(1 0))))))))
          nil)
    (show "line cluster" n (after n (append (plus-all n) (links (loop for q below (1- n) collect (list q (1+ q)))))) t))
  (show "3 by 4 cluster" 12 (after 12 (append (plus-all 12) (links (loop for q below 12
                                                                         unless (= 3 (mod q 4)) collect (list q (1+ q))
                                                                         when (< q 8) collect (list q (+ q 4)))))) t)
  (show "Bell pairs, partners half apart" 12
        (after 12 (loop for q below 6 collect (one-qubit *h* q) collect (cnot q (+ q 6))))
        t)
  (show "CCZ on |+++>, four times over" 12
        (after 12 (append (plus-all 12)
                          (loop for q below 12 by 3
                                collect (controlled-gate *z* (list q (1+ q)) (+ q 2)))))
        nil)
  (show "no structure, entries to 3" 8
        (canonical-form (encode-basis 'tensor-train (make-list 8 :initial-element 2)
                                      (list (random-vector 256))))
        nil))
