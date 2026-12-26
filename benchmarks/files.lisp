;;;; benchmarks/files.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The files of the benchmark in this checkout, and how its data are read.

(in-package #:blackfire/benchmarks)

(defun benchmarks-file (name)
  "The file NAME in the folder benchmarks/ of this checkout."
  (asdf:system-relative-pathname "open-blackfire" (concatenate 'string "benchmarks/" name)))

(defun read-records (file)
  "The records of FILE, a list of property lists. It evaluates nothing it reads."
  (with-open-file (stream file)
    (with-standard-io-syntax
      (let ((*read-eval* nil))
        (loop for record = (read stream nil nil)
              while record
              collect record)))))
