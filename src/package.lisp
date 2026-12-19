;;;; src/package.lisp

;;;; Copyright (c) 2022--2026, "the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com>
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The BLACKFIRE package.  Version 0.1.0 removed everything 0.0.1 held
;;;; (see CHANGELOG.md), so the package exports nothing yet.  The
;;;; hyperlattice virtual quantum system, its PROTOCOL-PHI specialisation
;;;; and the back ends come in later releases.
;;;;
;;;; The docstring comes from SETF DOCUMENTATION rather than DEFPACKAGE's
;;;; :DOCUMENTATION option, which ABCL 1.9.2 drops.

(in-package #:cl-user)

(defpackage #:blackfire
  (:use #:cl))

(setf (documentation (find-package '#:blackfire) t)
      "OPEN-BLACKFIRE, a vendor-agnostic quantum computing framework for
Common Lisp.  It exports nothing yet: its virtual quantum system and back
ends come in later releases.")
