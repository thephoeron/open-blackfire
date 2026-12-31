;;;; tests/system.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Tests of the virtual quantum system, which answers to the names of PROTOCOL-PHI. Those are written with
;;; their package here, PHI.

(defsuite system-checks :parent all
  :documentation "The virtual quantum system as a quantum register and as a quantum system of
PROTOCOL-PHI.")

(deftest one-class-is-a-quantum-register-and-a-quantum-system
    (:suite system-checks
     :claim "A virtual quantum system is an instance of QUANTUM-REGISTER and of PROTOCOL-PHI's QUANTUM-SYSTEM, its class has the metaclass of PROTOCOL-PHI, and what works on a quantum register works on it")
  (let ((system (make-virtual-quantum-system 2 :seed 1)))
    (expect (typep system 'quantum-register) "it is a quantum register")
    (expect (typep system 'phi:quantum-system) "it is a quantum system")
    (expect (typep (class-of system) 'phi:blackfire-class) "its class is a BLACKFIRE-CLASS")
    (expect (eq system (run-quantum-circuit system '((:h 0) (:cnot 0 1)))) "RUN-QUANTUM-CIRCUIT returns it")
    (expect (equalp #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
                    (density-matrix (quantum-register-hyperlattice system)))
            "and it is in a Bell state")))

(deftest a-derived-function-is-a-function
    (:suite system-checks
     :claim "An instance of a class under DERIVED-FUNCTION is a function that can be called, and it knows its base")
  (let ((function (make-instance 'blackfire/system::adjoint-function :base #'phi:pauli-x))
        (system (make-virtual-quantum-system 1)))
    (expect (functionp function) "it is a function")
    (expect (eq system (funcall function system 0)) "it can be called, and returns the system")
    (expect-equal '(1 1) (multiple-value-list (phi:measure system 0)))
    (expect (eq #'phi:pauli-x (blackfire/system::derived-function-base function)) "it knows its base")))

;;; ------------------------------------------------------------------
;;; The reference: the matrices that PROTOCOL-PHI's documentation gives, written out apart from the library
;;;
;;; Entries are numbers or the polynomials of root-two.lisp, and an angle is the cons of the cosine and the
;;; sine of its half, as in quantum-register.lisp.

(defun three-turns-matrix (theta phi lamda)
  "RZ(PHI) RY(THETA) RZ(LAMDA), as PROTOCOL-PHI documents U. THETA can be a matrix in place of an angle."
  (poly-times (textbook-matrix :rz (list phi))
              (poly-times (if (arrayp theta) theta (textbook-matrix :ry (list theta)))
                          (textbook-matrix :rz (list lamda)))))

(defparameter *phi-gates*
  (flet ((textbook (name) (lambda (&rest angles) (textbook-matrix name angles)))
         (root-two (name) (lambda () (root-two-matrix name)))
         (with-control (name) (lambda (&rest angles) (controlled (textbook-matrix name angles)))))
    (list (list 'phi:id 1 0 (textbook :id))
          (list 'phi:pauli-x 1 0 (textbook :x))
          (list 'phi:qnot 1 0 (textbook :x))
          (list 'phi:pauli-y 1 0 (textbook :y))
          (list 'phi:pauli-z 1 0 (textbook :z))
          (list 'phi:hadamard 1 0 (root-two :h))
          (list 'phi:square-root-of-not 1 0 (textbook :sqrt-x))
          (list 'phi:pi/4 1 0 (textbook :s))
          (list 'phi:sdg 1 0 (textbook :sdg))
          (list 'phi:pi/8 1 0 (root-two :t))
          (list 'phi:t-dagger 1 0 (root-two :tdg))
          (list 'phi:rotation 1 1 (textbook :phase))
          (list 'phi:u-theta 1 1 (textbook :u-theta))
          (list 'phi:u2 1 4 (textbook :u2))
          (list 'phi:u[0] 1 1 (lambda (gamma) (declare (ignore gamma)) (unit-matrix 2)))
          (list 'phi:u[1] 1 1 (textbook :phase))
          (list 'phi:u[2] 1 2 (lambda (phi lamda)
                                (three-turns-matrix (poly-scaled *half-root* (rows '(1 -1) '(1 1)))
                                                    phi lamda)))
          (list 'phi:u[3] 1 3 #'three-turns-matrix)
          (list 'phi:u 1 3 #'three-turns-matrix)
          (list 'phi:r[x] 1 1 (textbook :rx))
          (list 'phi:r[y] 1 1 (textbook :ry))
          (list 'phi:r[z] 1 1 (textbook :rz))
          (list 'phi:cnot 2 0 (textbook :cnot))
          (list 'phi:controlled-pauli-x 2 0 (with-control :x))
          (list 'phi:controlled-pauli-y 2 0 (with-control :y))
          (list 'phi:controlled-pauli-z 2 0 (with-control :z))
          (list 'phi:controlled-hadamard 2 0 (root-two :ch))
          (list 'phi:controlled-phase 2 1 (with-control :phase))
          (list 'phi:swap 2 0 (textbook :swap))
          (list 'phi:sqrt-swap 2 0 (textbook :sqrt-swap))
          (list 'phi:ising 2 1 (textbook :ising))
          (list 'phi:b[3] 2 3 (textbook :barenco))
          (list 'phi:toffoli 3 0 (textbook :toffoli))
          (list 'phi:fredkin 3 0 (textbook :fredkin))
          (list 'phi:nand 3 0 (textbook :nand))
          (list 'phi:d-theta 3 1 (textbook :deutsch))))
  "Each of the 36 gates of PROTOCOL-PHI, with its numbers of qubits and of angles, and a function of the
angles that returns its unitary matrix.")

(defparameter *phi-other-names*
  '((phi:unitary phi:u) (phi:x phi:pauli-x) (phi:quantum-not phi:pauli-x) (phi:y phi:pauli-y) (phi:z phi:pauli-z)
    (phi:controlled-not phi:cnot) (phi:srn phi:square-root-of-not) (phi:h phi:hadamard)
    (phi:cphase phi:controlled-phase) (phi:t-gate phi:pi/8) (phi:adjoint-pi/8 phi:t-dagger)
    (phi:tdg phi:t-dagger) (phi:s-gate phi:pi/4) (phi:s-dagger phi:sdg) (phi:adjoint-pi/4 phi:sdg)
    (phi:square-root-of-swap phi:sqrt-swap) (phi:cx phi:controlled-pauli-x) (phi:cy phi:controlled-pauli-y)
    (phi:cz phi:controlled-pauli-z) (phi:ch phi:controlled-hadamard) (phi:ccnot phi:toffoli)
    (phi:cswap phi:fredkin) (phi:deutsch phi:d-theta) (phi:barenco phi:b[3])
    (phi:m phi:measure) (phi:ndm phi:non-demolition-measurement))
  "The other names of PROTOCOL-PHI, each with the name that it stands for.")

(defparameter *phi-functors*
  '(phi:adjoint phi:controlled phi:double-controlled phi:controlled-adjoint phi:hermitian phi:doubled)
  "The functors of PROTOCOL-PHI that have a method.")

(defun sparse-times (a b)
  "The product of the matrices A and B of polynomials, fast when most entries of A are 0."
  (let* ((size (array-dimension a 0))
         (product (make-array (list size size) :initial-element 0)))
    (dotimes (i size product)
      (dotimes (k size)
        (unless (poly= 0 (aref a i k))
          (dotimes (j size)
            (unless (eql 0 (aref b k j))
              (setf (aref product i j)
                    (poly+ (aref product i j) (poly* (aref a i k) (aref b k j)))))))))))

(defun quantum-circuit-matrix (quantum-circuit count)
  "The product of the matrices of the operations of QUANTUM-CIRCUIT, all gates, on COUNT qubits."
  (loop with product = (unit-matrix (expt 2 count))
        for operation in quantum-circuit
        do (setf product (sparse-times (operation-matrix operation count) product))
        finally (return product)))

(defun same-but-for-size-p (a b)
  "True if the matrix A is a positive number times the matrix B, so that their phases are the same."
  (let* ((k (loop for index from 0
                  unless (poly= 0 (row-major-aref b index)) return index))
         (left (row-major-aref a k))
         (right (row-major-aref b k))
         (ratio (poly* left (poly-conjugate right))))
    (and (equal (array-dimensions a) (array-dimensions b))
         (poly= ratio (poly-conjugate ratio))
         (plusp (poly-value ratio))
         (loop for index below (array-total-size a)
               always (poly= (poly* left (row-major-aref b index))
                             (poly* right (row-major-aref a index)))))))

(defun poly-conjugated (matrix)
  "MATRIX with the complex conjugate of each entry."
  (table (array-dimension matrix 0) (array-dimension matrix 1)
         (lambda (i j) (poly-conjugate (aref matrix i j)))))

(defun kronecker (a b)
  "The matrix that does A to the qubits on the left and B to those on the right."
  (let ((size (array-dimension b 0)))
    (table (* size (array-dimension a 0)) (* size (array-dimension a 0))
           (lambda (i j)
             (poly* (aref a (floor i size) (floor j size)) (aref b (mod i size) (mod j size)))))))

(defun off-diagonal-matrix (matrix)
  "[[0, MATRIX], [MATRIX*, 0]], the Hermitian matrix of Harrow, Hassidim and Lloyd."
  (let ((size (array-dimension matrix 0)))
    (table (* 2 size) (* 2 size)
           (lambda (i j)
             (cond ((and (< i size) (>= j size)) (aref matrix i (- j size)))
                   ((and (>= i size) (< j size)) (poly-conjugate (aref matrix j (- i size))))
                   (t 0))))))

;;; A call is a list of a function, the list of its arguments after the system, the list of the qubits that it is
;;; about, and its matrix on them.

(defun draw-call (free prng)
  "A drawn gate of PROTOCOL-PHI on the first of the qubits FREE, as a call, and the qubits that are left."
  (destructuring-bind (name arity number matrix)
      (draw (one-of (remove-if (lambda (gate) (> (second gate) (length free))) *phi-gates*)) prng)
    (let ((qubits (subseq free 0 arity))
          (angles (loop repeat number collect (draw-angle prng))))
      (values (list (fdefinition name) (append qubits (mapcar #'angle-argument angles)) qubits
                    (apply matrix angles))
              (nthcdr arity free)))))

(defun with-functor (functor call free)
  "The CALL with FUNCTOR, a keyword, and the qubits that are left of FREE, or CALL when there are too few."
  (destructuring-bind (function arguments qubits matrix) call
    (flet ((with-controls (count new arguments matrix)
             (if (> count (length free))
                 (values call free)
                 (let ((controls (subseq free 0 count)))
                   (values (list new (funcall arguments controls) (append controls qubits)
                                 (controlled matrix count))
                           (nthcdr count free))))))
      (ecase functor
        (:adjoint (values (list (phi:adjoint function) arguments qubits (poly-dagger matrix)) free))
        (:one-control
         (with-controls 1 (phi:controlled function) (lambda (controls) (append controls arguments)) matrix))
        (:two-controls
         (with-controls 2 (phi:controlled function 2) (lambda (controls) (append controls arguments)) matrix))
        (:listed-control
         (with-controls 1 (phi:controlled function) (lambda (controls) (cons controls arguments)) matrix))
        (:listed-controls
         (with-controls 2 (phi:controlled function) (lambda (controls) (cons controls arguments)) matrix))
        (:double-controlled
         (with-controls 2 (phi:double-controlled function) (lambda (controls) (append controls arguments)) matrix))
        (:controlled-adjoint
         (with-controls 1 (phi:controlled-adjoint function) (lambda (controls) (append controls arguments))
           (poly-dagger matrix)))
        (:hermitian
         (if free
             (values (list (phi:hermitian function) (cons (first free) arguments)
                           (cons (first free) qubits) (off-diagonal-matrix matrix))
                     (rest free))
             (values call free)))
        (:doubled
         (let ((count (length qubits)))
           (if (> count (length free))
               (values call free)
               (let ((partners (subseq free 0 count)))
                 (values (list (phi:doubled function) (cons (mapcar #'list qubits partners) arguments)
                               (append qubits partners) (kronecker matrix (poly-conjugated matrix)))
                         (nthcdr count free))))))))))

(defparameter *functor-forms*
  '(:adjoint :one-control :two-controls :listed-control :listed-controls :double-controlled :controlled-adjoint
    :hermitian :doubled)
  "The functors, with each way to give controls.")

(defun calls (count depth)
  "A generator of lists of a call on COUNT qubits and the functors that it has, DEPTH at most."
  (make-generator
   (lambda (prng)
     (multiple-value-bind (call free) (draw-call (draw-qubits count count prng) prng)
       (let ((functors (loop repeat (draw (integers 0 depth) prng)
                             collect (draw (one-of *functor-forms*) prng))))
         (dolist (functor functors)
           (multiple-value-setq (call free) (with-functor functor call free)))
         (list call functors))))
   "calls of functions with functors"))

(defun call-quantum-circuit (system call)
  "The operations that the CALL would do to SYSTEM."
  (apply #'function-quantum-circuit system (first call) (second call)))

(defun call-is-right-p (system call count)
  "True if the operations of CALL on SYSTEM, of COUNT qubits, have its matrix, phase included."
  (same-but-for-size-p (quantum-circuit-matrix (call-quantum-circuit system call) count)
                       (embedded (fourth call) (third call) count)))

;;; ------------------------------------------------------------------
;;; The interface

(defun phi-functions ()
  "The generic functions that PROTOCOL-PHI exports, as a list of symbols."
  (let ((names '()))
    (do-external-symbols (symbol "PROTOCOL-PHI" names)
      (when (and (fboundp symbol) (typep (fdefinition symbol) 'generic-function))
        (push symbol names)))))

(deftest every-function-of-the-interface-is-covered
    (:suite system-checks
     :claim "PROTOCOL-PHI has 71 generic functions. 36 gates, 2 measurements, 26 other names and 6 functors have a method for a virtual quantum system, and only QUANTUM-CHAOTIC has none, so that a call signals an error. The gates have methods on the class itself")
  (let ((covered (append (mapcar #'first *phi-gates*) (mapcar #'first *phi-other-names*) *phi-functors*
                         '(phi:measure phi:non-demolition-measurement)))
        (system (make-virtual-quantum-system 1)))
    (expect-equal 71 (length (phi-functions)))
    (expect-equal 36 (length *phi-gates*))
    (expect-equal 26 (length *phi-other-names*))
    (expect-equal 70 (length covered))
    (expect-equal '(phi:quantum-chaotic) (set-difference (phi-functions) covered))
    (expect-equal '() (set-difference covered (phi-functions)))
    (loop for (name arity number) in *phi-gates*
          for others = (make-list (+ arity number) :initial-element (find-class t))
          do (expect (find-method (fdefinition name) '() (cons (find-class 'virtual-quantum-system) others) nil)
                     (format nil "~S has a method" name)))
    (expect-signals error (phi:quantum-chaotic #'phi:h))
    (expect-signals error (phi:quantum-chaotic #'phi:h system 0))))

(deftest system-package-api
    (:suite system-checks
     :claim "BLACKFIRE/SYSTEM exports the names that its documentation lists, each with a docstring, and shares none with PROTOCOL-PHI or BLACKFIRE/QUANTUM-REGISTER")
  (let ((names '()))
    (do-external-symbols (symbol "BLACKFIRE/SYSTEM") (push symbol names))
    (expect-equal '("FUNCTION-QUANTUM-CIRCUIT" "MAKE-VIRTUAL-QUANTUM-SYSTEM" "SYSTEM-ANGLE-TOLERANCE" "VIRTUAL-QUANTUM-SYSTEM")
                  (sort (mapcar #'symbol-name names) #'string<))
    (dolist (name '(function-quantum-circuit make-virtual-quantum-system system-angle-tolerance))
      (expect (documentation name 'function) (format nil "~S has a docstring" name)))
    (expect (documentation 'virtual-quantum-system 'type) "the class has a docstring")
    (expect (documentation (find-package "BLACKFIRE/SYSTEM") t) "the package has a docstring")
    (dolist (name names)
      (dolist (package '("PROTOCOL-PHI" "BLACKFIRE/QUANTUM-REGISTER"))
        (expect (not (eq :external (nth-value 1 (find-symbol (symbol-name name) package))))
                (format nil "~S is no name of ~A" name package))))))

;;; ------------------------------------------------------------------
;;; Gates

(deftest phi-gates-have-their-documented-matrices
    (:suite system-checks
     :claim "Each of the 36 gates of PROTOCOL-PHI has the matrix that its documentation gives, or that of QGAME for U-THETA and U2 and of OpenQASM's header for U[0], phase included, for three choices of angles, and returns the system")
  (let ((system (make-virtual-quantum-system 3)))
    (loop for (name arity number matrix) in *phi-gates*
          for qubits = (subseq '(2 0 1) 0 arity)
          do (loop for angles in '(((3/5 . 4/5) (5/13 . -12/13) (0 . 1) (4/5 . 3/5))
                                   ((0 . 1) (4/5 . -3/5) (15/17 . 8/17) (1 . 0))
                                   ((3/5 . -4/5) (0 . 1) (3/5 . 4/5) (5/13 . 12/13)))
                   for given = (subseq angles 0 number)
                   for arguments = (append qubits (mapcar #'angle-argument given))
                   do (expect (call-is-right-p system
                                               (list (fdefinition name) arguments qubits (apply matrix given))
                                               3)
                              (format nil "~S ~S" name arguments))
                      (expect (eq system (apply name system arguments)) (format nil "~S returns it" name))))))

(deftest other-names-do-the-same
    (:suite system-checks
     :claim "Each of the 24 other names of a gate does the operations of the name that it stands for, and M and NDM measure")
  (let ((system (make-virtual-quantum-system 3)))
    (loop for (other name) in *phi-other-names*
          for (nil arity number) = (assoc name *phi-gates*)
          when arity
            do (let ((arguments (append (subseq '(2 0 1) 0 arity)
                                        (subseq '((:half-tangent 1/2) (:half-tangent 1/3) :half-turn) 0 number))))
                 (expect-equal (apply #'function-quantum-circuit system (fdefinition name) arguments)
                               (apply #'function-quantum-circuit system (fdefinition other) arguments)
                               :description (format nil "~S" other)))))
  (dolist (measure (list #'phi:m #'phi:ndm))
    (let ((system (make-virtual-quantum-system 2)))
      (phi:x system 1)
      (expect-equal '(#*01 1) (multiple-value-list (funcall measure system '(0 1))) :test #'equalp)
      (expect-equal '(1 1) (multiple-value-list (funcall measure system 1))))))

(deftest programs-do-what-their-quantum-circuits-do
    (:suite system-checks :trials 100 :evidence (:max-failure-rate 1/30)
     :claim "Up to 8 drawn calls on 3 qubits, with functors or without, bring a system to the state that the product of their matrices gives, one call at a time and as one quantum circuit on a plain quantum register")
  (with-factors ((drawn (make-generator (lambda (prng)
                                          (loop repeat (draw (integers 1 8) prng)
                                                collect (first (draw (calls 3 1) prng))))
                                        "programs")))
    (let ((system (make-virtual-quantum-system 3))
          (whole (unit-matrix 8)))
      (flet ((program (system)
               (dolist (call drawn)
                 (apply (first call) system (second call)))))
        (let ((quantum-circuit (function-quantum-circuit system #'program)))
          (expect (equal-states-p (quantum-register-hyperlattice (make-quantum-register 3)) (quantum-register-hyperlattice system))
                  "writing down leaves the system as it was")
          (program system)
          (dolist (call drawn)
            (setf whole (sparse-times (embedded (fourth call) (third call) 3) whole)))
          (expect (same-matrices-p
                   (table 8 8 (lambda (i j) (poly* (aref whole i 0) (poly-conjugate (aref whole j 0)))))
                   (state-of system))
                  "the state is that of the matrices")
          (expect (equal-states-p (quantum-register-hyperlattice system)
                                  (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 3) quantum-circuit)))
                  "the quantum circuit does the same to a quantum register"))))))

;;; ------------------------------------------------------------------
;;; Functors

(deftest functors-have-their-matrices
    (:suite system-checks :trials 200 :evidence (:max-failure-rate 1/50)
     :claim "A drawn gate of PROTOCOL-PHI with up to 3 functors in any order, on 5 qubits, has the matrix that their definitions give, phase included: the conjugate transpose for ADJOINT, 1 on the rest of the diagonal for controls, given one by one or as a list, [[0, U], [U*, 0]] for HERMITIAN, and U times its complex conjugate on the partners for DOUBLED")
  (with-factors ((drawn (calls 5 3)))
    (destructuring-bind (call functors) drawn
      (observe :functors (length functors))
      (let ((right (call-is-right-p (make-virtual-quantum-system 5) call 5)))
        (expect right (format nil "~S of ~S" functors (first call)))))))

(deftest functors-work-on-every-gate
    (:suite system-checks
     :claim "Each functor, with each way to give controls, has the matrix of its definition on each of the 30 gates with one or two qubits")
  (let ((system (make-virtual-quantum-system 4)))
    (loop for (name arity number matrix) in *phi-gates*
          for qubits = (subseq '(2 0) 0 (min 2 arity))
          for angles = (subseq '((3/5 . 4/5) (5/13 . -12/13) (0 . 1) (4/5 . 3/5)) 0 number)
          when (< arity 3)
            do (dolist (functor *functor-forms*)
                 (expect (call-is-right-p
                          system
                          (with-functor functor
                            (list (fdefinition name) (append qubits (mapcar #'angle-argument angles)) qubits
                                  (apply matrix angles))
                            (set-difference '(0 1 2 3) qubits))
                          4)
                         (format nil "~S of ~S" functor name))))))

(deftest functors-take-programs
    (:suite system-checks
     :claim "A Fourier transform on 3 qubits, written in the names of PROTOCOL-PHI with a list of qubits as its argument, has the matrix of its definition, and so have its adjoint and the one with a control, given by itself or in a list")
  (labels ((fourier (system qubits)
             (loop for (qubit . later) on qubits
                   do (phi:h system qubit)
                      (loop for other in later
                            for part = 1/2 then (/ part 2)
                            do (phi:cphase system other qubit (list :pi part))))
             (phi:swap system (first qubits) (first (last qubits))))
           (power (j k)
             "e^(2 pi i J K/8), over the root of 8."
             (loop with product = (poly* 1/2 *half-root*)
                   repeat (mod (* j k) 8)
                   do (setf product (poly* product *x*))
                   finally (return product))))
    (let ((system (make-virtual-quantum-system 4))
          (matrix (table 8 8 #'power)))
      (loop for (function arguments qubits matrix)
              in (list (list #'fourier '((0 1 2)) '(0 1 2) matrix)
                       (list (phi:adjoint #'fourier) '((0 1 2)) '(0 1 2) (poly-dagger matrix))
                       (list (phi:controlled #'fourier) '(3 (0 1 2)) '(3 0 1 2) (controlled matrix))
                       (list (phi:controlled #'fourier) '((3) (0 1 2)) '(3 0 1 2) (controlled matrix))
                       (list (phi:hermitian #'fourier) '(3 (0 1 2)) '(3 0 1 2) (off-diagonal-matrix matrix)))
            do (expect (call-is-right-p system (list function arguments qubits matrix) 4)
                       (format nil "~S ~S" function arguments))))))

(deftest functors-know-their-base
    (:suite system-checks
     :claim "The adjoint of an adjoint is the function itself, a Hermitian function is its own adjoint, no control at all is the function itself, and DOUBLED moves the qubits and not an angle that is an integer")
  (let ((system (make-virtual-quantum-system 3))
        (hermitian (phi:hermitian #'phi:pi/8)))
    (expect (eq #'phi:pi/8 (phi:adjoint (phi:adjoint #'phi:pi/8))))
    (expect (eq hermitian (phi:adjoint hermitian)))
    (expect-equal '((:swap 1 2)) (function-quantum-circuit system (phi:controlled #'phi:swap) '() 1 2))
    (expect-equal (function-quantum-circuit system (phi:controlled #'phi:swap 1) 0 1 2)
                  (function-quantum-circuit system (phi:controlled #'phi:swap) '(0) 1 2))
    (expect-equal '((:rx 0 1) (:controlled (0) (:rx 1 2))
                    (:conjugate (:rx 2 1)) (:conjugate (:controlled (2) (:rx 3 2))))
                  (function-quantum-circuit system
                                            (phi:doubled (lambda (system)
                                                           (phi:r[x] system 0 1)
                                                           (funcall (phi:controlled #'phi:r[x]) system 0 1 2)))
                                            '((0 2) (1 3))))
    (expect (search "adjoint-function" (prin1-to-string (phi:adjoint #'phi:pi/8)) :test #'char-equal)
            "it prints what it is")))

(deftest hermitian-is-its-own-inverse
    (:suite system-checks
     :claim "HERMITIAN of each gate of one or two qubits done twice is the identity. Between two Hadamard gates on the qubit that it adds it is the matrix with (U + U*)/2 where that qubit is 0 before and after, as in the construction of Q#'s library")
  (loop for (name arity number matrix) in *phi-gates*
        for angles = (subseq '((3/5 . 4/5) (5/13 . -12/13) (0 . 1) (4/5 . 3/5)) 0 number)
        for size = (expt 2 arity)
        when (< arity 3)
          do (let* ((count (1+ arity))
                    (system (make-virtual-quantum-system count))
                    (unitary (apply matrix angles))
                    (hermitian (phi:hermitian (fdefinition name)))
                    (arguments (append (loop for qubit below count collect qubit) (mapcar #'angle-argument angles)))
                    (quantum-circuit (apply #'function-quantum-circuit system hermitian arguments))
                    (between (quantum-circuit-matrix (append '((:h 0)) quantum-circuit '((:h 0))) count)))
               (expect (same-but-for-size-p (quantum-circuit-matrix (append quantum-circuit quantum-circuit) count) (unit-matrix (* 2 size)))
                       (format nil "~S twice" name))
               ;; Each :H is the root of 2 times its unitary matrix, so BETWEEN is twice the one meant, times what the
               ;; matrix of the gate is times: compare the block with that number taken from the gate.
               (let* ((whole (quantum-circuit-matrix quantum-circuit count))
                      (sum (poly-plus unitary (poly-dagger unitary)))
                      (first (loop for index from 0
                                   unless (poly= 0 (row-major-aref unitary index)) return index))
                      (scale (poly* (aref whole (floor first size) (+ size (mod first size)))
                                    (poly-conjugate (row-major-aref unitary first))))
                      (length (poly* (row-major-aref unitary first)
                                     (poly-conjugate (row-major-aref unitary first)))))
                 (expect (loop for i below size
                               always (loop for j below size
                                            always (poly= (poly* length (aref between i j))
                                                          (poly* scale (aref sum i j)))))
                         (format nil "~S between two Hadamard gates" name))))))

(deftest doubled-is-the-conjugate-and-not-the-adjoint
    (:suite system-checks
     :claim "DOUBLED of a gate on one qubit leaves the Bell state (|00> + |11>)/root 2 as it is, for all 22 of them, and the gate with its adjoint on the partner does so only where the transpose of the matrix is the matrix or its opposite")
  (let ((left-alone 0) (compared 0))
    (loop for (name arity number matrix) in *phi-gates*
          for angles = (subseq '((3/5 . 4/5) (5/13 . -12/13) (15/17 . 8/17) (4/5 . 3/5)) 0 number)
          for arguments = (mapcar #'angle-argument angles)
          when (= 1 arity)
            do (let* ((unitary (apply matrix angles))
                      (symmetric (or (poly= (aref unitary 0 1) (aref unitary 1 0))
                                     (and (poly= 0 (aref unitary 0 0))
                                          (poly= 0 (aref unitary 1 1))
                                          (poly= 0 (poly+ (aref unitary 0 1) (aref unitary 1 0))))))
                      (bell (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))))
                      (system (make-virtual-quantum-system bell))
                      (other (make-virtual-quantum-system bell)))
                 (apply (phi:doubled (fdefinition name)) system '((0 1)) 0 arguments)
                 (apply name other 0 arguments)
                 (apply (phi:adjoint (fdefinition name)) other 1 arguments)
                 (incf compared)
                 (expect (equal-states-p (quantum-register-hyperlattice bell) (quantum-register-hyperlattice system))
                         (format nil "~S doubled" name))
                 (when (equal-states-p (quantum-register-hyperlattice bell) (quantum-register-hyperlattice other))
                   (incf left-alone)
                   (expect symmetric (format nil "~S and its transpose" name)))))
    (expect-equal 22 compared)
    (expect (< left-alone compared) "the adjoint is another gate")))

(deftest doubled-holds-the-density-matrix
    (:suite system-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "After a drawn program on 2 qubits, doubled on 4, the amplitude of the bits i of the qubits and j of the partners is the entry R(i, j) of the density matrix R of the program alone, but for one phase for all of them. So these bits have the probability |R(i, j)|^2")
  (with-factors ((drawn (make-generator (lambda (prng)
                                          (loop repeat (draw (integers 1 6) prng)
                                                collect (first (draw (calls 2 0) prng))))
                                        "programs")))
    (flet ((program (system)
             (dolist (call drawn)
               (apply (first call) system (second call)))))
      (let ((alone (make-virtual-quantum-system 2))
            (doubled (make-virtual-quantum-system 4)))
        (program alone)
        (funcall (phi:doubled #'program) doubled '((0 2) (1 3)))
        (let ((r (state-of alone))
              (whole (state-of doubled)))
          (expect (same-matrices-p
                   (table 16 16 (lambda (k l)
                                  (poly* (aref r (floor k 4) (mod k 4))
                                         (poly-conjugate (aref r (floor l 4) (mod l 4))))))
                   whole)))))))

;;; ------------------------------------------------------------------
;;; Refusals

(defun noisy-program (system)
  "A gate and then noise."
  (phi:h system 0)
  (apply-operation system '(:depolarize 0 1/10)))

(defun measuring-program (system)
  "A gate and then a measurement."
  (phi:h system 0)
  (phi:measure system 0))

(defun looking-program (system)
  "A gate and then a look at the state."
  (phi:h system 0)
  (quantum-register-hyperlattice system))

(deftest functors-refuse-what-they-cannot-do
    (:suite system-checks
     :claim "A functor of a function with noise, a measurement or a look at the state, wrong controls, wrong pairs and wrong arguments all signal an OPERATION-ERROR, and leave the state as it was and the system ready for more")
  (let ((system (make-virtual-quantum-system 4)))
    (phi:h system 1)
    (let ((before (quantum-register-hyperlattice system)))
      (flet ((refused (description function &rest arguments)
               (expect-signals operation-error (progn (apply function system arguments) nil)
                               :description description)
               (expect (eq before (quantum-register-hyperlattice system)) (format nil "~A: the state stays" description))))
        (loop for (description program) in (list (list "noise" #'noisy-program)
                                                 (list "a measurement" #'measuring-program)
                                                 (list "a look at the state" #'looking-program))
              do (refused (format nil "the adjoint of ~A" description) (phi:adjoint program))
                 (refused (format nil "~A with a control" description) (phi:controlled program) 1)
                 (refused (format nil "~A made Hermitian" description) (phi:hermitian program) 1)
                 (refused (format nil "~A doubled" description) (phi:doubled program) '((0 1))))
        (refused "no control" (phi:controlled #'phi:x))
        (refused "a control too few" (phi:controlled #'phi:x 2) 0)
        (refused "a list with a control too many" (phi:controlled #'phi:x 2) '(0 1 2) 3)
        (refused "a dotted list of controls" (phi:controlled #'phi:x) '(0 . 1) 3)
        (refused "the target as a control" (phi:controlled #'phi:x) 1 1)
        (refused "a control past the last" (phi:controlled #'phi:x) 4 1)
        (refused "nothing for the qubit more" (phi:hermitian #'phi:x))
        (refused "the target as the qubit more" (phi:hermitian #'phi:x) 1 1)
        (refused "no pairs" (phi:doubled #'phi:x))
        (refused "a number for the pairs" (phi:doubled #'phi:x) 1 0)
        (refused "a triple for a pair" (phi:doubled #'phi:x) '((0 1 2)) 0)
        (refused "a qubit in two pairs" (phi:doubled #'phi:x) '((0 1) (2 1)) 0)
        (refused "a qubit without a partner" (phi:doubled #'phi:cnot) '((0 1)) 0 2)
        (refused "a partner past the last" (phi:doubled #'phi:x) '((0 4)) 0)
        (refused "a wrong qubit in the original" (phi:adjoint #'phi:x) 4)
        (refused "an angle without a tolerance" (phi:adjoint #'phi:r[x]) 0 1))
      (dolist (functor *phi-functors*)
        (expect-signals operation-error (funcall functor #'phi:x :surplus)
                        :description (format nil "~S with a surplus argument" functor)))
      (expect-signals operation-error (phi:controlled #'phi:x 0))
      (expect-signals operation-error (phi:controlled #'phi:x 1 1))
      (expect-signals operation-error (function-quantum-circuit system #'measuring-program))
      (expect-signals operation-error (function-quantum-circuit system (lambda (system) (run-quantum-circuit system :x))))
      (funcall (phi:adjoint #'phi:h) system 1)
      (expect (equal-states-p (quantum-register-hyperlattice (make-quantum-register 4)) (quantum-register-hyperlattice system))
              "the system goes on"))))

;;; ------------------------------------------------------------------
;;; Angles

(deftest radians-need-a-tolerance
    (:suite system-checks
     :claim "An angle in radians is refused as inexact by a system without a tolerance, and stands for the nearest turn in one with a tolerance, or with *ANGLE-TOLERANCE*. A system's own tolerance comes first. It holds for quantum circuits, drawn quantum circuits, runs and outcomes")
  (let ((plain (make-virtual-quantum-system 1))
        (system (make-virtual-quantum-system 1 :angle-tolerance 1/1000000)))
    (expect (null (system-angle-tolerance plain)))
    (expect-equal 1/1000000 (system-angle-tolerance system))
    (expect-signals inexact-operation (phi:r[x] plain 0 0.3d0))
    (multiple-value-bind (turn bound) (nearest-turn 0.3d0 1/1000000)
      (let ((exact (make-quantum-register 1)))
        (run-quantum-circuit exact (list (list :rx 0 turn)))
        (flet ((same (quantum-register description)
                 (expect (equal-states-p (quantum-register-hyperlattice exact) (quantum-register-hyperlattice quantum-register)) description)
                 (expect-equal bound (quantum-register-error-bound quantum-register))))
          (same (phi:r[x] system 0 0.3d0) "with a tolerance of its own")
          (same (let ((*angle-tolerance* 1/1000000)) (phi:r[x] plain 0 0.3d0)) "with that of all quantum registers")
          (same (let ((*angle-tolerance* 1/2))
                  (phi:r[x] (make-virtual-quantum-system 1 :angle-tolerance 1/1000000) 0 0.3d0))
                "its own comes first")
          (same (sample-quantum-circuit (make-virtual-quantum-system 1 :angle-tolerance 1/1000000) '((:rx 0 0.3d0)))
                "a drawn quantum circuit"))
        (let ((new (make-virtual-quantum-system 1 :angle-tolerance 1/1000000 :seed 5)))
          (expect-equal 1 (car (first (operation-outcomes new '(:rx 0 0.3d0)))) :test #'exact-equal-p)
          (expect-equal 100 (reduce #'+ (sample-runs new '((:rx 0 0.3d0)) '(0) 100) :key #'cdr)))))))

(deftest programs-in-radians-are-undone-exactly
    (:suite system-checks :trials 60 :evidence (:max-failure-rate 1/20)
     :claim "A program with drawn turns in radians, controls among them, and then its ADJOINT, brings a system with a tolerance back to the state before it exactly, and the bound on the error is twice that of the program")
  (with-factors ((seed (integers 0 100000)))
    (let* ((prng (make-prng seed))
           (turns (loop repeat 5
                        collect (list (draw (one-of (list #'phi:r[x] #'phi:r[y] #'phi:r[z] #'phi:rotation #'phi:u-theta))
                                            prng)
                                      (draw-qubits 2 3 prng)
                                      (/ (draw (integers -7000 7000) prng) 1d3)
                                      (draw (one-of '(t nil)) prng)))))
      (flet ((program (system)
               (loop for (turn (control target) angle with-control) in turns
                     do (phi:h system target)
                        (if with-control
                            (funcall (phi:controlled turn) system control target angle)
                            (funcall turn system target angle)))))
        (let ((system (make-virtual-quantum-system 3 :angle-tolerance 1/1000)))
          (program system)
          (let ((bound (quantum-register-error-bound system)))
            (funcall (phi:adjoint #'program) system)
            (expect (equal-states-p (quantum-register-hyperlattice (make-quantum-register 3)) (quantum-register-hyperlattice system)))
            (expect-equal (* 2 bound) (quantum-register-error-bound system))))))))

;;; ------------------------------------------------------------------
;;; Measurement

(deftest measurements-find-the-bell-states
    (:suite system-checks
     :claim "CNOT, HADAMARD and MEASURE tell the four Bell states apart every time, for 10 seeds each")
  (loop for (prepare bits) in '((() #*00) ((phi:x) #*01) ((phi:z) #*10) ((phi:x phi:z) #*11))
        do (dotimes (seed 10)
             (let ((system (make-virtual-quantum-system 2 :seed seed)))
               (phi:h system 0)
               (phi:cnot system 0 1)
               (dolist (gate prepare) (funcall gate system 0))
               (phi:cnot system 0 1)
               (phi:h system 0)
               (expect-equal (list bits 1) (multiple-value-list (phi:measure system '(0 1))) :test #'equalp)))))

(deftest measured-qubits-keep-their-bits
    (:suite system-checks
     :claim "A second measurement finds the bits of the first with probability 1, for both kinds of measurement, and a system draws the same bits as a quantum register with its seed")
  (dolist (measure (list #'phi:measure #'phi:non-demolition-measurement))
    (dotimes (seed 20)
      (let ((system (make-virtual-quantum-system 3 :seed seed))
            (quantum-register (make-quantum-register 3 :seed seed)))
        (dolist (qubit '(0 1 2)) (phi:h system qubit) (apply-operation quantum-register (list :h qubit)))
        (let ((found (multiple-value-list (funcall measure system '(2 0)))))
          (expect-equal found (multiple-value-list (measure-qubits quantum-register '(2 0))) :test #'equalp)
          (expect-equal 1/4 (second found))
          (expect-equal (list (first found) 1) (multiple-value-list (funcall measure system '(2 0))) :test #'equalp)
          (expect-equal (list (sbit (first found) 1) 1) (multiple-value-list (funcall measure system 0))))))))

(deftest teleportation-works
    (:suite system-checks
     :claim "Teleportation written in the names of PROTOCOL-PHI, with what follows the measurement decided by its bits, brings a qubit's state to another one, for 20 seeds")
  (dotimes (seed 20)
    (let ((system (make-virtual-quantum-system 3 :seed seed))
          (alone (make-virtual-quantum-system 1)))
      (flet ((prepare (system)
               (phi:h system 0)
               (phi:t-gate system 0)
               (phi:h system 0)))
        (prepare system)
        (prepare alone)
        (phi:h system 1)
        (phi:cnot system 1 2)
        (phi:cnot system 0 1)
        (phi:h system 0)
        (when (= 1 (phi:measure system 1)) (phi:x system 2))
        (when (= 1 (phi:measure system 0)) (phi:z system 2))
        (expect (same-matrices-p (state-of alone)
                                 (density-matrix (reduced-state (quantum-register-hyperlattice system) '(2)))))))))

;;; ------------------------------------------------------------------
;;; Making systems

(deftest systems-start-from-quantum-registers
    (:suite system-checks
     :claim "A system that starts from a quantum register has its state, its order, its bounds and its success probability, a seed of its own, and leaves the quantum register as it was. Wrong arguments are refused")
  (let* ((quantum-register (make-quantum-register 3 :seed 9 :order '(2 0 1))))
    (run-quantum-circuit quantum-register '((:h 0) (:rx 1 (:radians 1 1/100)) (:lose 0 1/4)))
    (let* ((before (quantum-register-hyperlattice quantum-register))
           (system (make-virtual-quantum-system quantum-register :seed 4)))
      (expect (eq before (quantum-register-hyperlattice system)))
      (expect-equal '(2 0 1) (quantum-register-order system))
      (expect-equal 3/4 (quantum-register-success-probability system))
      (expect-equal (quantum-register-error-bound quantum-register) (quantum-register-error-bound system))
      (expect-equal 4 (quantum-register-seed system))
      (phi:x system 1)
      (expect (eq before (quantum-register-hyperlattice quantum-register)))
      (expect (typep (quantum-register-seed (make-virtual-quantum-system quantum-register)) '(integer 0)))))
  (let* ((samples (make-state-samples (loop for axes in (all-axes 1)
                                            for quantum-register = (run-quantum-circuit (make-quantum-register 1 :seed 3) (axes-quantum-circuit axes))
                                            collect (make-sample-context axes (sample-qubits quantum-register '(0) 200)))))
         (quantum-register (sampled-quantum-register samples))
         (system (make-virtual-quantum-system quantum-register)))
    (phi:h system 0)
    (expect (plusp (quantum-register-sampling-bound quantum-register)))
    (expect-equal (multiple-value-list (quantum-register-sampling-bound quantum-register))
                  (multiple-value-list (quantum-register-sampling-bound system))))
  (expect-equal '(1 0) (quantum-register-order (make-virtual-quantum-system 2 :order '(1 0))))
  (let ((flat (make-virtual-quantum-system 2 :encoding 'flat-basis)))
    (phi:h flat 0)
    (phi:cnot flat 0 1)
    (expect-equal 1/2 (nth-value 1 (phi:measure flat '(0 1)))))
  (dolist (arguments (list '(0) '("2") '(nil) '(2 :seed -1) '(2 :order (0 0)) '(2 :angle-tolerance 0)
                           '(2 :angle-tolerance "1") (list (make-quantum-register 2) :order '(1 0))
                           (list (make-quantum-register 2) :encoding 'flat-basis)))
    (expect-signals operation-error (apply #'make-virtual-quantum-system arguments)
                    :description (format nil "~S" arguments))))

(defclass noisy-system (virtual-quantum-system)
  ((rate :initarg :rate :reader noisy-system-rate
         :documentation "The chance of an error after each CNOT."))
  (:metaclass phi:blackfire-class)
  (:documentation "A system whose CNOTs have noise."))

(defmethod phi:cnot :after ((system noisy-system) control target)
  "Depolarize both qubits."
  (apply-operation system (list :depolarize control target (noisy-system-rate system))))

(deftest a-subclass-changes-one-gate
    (:suite system-checks
     :claim "A subclass with a slot of its own and one method after CNOT has noise there and nowhere else. The quantum circuit of a function shows it, and its adjoint is refused")
  (flet ((pair (system)
           (phi:h system 0)
           (phi:cnot system 0 1)))
    (let ((system (make-instance 'noisy-system :start 2 :rate 1/10)))
      (expect-equal '((:h 0) (:cnot 0 1) (:depolarize 0 1 1/10)) (function-quantum-circuit system #'pair))
      (pair system)
      (expect (equal-states-p (quantum-register-hyperlattice system)
                              (quantum-register-hyperlattice
                               (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1) (:depolarize 0 1 1/10))))))
      (expect-signals operation-error (funcall (phi:adjoint #'pair) system)))))
