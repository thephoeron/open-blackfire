;;;; .github/ci/run-tests.lisp

;;;; Load open-blackfire, its photonic back end, its benchmark and their
;;;; cl-falsify suites from this checkout through Quicklisp and run the three
;;;; suites.  Print the tests that took the longest, so that a slow implementation shows
;;;; where its time goes.  Print OPEN-BLACKFIRE-TESTS-PASSED and exit 0 only when all pass; exit 1
;;;; on any test failure or error.  The workflow looks for the line as well
;;;; as the exit code, because on ECL an internal error can end the run with
;;;; exit code 0.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))

(format t "~&IMPLEMENTATION: ~A ~A~%"
        (lisp-implementation-type) (lisp-implementation-version))

(push (uiop:getcwd) asdf:*central-registry*)

(defun run-suite (name)
  "Run the cl-falsify suite NAME, a string, and print how many seconds its 40 slowest tests took.  Signal an error
when a test fails."
  (let* ((report (uiop:symbol-call '#:cl-falsify '#:test-system name))
         (times (loop for result in (uiop:symbol-call '#:cl-falsify '#:report-results report)
                      collect (cons (uiop:symbol-call '#:cl-falsify '#:result-elapsed result) (prin1-to-string result)))))
    (format t "~&The slowest tests of ~A, in seconds:~%" name)
    (loop for (seconds . test) in (sort times #'> :key #'car)
          repeat 40
          do (format t "~&  ~8,2F  ~A~%" seconds test))
    (finish-output)))

(handler-case
    (progn
      (ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test"
                      "open-blackfire/benchmarks/test"))
      (run-suite "OPEN-BLACKFIRE-TEST:ALL")
      (run-suite "OPEN-BLACKFIRE-PHOTONIC-TEST:ALL")
      (run-suite "OPEN-BLACKFIRE-BENCHMARKS-TEST:ALL")
      (format t "~&OPEN-BLACKFIRE-TESTS-PASSED~%")
      (finish-output)
      (uiop:quit 0))
  (serious-condition (condition)
    (format *error-output* "~&Test run failed: ~S: ~A~%" (type-of condition) condition)
    (finish-output *error-output*)
    (uiop:quit 1)))
