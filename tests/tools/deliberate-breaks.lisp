;;;; tests/tools/deliberate-breaks.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Shows that the tests can fail, for the core, which has the quantum register, and for the
;;;; photonic back end: for each break, a fresh SBCL loads the
;;;; library and its tests, breaks the library on purpose, and runs the tests
;;;; aimed at the break, which must end falsified.  A last fresh SBCL runs the
;;;; whole suite on the unbroken library, which must pass.  Each break lives
;;;; only in its own child process, so nothing needs restoring.  From the
;;;; repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/deliberate-breaks.lisp
;;;; BREAKS_PART in the environment, 1/4, 2/4 and so on, runs a part of the breaks, so
;;;; that the parts can run at the same time.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload (list "open-blackfire/test" "open-blackfire/back-ends/photonic/test") :silent t)   ; so the break forms below can be read
(in-package #:open-blackfire-test)

(defparameter *breaks*
  '(("the IBM Quantum package comes back"
     (make-package "OPEN-BLACKFIRE/QUANTUM-CLOUD/IBM-QUANTUM" :use '() :nicknames '("OBFQ/IBM"))
     (removed-packages-are-gone))
    ("an .asd file makes BLACKFIRE/ASDF again"
     (make-package "BLACKFIRE/ASDF" :use '())
     (removed-packages-are-gone))
    ("BLACKFIRE exports a symbol"
     (export (intern "TELEPORT" "BLACKFIRE") "BLACKFIRE")
     (blackfire-package-api))
    ("BLACKFIRE gains a nickname"
     (rename-package "BLACKFIRE" "BLACKFIRE" '("OB"))
     (blackfire-package-api))
    ("BLACKFIRE uses another package"
     (use-package (make-package "STRANGER" :use '()) "BLACKFIRE")
     (blackfire-package-api))
    ("BLACKFIRE loses its docstring"
     (setf (documentation (find-package "BLACKFIRE") t) nil)
     (blackfire-package-api))
    ("loading no longer adds :BLACKFIRE to *FEATURES*"
     (setf *features* (remove :blackfire *features*))
     (load-registers-module-and-feature))
    ("loading no longer provides the BLACKFIRE module"
     (setf *modules* (remove "BLACKFIRE" *modules* :test #'string=))
     (load-registers-module-and-feature))
    ("the BLACKFIRE system reports another version"
     (setf (asdf:component-version (asdf:find-system "blackfire")) "0.0.1")
     (systems-share-the-version))
    ("the system has no version (0.0.1's unquoted VERSION read as a symbol)"
     (setf (asdf:component-version (asdf:find-system "open-blackfire")) nil)
     (systems-share-the-version))
    ("OPEN-BLACKFIRE gains a dependency"
     (push "alexandria" (slot-value (asdf:find-system "open-blackfire") (quote asdf/system::depends-on)))
     (systems-have-their-dependencies))
    ("SEMVER-CORE-P accepts leading zeros"
     (defun semver-core-p (object)
       (and (stringp object)
            (= 2 (count #\. object))
            (every (lambda (c) (or (digit-char-p c) (char= c #\.))) object)
            (not (search ".." object))
            (char/= #\. (char object 0))
            (char/= #\. (char object (1- (length object))))))
     (semver-check-known-answers semver-check-properties))
    ("SEMVER-CORE-P accepts any string"
     (defun semver-core-p (object) (stringp object))
     (semver-check-known-answers semver-check-properties))))

(defun gate-break (name function)
  "A form that makes the matrix of the gate NAME the value of FUNCTION on it."
  `(defmethod find-gate :around ((name (eql ,name)) &rest angles)
     (declare (ignore angles))
     (make-gate (funcall ,function (gate-matrix (call-next-method))))))

(defun class-break (function)
  "A form that makes the class of a gate the value of FUNCTION on its name and the matrix."
  `(let ((original (fdefinition 'blackfire/quantum-register::%gate-class)))
     (setf (fdefinition 'blackfire/quantum-register::%gate-class)
           (lambda (matrix) (funcall ,function (funcall original matrix) matrix)))))

;;; A gate without angles is made when the library is loaded, before the break, so a break
;;; of what makes gates shows in those that are made later.

(defparameter *quantum-register-breaks*
  (list
   (list "S is its own inverse"
         (gate-break :s '(function dagger))
         '(gates-have-textbook-matrices quarter-turns-are-phases maps-are-the-textbook-matrices
           gates-equal-the-textbook-for-every-angle))
   (list "RY turns the wrong way"
         (gate-break :ry '(function dagger))
         '(gates-have-textbook-matrices quantum-circuits-agree-with-whole-matrices
           gates-equal-the-textbook-for-every-angle))
   (list "RZ loses its phase, which only a control shows"
         (gate-break :rz '(lambda (m) (scaled (/ (aref m 0 0)) m)))
         '(gates-have-textbook-matrices controlled-maps-are-exact))
   (list "H gets a minus sign"
         (gate-break :h '(lambda (m) (scaled -1 m)))
         '(gates-have-textbook-matrices))
   (list "RX is twice its matrix, which changes no state"
         (gate-break :rx '(lambda (m) (scaled 2 m)))
         '(gates-equal-the-textbook-for-every-angle))
   (list "CNOT's control and target change places"
         (gate-break :cnot '(lambda (m) (embedded m '(1 0) 2)))
         '(gates-have-textbook-matrices controls-say-the-same-in-every-way
           quantum-circuits-agree-with-whole-matrices))
   (list "the root of SWAP is the other one"
         (gate-break :sqrt-swap '(function dagger))
         '(gates-have-textbook-matrices))
   (list "NAND is AND"
         (gate-break :nand '(lambda (m) (declare (ignore m)) (gate-matrix (find-gate :toffoli))))
         '(gates-have-textbook-matrices quantum-circuits-can-be-undone))
   (list "the Deutsch gate turns the wrong way"
         '(defmethod find-gate :around ((name (eql :deutsch)) &rest angles)
           (let ((angle (first angles)))
             (call-next-method name (if (eql 0 angle) 0 (opposite angle)))))
         '(gates-have-textbook-matrices))
   (list "a control adds the gate and does not take 1 off"
         '(setf (fdefinition 'blackfire/quantum-register::%minus-one)
           (lambda (terms qubits) (declare (ignore qubits)) terms))
         '(gates-have-textbook-matrices controlled-maps-are-exact))
   (list "a controlled gate has a third term"
         '(setf (fdefinition 'blackfire/quantum-register::%minus-one)
           (lambda (terms qubits)
             (declare (ignore qubits))
             (cons (blackfire/quantum-register::%scaled-term -1 '()) terms)))
         '(sixty-four-qubits matrices-become-few-terms))
   (list "a control does not look at the size of the matrix"
         '(setf (fdefinition 'blackfire/quantum-register::%exact-root) (constantly 1))
         '(malformed-operations-are-refused controlled-maps-are-exact controls-need-an-exact-root
           which-gates-take-a-control))
   (list "MAKE-GATE does not see permutations"
         (class-break '(lambda (name m)
                        (declare (ignore m))
                        (if (eq 'permutation-gate name) 'monomial-gate name)))
         '(gates-have-their-classes made-gates-have-their-matrix-and-class
           products-stay-in-the-class))
   (list "-X and iX are taken for permutations"
         (class-break '(lambda (name m)
                        (if (and (eq 'monomial-gate name)
                                 (= 1 (length (remove 0 (remove-duplicates
                                                         (loop for k below (array-total-size m)
                                                               collect (row-major-aref m k)))))))
                            'permutation-gate
                            name)))
         '(made-gates-have-their-matrix-and-class))
   (list "-1 and i are taken for the gate that changes nothing"
         (class-break '(lambda (name m)
                        (if (and (eq 'diagonal-gate name)
                                 (loop for i below (array-dimension m 0)
                                       always (= (aref m 0 0) (aref m i i))))
                            'identity-gate
                            name)))
         '(made-gates-have-their-matrix-and-class))
   (list "a diagonal gate is only monomial"
         (class-break '(lambda (name m)
                        (declare (ignore m))
                        (if (eq 'diagonal-gate name) 'monomial-gate name)))
         '(gates-have-their-classes made-gates-have-their-matrix-and-class
           products-stay-in-the-class))
   (list "gates made from gates are plain ones"
         '(let ((original (fdefinition 'blackfire/quantum-register::%gate)))
           (setf (fdefinition 'blackfire/quantum-register::%gate)
            (lambda (class qubits terms matrix)
              (funcall original (if (symbolp class) class 'gate) qubits terms matrix))))
         '(adjoints-undo-gates-and-keep-the-class controls-keep-the-class))
   (list "the adjoint is only the transpose"
         '(setf (fdefinition 'blackfire/quantum-register::%adjoint)
           (lambda (m) (table 2 2 (lambda (i j) (aref m j i)))))
         '(adjoints-undo-gates-and-keep-the-class))
   (list "the blocks of a matrix change places"
         '(let ((original (fdefinition 'blackfire/quantum-register::%block)))
           (setf (fdefinition 'blackfire/quantum-register::%block)
            (lambda (m k) (funcall original m (nth k '(0 2 1 3))))))
         '(made-gates-have-their-matrix-and-class))
   (list "a term keeps the qubits where it is a number"
         '(setf (fdefinition 'blackfire/quantum-register::%scalar-of) (constantly nil))
         '(matrices-become-few-terms))
   (list "every block of a matrix gets a term, needed or not"
         '(setf (fdefinition 'blackfire/quantum-register::%spanned)
           (lambda (blocks)
             (loop for b in blocks
                   for k from 0
                   collect (list (table 2 2 (lambda (i j) (if (= k (+ (* 2 i) j)) 1 0))) b))))
         '(matrices-become-few-terms))
   (list "MAKE-GATE does not ask for a multiple of a unitary matrix"
         '(setf (fdefinition 'make-gate)
           (lambda (m)
             (make-instance 'gate :qubits (blackfire/quantum-register::%check-matrix m)
                                  :map nil :maps '())))
         '(wrong-gates-are-refused))
   (list "MAKE-GATE takes floats"
         '(let ((original (fdefinition 'blackfire/quantum-register::%check-matrix)))
           (setf (fdefinition 'blackfire/quantum-register::%check-matrix)
            (lambda (m) (handler-case (funcall original m) (inexact-operation () nil)))))
         '(wrong-gates-are-refused))
   (list "X is made anew at every call"
         (gate-break :x '(function identity))
         '(gates-are-made-once))
   (list "FIND-GATE ignores angles that a gate does not take"
         '(setf (fdefinition 'blackfire/quantum-register::%without-angles)
           (lambda (name angles gate) (declare (ignore name angles)) gate))
         '(wrong-gates-are-refused))
   (list "a refusal names the gate and not the operation"
         '(setf (fdefinition 'blackfire/quantum-register::%made-for)
           (lambda (operation function &rest arguments)
             (declare (ignore operation))
             (apply function arguments)))
         '(wrong-gates-are-refused))
   (list "a gate goes on its qubits in ascending order"
         '(let ((original (fdefinition 'blackfire/quantum-register::%quantum-operation)))
           (setf (fdefinition 'blackfire/quantum-register::%quantum-operation)
            (lambda (operation count)
              (multiple-value-bind (gate qubits) (funcall original operation count)
                (values gate (sort (copy-list qubits) #'<))))))
         '(maps-are-the-textbook-matrices controlled-maps-are-exact one-method-adds-a-gate))
   (list "the weight of every map is 1"
         '(setf (fdefinition 'blackfire/quantum-register:operation-maps)
           (let ((original #'blackfire/quantum-register:operation-maps))
             (lambda (operation qubits) (list (cons 1 (cdr (first (funcall original operation qubits))))))))
         '(maps-are-the-textbook-matrices))
   (list "a qubit may be named twice"
         '(setf (fdefinition 'blackfire/quantum-register::%check-qubits) (constantly nil))
         '(malformed-operations-are-refused))
   (list "an angle in radians is taken for a tangent"
         '(let ((original #'blackfire/quantum-register::%half-angle))
           (setf (fdefinition 'blackfire/quantum-register::%half-angle)
            (lambda (angle operation)
              (if (realp angle) (list 1 (rational angle)) (funcall original angle operation)))))
         '(malformed-operations-are-refused))
   (list "T is taken for S"
         '(defmethod find-gate ((name (eql :t)) &rest angles)
           (declare (ignore angles))
           (find-gate :s))
         '(gates-with-the-root-of-2 root-two-quantum-circuits-agree-with-whole-matrices
           known-answers-with-the-root-of-2 many-qubits-with-t))
   (list "a quantum register starts at |1...1>"
         '(let ((original #'blackfire/quantum-register:make-quantum-register))
           (setf (fdefinition 'blackfire/quantum-register:make-quantum-register)
            (lambda (qubits &rest arguments)
              (run-quantum-circuit (apply original qubits arguments)
                                   (loop for q below qubits collect (list :x q))))))
         '(quantum-register-starts-at-zero bell-state-by-quantum-circuit))
   (list "a quantum circuit runs backwards"
         '(defmethod run-quantum-circuit :around ((quantum-register quantum-register) quantum-circuit)
           (call-next-method quantum-register (if (ignore-errors (list-length quantum-circuit)) (reverse quantum-circuit) quantum-circuit)))
         ;; QUANTUM-CIRCUITS-CAN-BE-UNDONE can't see this one: the inverse runs backwards too.
         '(bell-state-by-quantum-circuit quantum-circuits-agree-with-whole-matrices))
   (list "a quantum circuit is applied before all of it is checked"
         '(defmethod run-quantum-circuit :around ((quantum-register quantum-register) quantum-circuit)
           (if (and (consp quantum-circuit) (rest quantum-circuit) (ignore-errors (list-length quantum-circuit)))
               (dolist (operation quantum-circuit quantum-register) (call-next-method quantum-register (list operation)))
               (call-next-method)))
         '(refused-quantum-circuits-change-nothing))
   (list "an operation returns a new quantum register"
         '(defmethod apply-operation :around ((quantum-register quantum-register) operation)
           (let ((new (make-quantum-register (quantum-register-qubits quantum-register))))
             (setf (slot-value new 'blackfire/quantum-register::hyperlattice) (quantum-register-hyperlattice quantum-register))
             (call-next-method new operation)))
         '(quantum-register-stays-and-hyperlattice-is-new))
   (list "BLACKFIRE/QUANTUM-REGISTER exports another name"
         '(export 'blackfire/quantum-register::%refuse "BLACKFIRE/QUANTUM-REGISTER")
         '(quantum-register-package-api)))
  "Breaks of the quantum register and its gates.")

(defun wrapped (name lambda-list body)
  "A form that makes the internal function NAME one with LAMBDA-LIST and BODY, in which ORIGINAL
is the old one."
  (let ((symbol (find-symbol (symbol-name name) "BLACKFIRE/QUANTUM-REGISTER")))
    `(let ((original (fdefinition ',symbol)))
       (setf (fdefinition ',symbol) (lambda ,lambda-list ,body)))))

(defparameter *noise-breaks*
  (list
   (list "a flip changes the qubit when it should not"
         (wrapped '%one-of '(matrix chance) '(funcall original matrix (- 1 chance)))
         '(every-noise-for-every-chance noise-agrees-with-whole-matrices outcomes-of-known-operations))
   (list "a phase flip is a bit flip"
         '(defmethod find-operation ((name (eql :phase-flip)) &rest parameters)
           (apply #'find-operation :bit-flip parameters))
         '(every-noise-for-every-chance))
   (list "depolarizing counts the chance as Qiskit does"
         (wrapped '%depolarizing '(qubits chance)
                  '(funcall original qubits (* chance (- 1 (expt 4 (- qubits))))))
         '(every-noise-for-every-chance noise-agrees-with-whole-matrices))
   (list "depolarizing two qubits depolarizes the first"
         (wrapped '%kronecker '(a b)
                  '(progn b (funcall original a (unit-matrix 2))))
         '(every-noise-for-every-chance))
   (list "a reset keeps |1> out, and forgets that it was there"
         '(defmethod find-operation ((name (eql :reset)) &rest parameters)
           (let ((chance (first parameters)))
             (make-quantum-operation (list (cons (- 1 chance) (unit-matrix 2))
                                           (cons chance #2A((1 0) (0 0)))))))
         '(every-noise-for-every-chance noise-agrees-with-whole-matrices))
   (list "damping lets the coherences stay"
         '(defmethod find-operation ((name (eql :damp)) &rest parameters)
           (let ((rate (first parameters)))
             (make-quantum-operation (list (cons (- 1 rate) (unit-matrix 2))
                                           (cons rate #2A((1 0) (0 0)))
                                           (cons rate #2A((0 1) (0 0)))))))
         '(every-noise-for-every-chance))
   (list "a lost run counts"
         '(defmethod find-operation ((name (eql :lose)) &rest parameters)
           (declare (ignore parameters))
           (find-operation :id))
         '(every-noise-for-every-chance noise-agrees-with-whole-matrices))
   (list "the success probability is that of the last operation"
         '(defmethod run-quantum-circuit :after ((quantum-register quantum-register) quantum-circuit)
           (when quantum-circuit
             (let ((new (make-quantum-register (quantum-register-qubits quantum-register))))
               (setf (slot-value new 'blackfire/quantum-register::hyperlattice)
                     (quantum-register-hyperlattice quantum-register)
                     (slot-value quantum-register 'blackfire/quantum-register::success-probability)
                     (reduce #'+ (operation-outcomes new (first (last quantum-circuit))) :key #'car)))))
         '(noise-agrees-with-whole-matrices))
   (list "the mean forgets the probabilities"
         (wrapped '%outcomes '(hyperlattice maps)
                  '(loop with outcomes = (funcall original hyperlattice maps)
                         for (nil . new) in outcomes
                         collect (cons (/ (length outcomes)) new)))
         '(every-noise-for-every-chance outcomes-are-the-images-of-the-maps
           outcomes-of-known-operations))
   (list "the mean is the first outcome"
         (wrapped '%mean '(hyperlattice maps)
                  '(funcall original hyperlattice (subseq maps 0 1)))
         '(every-noise-for-every-chance outcomes-are-the-images-of-the-maps))
   (list "OPERATION-OUTCOMES leaves the last one out"
         '(defmethod operation-outcomes :around ((quantum-register quantum-register) operation)
           (let ((outcomes (call-next-method)))
             (if (rest outcomes) (butlast outcomes) outcomes)))
         '(outcomes-are-the-images-of-the-maps outcomes-of-known-operations))
   (list "outcomes that never happen are returned"
         (wrapped '%outcomes '(hyperlattice maps)
                  '(or (funcall original hyperlattice maps) (list (cons 0 hyperlattice))))
         '(impossible-outcomes-change-nothing))
   (list "chances may add up to more than 1"
         '(setf (fdefinition 'blackfire/quantum-register::%no-negative-eigenvalue-p) (constantly t))
         '(operations-add-up-to-one-at-most wrong-noise-is-refused))
   (list "only the diagonal shows whether the chances add up to more than 1"
         '(setf (fdefinition 'blackfire/quantum-register::%no-negative-eigenvalue-p)
           (lambda (matrix) (loop for k below (array-dimension matrix 0) always (<= 0 (aref matrix k k)))))
         '(operations-add-up-to-one-at-most))
   (list "a certain outcome is no gate"
         '(setf (fdefinition 'blackfire/quantum-register::make-gate)
           (lambda (matrix)
             (make-instance 'quantum-operation
                            :qubits (1- (integer-length (array-dimension matrix 0)))
                            :maps (quantum-operation-maps (find-gate :x)))))
         '(a-certain-outcome-is-a-gate))
   (list "noise can have a control"
         '(progn
           (defmethod controlled-gate ((gate quantum-operation) &optional (controls 1))
             (declare (ignore controls))
             (find-gate :cnot))
           (defclass blackfire/quantum-register::gate-again (quantum-operation) ())
           (let ((original (fdefinition 'blackfire/quantum-register::%controlled-operation)))
             (setf (fdefinition 'blackfire/quantum-register::%controlled-operation)
                   (lambda (operation count)
                     (if (member (first (third operation)) (noise-names))
                         (values (find-gate :cnot) '(0 1))
                         (funcall original operation count))))))
         '(wrong-noise-is-refused))
   (list "a float is taken for a chance"
         (wrapped '%chance '(name parameters)
                  '(funcall original name
                            (if (floatp (first parameters)) (list (rational (first parameters))) parameters)))
         '(wrong-noise-is-refused))
   (list "a measured bit is the other one"
         (wrapped '%measured '(quantum-register hyperlattice qubit)
                  '(multiple-value-bind (bit probability state) (funcall original quantum-register hyperlattice qubit)
                    (values (- 1 bit) probability state)))
         '(measuring-projects-the-state teleported-states-arrive many-qubits-are-measured))
   (list "a measurement leaves the state as it was"
         (wrapped '%measured '(quantum-register hyperlattice qubit)
                  '(multiple-value-bind (bit probability) (funcall original quantum-register hyperlattice qubit)
                    (values bit probability hyperlattice)))
         '(measuring-projects-the-state many-qubits-are-measured teleported-states-arrive))
   (list "the bits come in the order of the qubits' numbers"
         '(defmethod measure-qubits :around ((quantum-register quantum-register) qubits)
           (call-next-method quantum-register (if (ignore-errors (every #'integerp qubits)) (sort (copy-list qubits) #'<) qubits)))
         '(measuring-projects-the-state many-qubits-are-measured))
   (list "each bit is as likely, whatever the state"
         (wrapped '%draw '(probabilities generator)
                  '(or (position 1 probabilities)
                    (funcall original (loop with n = (length probabilities) repeat n collect (/ n)) generator)))
         '(samples-agree-with-the-mean samples-are-outcomes draws-are-exact))
   (list "the likeliest outcome is drawn every time"
         (wrapped '%draw '(probabilities generator)
                  '(progn original generator (position (reduce #'max probabilities) probabilities)))
         '(samples-agree-with-the-mean samples-are-outcomes draws-are-exact one-seed-one-run))
   (list "a draw takes the remainder, so low numbers come too often"
         (wrapped '%random-below '(bound generator)
                  '(progn original (mod (cl-isaac:rand-bits generator (integer-length (1- bound))) bound)))
         '(draws-are-exact))
   (list "SAMPLE-QUANTUM-CIRCUIT gives the mean"
         '(defmethod sample-quantum-circuit ((quantum-register quantum-register) quantum-circuit) (run-quantum-circuit quantum-register quantum-circuit))
         '(samples-are-outcomes one-seed-one-run))
   (list "SAMPLE-QUANTUM-CIRCUIT does not count lost runs"
         '(defmethod sample-quantum-circuit :after ((quantum-register quantum-register) quantum-circuit)
           (declare (ignore quantum-circuit))
           (setf (slot-value quantum-register 'blackfire/quantum-register::success-probability) 1))
         '(samples-are-outcomes))
   (list "every quantum register draws the same"
         '(let ((original (fdefinition 'blackfire/quantum-register::%seeded-generator)))
           (setf (fdefinition 'blackfire/quantum-register::%seeded-generator)
            (lambda (seed) (declare (ignore seed)) (funcall original 0))))
         '(one-seed-one-run))
   (list "only the lowest 32 bits of a seed count"
         (wrapped '%seeded-generator '(seed) '(funcall original (ldb (byte 32 0) seed)))
         '(one-seed-one-run))
   (list "a new quantum register has the seed 0"
         '(setf (fdefinition 'blackfire/quantum-register::%fresh-seed) (constantly 0))
         '(one-seed-one-run))
   (list "the library does not list its noise"
         '(setf (fdefinition 'noise-names) (constantly '(:bit-flip)))
         '(every-noise-for-every-chance)))
  "Breaks of noise, measurement and draws.")

(defparameter *quantum-circuit-breaks*
  (list
   (list "samples come in the order of the qubits' numbers"
         (wrapped '%in-order-of '(qubits) '(funcall original (sort (copy-list qubits) #'<)))
         '(samples-of-one-state samples-of-many-qubits))
   (list "a sample leaves the quantum register in the state that belongs to it"
         '(defmethod sample-qubits :after ((quantum-register quantum-register) qubits number)
           (declare (ignore number))
           (measure-qubits quantum-register qubits))
         '(samples-of-one-state))
   (list "only the first 32 bits of a chance count"
         (wrapped '%draws-below '(number chance generator)
                  '(funcall original number (/ (floor (* chance (expt 2 32))) (expt 2 32)) generator))
         '(a-draw-stops-where-it-differs))
   (list "the shares of a draw forget what was drawn before"
         (wrapped '%shares '(number probabilities generator)
                  '(progn original
                    (loop with left = number
                          for (probability . more) on probabilities
                          for count = (if more
                                          (blackfire/quantum-register::%draws-below left (/ probability 2) generator)
                                          left)
                          do (decf left count)
                          collect count)))
         '(samples-of-one-state samples-of-many-qubits))
   (list "a run of operations is done from the last to the first"
         (wrapped '%after-all '(hyperlattice steps) '(funcall original hyperlattice (reverse steps)))
         '(quantum-circuits-agree-with-whole-matrices long-quantum-circuits-agree-with-whole-matrices
           long-quantum-circuits-agree-with-amplitudes a-thousand-qubits whole-quantum-circuits-are-their-operations))
   (list "the last operation before the end is forgotten"
         (wrapped '%after-all '(hyperlattice steps)
                  '(funcall original hyperlattice (if (rest steps) (butlast steps) steps)))
         '(quantum-circuits-agree-with-whole-matrices long-quantum-circuits-agree-with-whole-matrices
           whole-quantum-circuits-are-their-operations))
   (list "operations before a mean are done after it"
         '(let ((original #'blackfire/quantum-register::%advance))
           (setf (fdefinition 'blackfire/quantum-register::%advance)
            (lambda (quantum-register quantum-circuit settle choose)
              (funcall original quantum-register
                       (if (listp (rest quantum-circuit))
                           (stable-sort (copy-list quantum-circuit) #'<
                                        :key (lambda (operation)
                                               (if (and (consp operation)
                                                        (member (first operation) (noise-names)))
                                                   0
                                                   1)))
                           quantum-circuit)
                       settle choose))))
         '(noise-agrees-with-whole-matrices whole-quantum-circuits-are-their-operations))
   (list "an outcome drawn ahead counts with its own probability"
         (wrapped '%drawn-ahead '(maps quantum-register)
                  '(let ((drawn (funcall original maps quantum-register)))
                    (when drawn (rassoc (cdr drawn) maps))))
         '(samples-are-outcomes))
   (list "outcomes are drawn ahead whatever the state"
         '(let ((original (fdefinition 'blackfire/quantum-register::%drawn-ahead)))
           (setf (fdefinition 'blackfire/quantum-register::%drawn-ahead)
            (lambda (maps quantum-register)
              (or (funcall original maps quantum-register)
                  (nth (blackfire/quantum-register::%draw (loop with n = (length maps) repeat n collect (/ n))
                                                          (blackfire/quantum-register::%generator quantum-register))
                       maps)))))
         '(samples-are-outcomes))
   (list "outcomes are drawn past an operation that may be impossible"
         '(setf (fdefinition 'blackfire/quantum-register::%never-fails-p) (constantly t))
         '(whole-quantum-circuits-are-their-operations))
   (list "a refusal names the last operation of a run"
         (wrapped '%impossible-step '(hyperlattice steps)
                  '(progn original hyperlattice (first (last steps))))
         '(whole-quantum-circuits-are-their-operations))
   (list "a run forgets the weights"
         (wrapped '%after-all '(hyperlattice steps)
                  '(let ((new (funcall original hyperlattice steps))) (values new 1)))
         '(noise-agrees-with-whole-matrices)))
  "Breaks of quantum circuits that are done in one call.")

(defparameter *order-breaks*
  (list
   (list "an order is read as the list of the factors of the qubits"
         (wrapped '%places '(order) '(progn original (coerce order 'simple-vector)))
         '(an-order-renames-the-factors orders-are-lists-of-all-qubits))
   (list "outcomes are worked out as if there were no order"
         '(defmethod operation-outcomes ((quantum-register quantum-register) operation)
           (blackfire/quantum-register::%outcomes
            (quantum-register-hyperlattice quantum-register)
            (blackfire/quantum-register::%operation-maps operation (quantum-register-qubits quantum-register))))
         '(an-order-keeps-draws-and-outcomes))
   (list "bits come in the order of the factors"
         (wrapped '%in-order-of '(factors drawn)
                  '(progn factors (funcall original drawn drawn)))
         '(bits-belong-to-their-qubits-in-any-order measuring-in-any-order))
   (list "an order may miss a qubit"
         (wrapped '%check-order '(order count)
                  '(funcall original (if (and (listp order) (= 2 (length order))) '(0 1 2) order) count))
         '(orders-are-lists-of-all-qubits))
   (list "operations on the same qubits count as the largest of them"
         '(let ((original (fdefinition 'blackfire/quantum-register::%links)))
           (setf (fdefinition 'blackfire/quantum-register::%links)
            (lambda (steps count)
              (let ((links (funcall original steps count)))
                (dolist (link links links)
                  (setf (blackfire/quantum-register::link-weight link)
                        (loop for step in steps
                              when (equal (blackfire/quantum-register::link-qubits link)
                                          (blackfire/quantum-register::step-qubits step))
                                maximize (blackfire/quantum-register::%step-weight step))))))))
         '(two-operations-reach-the-bound))
   (list "an operation with four terms counts as one with two"
         (wrapped '%step-weight '(step) '(min 1 (funcall original step)))
         '(two-operations-reach-the-bound))
   (list "a cut is as if its left side were the smaller"
         (wrapped '%cut-bounds '(order links)
                  '(loop for bound in (funcall original order links)
                         for place from 1
                         collect (min bound (expt 2 (floor place 2)))))
         '(cuts-are-within-their-bounds))
   (list "the search never puts a qubit into the last two places"
         (wrapped '%best-place '(qubit others links)
                  '(multiple-value-bind (place cost) (funcall original qubit others links)
                    (values (min place (max 0 (- (length others) 2))) cost)))
         '(the-best-place-is-the-best))
   (list "any order that is smaller is suggested"
         '(defun suggest-order (quantum-circuit qubits)
           (let ((links (blackfire/quantum-register::%links
                         (blackfire/quantum-register::%quantum-circuit-steps quantum-circuit qubits) qubits)))
             (values (blackfire/quantum-register::%found-order links qubits 0))))
         '(suggestions-are-orders known-orders-are-found)))
  "Breaks of quantum registers with an order of their own, and of suggested orders.")

(defparameter *encoding-breaks*
  (list
   (list "a quantum register takes no other encoding"
         '(let ((original #'make-quantum-register))
           (setf (fdefinition 'make-quantum-register)
            (lambda (qubits &key seed order encoding)
              (declare (ignore encoding))
              (funcall original qubits :seed seed :order order))))
         '(encodings-that-are-none))
   (list "a flat quantum register draws the other way round"
         '(let ((original (fdefinition 'hyperlattices/internals:%split-number)))
           (setf (fdefinition 'hyperlattices/internals:%split-number)
            (lambda (number weights split)
              (if (= 1 (count-if #'plusp weights))
                  (funcall original number weights split)
                  (reverse (funcall original number (reverse weights) split))))))
         '(one-seed-one-run))
   (list "a flat quantum register keeps one row for two"
         '(let ((original (fdefinition 'hyperlattices/flat-basis::%echelon-rows)))
           (setf (fdefinition 'hyperlattices/flat-basis::%echelon-rows)
            (lambda (rows)
              (multiple-value-bind (echelon leads) (funcall original rows)
                (values (list (first echelon)) (list (first leads)))))))
         '(flat-quantum-registers-agree-with-whole-matrices)))
  "Breaks of quantum registers that keep their state in another encoding.")

(defparameter *root-two-breaks*
  (list
   (list "the inverse of T is T"
         '(defmethod find-gate ((name (eql :tdg)) &rest angles)
           (declare (ignore angles))
           (find-gate :t))
         '(gates-with-the-root-of-2 root-two-quantum-circuits-agree-with-whole-matrices))
   (list "controlled Hadamard is controlled Z"
         '(defmethod find-gate ((name (eql :ch)) &rest angles)
           (declare (ignore angles))
           (find-gate :cz))
         '(gates-with-the-root-of-2 known-answers-with-the-root-of-2))
   (list "the exact root can be the negative one"
         (wrapped '%exact-root '(number)
                  '(let ((root (funcall original number)))
                    (and root (hyperlattices:exact-product -1 root))))
         '(made-gates-with-the-root-of-2 which-gates-take-a-control))
   (list "only a rational has an exact root"
         (wrapped '%exact-root '(number) '(and (rationalp number) (funcall original number)))
         '(which-gates-take-a-control))
   (list "only a rational is an exact root"
         (wrapped '%exact-root '(number)
                  '(let ((root (funcall original number))) (and (rationalp root) root)))
         '(which-gates-take-a-control controls-need-an-exact-root))
   (list "a number with a rational part of 0 is taken for 0"
         (wrapped '%zero-p '(number)
                  '(funcall original (hyperlattices:exact-rational-part number)))
         '(root-two-quantum-circuits-agree-with-whole-matrices))
   (list "a diagonal matrix with the root of 2 in its last entry changes nothing"
         (class-break '(lambda (name m)
                        (if (and (eq 'diagonal-gate name)
                                 (typep (row-major-aref m (1- (array-total-size m)))
                                        'hyperlattices:root-two-number))
                            'identity-gate
                            name)))
         '(gates-with-the-root-of-2))
   (list "a sum leaves the root of 2 out"
         (wrapped '%sum '(numbers) '(hyperlattices:exact-rational-part (funcall original numbers)))
         '(root-two-outcomes-are-images one-seed-one-run-with-the-root-of-2))
   (list "a draw against a chance with the root of 2 takes its rational part for all of it"
         (wrapped '%draws-below '(number chance generator)
                  '(funcall original number
                    (max 0 (min 1 (hyperlattices:exact-rational-part chance))) generator))
         '(root-two-samples-agree root-two-runs-that-end))
   (list "a draw by digits stops after 32 of them"
         '(setf (fdefinition 'blackfire/quantum-register::%draw-by-digits)
           (lambda (probabilities generator)
             (let ((drawn (/ (cl-isaac:rand-bits generator 32) (expt 2 32))))
               (loop with sum = 0
                     for (probability . more) on probabilities
                     for position from 0
                     do (setf sum (hyperlattices:exact-sum sum probability))
                     when (or (null more) (hyperlattices:exact-less-p drawn sum))
                       return position))))
         '(draws-with-the-root-of-2-are-exact))
   (list "a draw by digits forgets that the outcomes before took their part"
         (wrapped '%draw-by-digits '(probabilities generator)
                  '(funcall original (reverse probabilities) generator))
         '(draws-with-the-root-of-2-are-exact root-two-samples-agree))
   (list "the largest of some chances is the first"
         (wrapped '%largest '(numbers) '(progn original (first numbers)))
         '(root-two-samples-agree))
   (list "a weight with the root of 2 may be negative"
         (wrapped 'make-quantum-operation '(outcomes)
                  '(funcall original
                    (loop for (weight . matrix) in outcomes
                          collect (cons (if (and (typep weight 'hyperlattices:root-two-number)
                                                 (blackfire/quantum-register::%real-p weight)
                                                 (minusp (hyperlattices:exact-sign weight)))
                                            0
                                            weight)
                                        matrix))))
         '(refusals-with-the-root-of-2))
   (list "the probability of a run keeps no root of 2"
         '(defmethod quantum-register-success-probability :around ((quantum-register quantum-register))
           (hyperlattices:exact-rational-part (call-next-method)))
         '(root-two-quantum-circuits-agree-with-whole-matrices)))
  "Breaks of gates, noise and draws with the root of 2.")

(defparameter *run-breaks*
  (list
   (list "the runs that come up for an outcome all have it"
         (wrapped '%choice-of '(step)
                  '(let ((choice (funcall original step)))
                    (setf (slot-value choice 'blackfire/quantum-register::known-p) t)
                    choice))
         '(runs-agree-with-the-density-matrix errors-on-a-long-way))
   (list "the likely outcome is taken for no change"
         (wrapped '%choice-of '(step)
                  '(let ((choice (funcall original step)))
                    (when (and (blackfire/quantum-register::choice-usual choice)
                               (blackfire/quantum-register::choice-others choice))
                      (setf (slot-value choice 'blackfire/quantum-register::usual)
                            (cons 1 (gate-map (find-gate :id)))))
                    choice))
         '(runs-agree-with-the-density-matrix))
   (list "no run ends early"
         (wrapped '%choice-of '(step)
                  '(let ((choice (funcall original step)))
                    (setf (slot-value choice 'blackfire/quantum-register::lost) 0)
                    choice))
         '(runs-agree-with-the-density-matrix))
   (list "outcomes that add up to less than 1 are taken for all there are"
         '(setf (fdefinition 'blackfire/quantum-register::%certain-sum-p) (constantly t))
         '(runs-agree-with-the-density-matrix))
   (list "a bound is half of what it should be"
         (wrapped '%probability-bound '(weight matrix) '(/ (funcall original weight matrix) 2))
         '(runs-agree-with-the-density-matrix))
   (list "runs that found the same count once"
         (wrapped '%samples '(quantum-register hyperlattice qubits number)
                  '(loop for (bits) in (funcall original quantum-register hyperlattice qubits number)
                         collect (cons bits 1)))
         '(runs-agree-with-the-density-matrix errors-on-a-long-way)))
  "Breaks of many runs at once.")

(defparameter *angle-breaks*
  (list
   (list "pi is a unit too large"
         (wrapped '%pi '(bits) '(+ 2 (funcall original bits)))
         '(pi-in-whole-numbers))
   (list "the series for pi ends a term early"
         (wrapped '%pi '(bits) '(ash (funcall original (- bits 8)) 8))
         '(pi-in-whole-numbers))
   (list "pi is 22/7"
         (wrapped '%pi '(bits) '(progn original (floor (* 22 (ash 1 bits)) 7)))
         '(pi-in-whole-numbers nearest-turns-are-the-simplest bounds-of-nearest-turns
           gates-are-as-near-as-their-bounds-say))
   (list "the error of a cosine is said to be 0"
         (wrapped '%cosine-and-sine '(x bits)
                  '(multiple-value-bind (cosine sine) (funcall original x bits)
                    (values cosine sine 0)))
         '(cosines-and-sines-in-whole-numbers))
   (list "a sine lacks the term with x^5"
         (wrapped '%cosine-and-sine '(x bits)
                  '(multiple-value-bind (cosine sine error) (funcall original x bits)
                    (values cosine (- sine (floor (expt x 5) (* 120 (ash 1 (* 4 bits))))) error)))
         '(cosines-and-sines-in-whole-numbers nearest-turns-are-the-simplest))
   (list "the simplest fraction may lie outside, by a part in 100 of what is between"
         (wrapped '%simplest-between '(low high)
                  '(funcall original low (+ high (/ (- high low) 100))))
         '(nearest-turns-are-the-simplest))
   (list "the nearest turn is one in the middle, not the simplest"
         (wrapped '%simplest-between '(low high) '(progn original (/ (+ low high) 2)))
         '(nearest-turns-are-the-simplest known-nearest-turns))
   (list "the tolerance is twice what was asked for"
         (wrapped '%turn-within '(units tolerance rational-p bits)
                  '(funcall original units (* 2 tolerance) rational-p bits))
         '(nearest-turns-are-the-simplest bounds-of-nearest-turns too-few-digits-show-no-turn))
   (list "few digits are taken for enough"
         (wrapped '%turn-within '(units tolerance rational-p bits)
                  '(or (funcall original units tolerance rational-p bits) '(1 0)))
         '(too-few-digits-show-no-turn))
   (list "the bound of a turn is half of what it should be"
         (wrapped '%error-of-turn '(units c s bits) '(/ (funcall original units c s bits) 2))
         '(bounds-of-nearest-turns gates-are-as-near-as-their-bounds-say
           largest-changes-reach-the-bounds))
   (list "the bound of a turn is 2 parts in 100 too large"
         (wrapped '%error-of-turn '(units c s bits)
                  '(* 102/100 (funcall original units c s bits)))
         '(bounds-of-nearest-turns largest-changes-reach-the-bounds))
   (list "whole turns are taken off without a change of sign"
         (wrapped '%angle-in-units '(angle bits) '(values (funcall original angle bits)))
         '(whole-turns-show-with-a-control gates-are-as-near-as-their-bounds-say))
   (list "a turn back is another turn than the one there"
         (wrapped '%nearest-half-angle '(angle tolerance rational-p)
                  '(funcall original angle
                    (if (minusp (second angle)) (* 9/10 tolerance) tolerance) rational-p))
         '(turning-back-undoes-a-turn a-fourier-transform-and-back))
   (list "a turn with a control may have any length"
         (wrapped '%nearest-half-angle '(angle tolerance rational-p)
                  '(progn rational-p (funcall original angle tolerance nil)))
         '(gates-are-as-near-as-their-bounds-say whole-turns-show-with-a-control))
   (list "a quarter of pi is half of it"
         (wrapped '%exact-part-of-pi '(number)
                  '(funcall original (if (= 1/4 number) 1/2 number)))
         '(known-nearest-turns gates-are-as-near-as-their-bounds-say))
   (list "a tolerance of its own does not come before *ANGLE-TOLERANCE*"
         (wrapped '%tolerance-of '(rest angle operation)
                  '(funcall original (if *angle-tolerance* '() rest) angle operation))
         '(what-an-angle-can-be))
   (list "a negative tolerance is taken for a positive one"
         (wrapped '%tolerance-of '(rest angle operation)
                  '(funcall original (if (realp (first rest)) (cons (abs (first rest)) (rest rest)) rest)
                    angle operation))
         '(what-an-angle-can-be))
   (list "the angles of :BARENCO count once each"
         (wrapped '%error-sum '(half-angles &rest factors)
                  '(progn factors (funcall original half-angles)))
         '(bounds-of-gates-are-those-of-their-angles gates-are-as-near-as-their-bounds-say
           largest-changes-reach-the-bounds))
   (list "the last angle of :U3 has no bound"
         (wrapped '%error-sum '(half-angles &rest factors)
                  '(apply original (if (third half-angles) (butlast half-angles) half-angles) factors))
         '(bounds-of-gates-are-those-of-their-angles gates-are-as-near-as-their-bounds-say))
   (list "the inverse of a gate has no bound"
         '(defmethod gate-adjoint :around ((gate gate))
           (let ((adjoint (call-next-method)))
             (setf (slot-value adjoint 'blackfire/quantum-register::error-bound) 0)
             adjoint))
         '(bounds-of-gates-are-those-of-their-angles))
   (list "a gate with controls has no bound"
         '(defmethod controlled-gate :around ((gate gate) &optional controls)
           (declare (ignore controls))
           (let ((controlled (call-next-method)))
             (setf (slot-value controlled 'blackfire/quantum-register::error-bound) 0)
             controlled))
         '(bounds-of-gates-are-those-of-their-angles gates-are-as-near-as-their-bounds-say
           quantum-registers-are-as-near-as-their-bounds-say))
   (list "a quantum register keeps the largest bound of its gates"
         '(defmethod run-quantum-circuit :around ((quantum-register quantum-register) quantum-circuit)
           (let ((before (quantum-register-error-bound quantum-register)))
             (call-next-method)
             (setf (slot-value quantum-register 'blackfire/quantum-register::error-bound)
                   (loop with largest = before
                         for operation in quantum-circuit
                         for found = (blackfire/quantum-register::%quantum-operation
                                      operation (quantum-register-qubits quantum-register))
                         when (typep found 'gate)
                           do (setf largest (max largest (gate-error-bound found)))
                         finally (return largest)))
             quantum-register))
         '(quantum-registers-are-as-near-as-their-bounds-say bounds-of-quantum-registers-add-up)))
  "Breaks of turns by any angle and of what they say about their errors.")

(defun sample-wrapped (name lambda-list form)
  "A form that makes the function NAME of BLACKFIRE/SAMPLES that of FORM, in which ORIGINAL is the old one."
  (let ((symbol (find-symbol (symbol-name name) "BLACKFIRE/SAMPLES")))
    `(let ((original (fdefinition ',symbol)))
       (declare (ignorable original))
       (setf (fdefinition ',symbol) (lambda ,lambda-list (declare (ignorable ,@(set-difference lambda-list lambda-list-keywords))) ,form)))))

(defparameter *sample-breaks*
  (list
   (list "y is measured as x"
         (sample-wrapped '#:axes-quantum-circuit '(axes) '(remove :sdg (funcall original axes) :key #'first))
         '(means-are-those-of-pauli-matrices confirmations-are-within-their-bound))
   (list "a product with Y has the other sign"
         (sample-wrapped '#:%product-phase '(x z) '(conjugate (funcall original x z)))
         '(means-are-those-of-pauli-matrices))
   (list "samples along the same axes stay apart"
         (sample-wrapped '#:%joined-contexts '(contexts) 'contexts)
         '(settings-are-all-of-them-once))
   (list "the counts of a context can be changed from outside"
         '(defmethod context-counts ((context blackfire/samples:sample-context))
           (blackfire/samples::%context-counts context))
         '(contexts-keep-what-was-found))
   (list "the bound on the means leaves out the chance to be unlucky"
         (sample-wrapped '#:%statistical-square '(spread chance) '(/ spread 2))
         '(true-states-agree-and-others-are-refuted))
   (list "the order of the qubits is forgotten"
         (sample-wrapped '#:%chosen '(samples qubits) 'samples)
         '(true-states-agree-and-others-are-refuted))
   (list "negative eigenvalues are left out and the rest stay as they are"
         (sample-wrapped '#:%kept-values '(values)
                         '(loop for value in values
                                while (plusp value) collect (/ value blackfire/samples::+unit+)))
         '(kept-values-are-those-of-the-nearest-state))
   (list "eigenvalues are taken for exact"
         (sample-wrapped '#:%eigenvalues-within '(matrix vectors)
                         '(let ((values (mapcar #'car (blackfire/samples::%eigenpairs matrix))))
                           (values (/ (+ (first (last values)) (ash 1 30)) blackfire/samples::+unit+)
                                   (/ (first values) blackfire/samples::+unit+))))
         '(eigenvalues-are-found-and-bounded))
   (list "the bound of an estimate is a twentieth of what it should be"
         (sample-wrapped '#:%distance-bound '(mixture matrix vectors square threshold)
                         '(/ (funcall original mixture matrix vectors square threshold) 20))
         '(estimates-are-within-their-bound))
   (list "missing settings are not noticed"
         (sample-wrapped '#:%check-determined '(samples) 'nil)
         '(missing-settings-are-named))
   (list "the quantum register forgets the bound of its samples"
         '(defmethod quantum-register-sampling-bound ((quantum-register quantum-register)) (values 0 0))
         '(sampled-quantum-registers-are-quantum-registers estimates-are-within-their-bound))
   (list "the share of failures is taken for their chance"
         (sample-wrapped '#:%failure-bound '(failures size chance) '(/ failures size))
         '(rates-of-failures-are-bounded-by-the-binomial-tail confirmations-are-wrong-as-often-as-they-may-be))
   (list "parities are guessed and not proved"
         (sample-wrapped '#:%certain-p '(turned set) 't)
         '(confirmations-that-fail-say-why))
   (list "a mixed state is taken for a pure one"
         '(setf (fdefinition 'hyperlattices:purity) (constantly 1))
         '(confirmations-that-fail-say-why))
   (list "a confirmation changes the quantum register"
         (sample-wrapped '#:%copied-quantum-register '(quantum-register) 'quantum-register)
         '(known-states-are-confirmed-by-two-settings))
   (list "a part has its qubits in the order of their numbers"
         '(defmethod part-samples :around (samples qubits)
           (call-next-method samples (sort (copy-list qubits) (function <))))
         '(parts-have-the-samples-of-their-qubits))
   (list "groups are always taken for independent"
         (sample-wrapped '#:%grouped-quantum-register '(samples groups apart chance seed estimate &optional readout)
                         '(funcall original samples groups t chance seed estimate readout))
         '(groups-are-within-their-bounds groups-reach-many-qubits))
   (list "only the last operation joins its qubits"
         (sample-wrapped '#:%joined-groups '(links count) '(funcall original (last links) count))
         '(groups-are-what-operations-join))
   (list "the image of a product loses its signs"
         (sample-wrapped '#:%product-image '(matrix factor x z)
                         '(loop for (coefficient . product) in (funcall original matrix factor x z)
                                collect (cons (if (realp coefficient) (abs coefficient) coefficient) product)))
         '(images-are-those-of-whole-matrices))
   (list "the last of the confirming settings is left out"
         (sample-wrapped '#:%covering-axes '(products count) '(butlast (funcall original products count)))
         '(images-are-those-of-whole-matrices))
   (list "a quantum circuit is taken for one that makes the state of the quantum register"
         '(setf (fdefinition 'hyperlattices:equal-states-p) (constantly t))
         '(quantum-circuits-confirm-what-parities-do-not))
   (list "the bound by a quantum circuit is a tenth of what it should be"
         (sample-wrapped '#:%missed-by-quantum-circuit '(contexts products chance count)
                         '(multiple-value-bind (missed missing) (funcall original contexts products chance count)
                           (values (and missed (/ missed 10)) missing)))
         '(quantum-circuits-confirm-their-states))
   (list "the layout goes by pairs of qubits alone"
         (sample-wrapped '#:%map-dependences '(function samples)
                         '(funcall original
                           (lambda (qubits part size)
                             (unless (rest (rest qubits)) (funcall function qubits part size)))
                           samples))
         '(lines-are-found-from-samples)))
  "Breaks of states from samples.")

(defun operation-break (function)
  "A form that makes the gate of an operation the value of FUNCTION on the gate and the operation."
  `(let ((original (fdefinition 'blackfire/quantum-register::%quantum-operation)))
     (setf (fdefinition 'blackfire/quantum-register::%quantum-operation)
           (lambda (operation count)
             (multiple-value-bind (gate qubits) (funcall original operation count)
               (values (funcall ,function gate operation) qubits))))))

(defun derived-break (class form)
  "A form that makes FORM, of FUNCTION, SYSTEM and ARGUMENTS, the quantum circuit of a function of
CLASS."
  `(defmethod blackfire/system::derived-quantum-circuit ((function ,class) system arguments)
     (declare (ignorable system arguments))
     ,form))

(defparameter *system-breaks*
  (list
   (list "(:ADJOINT OPERATION) does the operation"
         '(setf (fdefinition 'gate-adjoint) #'identity)
         '(adjoint-operations-undo-exactly functors-have-their-matrices programs-in-radians-are-undone-exactly))
   (list "(:CONJUGATE OPERATION) is the adjoint"
         '(setf (fdefinition 'gate-conjugate) #'gate-adjoint)
         '(conjugate-operations-are-conjugate adjoints-undo-gates-and-keep-the-class
           doubled-is-the-conjugate-and-not-the-adjoint functors-have-their-matrices))
   (list "(:CONJUGATE OPERATION) does the operation"
         '(setf (fdefinition 'gate-conjugate) #'identity)
         '(conjugate-operations-are-conjugate doubled-holds-the-density-matrix))
   (list ":U-THETA turns the other way"
         (gate-break :u-theta '#'dagger)
         '(gates-have-textbook-matrices phi-gates-have-their-documented-matrices))
   (list ":U2 has no phase"
         '(defmethod find-gate :around ((name (eql :u2)) &rest angles)
           (apply #'call-next-method name (append (butlast angles) '(0))))
         '(gates-have-textbook-matrices phi-gates-have-their-documented-matrices))
   (list "U is the operation :U3, which has another phase"
         '(defmethod phi:u ((system virtual-quantum-system) qubit theta phi lamda)
           (apply-operation system (list :u3 qubit theta phi lamda)))
         '(phi-gates-have-their-documented-matrices functors-have-their-matrices))
   (list "the square root of NOT is QGAME's"
         '(defmethod phi:square-root-of-not ((system virtual-quantum-system) qubit)
           (apply-operation system (list :ry qubit '(:pi 1/2))))
         '(phi-gates-have-their-documented-matrices))
   (list "a gate has no method"
         '(remove-method #'phi:nand (find-method #'phi:nand '()
                                     (list* (find-class 'virtual-quantum-system)
                                      (make-list 3 :initial-element (find-class 't)))))
         '(every-function-of-the-interface-is-covered))
   (list "a gate returns nothing"
         '(defmethod phi:swap ((system virtual-quantum-system) a b)
           (apply-operation system (list :swap a b))
           nil)
         '(phi-gates-have-their-documented-matrices))
   (list "ADJOINT keeps the order"
         '(setf (fdefinition 'blackfire/system::%adjoint-quantum-circuit)
           (lambda (quantum-circuit) (loop for operation in quantum-circuit collect (list :adjoint operation))))
         ;; FUNCTORS-HAVE-THEIR-MATRICES draws few gates whose adjoint has an order, and misses this 1 time in 3.
         '(programs-in-radians-are-undone-exactly))
   (list "a control is on the last operation only"
         '(setf (fdefinition 'blackfire/system::%controlled-quantum-circuit)
           (lambda (controls quantum-circuit)
             (append (butlast quantum-circuit)
              (loop for operation in (last quantum-circuit) collect (list :controlled controls operation)))))
         '(functors-take-programs functors-have-their-matrices))
   (list "a list of controls is only one control"
         '(setf (fdefinition 'blackfire/system::%split-controls)
           (lambda (function arguments)
             (let ((count (or (blackfire/system::controlled-function-number function) 1)))
               (values (subseq arguments 0 count) (nthcdr count arguments)))))
         '(functors-have-their-matrices functors-work-on-every-gate functors-know-their-base))
   (list "HERMITIAN has Hadamard gates around it, as in Q#"
         (derived-break 'blackfire/system::hermitian-function
          '(let ((quantum-circuit (blackfire/system::%base-quantum-circuit function system (rest arguments)))
                 (controls (list (first arguments))))
             (append (list (list :h (first arguments)))
              (blackfire/system::%controlled-quantum-circuit controls quantum-circuit)
              (list (list :x (first arguments)))
              (blackfire/system::%controlled-quantum-circuit controls (blackfire/system::%adjoint-quantum-circuit quantum-circuit))
              (list (list :h (first arguments))))))
         '(functors-have-their-matrices functors-work-on-every-gate hermitian-is-its-own-inverse))
   (list "HERMITIAN does not undo the function"
         (derived-break 'blackfire/system::hermitian-function
          '(let ((quantum-circuit (blackfire/system::%base-quantum-circuit function system (rest arguments)))
                 (controls (list (first arguments))))
             (append (blackfire/system::%controlled-quantum-circuit controls quantum-circuit)
              (list (list :x (first arguments)))
              (blackfire/system::%controlled-quantum-circuit controls quantum-circuit))))
         '(functors-have-their-matrices functors-work-on-every-gate hermitian-is-its-own-inverse))
   (list "DOUBLED does the same function twice"
         '(setf (fdefinition 'blackfire/system::%conjugate-quantum-circuit) #'identity)
         '(functors-have-their-matrices doubled-is-the-conjugate-and-not-the-adjoint
           doubled-holds-the-density-matrix))
   (list "DOUBLED moves angles that are integers"
         '(setf (fdefinition 'blackfire/system::%move-operation)
           (lambda (operation function) (sublis (list (cons 0 (funcall function 0)) (cons 1 (funcall function 1))) operation)))
         '(functors-know-their-base))
   (list "a pair can share a qubit with another"
         '(setf (fdefinition 'blackfire/system::%check-pairs) (constantly nil))
         '(functors-refuse-what-they-cannot-do))
   (list "a function whose operations are written down does them too"
         '(defmethod function-quantum-circuit :after ((system virtual-quantum-system) function &rest arguments)
           (apply function system arguments))
         '(programs-do-what-their-quantum-circuits-do functors-refuse-what-they-cannot-do))
   (list "a function can look at the state while its operations are written down"
         '(remove-method #'quantum-register-hyperlattice
           (find-method #'quantum-register-hyperlattice '(:before) (list (find-class 'virtual-quantum-system))))
         '(functors-refuse-what-they-cannot-do))
   (list "a refusal leaves the system writing"
         '(defmethod function-quantum-circuit ((system virtual-quantum-system) function &rest arguments)
           (let ((outer (blackfire/system::%written system)))
             (setf (blackfire/system::%written system) '())
             (apply function system arguments)
             (prog1 (reverse (blackfire/system::%written system))
               (setf (blackfire/system::%written system) outer))))
         '(functors-refuse-what-they-cannot-do))
   (list "a system forgets its tolerance"
         '(setf (fdefinition 'blackfire/system::%with-tolerance)
           (lambda (system function) (declare (ignore system)) (funcall function)))
         '(radians-need-a-tolerance programs-in-radians-are-undone-exactly))
   (list "the tolerance of all quantum registers comes first"
         '(setf (fdefinition 'blackfire/system::%with-tolerance)
           (lambda (system function)
             (let ((*angle-tolerance* (or *angle-tolerance* (system-angle-tolerance system))))
               (funcall function))))
         '(radians-need-a-tolerance))
   (list "MEASURE is a Bell measurement"
         '(defmethod phi:measure :before ((system virtual-quantum-system) (qubits list))
           (when (= 2 (length qubits))
             (run-quantum-circuit system (list (list :cnot (first qubits) (second qubits)) (list :h (first qubits))))))
         '(other-names-do-the-same measurements-find-the-bell-states measured-qubits-keep-their-bits))
   (list "a system that starts from a quantum register forgets its bounds"
         '(let ((original (fdefinition 'blackfire/quantum-register::%take-state)))
           (setf (fdefinition 'blackfire/quantum-register::%take-state)
            (lambda (quantum-register other seed)
              (prog1 (funcall original quantum-register other seed)
                (setf (slot-value quantum-register 'blackfire/quantum-register::error-bound) 0
                      (slot-value quantum-register 'blackfire/quantum-register::sampling-bound) '(0 . 0))))))
         '(systems-start-from-quantum-registers)))
  "Breaks of the virtual quantum system and its functors, and of what the quantum register got for
them.")

;;; The names of the noise package that the breaks below change are internal, so they are written whole.

(defun around-break (name lambda-list &rest forms)
  "A form that makes the function NAME do FORMS with LAMBDA-LIST, in which ORIGINAL is the function that was there."
  `(let ((original (fdefinition ',name)))
     (declare (ignorable original))
     (setf (fdefinition ',name) (lambda ,lambda-list (declare (ignorable ,@(set-difference (mapcar (lambda (x) (if (consp x) (first x) x)) lambda-list)
                                                                                           lambda-list-keywords)))
                                  ,@forms))))

(defparameter *measured-noise-breaks*
  (list
   (list "a noisy operator has its noise before the gate"
         (around-break 'blackfire/noise::%noisy-operators '(quantum-circuit model qubits)
                       '(loop for operation in quantum-circuit
                              append (let ((both (funcall original (list operation) model qubits)))
                                       (append (rest both) (list (first both))))))
         '(both-forms-do-the-noise-of-the-model noisy-functions-are-refused-or-done))
   (list "qubits that wait have no noise on a noisy system"
         '(setf (fdefinition 'blackfire/noise::%noisy-system) #'blackfire/noise::%noisy-operators)
         '(both-forms-do-the-noise-of-the-model forms-differ-as-the-note-says long-programs-differ-more classes-have-their-noise
           signatures-choose-a-method))
   (list "a noisy operator has the noise of the whole system"
         '(setf (fdefinition 'blackfire/noise::%noisy-operators) #'blackfire/noise::%noisy-system)
         '(both-forms-do-the-noise-of-the-model forms-differ-as-the-note-says long-programs-differ-more))
   (list "a noisy system has its noise once, at the end"
         (around-break 'blackfire/noise::%noisy-system '(quantum-circuit model qubits)
                       '(append quantum-circuit (noise-model-parts model qubits)))
         '(both-forms-do-the-noise-of-the-model a-program-is-its-pieces-when-no-gate-moves-up long-programs-differ-more))
   (list "the second step goes into the first"
         (around-break 'quantum-circuit-steps '(quantum-circuit qubits)
                       '(let ((steps (funcall original quantum-circuit qubits)))
                         (if (rest steps) (cons (append (first steps) (second steps)) (rest (rest steps))) steps)))
         '(steps-are-as-few-as-the-longest-chain both-forms-do-the-noise-of-the-model))
   (list "steps from a function are not checked"
         (around-break 'blackfire/noise::%check-steps '(steps quantum-circuit qubits) 'steps)
         '(steps-can-be-given))
   (list "a rule for a gate's name comes before one for its qubits"
         (around-break 'blackfire/noise::%added-noise '(model operation places)
                       '(let ((by-name (find (first operation) (blackfire/noise::%model-gates model) :key #'car)))
                         (if by-name
                             (loop for qubit in places collect (list (cdr by-name) qubit))
                             (funcall original model operation places))))
         '(both-forms-do-the-noise-of-the-model))
   (list "a part that reaches out of a gate is left out"
         (around-break 'blackfire/noise::%own-part '(part places)
                       '(when (subsetp (rest part) places) part))
         '(both-forms-do-the-noise-of-the-model forms-differ-as-the-note-says noise-maps-are-noise))
   (list "a model moves the other way"
         (around-break 'move-noise-model '(model qubits)
                       '(funcall original model (loop for k below (length qubits) collect (or (position k qubits) k))))
         '(moved-noise-is-the-same-noise))
   (list "a signature without a method is accepted"
         (around-break 'blackfire/system::%method-for-p '(function classes) 't)
         '(signatures-choose-a-method))
   (list "the noise of a class of one's own is not asked for"
         '(defmethod system-noise :around ((system virtual-quantum-system))
           (or (slot-value system 'blackfire/system::noise) (make-noise-model)))
         '(classes-have-their-noise))
   (list "a noisy function gets the noise again"
         '(remove-method #'phi:quantum-chaotic
           (find-method #'phi:quantum-chaotic '() (list (find-class 'blackfire/system::noisy-function))))
         '(noisy-functions-are-refused-or-done))
   (list "U is three operations"
         '(defmethod phi:u ((system virtual-quantum-system) qubit theta phi lamda)
           (dolist (operation (list (list :rz qubit lamda) (list :ry qubit theta) (list :rz qubit phi)) system)
             (apply-operation system operation)))
         '(noisy-programs-in-radians signatures-choose-a-method))
   (list "the matrix of noise has no conjugate in it"
         '(defmethod noise-map-matrix :around ((noise-map noise-map))
           (let* ((outcomes (blackfire/noise::%outcomes noise-map))
                  (size (expt 2 (quantum-operation-qubits noise-map))))
             (table (* size size) (* size size)
                    (lambda (row column)
                      (reduce #'exact-sum
                              (loop for (weight . matrix) in outcomes
                                    collect (exact-product weight (exact-product (aref matrix (floor row size) (floor column size))
                                                                                 (aref matrix (mod row size) (mod column size))))))))))
         '(one-matrix-does-what-the-noise-does matrices-of-all-noises))
   (list "the matrix of noise has its rows as columns"
         '(defmethod noise-map-matrix :around ((noise-map noise-map))
           (let ((matrix (call-next-method)))
             (table (array-dimension matrix 0) (array-dimension matrix 1) (lambda (i j) (aref matrix j i)))))
         '(one-matrix-does-what-the-noise-does matrices-of-all-noises))
   (list "a matrix that is that of no noise is taken for none"
         (around-break 'blackfire/noise::%outcomes-of-matrix '(matrix)
                       '(or (funcall original matrix) (list (cons 1 (unit-matrix (isqrt (array-dimension matrix 0)))))))
         '(wrong-matrices-are-refused))
   (list "noise maps are composed in the other order"
         '(defmethod compose-noise-maps :around (first &rest more)
           (let ((all (reverse (cons first more))))
             (apply #'call-next-method all)))
         '(noise-maps-are-composed-and-compared))
   (list "all noise is at the distance 0"
         (around-break 'noise-map-distance '(first second) '(progn (funcall original first second) 0))
         '(noise-maps-are-composed-and-compared noise-with-memory-shows))
   (list "noise from samples adds nothing to the bound of a quantum register"
         (around-break 'blackfire/quantum-register::%bound-after '(bound more) 'bound)
         '(bounds-of-noise-add-up))
   (list "a chance counts each time that the noise is done"
         '(defmethod blackfire/quantum-register::%operation-sources :around ((operation noise-map))
           (mapcar #'copy-list (call-next-method)))
         '(bounds-of-noise-add-up))
   (list "the two states along y are exchanged when they are prepared"
         (around-break 'prepared-quantum-circuit '(axes bits)
                       '(funcall original axes (loop for axis in axes for bit in bits collect (if (eq :y axis) (- 1 bit) bit))))
         '(prepared-states-stand-for-bell-pairs noise-is-found-from-exact-samples))
   (list "the runs of a setting are pooled, whatever was prepared"
         (around-break 'blackfire/samples::%context-means '(context &optional (prepared 0)) '(funcall original context))
         '(noise-is-found-from-exact-samples))
   (list "what is missing to all probabilities is not added"
         (around-break 'blackfire/noise::%filling '(missing left scale dimension) ''())
         '(noise-is-found-from-exact-samples bounds-hold-for-drawn-samples shared-noise-is-found))
   (list "the bound leaves out the way to the nearest noise"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits)
                       '(multiple-value-bind (outcomes distance way) (funcall original table off qubits digits)
                         (values outcomes (- distance way) way)))
         '(a-bound-covers-what-fits-no-noise))
   (list "small parts of the noise are left out"
         (around-break 'blackfire/noise::%nearest-outcomes '(state &optional (square 0)) '(list (first (funcall original state square))))
         '(small-errors-stay-in-the-noise noise-is-found-from-exact-samples))
   (list "the empty quantum circuit is taken to have no errors"
         (around-break 'blackfire/noise::%divided-table '(table off empty empty-off samples)
                       '(funcall original table off (blackfire/noise::%unit-table (array-dimension table 0)) empty-off samples))
         '(errors-of-preparing-and-reading-are-divided-out))
   (list "the noise is divided from the other side"
         (around-break 'blackfire/noise::%divided-table '(table off empty empty-off samples)
                       '(flet ((turned (table) (blackfire/noise::%transposed table)))
                         (multiple-value-bind (quotient off) (funcall original (turned table) off (turned empty) empty-off samples)
                           (values (turned quotient) off))))
         '(errors-of-preparing-and-reading-are-divided-out))
   (list "a gate that is named is not taken out"
         (around-break 'blackfire/noise::%gate-table '(gate qubits)
                       '(progn (funcall original gate qubits) (blackfire/noise::%unit-table (expt 4 qubits))))
         '(two-qubits-and-a-gate))
   (list "a line of the settings is there twice"
         (around-break 'blackfire/noise::%field-product '(a b) '(funcall original (if (= a 8) 7 a) b))
         '(settings-show-every-pair))
   (list "a qubit keeps what it has of the shared noise"
         (around-break 'blackfire/noise::%part-table '(table place) '(blackfire/noise::%unit-table 4))
         '(shared-noise-is-found))
   (list "turns that two qubits share are not looked for"
         (around-break 'blackfire/noise::%shared-step '(numbers off slopes damping)
                       '(let ((new (funcall original numbers off slopes damping)))
                          (and new (append (subseq new 0 9) (make-list 9 :initial-element 0)))))
         '(shared-noise-is-found))
   (list "the search for shared noise takes steps that lead away"
         (around-break 'blackfire/noise::%sum-of-squares '(table)
                       '(progn (funcall original table) (decf (get 'steps 'left 0))))
         '(the-search-for-shared-noise-leads-to-the-samples))
   (list "it doesn't matter how little shared noise leaves of a qubit"
         (around-break 'blackfire/noise::%shared-noise '(table spread singles single-spread pair samples)
                       '(progn single-spread (funcall original table spread singles 0 pair samples)))
         '(strong-shared-noise-is-found-from-drawn-samples))
   (list "the search for shared noise ends after one step"
         (around-break 'blackfire/noise::%shared-step '(numbers off slopes damping)
                       '(and (every #'zerop numbers) (funcall original numbers off slopes damping)))
         '(shared-noise-is-found strong-shared-noise-is-found-from-drawn-samples))
   (list "the check looks at neighbors alone"
         (around-break 'blackfire/noise::%sets-of '(qubits most)
                       '(remove-if (lambda (places) (> (- (first (last places)) (first places)) 1)) (funcall original qubits most)))
         '(models-are-checked))
   (list "the check looks at two qubits at most"
         (around-break 'blackfire/noise::%sets-of '(qubits most) '(funcall original qubits (min 2 most)))
         '(models-are-checked))
   (list "the check forgets the errors of reading"
         (around-break 'blackfire/noise::%before-parts '(product parts readings qubits) '(funcall original product parts nil qubits))
         '(models-with-errors-of-reading)))
  "Breaks of noise as an object, of noise from samples, and of QUANTUM-CHAOTIC.")

(defparameter *tomography-breaks*
  (list
   ;; The three that follow make a bound too small by a constant. Samples don't show that, since the bounds are cautious.
   (list "each of the two bounds of a process gets the whole chance"
         '(defmethod sampled-quantum-process :around ((samples blackfire/samples:state-samples) &rest options &key (chance 1/1000) faithful &allow-other-keys)
           (if faithful (apply #'call-next-method samples :chance (* 2 chance) options) (call-next-method)))
         '(bounds-of-a-process-are-those-of-the-proofs))
   (list "the bound from the variance has four times its chance"
         ;; The test has the chance 1/1000.
         (around-break 'blackfire/samples::%logarithm-above '(number) '(funcall original (if (= 8000 number) 2000 number)))
         '(bounds-of-a-fidelity-are-those-of-the-proofs))
   (list "the sum for the bound from the range is a quarter of what it is"
         (around-break 'blackfire/samples::%logarithm-above '(number) '(if (= 4000 number) (/ (funcall original number) 4) (funcall original number)))
         '(bounds-of-a-fidelity-are-those-of-the-proofs))
   (list "a phase is divided by a length that is rounded to a unit"
         '(defun blackfire/samples::%rotation (above below entry size)
           (let* ((unit blackfire/samples::+unit+)
                  (difference (- below above))
                  (tangent (* (if (minusp difference) -1 1)
                              (floor (* 2 size unit) (+ (abs difference) (isqrt (+ (* difference difference) (* 4 size size)))))))
                  (cosine (floor (* unit unit) (isqrt (+ (* unit unit) (* tangent tangent)))))
                  (sine (floor (* tangent cosine) unit)))
             (values cosine (complex (round (* sine (realpart entry)) size) (round (* sine (imagpart entry)) size)))))
         '(eigenvectors-keep-their-length more-runs-bring-noise-nearer))
   (list "the Choi matrix is taken with its first qubits transposed"
         (around-break 'blackfire/noise::%one-matrix-of-choi '(choi)
                       '(let ((half (isqrt (array-dimension choi 0))))
                         (funcall original (table (* half half) (* half half)
                                                  (lambda (row column)
                                                    (multiple-value-bind (k i) (floor row half)
                                                      (multiple-value-bind (l j) (floor column half)
                                                        (aref choi (+ (* half l) i) (+ (* half k) j)))))))))
         '(forms-of-a-process-give-each-other-back))
   (list "the Pauli matrix Y has the other sign"
         (around-break 'blackfire/noise::%pauli-entry '(number row qubits)
                       '(multiple-value-bind (column value) (funcall original number row qubits) (values column (conjugate value))))
         '(pauli-matrices-of-known-gates))
   (list "every run is taken to get through"
         '(defmethod fidelity :around ((object quantum-process) (target list))
           (values (call-next-method) 1))
         '(fidelities-are-overlaps-of-bell-pairs))
   (list "a process takes no step, as noise does"
         (around-break 'blackfire/noise::%gate-places '(operation qubits)
                       '(multiple-value-bind (found places) (blackfire/quantum-register::%quantum-operation operation qubits) (values places (typep found 'gate))))
         '(measured-gates-take-a-step))
   (list "a process as noise forgets its bound"
         (around-break 'blackfire/noise::%process-as '(kind process new-p bound chance) '(funcall original kind process t bound chance))
         '(processes-are-made-and-refused))
   (list "one of two states is the conjugate one"
         (around-break 'blackfire/samples::%overlap '(quantum-register pure)
                       '(let ((first (state-of quantum-register)) (second (state-of pure)) (sum 0))
                         (dotimes (k (array-total-size first) sum)
                           (setf sum (exact-sum sum (exact-product (row-major-aref first k) (row-major-aref second k)))))))
         '(fidelities-of-quantum-registers))
   (list "the order of the qubits of a state is forgotten"
         (around-break 'blackfire/samples::%density-by-qubits '(quantum-register most)
                       '(progn (funcall original quantum-register most) (state-of quantum-register)))
         '(fidelities-from-exact-samples any-state-can-be-bounded))
   (list "the target of a fidelity from counts is the transposed gate"
         (around-break 'blackfire/noise::%bell-pairs-after '(target qubits)
                       '(funcall original
                                 (loop for gate in (reverse (blackfire/noise::%check-gates target)) collect (list :adjoint (list :conjugate gate)))
                                 qubits))
         '(fidelities-from-exact-samples fidelities-from-samples-are-within-their-bound))
   (list "one of the settings for a fidelity is left out"
         (around-break 'blackfire/samples::%covering-axes '(products count) '(or (rest (funcall original products count)) (funcall original products count)))
         '(settings-for-a-fidelity-are-few))
   (list "the bound of a fidelity is a tenth of what it should be"
         (around-break 'blackfire/samples::%fidelity-from-counts '(samples products prepared chance)
                       '(multiple-value-bind (found bound) (funcall original samples products prepared chance) (values found (/ bound 10))))
         '(fidelities-from-samples-are-within-their-bound))
   (list "all runs of a setting count the same, whatever was prepared"
         (around-break 'blackfire/samples::%fidelity-from-counts '(samples products prepared chance)
                       '(progn prepared (funcall original samples products 0 chance)))
         '(fidelities-from-exact-samples))
   (list "a product that no setting shows counts as 0"
         (around-break 'blackfire/samples::%times-shown '(products samples)
                       '(handler-case (funcall original products samples)
                         (undetermined-state () (let ((times (make-hash-table)))
                                                  (loop for (product) in products do (setf (gethash product times) 1))
                                                  times))))
         '(wrong-samples-for-a-fidelity))
   (list "the part before a process is not made even"
         (around-break 'blackfire/samples::%lack-before '(matrix before)
                       '(values (table before before (constantly 0)) (nth-value 1 (funcall original matrix before))))
         '(states-are-processes-with-nothing-before))
   (list "the nearest density matrix is scaled, as in 0.12.0"
         '(defmethod blackfire/samples::%nearest-parts ((shown blackfire/samples::shown-process) &optional matrix vectors)
           (declare (ignore matrix vectors))
           (call-next-method))
         '(states-are-processes-with-nothing-before nearest-processes-are-nearer))
   (list "what is missing to all probabilities is not added to a process"
         (around-break 'blackfire/noise::%filling '(missing left scale dimension) ''())
         '(nearest-processes-are-nearer))
   (list "small parts of an estimate are kept by default"
         (around-break 'blackfire/samples::%best-rank '(values weights square threshold most) '(length weights))
         '(nearest-states-keep-their-parts))
   (list "small parts of an estimate are left out when all are asked for"
         (around-break 'blackfire/samples::%estimate '(samples chance &key most estimate readout) '(funcall original samples chance :most most :readout readout))
         '(nearest-states-keep-their-parts))
   (list "an estimate of before gets its parts in another way"
         (around-break 'blackfire/samples::%kept-values '(values) '(mapcar (lambda (value) (- value 1/100)) (funcall original values)))
         '(estimates-of-states-are-those-of-before))
   (list "the bound of a given state leaves out the way from the estimate"
         (around-break 'blackfire/samples::%half-trace-norm-above '(matrix) '(progn (funcall original matrix) 0))
         '(any-state-can-be-bounded))
   (list "the second bound is a twentieth of what it should be"
         (around-break 'blackfire/samples::%bound-by-parts '(shown matrix)
                       '(let ((bound (funcall original shown matrix))) (and bound (/ bound 20))))
         '(bounds-of-processes-hold))
   (list "the runs of both prepared states are counted together"
         (around-break 'blackfire/samples::%context-means '(context &optional (prepared 0)) '(funcall original context))
         '(the-spread-of-a-table-is-what-chance-makes-it))
   (list "the bound of a process leaves out the way to it"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits)
                       '(multiple-value-bind (outcomes distance way) (funcall original table off qubits digits)
                         (values outcomes (- distance way) way)))
         '(samples-that-fit-no-process)))
  "Breaks of the tomography of states and processes.")

(defparameter *statistics-breaks*
  (list
   (list "the gates that take y to z come in the wrong order"
         (around-break 'axes-quantum-circuit '(axes) '(reverse (funcall original axes)))
         '(programs-follow-quantum-statistics))
   (list "a measurement leaves the state as it was"
         '(defmethod measure-qubits :around ((quantum-register quantum-register) qubits)
           (declare (ignore qubits))
           (let ((state (quantum-register-hyperlattice quantum-register)))
             (prog1 (call-next-method)
               (setf (slot-value quantum-register 'blackfire/quantum-register::hyperlattice) state))))
         '(results-in-time-follow-quantum-statistics))
   (list "a measurement is of the next qubit"
         '(defmethod measure-qubits :around ((quantum-register quantum-register) qubits)
           (call-next-method quantum-register
            (loop for qubit in qubits collect (mod (1+ qubit) (quantum-register-qubits quantum-register)))))
         '(results-in-time-follow-quantum-statistics))
   (list "each group of runs is counted twice"
         '(defmethod sample-runs :around ((quantum-register quantum-register) quantum-circuit qubits number)
           (loop for (bits . count) in (call-next-method quantum-register quantum-circuit qubits (floor number 2))
                 collect (cons bits (* 2 count))))
         '(programs-follow-quantum-statistics))
   (list "every group of runs draws the same numbers"
         '(defmethod sample-runs :around ((quantum-register quantum-register) quantum-circuit qubits number)
           (declare (ignore quantum-circuit qubits number))
           (setf (slot-value quantum-register 'blackfire/quantum-register::generator) nil)
           (call-next-method))
         '(programs-follow-quantum-statistics))
   (list "qubits that wait have no noise"
         (around-break 'blackfire/noise::%noisy-system '(quantum-circuit model qubits) '(blackfire/noise::%noisy-operators quantum-circuit model qubits))
         '(waiting-pairs-in-noisy-systems)))
  "Breaks that only the counts of whole programs show.")

(defparameter *readout-breaks*
  (list
   (list "how often each state gets through is let go in the search for a process"
         '(defmethod blackfire/samples::%nearest-parts :around ((shown blackfire/samples::shown-process) &optional matrix vectors)
           (declare (ignore matrix vectors))
           (if (blackfire/samples::%shown-rest shown)
               (blackfire/samples::%nearest-parts (make-instance 'blackfire/samples::shown-state :matrix (blackfire/samples::%shown-matrix shown) :square (blackfire/samples::%shown-square shown)))
               (call-next-method)))
         '(runs-that-get-through-are-not-off-on-average))
   (list "lost runs of a process are left out of its shares"
         (around-break 'blackfire/samples::%context-runs '(context prepared lost-p) '(funcall original context prepared nil))
         '(lossy-processes-are-found))
   (list "the bound of a process has no part for how often a run gets through"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off)
                       '(multiple-value-bind (outcomes distance way) (funcall original table off qubits digits through-off)
                         (values outcomes (if through-off (- distance (/ through-off 2)) distance) way)))
         '(how-often-runs-get-through-is-part-of-the-bound bounds-with-lost-runs-are-those-of-the-proofs))
   (list "a lost run is no result for the range of a mean"
         (around-break 'blackfire/samples::%mean-ranges '(readout results lost-p) '(funcall original readout results nil))
         '(bounds-with-lost-runs-are-those-of-the-proofs))
   (list "a fidelity from counts forgets the lost runs"
         (around-break 'blackfire/samples::%group-statistics '(values counts &optional runs) '(funcall original values counts))
         '(bounds-with-lost-runs-are-those-of-the-proofs processes-are-found-behind-their-detectors))
   (list "an unknown number of lost runs is taken for none"
         (around-break 'blackfire/samples::%number-lost '(context) '(or (funcall original context) 0))
         '(states-are-found-behind-their-detectors bounds-of-corrected-means-are-those-of-the-proofs))
   (list "the detectors are found without the row for lost runs"
         '(defmethod sampled-readout :around ((contexts list) &key &allow-other-keys)
           (if (typep (first contexts) 'blackfire/samples:process-context)
               (sampled-readout (loop for context in contexts collect (make-sample-context (context-axes context) (context-counts context))))
               (call-next-method)))
         '(readout-models-are-what-was-found states-are-found-behind-their-detectors))
   (list "the matrix of the detectors is transposed"
         (around-break 'blackfire/samples::%inverse-matrix '(matrix)
                       '(let ((inverse (funcall original matrix)))
                         (table (array-dimension inverse 0) (array-dimension inverse 1) (lambda (i j) (aref inverse j i)))))
         '(corrected-shares-are-those-before-the-detectors states-are-found-behind-their-detectors processes-are-found-behind-their-detectors))
   (list "a group of the detectors goes by the order of the qubits"
         (around-break 'blackfire/samples::%chosen-readout '(readout qubits) '(funcall original readout (sort (copy-list qubits) #'<)))
         '(states-are-found-behind-their-detectors))
   (list "each of the two errors behind a detector has the whole chance"
         (around-break 'blackfire/samples::%readout-slacks '(readout chance) '(funcall original readout (* 2 chance)))
         '(bounds-of-corrected-means-are-those-of-the-proofs bounds-behind-detectors-are-those-of-the-proofs))
   (list "only the events of one prepared state are counted for the detectors"
         (around-break 'blackfire/samples::%readout-slacks '(readout chance)
                       '(funcall original readout (* chance (reduce #'max (blackfire/samples::%readout-parts readout)
                                                             :key (lambda (part) (array-dimension (blackfire/samples::%part-matrix part) 1))))))
         '(bounds-of-corrected-means-are-those-of-the-proofs bounds-behind-detectors-are-those-of-the-proofs))
   (list "the detectors count as known exactly"
         (around-break 'blackfire/samples::%readout-biases '(readout chance) '(map 'vector (constantly 0) (funcall original readout chance)))
         '(bounds-behind-detectors-are-those-of-the-proofs))
   (list "shared errors of reading are looked for in the bits of each group alone"
         '(defmethod readout-model-excess :around ((readout blackfire/samples:readout-model) contexts &key &allow-other-keys)
           (multiple-value-bind (excess qubits) (call-next-method)
             (if (rest qubits) (values 0 '()) (values excess qubits))))
         '(shared-errors-of-reading-are-noticed))
   (list "a fidelity doesn't count that the model of the detectors can be wrong about the lost runs"
         (around-break 'blackfire/samples::%fidelity-from-counts '(samples products prepared chance &optional readout)
                       '(multiple-value-bind (fidelity bound through its-bound) (funcall original samples products prepared chance readout)
                         (if (and readout through)
                             (values fidelity (- bound (/ (svref (blackfire/samples::%readout-biases readout (/ chance 2)) 0) (expt 4 prepared))) through its-bound)
                             (values fidelity bound through its-bound))))
         '(bounds-behind-lossy-detectors-are-those-of-the-proofs))
   (list "how often a run gets through is taken to be known by the detectors exactly, with a fidelity"
         (around-break 'blackfire/samples::%fidelity-from-counts '(samples products prepared chance &optional readout)
                       '(multiple-value-bind (fidelity bound through its-bound) (funcall original samples products prepared chance readout)
                         (if (and readout through)
                             (values fidelity bound through (- its-bound (svref (blackfire/samples::%readout-biases readout (/ chance 2)) 0)))
                             (values fidelity bound through its-bound))))
         '(bounds-behind-lossy-detectors-are-those-of-the-proofs))
   (list "how often a run gets through is taken to be known by the detectors exactly, in a process"
         (around-break 'blackfire/noise::%found-table '(samples empty chance &optional readout)
                       '(multiple-value-bind (table off through-off) (funcall original samples empty chance readout)
                         (values table off
                          (if (and readout through-off) (- through-off (svref (blackfire/samples::%readout-biases readout (/ chance 3)) 0)) through-off))))
         '(bounds-behind-lossy-detectors-are-those-of-the-proofs))
   (list "the check of the groups takes the model as exact"
         '(defmethod readout-model-excess :around ((readout blackfire/samples:readout-model) (contexts list) &key &allow-other-keys)
           (let ((original (fdefinition 'blackfire/samples::%readout-slacks)))
             (unwind-protect
                  (progn
                    (setf (fdefinition 'blackfire/samples::%readout-slacks) (lambda (readout chance) (mapcar (constantly 0) (funcall original readout chance))))
                    (call-next-method))
               (setf (fdefinition 'blackfire/samples::%readout-slacks) original))))
         '(shared-errors-of-reading-are-noticed))
   (list "a state can get through more often than always until the last step"
         '(defun blackfire/noise::%rest-before (state)
           (let ((dimension (isqrt (array-dimension state 0))))
             (table dimension dimension (lambda (k l) (loop for i below dimension sum (aref state (+ (* dimension k) i) (+ (* dimension l) i)))))))
         '(no-state-gets-through-more-than-always))
   (list "a true :ALLOW-OTHER-KEYS is refused like an unknown option"
         (around-break 'blackfire/samples::%check-options '(options &rest known)
                       '(progn (apply original options known)
                         (when (getf options :allow-other-keys) (error 'operation-error :operation :allow-other-keys :reason "unknown"))))
         '(options-that-no-method-knows))
   (list "an unknown option is ignored"
         (around-break 'blackfire/samples::%check-options '(options &rest known) 't)
         '(readout-models-are-what-was-found bounds-of-corrected-means-are-those-of-the-proofs processes-are-found-behind-their-detectors options-that-no-method-knows))
   (list "errors of reading are taken back twice"
         '(defmethod sampled-fidelity :around ((samples blackfire/samples:state-samples) (target list) &rest options &key empty readout &allow-other-keys)
           (if (and empty readout) (apply #'call-next-method samples target :readout nil options) (call-next-method)))
         '(processes-are-found-behind-their-detectors)))
  "Breaks of lost runs and of errors of reading.")

(defparameter *axes-breaks*
  (list
   (list "only one of two detectors makes its errors along other axes"
         (around-break 'blackfire/samples::%product-factor '(product width factors)
                       '(funcall original product width (cons (first factors) (loop repeat (1- (length factors)) collect '(1 1 1)))))
         '(errors-of-two-detectors-along-any-axes))
   (list "the axis -z has the gate of its formula, which is 0"
         (around-break 'blackfire/samples::%axis-gate '(numbers)
                       '(if (= -1 (third numbers)) (make-gate #2A((0 0) (0 0))) (funcall original numbers)))
         '(axes-have-exact-gates))
   (list "the gate of an axis is that of its mirror image in the plane of x and z"
         (around-break 'blackfire/samples::%axis-gate '(numbers) '(destructuring-bind (x y z) numbers (funcall original (list x (- y) z))))
         '(axes-have-exact-gates states-are-found-along-any-axes))
   (list "a prepared state along y has its own bit"
         (around-break 'prepared-quantum-circuit '(axes bits)
                       '(funcall original (loop for axis in axes collect (if (consp axis) (list (first axis) (- (second axis)) (third axis)) axis)) bits))
         '(axes-have-exact-gates processes-are-found-from-any-states))
   (list "other axes are taken for the nearest of x, y and z"
         (around-break 'blackfire/samples::%axis-numbers '(axis)
                       '(let* ((numbers (funcall original axis)) (most (reduce #'max numbers :key #'abs)))
                         (loop for x in numbers collect (if (= most (abs x)) (signum x) 0))))
         '(states-are-found-along-any-axes processes-are-found-from-any-states))
   (list "the three numbers of x are another axis than x"
         (around-break 'blackfire/samples::%as-axis '(axis axes) '(if (equal axis '(1 0 0)) axis (funcall original axis axes)))
         '(axes-are-kept-and-refused))
   (list "any three numbers are an axis"
         (around-break 'blackfire/samples::%as-axis '(axis axes) '(if (and (consp axis) (ignore-errors (every #'realp axis))) (copy-list axis) (funcall original axis axes)))
         '(axes-are-kept-and-refused))
   (list "CONTEXT-AXES gives away the axes of the context"
         '(defmethod context-axes ((context blackfire/samples:sample-context)) (blackfire/samples::%context-axes context))
         '(axes-are-kept-and-refused))
   (list "four prepared states have the weights of six"
         (around-break 'blackfire/samples::%least-squares '(rows)
                       '(if (= 4 (length (first rows)))
                         (let ((back (make-array (list 4 (length rows)))))
                           (loop for row in rows for k from 0 do (loop for x in row for i from 0 do (setf (aref back i k) (/ x (if (zerop i) (length rows) 2)))))
                           back)
                         (funcall original rows)))
         '(processes-are-found-from-any-states bounds-along-any-axes-are-those-of-the-proofs))
   (list "each axis has its own numbers for weights"
         (around-break 'blackfire/samples::%least-squares '(rows)
                       '(if (= 3 (length (first rows)))
                         (blackfire/samples::%flipped (make-array (list (length rows) 3) :initial-contents rows))
                         (funcall original rows)))
         '(states-are-found-along-any-axes bounds-along-any-axes-are-those-of-the-proofs))
   (list "the spread leaves out the weights of the prepared states"
         (around-break 'blackfire/samples::%set-weights '(context grid state)
                       '(if (plusp (blackfire/samples::%grid-prepared grid))
                         (map 'simple-vector (lambda (x) (* x 5/12)) (funcall original context grid state)) ; 5/3 for six states, in place of 4 for these four
                         (funcall original context grid state)))
         '(bounds-along-any-axes-are-those-of-the-proofs the-spread-along-any-axes-is-what-chance-makes-it))
   (list "the spread is that of x, y and z"
         (around-break 'blackfire/samples::%set-weights '(context grid state)
                       '(let ((weights (funcall original context grid state)))
                         (if (zerop (blackfire/samples::%grid-prepared grid)) (fill weights 1) weights)))
         '(bounds-along-any-axes-are-those-of-the-proofs))
   (list "the errors of a readout model don't add up along other axes"
         (around-break 'blackfire/samples::%grid-bias-factors '(grid) '(loop for three in (funcall original grid) collect '(1 1 1)))
         '(bounds-along-any-axes-are-those-of-the-proofs))
   (list "the fidelity leaves out that they add up"
         (around-break 'blackfire/samples::%product-factor '(product width factors) '1)
         '(bounds-along-any-axes-are-those-of-the-proofs))
   (list "how often a run gets through is the mean of all prepared states, however few there are"
         (around-break 'blackfire/samples::%grid-through-weights '(context grid)
                       '(map 'simple-vector (lambda (weight) (if (zerop weight) 0 1/12)) (funcall original context grid)))
         '(processes-are-found-from-any-states bounds-along-any-axes-are-those-of-the-proofs))
   (list "a fidelity forgets its 1 when lost runs are counted along other axes"
         (around-break 'blackfire/samples::%grid-values '(products grid samples counted-p) '(funcall original products grid samples nil))
         '(processes-are-found-from-any-states bounds-along-any-axes-are-those-of-the-proofs))
   (list "the bound by the largest eigenvalue is used along other axes"
         '(defun blackfire/samples::%largest-deviation (samples dimension chance)
           (let ((root (blackfire/samples::%root-above (/ (* 8 (blackfire/samples::%logarithm-above (/ dimension chance)))
                                                          3 (reduce #'min (blackfire/samples::%samples-contexts samples) :key #'context-size)))))
             (if (> root 1) nil root)))
         '(bounds-along-any-axes-are-those-of-the-proofs))
   (list "a faithful process has the smaller bound along other axes"
         '(defmethod sampled-quantum-process :around ((samples blackfire/samples:state-samples) &key faithful &allow-other-keys)
           (let ((process (call-next-method)))
             (if faithful (make-quantum-process process :bound (* 9/10 (noise-map-bound process))) process)))
         '(bounds-along-any-axes-are-those-of-the-proofs))
   (list "two axes of a qubit are enough"
         (around-break 'blackfire/samples::%axes-to-see '(samples) '(blackfire/samples::%axes-by-qubit samples))
         '(what-is-missing-along-any-axes))
   (list "a prepared state without a run is taken for one with"
         (around-break 'blackfire/samples::%context-states '(context prepared) '(loop for state below (ash 1 prepared) collect state))
         '(what-is-missing-along-any-axes processes-are-found-from-any-states))
   (list "what takes x, y and z alone takes other axes for them"
         (around-break 'blackfire/samples::%check-plain-axes '(samples what) 'nil)
         '(what-is-missing-along-any-axes))
   (list "an empty quantum circuit can have other states and axes"
         (around-break 'blackfire/noise::%same-grid-p '(first second) 't)
         '(processes-are-found-from-any-states))
   (list "a product that two settings show counts twice in AGREES-P"
         (around-break 'blackfire/samples::%other-differences '(matrix samples plus minus times)
                       '(multiple-value-bind (sum spread) (funcall original matrix samples plus minus times)
                         (values sum (* 10/9 spread))))
         '(states-agree-along-any-axes))))

(defparameter *likelihood-breaks*
  (list
   (list "the first state is likely enough"
         (around-break 'blackfire/samples::%likely-enough-p '(counts slope limit) 't)
         '(what-is-found-is-likeliest the-search-gets-there-for-any-counts))
   (list "nothing is ever proved to be likely enough"
         (around-break 'blackfire/samples::%likely-enough-p '(counts slope limit) 'nil)
         '(what-is-found-is-likeliest the-search-gets-there-for-any-counts what-is-not-proved-is-not-returned))
   (list "a hundred times as much may be left to gain"
         (around-break 'blackfire/samples::%likeliest '(counts &optional (rounds 500))
                       '(let ((total (blackfire/samples::%counts-total counts)))
                         (setf (slot-value counts 'blackfire/samples::total) (/ total 100))
                         (unwind-protect (funcall original counts rounds)
                           (setf (slot-value counts 'blackfire/samples::total) total))))
         '(what-is-found-is-likeliest the-search-gets-there-for-any-counts))
   (list "what is not proved is returned"
         (around-break 'blackfire/samples::%proved-likeliest '(samples prepared readout &optional (rounds 500))
                       '(let ((counts (blackfire/samples::%result-counts samples prepared readout)))
                         (multiple-value-bind (matrix lost-matrix) (blackfire/samples::%likeliest counts rounds)
                           (values matrix lost-matrix counts))))
         '(what-is-not-proved-is-not-returned))
   (list "the search has 96 digits for any number of runs"
         '(let ((original (fdefinition 'max)))
           (declare (ignorable original))
           (setf (fdefinition 'blackfire/samples::%search-unit) (lambda () (setf blackfire/samples::*search-bits* 96) (expt 2 96))))
         '(the-search-gets-there-for-any-counts))
   (list "the curvature is that of the determinant alone"
         (around-break 'blackfire/samples::%result-weights '(function counts &rest vectors)
                       '(if (rest vectors)
                         (funcall original (constantly 0) counts (first vectors) (second vectors))
                         (apply original function counts vectors)))
         '(what-is-found-is-likeliest))
   (list "a step is as long as it likes"
         (around-break 'blackfire/samples::%rises-p '(counts chances changes change size power) 't)
         '(the-search-gets-there-for-any-counts))
   (list "the digits of the likeliest process go by its distance alone"
         (around-break 'blackfire/noise::%as-likely-p '(counts blocks next) 't)
         '(rounding-keeps-the-likelihood))
   (list "no digits are enough for the likeliest process"
         (around-break 'blackfire/noise::%as-likely-p '(counts blocks next) 'nil)
         '(rounding-keeps-the-likelihood))
   (list "the likelihood forgets the lost runs"
         (around-break 'blackfire/samples::%group-lost '(group) '0)
         '(what-is-found-is-likeliest likeliest-states-and-processes-are-the-true-ones))
   (list "the likelihood forgets the errors of reading"
         (around-break 'blackfire/samples::%whole-readout '(readout) ''())
         '(what-is-found-is-likeliest likeliest-states-and-processes-are-the-true-ones))
   (list "the likelihood forgets that detectors lose runs"
         (around-break 'blackfire/samples::%lost-row '(readout) 'nil)
         '(what-is-found-is-likeliest likeliest-states-and-processes-are-the-true-ones))
   (list "errors of reading go the same way from a state to chances and back"
         (around-break 'blackfire/samples::%read-vector '(vector readout back-p) '(funcall original vector readout nil))
         '(what-is-found-is-likeliest))
   (list "a step for a process may change what it leaves of the even mixture"
         (around-break 'blackfire/samples::%moved '(factors change size before)
                       '(if (= 1 before)
                         (funcall original factors change size before)
                         (loop for factor in factors
                               for matrix in (blackfire/samples::%entrywise (lambda (one x) (+ one (round (* x size)))) (blackfire/samples::%ones change) change)
                               collect (blackfire/samples::%matrix-product factor (blackfire/samples::%lower-root matrix)))))
         '(what-is-found-is-likeliest))
   (list "lengths are single floats"
         (around-break 'blackfire/samples::%inner-product '(first second) '(rational (coerce (funcall original first second) 'single-float)))
         '(every-lisp-finds-the-same))
   (list "the likeliest state is the nearest one"
         (around-break 'blackfire/samples::%likely-estimate '(shown matrix as-likely-p) '(blackfire/samples::%estimate-shown shown :whole t))
         '(the-likeliest-is-nearer-to-the-truth bounds-of-the-likeliest-are-those-of-the-proofs))
   (list "the likeliest process is the nearest one"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off likely lossy-p as-likely-p)
                       '(funcall original table off qubits digits through-off))
         '(the-likeliest-is-nearer-to-the-truth))
   (list "the bound of the likeliest process leaves out how far it is from the samples"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off likely lossy-p as-likely-p)
                       '(multiple-value-bind (outcomes distance way) (funcall original table off qubits digits through-off likely lossy-p as-likely-p)
                         (values outcomes (if likely (- distance way) distance) way)))
         '(bounds-of-the-likeliest-are-those-of-the-proofs))
   (list "the bound of a state leaves out how far it is from the samples"
         (around-break 'blackfire/samples::%length-bound '(rank dimension square distance slack) '(funcall original rank dimension square distance 0))
         '(bounds-of-the-likeliest-are-those-of-the-proofs))
   (list "the bound of a state never goes by way of the state with the smallest one"
         (around-break 'blackfire/samples::%least-bound '(&rest bounds) '(apply original (if (third bounds) (list (first bounds) (second bounds)) bounds)))
         '(the-likeliest-state-has-the-best-bound-there-is))
   (list "the way from the state with the smallest bound doesn't count"
         (around-break 'blackfire/samples::%half-trace-norm-above '(matrix) '(progn (funcall original matrix) 0))
         '(the-likeliest-state-has-the-best-bound-there-is))
   (list "the likeliest state has 20 digits with any number of runs"
         (around-break 'blackfire/samples::%likely-estimate '(shown matrix as-likely-p) '(funcall original shown matrix (constantly t)))
         '(rounding-keeps-the-likelihood))
   (list "the likeliest process has as few digits as the bound allows"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off likely lossy-p as-likely-p)
                       '(funcall original table off qubits (or digits (if likely 6 nil)) through-off likely lossy-p as-likely-p))
         '(bounds-of-the-likeliest-are-those-of-the-proofs likeliest-states-and-processes-are-the-true-ones))
   (list "a process whose runs were counted always loses some"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off likely lossy-p as-likely-p)
                       '(funcall original table off qubits digits through-off likely (or lossy-p (and likely through-off t)) as-likely-p))
         '(likeliest-states-and-processes-are-the-true-ones))
   (list "the second bound of the likeliest process is that of the nearest one"
         '(defmethod sampled-quantum-process :around ((samples blackfire/samples:state-samples) &rest options &key estimate faithful &allow-other-keys)
           (let ((found (call-next-method)))
             (if (and faithful (eq :likelihood estimate))
                 (make-quantum-process found :bound (noise-map-bound (apply #'sampled-quantum-process samples :estimate :nearest options)))
                 found)))
         '(the-second-bound-goes-by-what-was-found))
   (list "the bound of the likeliest process leaves out how often a run gets through"
         (around-break 'blackfire/noise::%noise-near '(table off qubits digits &optional through-off likely lossy-p as-likely-p)
                       '(multiple-value-bind (outcomes distance way) (funcall original table off qubits digits through-off likely lossy-p as-likely-p)
                         (values outcomes (if (and likely through-off) (+ way (/ off 2)) distance) way)))
         '(lost-runs-are-in-the-bound-of-the-likeliest))
   (list "groups get the nearest state in place of the likeliest"
         (around-break 'blackfire/samples::%grouped-quantum-register '(samples groups apart chance seed estimate &optional readout)
                       '(funcall original samples groups apart chance seed (if (eq :likelihood estimate) :nearest estimate) readout))
         '(groups-have-their-likeliest-states))
   (list "the likelihood of groups forgets the errors of reading"
         (around-break 'blackfire/samples::%grouped-quantum-register '(samples groups apart chance seed estimate &optional readout)
                       '(funcall original samples groups apart chance seed estimate (if (eq :likelihood estimate) nil readout)))
         '(groups-have-their-likeliest-states))
   (list "the likelihood takes samples of an empty quantum circuit and forgets them"
         '(defmethod sampled-quantum-process :around ((samples blackfire/samples:state-samples) &rest options &key estimate empty &allow-other-keys)
           (if (and empty (eq :likelihood estimate))
               (sampled-quantum-process samples :estimate estimate)
               (call-next-method)))
         '(what-the-likelihood-refuses))))

(setf *breaks* (append *breaks* *likelihood-breaks* *axes-breaks* *readout-breaks* *tomography-breaks* *statistics-breaks* *measured-noise-breaks* *system-breaks* *sample-breaks* *quantum-register-breaks* *angle-breaks* *noise-breaks* *quantum-circuit-breaks*
                       *order-breaks* *encoding-breaks* *root-two-breaks* *run-breaks*))

(in-package #:open-blackfire-photonic-test)

(defparameter *photonic-breaks*
  '(("H gets a sign error"
     (let ((original #'blackfire/back-ends/photonic::gate-matrix))
       (setf (fdefinition 'blackfire/back-ends/photonic::gate-matrix)
             (lambda (name parameters)
               (if (eq name :h)
                   (let ((r (/ (sqrt 2d0)))) `((,r ,r) (,(- r) ,r)))
                   (funcall original name parameters)))))
     (exact-matches-ideal bell-pair-from-cnot))
    ("runs that were not accepted aren't counted as lost"
     (defun blackfire/back-ends/photonic:process-context-of-group (before after bits group)
       (blackfire/samples:make-process-context
        before after
        (loop for (state . count) in (blackfire/back-ends/photonic:sample-group-frequencies group)
              collect (cons (concatenate 'simple-bit-vector bits state) count))
        :lost '()))
     (cz-is-found-with-its-lost-runs))
    ("a gate that is given itself has its rows for columns"
     (let ((original #'blackfire/back-ends/photonic::gate-rows))
       (setf (fdefinition 'blackfire/back-ends/photonic::gate-rows)
             (lambda (gate) (destructuring-bind ((a b) (c d)) (funcall original gate) (list (list a c) (list b d))))))
     (gates-of-one-qubit-are-operations))
    ("T is done as S"
     (let ((original #'blackfire/back-ends/photonic::gate-matrix))
       (setf (fdefinition 'blackfire/back-ends/photonic::gate-matrix)
             (lambda (name parameters) (funcall original (if (eq name :t) :s name) parameters))))
     (photonic-programs-follow-quantum-statistics))
    ("CZ's beam splitters have reflectivity 1/2, not 1/3"
     (defun blackfire/back-ends/photonic::cz-step (modes control target ancilla)
       (let* ((s (sqrt 0.5d0)) (r (sqrt 0.5d0))
              (c0 (* 2 control)) (c1 (1+ c0)) (t0 (* 2 target)) (t1 (1+ t0)))
         (cl-photonic/matrices:matrix*
          (blackfire/back-ends/photonic::single modes control '((1 0) (0 -1)))
          (blackfire/back-ends/photonic::embed modes (list (cons (list c0 ancilla) `((,s ,r) (,r ,(- s))))
                                                            (cons (list t0 (1+ ancilla)) `((,s ,r) (,r ,(- s))))
                                                            (cons (list c1 t1) `((,(- s) ,r) (,r ,s))))))))
     (bell-pair-from-cnot cz-acts-on-basis-states exact-matches-ideal))
    ("CZ loses its Z correction on the control"
     (defun blackfire/back-ends/photonic::cz-step (modes control target ancilla)
       (let* ((third (/ 1d0 3)) (s (sqrt third)) (r (sqrt (- 1 third)))
              (c0 (* 2 control)) (c1 (1+ c0)) (t0 (* 2 target)) (t1 (1+ t0)))
         (blackfire/back-ends/photonic::embed modes (list (cons (list c0 ancilla) `((,s ,r) (,r ,(- s))))
                                                          (cons (list t0 (1+ ancilla)) `((,s ,r) (,r ,(- s))))
                                                          (cons (list c1 t1) `((,(- s) ,r) (,r ,s)))))))
     (cz-between-random-gates))
    ("SWAP does nothing"
     (defun blackfire/back-ends/photonic::swap-step (modes a b)
       (declare (ignore a b))
       (cl-photonic/matrices:identity-matrix modes))
     (swap-moves-a-qubit exact-matches-ideal))
    ("DECODE-PATTERN ignores photons in extra modes"
     (let ((original #'blackfire/back-ends/photonic:decode-pattern))
       (setf (fdefinition 'blackfire/back-ends/photonic:decode-pattern)
             (lambda (pattern qubits)
               (funcall original (append (subseq pattern 0 (min (length pattern) (* 2 qubits)))
                                         (make-list (max 0 (- (length pattern) (* 2 qubits))) :initial-element 0))
                        qubits))))
     (decoding-patterns))
    ("the limit of one CZ or CNOT per run is gone"
     (defun blackfire/back-ends/photonic::entangling-p (operation)
       (declare (ignore operation))
       nil)
     (malformed-runs-are-refused cz-cascades-go-wrong))
    ("TAKE-SAMPLE-GROUP ignores UNIFORM"
     (let ((original #'blackfire/back-ends/photonic:take-sample-group))
       (setf (fdefinition 'blackfire/back-ends/photonic:take-sample-group)
             (lambda (source operations runs &key random-state uniform)
               (declare (ignore uniform random-state))
               (funcall original source operations runs :random-state (make-random-state t)))))
     (seeded-groups-replay))
    ("the frequency table drops the last basis state"
     (let ((original #'blackfire/back-ends/photonic::tally))
       (setf (fdefinition 'blackfire/back-ends/photonic::tally)
             (lambda (states) (butlast (funcall original states)))))
     (seeded-groups-replay groups-agree-with-exact))
    ("the acceptance rate divides by one run too many"
     (setf (fdefinition 'blackfire/back-ends/photonic:sample-group-acceptance-rate)
           (lambda (group) (/ (blackfire/back-ends/photonic:sample-group-accepted group)
                              (1+ (blackfire/back-ends/photonic:sample-group-runs group)))))
     (seeded-groups-replay))
    ("RY turns the wrong way"
     (let ((original #'blackfire/back-ends/photonic::gate-matrix))
       (setf (fdefinition 'blackfire/back-ends/photonic::gate-matrix)
             (lambda (name parameters)
               (if (eq name :ry)
                   (funcall original name (list (- (first parameters))))
                   (funcall original name parameters)))))
     (exact-matches-ideal))
    ("a malformed operation is accepted"
     (setf (fdefinition 'blackfire/back-ends/photonic::check-operation)
           (lambda (operation qubits) (declare (ignore operation qubits)) nil))
     (malformed-runs-are-refused))))

(in-package #:open-blackfire-test)

(defparameter *suites*
  '((:core "open-blackfire/test" "OPEN-BLACKFIRE-TEST" open-blackfire-test::*breaks*)
    (:photonic "open-blackfire/back-ends/photonic/test" "OPEN-BLACKFIRE-PHOTONIC-TEST"
     open-blackfire-photonic-test::*photonic-breaks*))
  "Each suite's key, test system, package and list of breaks.")

(defparameter *part*
  (let ((part (uiop:getenv "BREAKS_PART")))
    (if part
        (let ((slash (position #\/ part)))
          (list (1- (parse-integer part :end slash)) (parse-integer part :start (1+ slash))))
        '(0 1)))
  "Which part of the breaks to run, from 0, and how many parts there are.")

(defun child-setup (system package)
  "Evals that load SYSTEM in a child SBCL and enter PACKAGE.  Each is read
only after the ones before it have run, so later ones can name their packages."
  (list "(load (merge-pathnames \"quicklisp/setup.lisp\" (user-homedir-pathname)))"
        (format nil "(push ~S asdf:*central-registry*)" (namestring (uiop:getcwd)))
        (format nil "(ql:quickload ~S :silent t)" system)
        (format nil "(in-package ~S)" package)))

(defun child-script (system package break-form tests)
  "Evals for a child SBCL: load, break, run TESTS, print each verdict."
  (let ((*package* (find-package package)))
    (append (child-setup system package)
            (list (format nil "(handler-bind ((warning (function muffle-warning))) ~S)" break-form)
                  (format nil "(dolist (name (quote ~S))
  (format t \"~~&VERDICT ~~A ~~A~~%\" name
          (cl-falsify:result-verdict (first (cl-falsify:report-results (cl-falsify:run name :print nil))))))" tests)
                  "(uiop:quit 0)"))))

(defun run-child (evals)
  (uiop:run-program (list* "sbcl" "--noinform" "--non-interactive" "--no-userinit"
                           (loop for e in evals append (list "--eval" e)))
                    :output :string :error-output :output :ignore-error-status t))

(defun verdicts (output)
  (with-input-from-string (in output)
    (loop for line = (read-line in nil) while line
          when (and (> (length line) 8) (string= "VERDICT " line :end2 8))
            collect (subseq line 8))))

(let ((failures 0) (n 0) (seen 0) (all-clean t))
  (dolist (suite *suites*)
    (destructuring-bind (key system package breaks) suite
      (format t "~&~A breaks:~%" key)
      (dolist (b (symbol-value breaks))
        (destructuring-bind (description form tests) b
          (when (= (first *part*) (mod (1- (incf seen)) (second *part*)))
          (incf n)
          (let* ((vs (verdicts (run-child (child-script system package form tests))))
                 (caught (and vs (every (lambda (v) (search "FALSIFIED" v)) vs) (= (length vs) (length tests)))))
            (unless caught (incf failures))
            (format t "~&~:[NOT CAUGHT~;caught    ~]  ~A~%~{            ~A~%~}" caught description vs)))))
      (let* ((output (run-child (append (child-setup system package)
                                        (list (format nil "(format t \"~~&VERDICT all ~~A~~%\" (cl-falsify:report-passed-p (cl-falsify:run (find-symbol \"ALL\" ~S) :print nil)))" package)
                                              "(uiop:quit 0)"))))
             (clean (equal (verdicts output) '("all T"))))
        (unless clean (setf all-clean nil))
        (format t "~&~A: unbroken suite ~:[FAILED~;passes~]~%" key clean))))
  (format t "~&~D of ~D breaks caught; unbroken suites ~:[FAILED~;pass~]~%" (- n failures) n all-clean)
  (uiop:quit (if (and all-clean (zerop failures)) 0 1)))
