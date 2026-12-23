;;;; .github/ci/run-tests.lisp

;;;; Load open-blackfire, its photonic back end, its benchmark and their
;;;; cl-falsify suites from this checkout through Quicklisp and run the three
;;;; suites.  Print OPEN-BLACKFIRE-TESTS-PASSED and exit 0 only when all pass; exit 1
;;;; on any test failure or error.  The workflow looks for the line as well
;;;; as the exit code, because on ECL an internal error can end the run with
;;;; exit code 0.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))

(format t "~&IMPLEMENTATION: ~A ~A~%"
        (lisp-implementation-type) (lisp-implementation-version))

(push (uiop:getcwd) asdf:*central-registry*)

(handler-case
    (progn
      (ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test"
                      "open-blackfire/benchmarks/test"))
      (asdf:test-system "open-blackfire")
      (asdf:test-system "open-blackfire/back-ends/photonic")
      (asdf:test-system "open-blackfire/benchmarks")
      (format t "~&OPEN-BLACKFIRE-TESTS-PASSED~%")
      (finish-output)
      (uiop:quit 0))
  (serious-condition (condition)
    (format *error-output* "~&Test run failed: ~S: ~A~%" (type-of condition) condition)
    (finish-output *error-output*)
    (uiop:quit 1)))
