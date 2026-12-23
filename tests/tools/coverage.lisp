;;;; tests/tools/coverage.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Branch coverage of OPEN-BLACKFIRE and its photonic back end under their
;;;; cl-falsify suites, on SBCL with sb-cover.  From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/coverage.lisp
;;;; writes an HTML report to ./coverage/.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(require :sb-cover)
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload '("cl-falsify" "cl-photonic") :silent t)
(declaim (optimize sb-cover:store-coverage-data))
(asdf:load-system "open-blackfire/back-ends/photonic"
                  :force '("open-blackfire" "open-blackfire/back-ends/photonic"))
(declaim (optimize (sb-cover:store-coverage-data 0)))
(ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test") :silent t)
(cl-falsify:run (find-symbol "ALL" "OPEN-BLACKFIRE-TEST"))
(cl-falsify:run (find-symbol "ALL" "OPEN-BLACKFIRE-PHOTONIC-TEST"))
(sb-cover:report (merge-pathnames "coverage/" (uiop:getcwd)))
(uiop:quit 0)
