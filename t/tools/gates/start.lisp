;;;; start.lisp -- what the five evidence scripts share

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.
;;;;
;;;; Evidence for the plan in ROADMAP.md. Nothing here is library code. Each
;;;; script runs by itself, from any directory, and needs hyperlattices 2.0.0
;;;; or later where ASDF can find it:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load PATH/actions.lisp

(require :asdf)

(let ((*compile-verbose* nil))
  (asdf:load-system "hyperlattices"))

(unless (uiop:version<= "2.0.0" (asdf:component-version (asdf:find-system "hyperlattices")))
  (error "This evidence needs hyperlattices 2.0.0 or later, not ~A."
         (asdf:component-version (asdf:find-system "hyperlattices"))))

(defpackage #:open-blackfire-gates-evidence
  (:use #:common-lisp #:hyperlattices)
  ;; hyperlattices 2.1.0 has a TRANSFORM-BASIS of its own, and these scripts another.
  (:shadow #:transform-basis)
  (:documentation "Evidence for the gates and state examples of OPEN-BLACKFIRE."))

(load (merge-pathnames "dense.lisp" *load-truename*))
(load (merge-pathnames "transform.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(setf *print-pretty* nil)

(defvar *random* (sb-ext:seed-random-state 20261222)
  "The random state of every drawn value, so that a run can be repeated.")

(defun report (control &rest arguments)
  "Print one line of evidence."
  (format t "~&   ~?~%" control arguments)
  (finish-output))

(defun section (title)
  "Print the heading of a section."
  (format t "~&~%~A~%" title))

(defun every-sample-p (count test)
  "True when TEST, a function of no arguments, is true COUNT times."
  (loop repeat count always (funcall test)))

(defun random-entry (&optional (size 3))
  "A complex integer with both parts from -SIZE to SIZE."
  (complex (- (random (1+ (* 2 size)) *random*) size)
           (- (random (1+ (* 2 size)) *random*) size)))

(defun random-vector (dimension)
  "A list of DIMENSION random entries, not all 0."
  (loop for vector = (loop repeat dimension collect (random-entry))
        unless (every #'zerop vector) return vector))
