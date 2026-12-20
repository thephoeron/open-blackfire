;;;; t/tools/deliberate-breaks.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Shows that the tests can fail, for the core and the photonic back end:
;;;; for each break, a fresh SBCL loads the
;;;; library and its tests, breaks the library on purpose, and runs the tests
;;;; aimed at the break, which must end falsified.  A last fresh SBCL runs the
;;;; whole suite on the unbroken library, which must pass.  Each break lives
;;;; only in its own child process, so nothing needs restoring.  From the
;;;; repository root:
;;;;   sbcl --non-interactive --no-userinit --load t/tools/deliberate-breaks.lisp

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

(let ((failures 0) (n 0) (all-clean t))
  (dolist (suite *suites*)
    (destructuring-bind (key system package breaks) suite
      (format t "~&~A breaks:~%" key)
      (dolist (b (symbol-value breaks))
        (destructuring-bind (description form tests) b
          (incf n)
          (let* ((vs (verdicts (run-child (child-script system package form tests))))
                 (caught (and vs (every (lambda (v) (search "FALSIFIED" v)) vs) (= (length vs) (length tests)))))
            (unless caught (incf failures))
            (format t "~&~:[NOT CAUGHT~;caught    ~]  ~A~%~{            ~A~%~}" caught description vs))))
      (let* ((output (run-child (append (child-setup system package)
                                        (list (format nil "(format t \"~~&VERDICT all ~~A~~%\" (cl-falsify:report-passed-p (cl-falsify:run (find-symbol \"ALL\" ~S) :print nil)))" package)
                                              "(uiop:quit 0)"))))
             (clean (equal (verdicts output) '("all T"))))
        (unless clean (setf all-clean nil))
        (format t "~&~A: unbroken suite ~:[FAILED~;passes~]~%" key clean))))
  (format t "~&~D of ~D breaks caught; unbroken suites ~:[FAILED~;pass~]~%" (- n failures) n all-clean)
  (uiop:quit (if (and all-clean (zerop failures)) 0 1)))
