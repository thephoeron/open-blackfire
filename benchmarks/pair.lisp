;;;; benchmarks/pair.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Times this version and an earlier one in turn, about half an hour, and then writes the pages
;;;; anew. The environment variable BLACKFIRE_OLDER names the folders of the earlier version, a
;;;; checkout of open-blackfire of 0.5.0 or later and one of the HYPERLATTICES that it needed, with
;;;; a colon between them (a semicolon on Windows). From the top of the checkout:
;;;;   BLACKFIRE_OLDER=../older/open-blackfire/:../older/hyperlattices/
;;;;     sbcl --non-interactive --no-userinit --load benchmarks/pair.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:pathname-parent-directory-pathname (uiop:pathname-directory-pathname *load-truename*))
      asdf:*central-registry*)

(handler-case
    (let ((older (mapcar #'truename
                         (uiop:getenv-pathnames "BLACKFIRE_OLDER" :ensure-directory t))))
      (unless older
        (error "BLACKFIRE_OLDER names no folder."))
      (handler-bind ((warning #'muffle-warning))
        (uiop:symbol-call "QL" "QUICKLOAD" "open-blackfire/benchmarks" :silent t))
      (uiop:symbol-call "BLACKFIRE/BENCHMARKS" "RUN-PAIR" older)
      (uiop:symbol-call "BLACKFIRE/BENCHMARKS" "WRITE-COMPARISON")
      (format t "~&Wrote benchmarks/comparison.md~%"))
  (error (condition)
    (format t "~&The pair of runs failed: ~A~%" condition)
    (finish-output)
    (uiop:quit 1)))
(uiop:quit 0)
