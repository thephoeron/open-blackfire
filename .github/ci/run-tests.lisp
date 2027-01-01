;;;; .github/ci/run-tests.lisp

;;;; Load open-blackfire, its photonic back end, its benchmark and their
;;;; cl-falsify suites from this checkout through Quicklisp and run the three
;;;; suites.  Print the tests that took the longest, so that a slow implementation shows
;;;; where its time goes.  Print OPEN-BLACKFIRE-TESTS-PASSED and exit 0 only when all pass; exit 1
;;;; on any test failure or error.  The workflow looks for the line as well
;;;; as the exit code, because on ECL an internal error can end the run with
;;;; exit code 0.
;;;;
;;;; With the environment variable TEST_PART, such as 2/4, run only the second of four
;;;; parts of each suite, and print OPEN-BLACKFIRE-PART-PASSED 2/4 instead.  The parts
;;;; have every test once together.  Part 0 only loads.  run-tests.sh runs them at the same time.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))

(format t "~&IMPLEMENTATION: ~A ~A~%"
        (lisp-implementation-type) (lisp-implementation-version))

(push (uiop:getcwd) asdf:*central-registry*)

(defvar *part* (let ((part (uiop:getenv "TEST_PART")))
                 (when (plusp (length part))
                   (mapcar #'parse-integer (uiop:split-string part :separator "/"))))
  "The part of the tests to run, as a list of its number and that of all parts, or NIL for all tests.")

(defvar *slow-tests*
  '("ROOT-TWO-SAMPLES-AGREE" "SAMPLES-AGREE-WITH-THE-MEAN" "DEEP-QUANTUM-CIRCUITS-AGREE-WITH-AMPLITUDES"
    "SAMPLES-ARE-OUTCOMES" "ESTIMATES-ARE-WITHIN-THEIR-BOUND" "GROUPS-ARE-WITHIN-THEIR-BOUNDS"
    "TRUE-STATES-AGREE-AND-OTHERS-ARE-REFUTED" "RESULTS-IN-TIME-FOLLOW-QUANTUM-STATISTICS"
    "MORE-RUNS-BRING-NOISE-NEARER" "BOUNDS-OF-PROCESSES-HOLD" "GROUPS-REACH-MANY-QUBITS"
    "DRAWN-PROGRAMS-FOLLOW-QUANTUM-STATISTICS")
  "The names of tests that take long on Clasp. They are dealt to the parts before all others, so that the parts
take about as long as each other. A name that is no test is ignored, so nothing depends on this list but the time.")

(defun slow-first (tests)
  "The list TESTS with those of *SLOW-TESTS* first, in their order there."
  (let ((slow (loop for name in *slow-tests*
                    for test = (find name tests :test #'string=)
                    when test collect test)))
    (append slow (remove-if (lambda (test) (member test slow)) tests))))

(defun tests-to-run (package)
  "The names of the tests in the suite ALL of the package named PACKAGE that are in *PART*."
  (let ((tests (loop for test in (uiop:symbol-call '#:cl-falsify '#:list-tests (uiop:find-symbol* '#:all package))
                     collect (uiop:symbol-call '#:cl-falsify '#:test-name test))))
    (if *part*
        (loop for test in (slow-first tests)
              for number from 0
              when (= (mod number (second *part*)) (1- (first *part*)))
                collect test)
        tests)))

(defun run-suite (package)
  "Run the tests of the package named PACKAGE that are in *PART*, and print how many seconds the 40 slowest took.
Signal an error when a test fails."
  (let* ((report (uiop:symbol-call '#:cl-falsify '#:test-system (tests-to-run package)))
         (times (loop for result in (uiop:symbol-call '#:cl-falsify '#:report-results report)
                      collect (cons (uiop:symbol-call '#:cl-falsify '#:result-elapsed result)
                                    (uiop:symbol-call '#:cl-falsify '#:result-name result)))))
    (format t "~&The slowest tests of ~A, in seconds:~%" package)
    (loop for (seconds . test) in (sort times #'> :key #'car)
          repeat 40
          do (format t "~&  ~8,2F  ~A~%" seconds test))
    (finish-output)))

(handler-case
    (progn
      (ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test"
                      "open-blackfire/benchmarks/test"))
      (unless (eql 0 (first *part*))
        (run-suite '#:open-blackfire-test)
        (run-suite '#:open-blackfire-photonic-test)
        (run-suite '#:open-blackfire-benchmarks-test))
      (format t "~&~:[OPEN-BLACKFIRE-TESTS-PASSED~;OPEN-BLACKFIRE-PART-PASSED ~:*~{~D/~D~}~]~%" *part*)
      (finish-output)
      (uiop:quit 0))
  (serious-condition (condition)
    (format *error-output* "~&Test run failed: ~S: ~A~%" (type-of condition) condition)
    (finish-output *error-output*)
    (uiop:quit 1)))
