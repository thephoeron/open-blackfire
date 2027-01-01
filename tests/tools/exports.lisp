;;;; tests/tools/exports.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Checks that docs/quantum-register.md and docs/noise.md document BLACKFIRE/QUANTUM-REGISTER, and
;;;; docs/samples.md BLACKFIRE/SAMPLES, docs/system.md BLACKFIRE/SYSTEM, docs/measured-noise.md BLACKFIRE/NOISE, and docs/tomography.md names of both: that every
;;;; exported symbol has a heading there, in backquotes, and that every gate is
;;;; in the tables.  Prints each one that is missing, and exits 1 if any is.
;;;; From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/exports.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload "open-blackfire" :silent t)

(defpackage #:open-blackfire/exports
  (:use #:cl))
(in-package #:open-blackfire/exports)

(defun lines-starting-with (prefix)
  "The lines of the pages in docs/ on the packages that start with PREFIX."
  (loop for page in '("docs/quantum-register.md" "docs/noise.md" "docs/samples.md" "docs/system.md" "docs/measured-noise.md" "docs/tomography.md")
        append (with-open-file (in (merge-pathnames page (uiop:getcwd)) :external-format :utf-8)
                 (loop for line = (read-line in nil)
                       while line
                       when (eql 0 (search prefix line))
                         collect line))))

(defun missing (texts lines)
  "The members of TEXTS that are in none of LINES."
  (remove-if (lambda (text)
               (some (lambda (line) (search text line)) lines))
             texts))

(defun external-names (package)
  "The external symbols of PACKAGE as headings show them, in order."
  (let ((names '()))
    (do-external-symbols (symbol package)
      (push (format nil "`~(~A~)`" (symbol-name symbol)) names))
    (sort names #'string<)))

(let* ((names (append (external-names "BLACKFIRE/QUANTUM-REGISTER") (external-names "BLACKFIRE/SAMPLES")
                      (external-names "BLACKFIRE/SYSTEM") (external-names "BLACKFIRE/NOISE")))
       (gates (loop for name in (append (blackfire/quantum-register:gate-names)
                                        (blackfire/quantum-register:noise-names))
                    collect (format nil "`(~(~S~) " name)))
       (missing (append (missing names (lines-starting-with "### "))
                        (missing gates (lines-starting-with "| `(")))))
  (format t "~&~D exported symbols and ~D gates and noises~@[; missing: ~{~A~^, ~}~].~%"
          (length names) (length gates) missing)
  (uiop:quit (if missing 1 0)))
