;;;; benchmarks/one.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Times the workloads of one name and task, with the version of the benchmark and of the
;;;; libraries that it is told to use. pair.lisp starts it once for each version, in turn, and says
;;;; what to do in environment variables, so it needs nothing of the version that it times but
;;;; what version 0.5.0 of the benchmark has:
;;;;
;;;;   BLACKFIRE_FOLDERS  the folders of the libraries, the one of open-blackfire among them
;;;;   BLACKFIRE_WORK     the name and the task, such as GHZ/SAMPLE
;;;;   BLACKFIRE_RESULTS  the folder for the results

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(dolist (folder (uiop:getenv-pathnames "BLACKFIRE_FOLDERS" :ensure-directory t))
  (push folder asdf:*central-registry*))

(handler-case
    (progn
      (handler-bind ((warning #'muffle-warning))
        (uiop:symbol-call "QL" "QUICKLOAD" "open-blackfire/benchmarks" :silent t))
      (flet ((call (name &rest arguments)
               (apply #'uiop:symbol-call "BLACKFIRE/BENCHMARKS" name arguments)))
        (flet ((asked-for (workloads)
                 (remove (uiop:getenv "BLACKFIRE_WORK") workloads
                         :test-not #'string=
                         :key (lambda (workload)
                                (format nil "~A/~A" (call "WORKLOAD-NAME" workload)
                                        (call "WORKLOAD-TASK" workload))))))
          ;; The photonic back end takes a while to load, so it is loaded only when needed. Before version
          ;; 0.11.0 the function was REGISTER-WORKLOADS.
          (let ((workloads (or (asked-for (call (if (find-symbol "QUANTUM-REGISTER-WORKLOADS" "BLACKFIRE/BENCHMARKS")
                                                    "QUANTUM-REGISTER-WORKLOADS"
                                                    "REGISTER-WORKLOADS")))
                               (asked-for (call "WORKLOADS")))))
            (when workloads
              (call "RUN-BENCHMARK" :workloads workloads
                                    :folder (first (uiop:getenv-pathnames
                                                    "BLACKFIRE_RESULTS" :ensure-directory t))))))))
  (error (condition)
    (format t "~&The benchmark failed: ~A~%" condition)
    (finish-output)
    (uiop:quit 1)))
(uiop:quit 0)
