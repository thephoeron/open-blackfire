;;;; tests/gates.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the gates as objects. The whole matrices and the textbook's gates are those of
;;; quantum-register.lisp, and the definitions of the classes are written out here again.

(defsuite gate-checks :parent all
  :documentation "Gates as objects, their classes, and gates that a user adds.")

(defun gate-matrix (gate)
  "The whole matrix of GATE."
  (whole-matrix (gate-map gate) (gate-qubits gate)))

(defun class-by-definition (matrix)
  "The name of the class that the definitions give to a gate with MATRIX, a multiple of a
unitary matrix."
  (let* ((size (array-dimension matrix 0))
         (one-in-each-row (loop for i below size
                                always (= 1 (loop for j below size
                                                  count (/= 0 (aref matrix i j))))))
         (nothing-off-the-diagonal (loop for i below size
                                         always (loop for j below size
                                                      always (or (= i j) (zerop (aref matrix i j))))))
         (largest (loop with largest = 0
                        for k below (array-total-size matrix)
                        for entry = (row-major-aref matrix k)
                        when (realp entry) do (setf largest (max largest entry))
                        finally (return largest)))
         (made-of-0-and-1 (and (plusp largest)
                               (loop for k below (array-total-size matrix)
                                     always (member (/ (row-major-aref matrix k) largest) '(0 1))))))
    (cond ((and nothing-off-the-diagonal made-of-0-and-1) 'identity-gate)
          (nothing-off-the-diagonal 'diagonal-gate)
          ((and one-in-each-row made-of-0-and-1) 'permutation-gate)
          (one-in-each-row 'monomial-gate)
          (t 'gate))))

(defun class-name-of (object)
  "The name of the class of OBJECT."
  (class-name (class-of object)))

;;; Drawn gates

(defun draw-monomial (qubits kind prng)
  "A drawn matrix on QUBITS qubits with one entry in each row: 1 for the KIND :PERMUTATION,
and for :DIAGONAL and :MONOMIAL a phase."
  (let* ((size (expt 2 qubits))
         (left (loop for i below size collect i))
         (images (loop for j below size
                       collect (if (eq :diagonal kind)
                                   j
                                   (let ((image (draw (one-of left) prng)))
                                     (setf left (remove image left))
                                     image))))
         (phases (loop repeat size
                       collect (if (eq :permutation kind) 1 (phase-of (draw-angle prng))))))
    (table size size (lambda (i j) (if (= i (nth j images)) (nth j phases) 0)))))

(defun draw-matrix (qubits prng)
  "A drawn multiple of a unitary matrix on QUBITS qubits, of any class."
  (let ((kind (draw (one-of '(:permutation :diagonal :monomial :gates :gates)) prng)))
    (scaled (draw (one-of '(1 1 3 1/2 -1 #C(0 1))) prng)
            (if (eq :gates kind)
                (loop with product = (unit-matrix (expt 2 qubits))
                      repeat (draw (integers 0 4) prng)
                      do (destructuring-bind (operation places matrix) (draw-operation qubits prng)
                           (declare (ignore operation))
                           (setf product (times (embedded matrix places qubits) product)))
                      finally (return product))
                (draw-monomial qubits kind prng)))))

(defun matrices (&optional (max-qubits 3))
  "A generator of lists of a number of qubits and a drawn matrix on them."
  (make-generator (lambda (prng)
                    (let ((qubits (draw (integers 1 max-qubits) prng)))
                      (list qubits (draw-matrix qubits prng))))
                  "drawn matrices"))

;;; ------------------------------------------------------------------
;;; The gates of the library

(defparameter *grid*
  '((1 . 0) (4/5 . 3/5) (12/13 . -5/13) (0 . 1))
  "Angles by the cosine and the sine of their half: three with a half-tangent, and the half
turn.")

(defun library-factor (name angles)
  "What the matrix of the gate NAME in the library is, divided by TEXTBOOK-MATRIX. A turn by
the angle A with cos(A/2) not 0 has 1 in place of cos(A/2)."
  (case name
    ((:sqrt-x :sqrt-swap) 2)
    ((:rx :ry :rz :u3 :ising) (let ((c (car (first angles)))) (if (zerop c) 1 (/ c))))
    (:u (reduce #'* angles :key (lambda (angle) (library-factor :rz (list angle)))))
    (t 1)))

(defun tuples (count members)
  "Every list of COUNT of MEMBERS."
  (if (zerop count)
      '(())
      (loop for member in members
            append (loop for others in (tuples (1- count) members)
                         collect (cons member others)))))

;;; Why three values settle an angle. Let T be its half-tangent, and take the other angles
;;; as fixed. The entries of the gate, and those of the textbook times LIBRARY-FACTOR, are
;;;
;;; - for a turn (:RX, :RY, :RZ, :ISING, the first angle of :U3 and each of :U), 1 and T times numbers,
;;;   so polynomials of degree 1 or less in T, since cos(A/2) is taken out;
;;; - for every other angle, numbers times 1, cos A, sin A or exp(+-i A), which are 1, 1 - T^2,
;;;   2 T and (1 +- i T)^2 over 1 + T^2, but for the 1. So they are polynomials of degree 2 or
;;;   less when multiplied by 1 + T^2.
;;;
;;; Two polynomials of degree 2 or less in each half-tangent are equal when they agree on
;;; every choice of 3 values for each. A half turn has no half-tangent, and is compared too.

(defun turn-angle-p (name position)
  "True if the angle at POSITION of the gate NAME is that of a turn, whose cosine of the half
LIBRARY-FACTOR takes out."
  (or (eq :u name)
      (and (zerop position) (member name '(:rx :ry :rz :ising :u3)))))

(defun divided-difference (points values)
  "The divided difference of VALUES at POINTS. It is 0 for a polynomial of a degree less than
the number of points minus 1."
  (if (rest points)
      (/ (- (divided-difference (rest points) (rest values))
            (divided-difference (butlast points) (butlast values)))
         (- (first (last points)) (first points)))
      (first values)))

(deftest entries-have-low-degree-in-each-half-tangent
    (:suite gate-checks
     :claim "On 6 values of one half-tangent T, with the other angles on the grid, the entries of each gate and of the textbook lie on polynomials of degree 1 for the angle of a turn, and of degree 2 when multiplied by 1 + T^2 for every other angle")
  (let* ((angles (loop for m in '(0 1/2 1/3 -1/5 2/3 -3/4)
                       collect (cons (/ (- 1 (* m m)) (+ 1 (* m m))) (/ (* 2 m) (+ 1 (* m m))))))
         (points (loop for (c . s) in angles collect (/ s c))))
    (flet ((low-degree-p (matrices degree)
             (loop for k below (array-total-size (first matrices))
                   for values = (loop for matrix in matrices collect (row-major-aref matrix k))
                   always (loop for start from 0 to (- (length points) degree 2)
                                for end = (+ start degree 2)
                                always (zerop (divided-difference (subseq points start end)
                                                                  (subseq values start end)))))))
      (loop for (name nil number) in *signatures*
            do (dotimes (position number)
                 (let ((turn (turn-angle-p name position)))
                   (dolist (others (tuples (1- number) *grid*))
                     (loop for angle in angles
                           for point in points
                           for all = (append (subseq others 0 position) (list angle)
                                             (nthcdr position others))
                           for times = (if turn 1 (+ 1 (* point point)))
                           collect (scaled times (gate-matrix
                                                  (apply #'find-gate name
                                                         (mapcar #'angle-argument all))))
                             into gates
                           collect (scaled (* times (library-factor name all))
                                           (textbook-matrix name all))
                             into textbook
                           finally (expect (low-degree-p gates (if turn 1 2))
                                           (format nil "~S, angle ~D" name position))
                                   (expect (low-degree-p textbook (if turn 1 2))
                                           (format nil "the textbook's ~S, angle ~D"
                                                   name position))))))))))

(deftest gates-equal-the-textbook-for-every-angle
    (:suite gate-checks
     :claim "Each of the 26 gates with complex rational entries has its textbook matrix times a known positive number, for 3 values of each half-tangent and the half turn. In each half-tangent T the entries are polynomials of degree 1 or less for a turn, and become polynomials of degree 2 or less when multiplied by 1 + T^2 for every other angle, so this settles every angle")
  (let ((compared 0))
    (loop for (name qubits number) in *signatures*
          do (dolist (angles (tuples number *grid*))
               (let ((gate (apply #'find-gate name (mapcar #'angle-argument angles))))
                 (incf compared)
                 (expect-equal qubits (gate-qubits gate))
                 (expect (equalp (gate-matrix gate)
                                 (scaled (library-factor name angles) (textbook-matrix name angles)))
                         (format nil "~S ~S" name angles)))))
    (expect-equal 491 compared)))

(deftest gates-have-their-classes
    (:suite gate-checks
     :claim "The gates have the classes that the documentation lists, and a gate with angles has the class of its matrix")
  (loop for (class . names) in '((identity-gate :id)
                                 (permutation-gate :x :swap :cnot :toffoli :fredkin :nand)
                                 (diagonal-gate :z :s :sdg :cz)
                                 (monomial-gate :y)
                                 (gate :h :sqrt-x :sqrt-swap))
        do (dolist (name names)
             (expect-equal class (class-name-of (find-gate name)))))
  (let ((turn '(:half-tangent 1/3)))
    (loop for (class . calls) in `((gate (:rx ,turn) (:ry ,turn) (:u ,turn 0 0) (:u3 ,turn 0 0) (:ising ,turn)
                                    (:u-theta ,turn) (:u2 0 ,turn 0 0)
                                    (:barenco 0 0 ,turn) (:deutsch ,turn))
                                   (monomial-gate (:rx :half-turn) (:ry :half-turn) (:ising :half-turn)
                                    (:u :half-turn 0 0) (:u3 :half-turn 0 0) (:barenco 0 0 (:half-tangent 1)))
                                   (diagonal-gate (:phase ,turn) (:rz ,turn) (:u 0 ,turn 0) (:u3 0 ,turn 0) (:u2 ,turn 0 ,turn 0)
                                    (:barenco 0 ,turn 0) (:deutsch 0))
                                   (permutation-gate (:deutsch (:half-tangent 1)))
                                   (identity-gate (:phase 0) (:rx 0) (:rz 0) (:u 0 0 0) (:ising 0)))
          do (dolist (call calls)
               (expect (eq class (class-name-of (apply #'find-gate call))) (format nil "~S" call))))))

(deftest gates-are-made-once
    (:suite gate-checks
     :claim "A gate without angles is the same object at every call, a gate is a name of itself, and every name of GATE-NAMES has a method and its number of angles")
  (loop for (name nil number) in *signatures*
        do (expect-equal number (gate-angle-count name))
           (when (zerop number)
             (expect (eq (find-gate name) (find-gate name)) (format nil "~S" name))))
  (let ((gate (find-gate :rx '(:half-tangent 1/2))))
    (expect (eq gate (find-gate gate)))
    (expect-equal 0 (gate-angle-count gate)))
  (expect (search "3 qubits" (prin1-to-string (find-gate :toffoli))) "it prints its size")
  (expect (search "1 qubit" (prin1-to-string (find-gate :x))) "and in the singular"))

(deftest classes-are-a-lattice
    (:suite gate-checks
     :claim "The five classes are ordered as documented: IDENTITY-GATE is under DIAGONAL-GATE and PERMUTATION-GATE, both are under MONOMIAL-GATE, and that is under GATE")
  (let ((below '((gate gate monomial-gate diagonal-gate permutation-gate identity-gate)
                 (monomial-gate monomial-gate diagonal-gate permutation-gate identity-gate)
                 (diagonal-gate diagonal-gate identity-gate)
                 (permutation-gate permutation-gate identity-gate)
                 (identity-gate identity-gate))))
    (loop for (above . members) in below
          do (loop for (class) in below
                   do (expect-equal (and (member class members) t)
                                    (and (subtypep class above) t))))))

;;; ------------------------------------------------------------------
;;; Drawn gates

(deftest made-gates-have-their-matrix-and-class
    (:suite gate-checks :trials 300 :evidence (:max-failure-rate 1/50)
     :claim "MAKE-GATE on a drawn multiple of a unitary matrix gives a gate with that very matrix, of the class that the definitions give, with at most 4 terms on two qubits and 16 on three")
  (with-factors ((drawn (matrices)))
    (destructuring-bind (qubits matrix) drawn
      (let ((gate (make-gate matrix)))
        (observe :class (class-name-of gate))
        (expect-equal qubits (gate-qubits gate))
        (expect (equalp matrix (gate-matrix gate)))
        (expect-equal (class-by-definition matrix) (class-name-of gate))
        (expect (<= (length (linear-map-terms (gate-map gate))) (expt 4 (1- qubits))))))))

(deftest matrices-become-few-terms
    (:suite gate-checks
     :claim "MAKE-GATE writes the textbook matrices of CNOT, CZ, TOFFOLI, NAND and a turn of two qubits as sums of 2 products, those of SWAP and its root as 4, and that of FREDKIN as 5. A control adds one term or none")
  (loop for (terms . names) in '((1 :id :h) (2 :cnot :cz :toffoli :nand) (4 :swap :sqrt-swap) (5 :fredkin))
        do (dolist (name names)
             (let ((made (make-gate (textbook-matrix name '()))))
               (expect (= terms (length (linear-map-terms (gate-map made)))) (format nil "~S" name))
               (expect (= terms (length (linear-map-terms (gate-map (find-gate name)))))
                       (format nil "~S by name" name)))))
  (expect-equal 2 (length (linear-map-terms (gate-map (find-gate :ising '(:half-tangent 1/3))))))
  (expect-equal '(()) (linear-map-terms (gate-map (make-gate (unit-matrix 8)))))
  (loop for (name terms) in '((:id 1) (:x 2) (:cnot 2) (:toffoli 2) (:nand 3) (:swap 5) (:fredkin 5))
        do (expect-equal terms (length (linear-map-terms
                                        (gate-map (controlled-gate
                                                   (make-gate (textbook-matrix name '())))))))))

(deftest adjoints-undo-gates-and-keep-the-class
    (:suite gate-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "GATE-ADJOINT has the adjoint matrix, GATE-CONJUGATE has the conjugate one, and both have the class of the gate, for drawn gates")
  (with-factors ((drawn (matrices)))
    (let* ((matrix (second drawn))
           (gate (make-gate matrix))
           (adjoint (gate-adjoint gate))
           (conjugate (gate-conjugate gate)))
      (expect (equalp (dagger matrix) (gate-matrix adjoint)))
      (expect-equal (class-name-of gate) (class-name-of adjoint))
      (expect (equalp (table (array-dimension matrix 0) (array-dimension matrix 1)
                             (lambda (i j) (conjugate (aref matrix i j))))
                      (gate-matrix conjugate)))
      (expect-equal (class-name-of gate) (class-name-of conjugate))
      (expect-equal 'identity-gate (class-name-of (make-gate (times (gate-matrix adjoint) matrix)))))))

(deftest controls-keep-the-class
    (:suite gate-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "CONTROLLED-GATE has the unitary matrix with 1 before it, and the class of the gate, for drawn gates whose unitary matrix is rational, and refuses as inexact those that need another root than that of 2")
  (with-factors ((drawn (matrices 2)) (controls (integers 1 2)))
    (let* ((matrix (second drawn))
           (gate (make-gate matrix))
           (factor (aref (times (dagger matrix) matrix) 0 0))
           (root (/ (isqrt (numerator factor)) (isqrt (denominator factor))))
           (half (/ factor 2))
           (half-root (/ (isqrt (numerator half)) (isqrt (denominator half)))))
      (observe :exact (= factor (* root root)))
      (cond ((= factor (* root root))
             (let ((controlled (controlled-gate gate controls)))
               (expect-equal (+ controls (gate-qubits gate)) (gate-qubits controlled))
               (expect (equalp (controlled (scaled (/ root) matrix) controls)
                               (gate-matrix controlled)))
               (expect-equal (class-name-of gate) (class-name-of controlled))
               (expect-equal (class-by-definition (gate-matrix controlled))
                             (class-name-of controlled))))
            ;; Its matrix is compared in root-two.lisp.
            ((= half (* half-root half-root))
             (expect-equal (class-name-of gate) (class-name-of (controlled-gate gate controls))))
            (t (expect-signals inexact-operation (controlled-gate gate controls)))))))

(deftest products-stay-in-the-class
    (:suite gate-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "The product of two gates of one class has that class or one under it, for drawn permutations, diagonal matrices and matrices with one entry in each row")
  (with-factors ((kind (one-of '(:permutation :diagonal :monomial))) (qubits (integers 1 3))
                 (seed (integers 0 100000)))
    (let* ((prng (make-prng seed))
           (product (times (draw-monomial qubits kind prng) (draw-monomial qubits kind prng))))
      (expect (typep (make-gate product)
                     (ecase kind
                       (:permutation 'permutation-gate)
                       (:diagonal 'diagonal-gate)
                       (:monomial 'monomial-gate)))))))

(deftest classes-say-what-a-gate-does-to-states
    (:suite gate-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "After a drawn quantum circuit, a DIAGONAL-GATE leaves the probability of every basis state as it was. A MONOMIAL-GATE, and no other gate, takes every basis state to a basis state, and a PERMUTATION-GATE takes |+...+> to itself, as another MONOMIAL-GATE does only when the rows of its matrix have one sum")
  (with-factors ((drawn (matrices)) (seed (integers 0 100000)))
    (destructuring-bind (qubits matrix) drawn
      (let* ((gate (make-gate matrix))
             (operation (cons gate (loop for q below qubits collect q)))
             (prng (make-prng seed))
             (quantum-circuit (loop repeat 4 collect (first (draw-operation qubits prng))))
             (basis (tuples qubits '(0 1))))
        (flet ((counts (quantum-register)
                 (loop for bits in basis
                       collect (probability (quantum-register-hyperlattice quantum-register)
                                            (basis-event quantum-register bits))))
               (after (quantum-circuit)
                 (run-quantum-circuit (make-quantum-register qubits) quantum-circuit)))
          (observe :class (class-name-of gate))
          (when (typep gate 'diagonal-gate)
            (expect-equal (counts (after quantum-circuit))
                          (counts (after (append quantum-circuit (list operation))))))
          (expect-equal (typep gate 'monomial-gate)
                        (loop for bits in basis
                              for flips = (loop for q below qubits
                                                for bit in bits
                                                when (= 1 bit) collect (list :x q))
                              always (and (member 1 (counts (after (append flips (list operation)))))
                                          t)))
          (let ((all-h (loop for q below qubits collect (list :h q))))
            (when (typep gate 'permutation-gate)
              (expect (equalp (state-of (after all-h))
                              (state-of (after (append all-h (list operation)))))))
            (when (and (typep gate 'monomial-gate) (not (typep gate 'permutation-gate)))
              (let ((entries (loop for i below (expt 2 qubits)
                                   collect (loop for j below (expt 2 qubits) sum (aref matrix i j)))))
                (expect-equal (every (lambda (entry) (= entry (first entries))) entries)
                              (equalp (state-of (after all-h))
                                      (state-of (after (append all-h (list operation))))))))))))))

;;; ------------------------------------------------------------------
;;; Gates that a user adds

(defparameter *mixer* (make-gate #2A((3 #C(0 4)) (#C(0 4) 3)))
  "A gate of the tests: 3 + 4i X, which is 5 times a unitary matrix.")

(defmethod find-gate ((name (eql 'mixer)) &rest angles)
  "The gate *MIXER*."
  (declare (ignore angles))
  *mixer*)

(defmethod gate-angle-count ((name (eql 'shift)))
  "One number, which is no angle here."
  1)

(defmethod find-gate ((name (eql 'shift)) &rest angles)
  "Add the integer in ANGLES to the number that two qubits hold, modulo 4."
  (make-gate (apply #'moves (loop for j below 4 collect (mod (+ j (first angles)) 4)))))

(deftest one-method-adds-a-gate
    (:suite gate-checks
     :claim "A gate that a method on FIND-GATE adds works in a quantum circuit, under controls and as an object, on any qubits of a quantum register, and so does one with a number of its own")
  (let ((unitary (rows '(3/5 #C(0 4/5)) '(#C(0 4/5) 3/5))))
    (flet ((matrix (operation count)
             (whole-matrix (cdr (first (operation-maps operation count))) count)))
      (expect (equalp (scaled 5 (embedded unitary '(2) 3)) (matrix '(mixer 2) 3)))
      (expect (equalp (matrix '(mixer 2) 3) (matrix (list *mixer* 2) 3)))
      (expect (equalp (embedded (controlled unitary) '(2 0) 3)
                      (matrix '(:controlled (2) (mixer 0)) 3)))
      (expect (equalp (embedded (controlled unitary 2) '(2 1 0) 3)
                      (matrix (list :controlled '(2 1) (list *mixer* 0)) 3)))
      (expect (equalp (embedded (moves 3 0 1 2) '(2 0) 3) (matrix '(shift 2 0 3) 3)))
      (expect (equalp (embedded (controlled (moves 1 2 3 0)) '(1 2 0) 3)
                      (matrix '(:controlled (1) (shift 2 0 1)) 3)))
      (let ((quantum-register (run-quantum-circuit (make-quantum-register 3) (list '(shift 0 2 3) (list *mixer* 1)))))
        (expect-equal '(9/25 16/25)
                      (loop for bits in '((1 0 1) (1 1 1))
                            collect (probability (quantum-register-hyperlattice quantum-register)
                                                 (basis-event quantum-register bits)))))))
  (expect-equal 'permutation-gate (class-name-of (find-gate 'shift 1)))
  (expect (not (member 'mixer (gate-names))) "GATE-NAMES lists the gates of the library"))

(deftest wrong-gates-are-refused
    (:suite gate-checks
     :claim "MAKE-GATE refuses what is no matrix of a gate, FIND-GATE a wrong name or number of angles, CONTROLLED-GATE a wrong number of controls, and an operation reports itself")
  (dolist (matrix (list 1 '((1 0) (0 1)) #(1 0) #2A((1)) (make-array '(0 0)) (make-array '(2 3) :initial-element 0)
                        (unit-matrix 3) #2A((1 0) (0 0)) #2A((0 0) (0 0)) #2A((1 1) (0 1))
                        #2A((1 0) (0 2)) #2A((1 0) (0 :one))
                        (controlled #2A((2 0) (0 2)))))
    (let ((condition (handler-case (progn (make-gate matrix) nil)
                       (operation-error (c) c))))
      (expect condition (format nil "~S is refused" matrix))
      (expect (not (typep condition 'inexact-operation)) (format nil "~S is not inexact" matrix))
      (expect (eq matrix (operation-error-operation condition)))))
  (dolist (matrix '(#2A((1.0 0) (0 1)) #2A((1 0) (0 #C(0.0 1.0)))))
    (expect-signals inexact-operation (make-gate matrix)))
  (dolist (call '((:frob) (3) (nil) (:x 0) (:rx) (:rx 0 0) (:rx :pi) (:u3 0 0)))
    (let ((condition (handler-case (progn (apply #'find-gate call) nil)
                       (operation-error (c) c))))
      (expect (and condition (not (typep condition 'inexact-operation))) (format nil "~S" call))))
  (dolist (call '((:rx 1) (:u3 0 0.5 0)))
    (expect-signals inexact-operation (apply #'find-gate call)))
  (dolist (controls '(0 -1 1/2 nil))
    (expect-signals operation-error (controlled-gate (find-gate :x) controls)))
  (expect-signals inexact-operation (controlled-gate (find-gate :rx '(:half-tangent 2))))
  (dolist (operation (list (list *mixer*) (list *mixer* 0 1) (list *mixer* 3) '(shift 0 1) '(shift 0)
                           '(:rx 0 1/2) '(:controlled (0) (:rx 1 (:half-tangent 2))) (list :controlled '(0) (list *mixer* 0))))
    (let ((condition (handler-case (progn (operation-maps operation 3) nil)
                       (operation-error (c) c))))
      (expect condition (format nil "~S is refused" operation))
      (expect (eq operation (operation-error-operation condition))
              (format nil "~S is what the condition names" operation)))))
