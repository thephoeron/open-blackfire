;;;; benchmarks/compare.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Writes benchmarks/comparison.md anew from the results and the published figures, without
;;;; running the benchmark. run.lisp does the same at the end of a run. From the top of the
;;;; checkout:
;;;;   lw81.exe -init - -siteinit - -build benchmarks/compare.lisp
;;;;   sbcl --non-interactive --no-userinit --load benchmarks/compare.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:pathname-parent-directory-pathname (uiop:pathname-directory-pathname *load-truename*))
      asdf:*central-registry*)

(handler-case
    (progn
      (handler-bind ((warning #'muffle-warning))
        (uiop:symbol-call "QL" "QUICKLOAD" "open-blackfire/benchmarks" :silent t))
      (uiop:symbol-call "BLACKFIRE/BENCHMARKS" "WRITE-COMPARISON")
      (format t "~&Wrote benchmarks/comparison.md~%"))
  (error (condition)
    (format t "~&The comparison failed: ~A~%" condition)
    (finish-output)
    (uiop:quit 1)))
(uiop:quit 0)
