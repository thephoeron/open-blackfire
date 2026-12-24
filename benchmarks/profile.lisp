;;;; benchmarks/profile.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Asks SBCL's profiler which functions take the time of the largest circuit of each kind that the
;;;; last run on this version finished, writes them to benchmarks/results/profiles/, and then writes
;;;; the pages anew. It takes about two minutes. From the top of the checkout:
;;;;   sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/profile.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:pathname-parent-directory-pathname (uiop:pathname-directory-pathname *load-truename*))
      asdf:*central-registry*)

(handler-case
    (progn
      (handler-bind ((warning #'muffle-warning))
        (uiop:symbol-call "QL" "QUICKLOAD" "open-blackfire/benchmarks" :silent t))
      (uiop:symbol-call "BLACKFIRE/BENCHMARKS" "PROFILE-LAST-RUN")
      (uiop:symbol-call "BLACKFIRE/BENCHMARKS" "WRITE-COMPARISON")
      (format t "~&Wrote benchmarks/comparison.md~%"))
  (error (condition)
    (format t "~&The profile failed: ~A~%" condition)
    (finish-output)
    (uiop:quit 1)))
(uiop:quit 0)
