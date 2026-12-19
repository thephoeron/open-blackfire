;;;; t/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:cl-user)

(defpackage #:open-blackfire-test
  (:use #:cl #:cl-falsify)
  (:export #:all #:semver-core-p))
