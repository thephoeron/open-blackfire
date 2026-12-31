;;;; numbers.lisp -- which gates are exact over the complex rationals

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(load (merge-pathnames "start.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(section "G. The gates of protocol-phi, as matrices over the complex rationals up to a factor")

;;; A gate moves projections by x -> U x, which a factor does not change. So it is
;;; enough that some multiple of U has rational and complex rational entries. An
;;; angle A is given by the tangent TAN of A/2: cos A = (1 - t^2)/(1 + t^2) and
;;; sin A = 2 t/(1 + t^2).

(defun turn-of (tan)
  "exp(i A), for TAN = tan(A/2)."
  (/ (expt (complex 1 tan) 2) (1+ (* tan tan))))

(defun phase-gate (tan)
  "diag(1, exp(i A))."
  (matrix 2 2 (lambda (i j) (cond ((/= i j) 0) ((zerop i) 1) (t (turn-of tan))))))

(defun turn-x (tan)
  "cos(A/2) - i sin(A/2) X, over cos(A/2)."
  (matrix 2 2 (lambda (i j) (if (= i j) 1 (complex 0 (- tan))))))

(defun turn-y (tan)
  "cos(A/2) - i sin(A/2) Y, over cos(A/2)."
  (matrix 2 2 (lambda (i j) (cond ((= i j) 1) ((< i j) (- tan)) (t tan)))))

(defun controlled-matrix (u &optional (controls 1))
  "The whole matrix of U with CONTROLS controls before it."
  (let* ((d (* 2 (expt 2 controls))) (from (- d 2)))
    (matrix d d (lambda (i j) (if (and (>= i from) (>= j from))
                                  (aref u (- i from) (- j from))
                                  (if (= i j) 1 0))))))

(defun permutation (images)
  "The matrix that takes basis vector J to the J-th of IMAGES."
  (matrix (length images) (length images) (lambda (i j) (if (= i (nth j images)) 1 0))))

(let* ((h #C(1/2 1/2)) (g #C(1/2 -1/2)) (a 1/3) (b 2/5) (c -3/7)
       (cos (realpart (turn-of a))) (sin (imagpart (turn-of a)))
       (gates
         `(("id" ,*id*) ("pauli-x, qnot" ,*x*) ("pauli-y" ,*y*) ("pauli-z" ,*z*)
           ("hadamard" ,*h*) ("square-root-of-not" ,(matrix 2 2 (lambda (i j) (if (= i j) h g))))
           ("pi/4 (S)" ,*s*) ("sdg" ,(dagger *s*))
           ("rotation, u[1], r[z], angle A" ,(phase-gate a))
           ("r[x], angle A" ,(turn-x a)) ("r[y], angle A" ,(turn-y a))
           ("u, u[2], u[3], angles A, B, C" ,(product (phase-gate a) (product (turn-y b) (phase-gate c))))
           ("cnot, controlled-pauli-x" ,(controlled-matrix *x*))
           ("controlled-pauli-y" ,(controlled-matrix *y*)) ("controlled-pauli-z" ,(controlled-matrix *z*))
           ("controlled-phase, angle A" ,(controlled-matrix (phase-gate a)))
           ("swap" ,(permutation '(0 2 1 3)))
           ("sqrt-swap" #2A((1 0 0 0) (0 #C(1/2 1/2) #C(1/2 -1/2) 0) (0 #C(1/2 -1/2) #C(1/2 1/2) 0) (0 0 0 1)))
           ("ising, angle A" ,(matrix 4 4 (lambda (i j) (cond ((= i j) 1) ((= 3 (+ i j)) (complex 0 (- a))) (t 0)))))
           ("toffoli" ,(controlled-matrix *x* 2)) ("fredkin" ,(permutation '(0 1 2 3 4 6 5 7)))
           ("nand (Toffoli, then X)" ,(product (kronecker (kronecker *id* *id*) *x*) (controlled-matrix *x* 2)))
           ("d-theta, angle A" ,(controlled-matrix (matrix 2 2 (lambda (i j) (if (= i j) (complex 0 cos) sin))) 2))
           ("b[3], angles B, C, A"
            ,(controlled-matrix
              (let ((phi (turn-of b)) (alpha (turn-of c)))
                (scaled alpha (matrix 2 2 (lambda (i j)
                                            (cond ((= i j) cos)
                                                  ((< i j) (* #C(0 -1) sin (/ phi)))
                                                  (t (* #C(0 -1) sin phi))))))))))))
  (loop for (name u) in gates
        do (report "~32A U* U = ~A" name (unit-factor u))))
(report "T and t-dagger: the entries have the ratio (1 + i)/sqrt 2, so no multiple is rational")
(report "controlled-hadamard: the entries have the ratio 1/sqrt 2, so no multiple is rational")
(report "[[1 + i, 1], [-1, 1 - i]] has U* U = ~A; 3 is no sum of two rational squares, so this gate is"
        (unit-factor #2A((#C(1 1) 1) (-1 #C(1 -1)))))
(report "  exact on projections, and yet no unitary matrix over the complex rationals gives it")

(section "H. A turn by any angle, by one exact gate near it")

(defun convergents (x count)
  "The first COUNT continued fraction convergents of the rational X."
  (let ((p1 1) (q1 0) (p2 0) (q2 1))
    (loop repeat count
          collect (multiple-value-bind (whole rest) (floor x)
                    (psetf p1 (+ (* whole p1) p2) q1 (+ (* whole q1) q2) p2 p1 q2 q1)
                    (prog1 (/ p1 q1)
                      (when (zerop rest) (loop-finish))
                      (setf x (/ rest)))))))

(defun gate-error (tan angle)
  "The distance of diag(1, exp(i A)) for TAN = tan(A/2) from the one for ANGLE, up
to a phase: 2 sin(|difference|/4)."
  (* 2 (sin (/ (abs (- (* 2 (atan (coerce tan 'double-float))) angle)) 4))))

(loop for (name angle) in `(("T, angle pi/4" ,(/ pi 4)) ("angle 1" 1d0))
      do (report "~A" name)
         (loop for tan in (remove 0 (convergents (rational (tan (/ angle 2))) 12))
               for k from 1
               when (evenp k)
                 do (report "  tan(A/2) = ~12A error ~,2E, ~D bits" tan (gate-error tan angle)
                            (+ (integer-length (numerator tan)) (integer-length (denominator tan))))))

;;; The field with T: A + B w, for complex rationals A and B and w = exp(i pi/4),
;;; w^2 = i. It is used here for nothing but to check what follows.

(defun w* (x y)
  "The product of the conses X and Y of A and B."
  (cons (+ (* (car x) (car y)) (* #C(0 1) (cdr x) (cdr y)))
        (+ (* (car x) (cdr y)) (* (cdr x) (car y)))))

(defun w+ (x y) "The sum of X and Y." (cons (+ (car x) (car y)) (+ (cdr x) (cdr y))))

(defun squared-modulus (x)
  "|X|^2 as a cons of R and S, for R + S sqrt 2."
  (destructuring-bind (a . b) x
    (let ((u (+ (* a #C(0 -1) (conjugate b)) (* b (conjugate a)))))
      (cons (realpart (+ (* a (conjugate a)) (* b (conjugate b))))
            (realpart (* u #C(1/2 1/2)))))))

(defun w-one-qubit (u q n vector)
  "The 2 by 2 matrix U of such numbers on qubit Q of N of VECTOR, when CONTROL is 1."
  (let ((mask (ash 1 (- n 1 q))) (new (copy-seq vector)))
    (dotimes (k (length vector) new)
      (let ((bit (if (logtest mask k) 1 0)) (zero (logandc2 k mask)))
        (setf (svref new k)
              (w+ (w* (aref u bit 0) (svref vector zero))
                  (w* (aref u bit 1) (svref vector (logior zero mask)))))))))

(defun w-controlled (u c q n vector)
  "U on qubit Q when qubit C is 1."
  (let ((image (w-one-qubit u q n vector)) (mask (ash 1 (- n 1 c))))
    (dotimes (k (length vector) image)
      (unless (logtest mask k) (setf (svref image k) (svref vector k))))))

(defun w-matrix (matrix) "MATRIX with its entries as such numbers."
  (matrix 2 2 (lambda (i j) (let ((x (aref matrix i j))) (if (consp x) x (cons x 0))))))

(defparameter *w-h* (matrix 2 2 (lambda (i j) (cons 0 (* (if (= 1 i j) -1 1) #C(1/2 -1/2)))))
  "Hadamard: 1/sqrt 2 = w (1 - i)/2.")
(defparameter *w-t* (matrix 2 2 (lambda (i j) (cond ((/= i j) '(0 . 0)) ((zerop i) '(1 . 0)) (t '(0 . 1)))))
  "T.")

;;; The same gates over the complex rationals, with one more qubit: M0 + M1 w
;;; becomes M0 x 1 + M1 x L, for L with L^2 = i.

(defparameter *l* #2A((0 1) (#C(0 1) 0)) "L, a unitary with L L = i.")

(defun embedded (step extra)
  "STEP, one of (H q), (S q), (T q), (CNOT c q) and (CH c q), as a gate for TRANSFORM-BASIS
with the additional qubit EXTRA."
  (destructuring-bind (name a &optional b) step
    (ecase name
      (:h (one-qubit *h* a))
      (:s (one-qubit *s* a))
      (:t (list (list (cons a *p0*)) (list (cons a *p1*) (cons extra *l*))))
      (:cnot (cnot a b))
      (:ch (list (list (cons a *p0*))
                 (list (cons a *p1*) (cons b (scaled #C(1/2 -1/2) *h*)) (cons extra *l*)))))))

(defun w-step (step n vector)
  "STEP on VECTOR with the numbers A + B w."
  (destructuring-bind (name a &optional b) step
    (ecase name
      (:h (w-one-qubit *w-h* a n vector))
      (:s (w-one-qubit (w-matrix *s*) a n vector))
      (:t (w-one-qubit *w-t* a n vector))
      (:cnot (w-controlled (w-matrix *x*) a b n vector))
      (:ch (w-controlled *w-h* a b n vector)))))

(defun drawn-steps (n length &optional (names '(:h :s :t :cnot :ch)))
  "LENGTH steps on N qubits."
  (loop repeat length
        collect (let* ((name (nth (random (length names) *random*) names))
                       (a (random n *random*)) (b (mod (+ a 1 (random (1- n) *random*)) n)))
                  (if (member name '(:cnot :ch)) (list name a b) (list name a)))))

(defun run (steps train extra)
  "The train after STEPS."
  (reduce (lambda (v step) (transform-basis (embedded step extra) v)) steps :initial-value train))

(section "I. Clifford + T, and controlled H, exactly, with one more qubit")

(report "L* L = ~A, L L = ~S" (unit-factor *l*) (product *l* *l*))
(defun basis-bits (k n) "The vectors of the bits of K, for N qubits."
  (loop for q below n collect (if (logbitp (- n 1 q) k) '(0 1) '(1 0))))

(dolist (n '(2 3 4))
  (report "~D qubits, 12 drawn quantum circuits of 30 steps, all ~D outcomes: r + s sqrt 2 agrees: ~A"
          n (expt 2 n)
          (every-sample-p 12
            (lambda ()
              (let* ((steps (drawn-steps n 30))
                     (truth (let ((v (make-array (expt 2 n) :initial-element '(0 . 0))))
                              (setf (svref v 0) '(1 . 0))
                              (reduce (lambda (v step) (w-step step n v)) steps :initial-value v)))
                     (space (make-projection-hyperlattice (make-list (1+ n) :initial-element 2)))
                     (state (make-projection-quantum-hyperlattice
                             space (run steps (product-train (append (basis-bits 0 n) '((1 0)))) n))))
                (dotimes (k (expt 2 n) t)
                  (flet ((p (&rest lasts)
                           ;; the event K of the quantum register, with an event of the extra qubit
                           (probability state
                                        (projection-onto
                                         space (mapcar (lambda (last)
                                                         (product-vector space (append (basis-bits k n) (list last))))
                                                       lasts)))))
                    (let* ((r (p '(1 0) '(0 1))) (s (- (+ (p '(1 1)) (p '(1 #C(0 1)))) r)))
                      (unless (equal (cons r s) (squared-modulus (svref truth k)))
                        (return nil))))))))))

(section "J. Three ways to have T, on one quantum circuit whose answer is known")

;;; On n qubits in |+>, for each k < n/2 the phase gadget CNOT, T, CNOT on qubits k
;;; and k + n/2, eight times over. T^8 = 1, so the state should come back.

(defun gadgets (n times)
  "The steps of the gadgets, TIMES times."
  (loop repeat times
        nconc (loop for k below (floor n 2) for l = (+ k (floor n 2))
                    nconc (list (list :cnot k l) (list :t l) (list :cnot k l)))))

(defun run-turned (steps train tan)
  "The train after STEPS, with the turn of TAN for T."
  (reduce (lambda (v step)
            (transform-basis (if (eq :t (first step))
                                 (one-qubit (phase-gate tan) (second step))
                                 (embedded step nil))
                             v))
          steps :initial-value train))

(dolist (n '(4 6 8))
  (let* ((steps (gadgets n 8)) (plus (make-list n :initial-element '(1 1)))
         (turned (run-turned steps (product-train plus) 12/29))
         (exact (run steps (product-train (append plus '((1 0)))) n)))
    (report "~D qubits, ~D T gates: near T, 12/29: largest cut ~D, ~D octets; one more qubit: cut ~D, ~D octets"
            n (* 4 n) (largest-cut turned) (octets turned) (largest-cut exact) (octets exact))
    (report "  the exact one is the start again: ~A"
            (basis-equal-p (canonical-form exact) (canonical-form (product-train (append plus '((1 0)))))))))

(section "K. How the error grows with the number of T gates")

(defun outcome-table (train n &optional extra-vector)
  "The probabilities of the N-bit outcomes of TRAIN, as double-floats. With
EXTRA-VECTOR true there is one more qubit, which is not looked at."
  (let* ((v (coerce (first (decode-basis train)) 'simple-vector))
         (each (if extra-vector 2 1))
         (values (loop for k below (expt 2 n)
                       collect (loop for e below each
                                     sum (let ((x (svref v (+ e (* each k)))))
                                           (realpart (* x (conjugate x)))))))
         (sum (reduce #'+ values)))
    (mapcar (lambda (p) (coerce (/ p sum) 'double-float)) values)))

(defun exact-table (steps n)
  "The true probabilities, as double-floats, from the numbers A + B w."
  (let ((v (make-array (expt 2 n) :initial-element '(0 . 0))))
    (setf (svref v 0) '(1 . 0))
    (loop for x across (reduce (lambda (v step) (w-step step n v)) steps :initial-value v)
          for (r . s) = (squared-modulus x)
          collect (+ (coerce r 'double-float) (* s (sqrt 2d0))))))

(defun distance (p q)
  "Half the sum of the differences."
  (/ (loop for a in p for b in q sum (abs (- a b))) 2))

(let ((n 3) (tan 12/29))
  (report "turn with tan 12/29 for each T, or that turn once, in the extra qubit; error of one: ~,2E"
          (gate-error tan (/ pi 4)))
  (report "distance from the true probabilities, the mean and the largest of 10 drawn quantum circuits on ~D qubits" n)
  (dolist (count '(4 16 64))
    (let* ((quantum-circuits (loop repeat 10
                                   collect (loop repeat count
                                                 nconc (append (drawn-steps n 3 '(:h :s :cnot))
                                                               (list (list :t (random n *random*)))))))
           (pairs (loop for steps in quantum-circuits
                        for truth = (exact-table steps n)
                        for turned = (outcome-table (run-turned steps (product-train (basis-bits 0 n)) tan) n)
                        ;; (1, w) is the vector that L multiplies by w
                        for once = (outcome-table
                                    (run steps
                                         (product-train
                                          (append (basis-bits 0 n) (list (list 1 (turn-of tan)))))
                                         n)
                                    n t)
                        collect (cons (distance turned truth) (distance once truth)))))
      (flet ((mean (key) (/ (reduce #'+ pairs :key key) 10)) (largest (key) (reduce #'max pairs :key key)))
        (report "  ~2D T gates: each ~,2E, ~,2E; once ~,2E, ~,2E" count
                (mean #'car) (largest #'car) (mean #'cdr) (largest #'cdr))))))
