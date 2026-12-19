;;;; t/tools/coverage.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Branch coverage of OPEN-BLACKFIRE under its cl-falsify suite, on SBCL
;;;; with sb-cover.  From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load t/tools/coverage.lisp
;;;; writes an HTML report to ./coverage/.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(require :sb-cover)
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload "cl-falsify" :silent t)
(declaim (optimize sb-cover:store-coverage-data))
(asdf:load-system "open-blackfire" :force '("open-blackfire"))
(declaim (optimize (sb-cover:store-coverage-data 0)))
(ql:quickload "open-blackfire/test" :silent t)
(cl-falsify:run 'open-blackfire-test:all)
(sb-cover:report (merge-pathnames "coverage/" (uiop:getcwd)))
(uiop:quit 0)
