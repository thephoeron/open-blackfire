;;;; actions.lisp -- how a gate acts: a map, or an operation with many values?

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(load (merge-pathnames "start.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(defun drawn-gate (n)
  "A gate on N qubits with its name: H, S, X, a rotation, CNOT, CZ, root of SWAP or Toffoli."
  (flet ((qubits (count)
           (loop with chosen = '()
                 until (= count (length chosen))
                 do (pushnew (random n *random*) chosen)
                 finally (return chosen))))
    (let ((names (append '(h s x turn) (when (> n 1) '(cnot cz root-swap)) (when (> n 2) '(toffoli)))))
      (let ((name (nth (random (length names) *random*) names)))
        (values
         (ecase name
           (h (one-qubit *h* (first (qubits 1))))
           (s (one-qubit *s* (first (qubits 1))))
           (x (one-qubit *x* (first (qubits 1))))
           ;; [[1 + i, 1], [-1, 1 - i]] has A* A = 3
           (turn (one-qubit #2A((#C(1 1) 1) (-1 #C(1 -1))) (first (qubits 1))))
           (cnot (apply #'cnot (qubits 2)))
           (cz (destructuring-bind (a b) (qubits 2) (controlled-gate *z* (list a) b)))
           (root-swap (destructuring-bind (a b) (qubits 2)
                        (two-qubit #2A((1 0 0 0) (0 #C(1/2 1/2) #C(1/2 -1/2) 0)
                                       (0 #C(1/2 -1/2) #C(1/2 1/2) 0) (0 0 0 1))
                                   a b)))
           (toffoli (apply #'toffoli (qubits 3))))
         name)))))

(defun drawn-projection (space n)
  "A projection of SPACE, on N qubits, with a drawn rank."
  (projection-onto space (loop repeat (1+ (random (expt 2 n) *random*))
                               collect (random-vector (expt 2 n)))))

(defun drawn-state (space n)
  "SPACE with a drawn mixture of two vectors."
  (let ((w (/ (random 5 *random*) 4)))
    (make-projection-quantum-hyperlattice
     space (list (cons w (random-vector (expt 2 n))) (cons (- 1 w) (random-vector (expt 2 n)))))))

(section "A. One map on the projections of the whole quantum register")

(dolist (n '(1 2 3 4))
  (let* ((space (make-projection-hyperlattice (make-list n :initial-element 2)))
         (lattice (meet-lattice space))
         (samples (if (= n 4) 15 40))
         (names '()))
    (report "~D qubit~:P, ~D drawn gates and events:" n samples)
    (report "  keeps order, meet, span, complement and hyperjoin: ~A"
            (every-sample-p samples
              (lambda ()
                (multiple-value-bind (gate name) (drawn-gate n)
                  (pushnew name names)
                  (let* ((x (drawn-projection space n)) (y (drawn-projection space n))
                         (z (join lattice x (projection-onto space (list (random-vector (expt 2 n))))))
                         (gx (transform-projection gate x)) (gy (transform-projection gate y))
                         (gz (transform-projection gate z)))
                    (and (leq space gx gz)
                         (eq (leq space x y) (leq space gx gy))
                         (equal-elements-p space (transform-projection gate (meet space x y))
                                           (meet space gx gy))
                         (equal-elements-p space (transform-projection gate (join lattice x y))
                                           (join lattice gx gy))
                         (equal-elements-p space (transform-projection gate (orthocomplement space x))
                                           (orthocomplement space gx))
                         (eq (in-join-p space z x y) (in-join-p space gz gx gy))
                         (in-join-p space (join lattice gx gy) gx gy)))))))
    (report "  s and D of the moved state at moved events are the old values: ~A"
            (every-sample-p samples
              (lambda ()
                (let* ((gate (drawn-gate n)) (state (drawn-state space n))
                       (moved (transform-state gate state))
                       (x (drawn-projection space n)) (y (drawn-projection space n)))
                  (and (= (probability state x) (probability moved (transform-projection gate x)))
                       (= (decoherence state x y)
                          (decoherence moved (transform-projection gate x)
                                       (transform-projection gate y))))))))
    (report "  the moved density matrix is U R U* / c, by whole matrices: ~A"
            (every-sample-p (min samples 20)
              (lambda ()
                (let* ((gate (drawn-gate n)) (state (drawn-state space n))
                       (u (dense-operator gate n)) (c (unit-factor u)))
                  (and c (equalp (density-matrix (transform-state gate state))
                                 (scaled (/ c) (product u (product (density-matrix state)
                                                                   (dagger u))))))))))
    (report "  gates drawn: ~{~(~A~)~^, ~}" (reverse names))))

(section "B. No map on the qubits taken one by one")

(defparameter *qubit* (make-projection-hyperlattice 2) "One qubit.")
(defparameter *pair* (make-projection-hyperlattice '(2 2)) "Two qubits.")

(defun pure (&rest vector)
  "The pair of qubits in the state VECTOR."
  (make-projection-quantum-hyperlattice *pair* (list (cons 1 vector))))

(defun parts (state)
  "The density matrices of both qubits of STATE."
  (list (density-matrix (reduced-state state '(0))) (density-matrix (reduced-state state '(1)))))

(let ((states (list (cons "|00> + |11>" (pure 1 0 0 1))
                    (cons "|00> - |11>" (pure 1 0 0 -1))
                    (cons "half |00>, half |11>"
                          (make-projection-quantum-hyperlattice *pair* '((1/2 1 0 0 0) (1/2 0 0 0 1))))))
      (gate (cnot 0 1)))
  (loop for (name . state) in states
        do (report "~20A parts ~S" name (parts state))
           (report "~20A after CNOT ~S" "" (parts (transform-state gate state))))
  (report "equal parts before: ~A; equal parts after: ~A"
          (every (lambda (s) (equalp (parts (cdr s)) (parts (cdr (first states))))) states)
          (every (lambda (s) (equalp (parts (transform-state gate (cdr s)))
                                     (parts (transform-state gate (cdr (first states))))))
                 states))
  (report "CNOT takes the product event |+0> to one with Schmidt rank ~A"
          (schmidt-ranks (transform-projection gate (projection-onto *pair* '((1 0 1 0)))))))

(section "C. A gate known by its action on the basis states, extended by the hyperjoin")

(let* ((gate (cnot 0 1))
       (e00 (projection-onto *pair* '((1 0 0 0)))) (e10 (projection-onto *pair* '((0 0 1 0))))
       (a (transform-projection gate e00)) (b (transform-projection gate e10))
       (plus-0 (projection-onto *pair* '((1 0 1 0))))
       (right (transform-projection gate plus-0))
       (members (mapcar (lambda (v) (projection-onto *pair* (list v)))
                        '((1 0 0 1) (1 0 0 -1) (1 0 0 #C(0 1)) (3 0 0 4)))))
  (report "|+0> is in |00> v |10>: ~A" (in-join-p *pair* plus-0 e00 e10))
  (report "CNOT |+0> is in CNOT|00> v CNOT|10> = |00> v |11>: ~A" (in-join-p *pair* right a b))
  (report "but so are |00> - |11>, |00> + i|11> and 3|00> + 4|11>: ~A"
          (every (lambda (m) (in-join-p *pair* m a b)) members))
  (report "and they give the event |00> + |11> the probabilities ~{~A~^, ~}"
          (mapcar (lambda (v) (probability (apply #'pure v)
                                           (projection-onto *pair* '((1 0 0 1)))))
                  '((1 0 0 1) (1 0 0 -1) (1 0 0 #C(0 1)) (3 0 0 4))))
  (report "CNOT twice is 1, but the set after two of them still holds |-0>: ~A"
          (in-join-p *pair* (projection-onto *pair* '((1 0 -1 0)))
                     (transform-projection gate a) (transform-projection gate b))))
(report "on 60 drawn gates and superpositions of two events the right image is in the set: ~A"
        (every-sample-p 60
          (lambda ()
            (let* ((n 3) (space (make-projection-hyperlattice '(2 2 2))) (gate (drawn-gate n))
                   (u (random-vector 8)) (v (random-vector 8))
                   (x (projection-onto space (list u))) (y (projection-onto space (list v)))
                   (z (projection-onto space (list (mapcar #'+ u v)))))
              (or (not (in-join-p space z x y))
                  (in-join-p space (transform-projection gate z)
                             (transform-projection gate x) (transform-projection gate y)))))))

(section "D. A gate known by its table of probabilities |U[i, j]|^2")

(defun table (u)
  "The probabilities |U[i, j]|^2 / c."
  (let ((c (unit-factor u)))
    (matrix (array-dimension u 0) (array-dimension u 1)
            (lambda (i j) (/ (realpart (* (aref u i j) (conjugate (aref u i j)))) c)))))

(let ((unit-phase #C(3/5 4/5)))
  (loop for (name phase) in `(("H H" 1) ("H Z H" -1) ("H S H" #C(0 1)) ("H diag(1, 3/5 + 4i/5) H" ,unit-phase))
        for second = (product *h* (matrix 2 2 (lambda (i j) (cond ((/= i j) 0) ((zerop i) 1) (t phase)))))
        do (report "~24A tables of the two steps ~S and ~S, of the whole ~S" name
                   (table second) (table *h*) (table (product second *h*)))))
(report "one pair of tables, four products: no single-valued product of tables is right")

(defun product-bounds (s v)
  "The least and the greatest |(U D V)[0, 0]|^2 over all phases D, for one-qubit U
and V with |U[0, 0]|^2 = S^2 and |V[0, 0]|^2 = V^2, for S and V with rational
cosines and sines: conses of a cosine and a sine."
  (let ((a (* (car s) (car v))) (b (* (cdr s) (cdr v))))
    (list (expt (- (abs a) (abs b)) 2) (expt (+ (abs a) (abs b)) 2))))

(flet ((unit (p q) (let ((c (+ (* p p) (* q q)))) (cons (/ (- (* p p) (* q q)) c) (/ (* 2 p q) c)))))
  (report "the many-valued product holds the right table, on 200 drawn pairs: ~A"
          (every-sample-p 200
            (lambda ()
              (let* ((s (unit (1+ (random 9 *random*)) (random 9 *random*)))
                     (v (unit (1+ (random 9 *random*)) (random 9 *random*)))
                     (d (unit (1+ (random 9 *random*)) (random 9 *random*)))
                     (amplitude (+ (* (car s) (car v))
                                   (* -1 (cdr s) (cdr v) (complex (car d) (cdr d)))))
                     (p (realpart (* amplitude (conjugate amplitude)))))
                (destructuring-bind (low high) (product-bounds s v)
                  (<= low p high)))))))
(report "samples along z alone can't tell |+>, |-> and half |0>, half |1> apart: probabilities ~{~A~^, ~}"
        (mapcar (lambda (state)
                  (probability (make-projection-quantum-hyperlattice *qubit* state)
                               (projection-onto *qubit* '((1 0)))))
                '(((1 1 1)) ((1 1 -1)) ((1/2 1 0) (1/2 0 1)))))

(section "E. An operation with several outcomes")

;;; An operation is a list of matrices K with the sum of the K* K at most 1. It
;;; takes a ray to the finite set of the rays of the K x, each with its weight.

(defun branches (operation vector)
  "The set of (WEIGHT RAY) of OPERATION, a list of whole matrices, on VECTOR."
  (loop with norm = (inner vector vector)
        for k in operation
        for image = (apply-dense k vector)
        for weight = (/ (inner image image) norm)
        unless (zerop weight) collect (list weight image)))

(defun composed (second first)
  "The operation FIRST and then SECOND."
  (loop for a in first nconc (loop for b in second collect (product b a))))

(defun total (branches)
  "The unnormalized density matrix of BRANCHES."
  (reduce (lambda (a b) (matrix (array-dimension a 0) (array-dimension a 1)
                                (lambda (i j) (+ (aref a i j) (aref b i j)))))
          (mapcar (lambda (b) (scaled (first b) (outer (second b)))) branches)))

(let* ((measure-0 (list (dense-operator (one-qubit *p0* 0) 2) (dense-operator (one-qubit *p1* 0) 2)))
       (h (list (scaled #C(1/2 1/2) (dense-operator (one-qubit *h* 0) 2))))
       (cz (dense-operator (controlled-gate *z* '(0) 1) 2))
       (postselected (list (scaled 1/3 cz)))
       (flip (list (scaled 3/5 (dense-operator (one-qubit *id* 0) 2))
                   (scaled 4/5 (dense-operator (one-qubit *x* 0) 2)))))
  (report "measuring one qubit of |00> + |11>: ~S" (branches measure-0 '(1 0 0 1)))
  (report "a gate has one branch, of weight 1: ~S" (branches h '(1 0 0 0)))
  (report "a CZ that succeeds one time in nine has one branch, of weight ~A"
          (first (first (branches postselected '(1 1 1 1)))))
  (report "a flip with chance 16/25 has ~D branches; the mean of them has purity ~A, so it is no ray"
          (length (branches flip '(1 0 0 0)))
          (let ((r (total (branches flip '(1 0 0 0))))) (trace-of (product r r))))
  (report "composition is associative, and the weights multiply, on 40 drawn vectors: ~A"
          (every-sample-p 40
            (lambda ()
              (let ((v (random-vector 4)))
                (equalp (total (branches (composed measure-0 (composed h flip)) v))
                        (total (branches (composed (composed measure-0 h) flip) v)))))))
  (report "each branch of a measurement is the library's CONDITIONAL-STATE, on 40 drawn vectors: ~A"
          (every-sample-p 40
            (lambda ()
              (let* ((v (random-vector 4)) (state (apply #'pure v)))
                (loop for (weight image) in (branches measure-0 v)
                      for bit in (remove 0 '((1 0) (0 1))
                                         :key (lambda (b)
                                                (probability state (tensor-product
                                                                    (projection-onto *qubit* (list b))
                                                                    (top *qubit*)))))
                      for event = (tensor-product (projection-onto *qubit* (list bit)) (top *qubit*))
                      always (and (= weight (probability state event))
                                  (equalp (outer image)
                                          (density-matrix (conditional-state state event))))))))))

(section "F. One qubit alone has maps that are no gates")

(let* ((rays '((1 0) (0 1) (1 1) (1 -1) (1 #C(0 1)) (1 #C(0 -1))))
       (places (mapcar (lambda (r) (projection-onto *qubit* (list r))) rays))
       (opposite '(1 0 3 2 5 4))
       (all '()) (gates '()))
  ;; every permutation of the six rays that keeps opposite rays opposite
  (labels ((extend (chosen)
             (if (= 6 (length chosen))
                 (push (reverse chosen) all)
                 (dotimes (k 6)
                   (unless (member k chosen)
                     (extend (list* (nth k opposite) k chosen)))))))
    (extend '()))
  ;; those that H and S generate
  (flet ((action (m)
           (loop for p in places
                 collect (position (transform-projection (one-qubit m 0) p) places
                                   :test (lambda (a b) (equal-elements-p *qubit* a b))))))
    (let ((generators (list (action *h*) (action *s*))))
      (setf gates (list '(0 1 2 3 4 5)))
      (loop for new = (loop for g in gates
                            nconc (loop for h in generators
                                        for c = (mapcar (lambda (k) (nth k h)) g)
                                        unless (member c gates :test #'equal) collect c))
            while new do (setf gates (remove-duplicates (append new gates) :test #'equal)))))
  (report "the six rays along three axes have ~D maps that keep order and complement" (length all))
  (report "gates give ~D of them; the other ~D reverse the sense of the axes, as conjugation does"
          (length gates) (- (length all) (length gates))))
