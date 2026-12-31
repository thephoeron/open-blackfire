;;;; benchmarks/earlier.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Times version 0.2.0, 0.3.0 or 0.4.0, which came before the benchmark, with the benchmark that
;;;; version 0.5.0 has. It times what those versions can all do: the state of a quantum circuit and
;;;; one probability. Two environment variables name folders, each ending in a slash:
;;;;   BLACKFIRE_OLDER    checkouts of the earlier version and of the HYPERLATTICES it needs (2.2.0
;;;;                      serves all three), with a colon between them, or a semicolon on Windows
;;;;   BLACKFIRE_HARNESS  a checkout of version 0.5.0
;;;; The results go to benchmarks/results/ of this checkout. From the top of it:
;;;;   sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/earlier.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(dolist (folder (uiop:getenv-pathnames "BLACKFIRE_OLDER" :ensure-directory t))
  (push folder asdf:*central-registry*))

(defparameter cl-user::*results-here*
  (merge-pathnames "results/" (uiop:pathname-directory-pathname *load-truename*))
  "The folder for the results.")

(handler-bind ((warning #'muffle-warning))
  (uiop:symbol-call "QL" "QUICKLOAD" '("open-blackfire" "cl-isaac") :silent t)
  ;; The benchmark names functions that came later. It doesn't call them in what is timed here.
  (dolist (name '("SAMPLE-CIRCUIT" "MEASURE-QUBITS" "FIND-OPERATION"))
    (intern name "BLACKFIRE/REGISTER"))
  (dolist (name '("package" "circuits" "machine" "timing" "workloads"))
    (load (merge-pathnames (format nil "benchmarks/~A.lisp" name)
                           (first (uiop:getenv-pathnames "BLACKFIRE_HARNESS" :ensure-directory t))))))

(flet ((call (name &rest arguments)
         (apply #'uiop:symbol-call "BLACKFIRE/BENCHMARKS" name arguments)))
  (call "RUN-BENCHMARK"
        :workloads (remove-if-not (lambda (workload)
                                    (member (call "WORKLOAD-TASK" workload) '(:state :amplitude)))
                                  (call "REGISTER-WORKLOADS"))
        :folder cl-user::*results-here*))
(uiop:quit 0)
