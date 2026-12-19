;;;; t/tools/deliberate-breaks.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Shows that the tests can fail: for each break, a fresh SBCL loads the
;;;; library and its tests, breaks the library on purpose, and runs the tests
;;;; aimed at the break, which must end falsified.  A last fresh SBCL runs the
;;;; whole suite on the unbroken library, which must pass.  Each break lives
;;;; only in its own child process, so nothing needs restoring.  From the
;;;; repository root:
;;;;   sbcl --non-interactive --no-userinit --load t/tools/deliberate-breaks.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload "open-blackfire/test" :silent t)   ; so the break forms below can be read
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

(defun child-setup ()
  "Evals that load the library and its tests in a child SBCL.  Each is read
only after the ones before it have run, so later ones can name their packages."
  (list "(load (merge-pathnames \"quicklisp/setup.lisp\" (user-homedir-pathname)))"
        (format nil "(push ~S asdf:*central-registry*)" (namestring (uiop:getcwd)))
        "(ql:quickload \"open-blackfire/test\" :silent t)"
        "(in-package #:open-blackfire-test)"))

(defun child-script (break-form tests)
  "Evals for a child SBCL: load, break, run TESTS, print each verdict."
  (let ((*package* (find-package :open-blackfire-test)))
    (append (child-setup)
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

(let ((failures 0) (n 0))
  (dolist (b *breaks*)
    (destructuring-bind (description form tests) b
      (incf n)
      (let* ((vs (verdicts (run-child (child-script form tests))))
             (caught (and vs (every (lambda (v) (search "FALSIFIED" v)) vs) (= (length vs) (length tests)))))
        (unless caught (incf failures))
        (format t "~&~:[NOT CAUGHT~;caught    ~]  ~A~%~{            ~A~%~}" caught description vs))))
  (let* ((output (run-child (append (child-setup)
                                    (list "(format t \"~&VERDICT all ~A~%\" (cl-falsify:report-passed-p (cl-falsify:run (quote open-blackfire-test:all) :print nil)))"
                                          "(uiop:quit 0)"))))
         (clean (equal (verdicts output) '("all T"))))
    (format t "~&~D of ~D breaks caught; unbroken suite ~:[FAILED~;passes~]~%" (- n failures) n clean)
    (uiop:quit (if (and clean (zerop failures)) 0 1))))
