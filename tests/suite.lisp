;;;; tests/suite.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; The cl-falsify suite for OPEN-BLACKFIRE.  Run it with
;;; (asdf:test-system "open-blackfire") or (cl-falsify:run 'open-blackfire-test:all).
;;; The tests of the quantum register are in quantum-register.lisp.
;;;
;;; Version 0.1.0 was a clean slate, and the BLACKFIRE package still exports
;;; nothing.  So the tests in this file check what the
;;; release promises: what 0.0.1 held is gone, the package and the systems
;;; are what CHANGELOG.md says, and loading registers the module and the
;;; feature.  The one function here, SEMVER-CORE-P, is the test's own
;;; checker, and its property test shows it refuses what it should.
;;; A pass corroborates these claims; it never proves them.

(defsuite all :documentation "Every test of OPEN-BLACKFIRE.")
(defsuite known-answers :parent all
  :documentation "The packages and systems compared with what CHANGELOG.md says.")
(defsuite properties :parent all
  :documentation "Claims tested on drawn inputs.")

(defparameter +removed-packages+
  '("OPEN-BLACKFIRE/QUANTUM-CLOUD/IBM-QUANTUM" "OBFQ/IBM"
    "OPEN-BLACKFIRE/ASDF" "BLACKFIRE/ASDF")
  "Packages and nicknames that 0.0.1 made and 0.1.0 removed.")

(defun version-file-form ()
  "The form in the VERSION file at the root of the OPEN-BLACKFIRE system."
  (with-open-file (in (asdf:system-relative-pathname "open-blackfire" "VERSION"))
    (read in)))

(defun semver-core-p (object)
  "True when OBJECT is a string MAJOR.MINOR.PATCH of SemVer 2: three
non-negative decimal integers with no leading zeros, separated by dots."
  (and (stringp object)
       (let ((parts (loop with start = 0
                          for dot = (position #\. object :start start)
                          collect (subseq object start dot)
                          while dot
                          do (setf start (1+ dot)))))
         (and (= (length parts) 3)
              (every (lambda (part)
                       (and (plusp (length part))
                            (every #'digit-char-p part)
                            (or (= (length part) 1) (char/= (char part 0) #\0))))
                     parts)))))

(defun dependency-names (system)
  "The names of SYSTEM's direct dependencies, as strings, those that only some Lisps have included."
  (loop for dependency in (asdf:system-depends-on (asdf:find-system system))
        collect (string-downcase
                 (cond ((atom dependency) dependency)
                       ;; (:VERSION NAME VERSION) or (:FEATURE FEATURES NAME)
                       ((eq :version (first dependency)) (second dependency))
                       (t (third dependency))))))

;;; ------------------------------------------------------------------
;;; Known answers

(deftest removed-packages-are-gone
    (:suite known-answers
     :claim "No package or nickname of 0.0.1's IBM Quantum client or its .asd files exists after loading 0.1.0")
  (dolist (name +removed-packages+)
    (expect (null (find-package name)) (format nil "package ~A is gone" name))))

(deftest blackfire-package-api
    (:suite known-answers
     :claim "BLACKFIRE exists, uses only COMMON-LISP, has no nicknames, exports nothing and has a docstring")
  (let ((package (find-package "BLACKFIRE")))
    (expect package "the BLACKFIRE package exists")
    (expect-equal (list (find-package "COMMON-LISP")) (package-use-list package))
    (expect-equal '() (package-nicknames package))
    (expect (= 0 (let ((n 0)) (do-external-symbols (s package) (declare (ignore s)) (incf n)) n))
            "BLACKFIRE exports no symbol")
    (expect (stringp (documentation package t)) "BLACKFIRE has a docstring")))

(deftest load-registers-module-and-feature
    (:suite known-answers
     :claim "Loading OPEN-BLACKFIRE provides the module BLACKFIRE and adds :BLACKFIRE to *FEATURES*, as 0.0.1 did")
  (expect (member :blackfire *features*) ":BLACKFIRE is in *FEATURES*")
  (expect (member "BLACKFIRE" *modules* :test #'string=) "BLACKFIRE is in *MODULES*"))

(deftest systems-share-the-version
    (:suite known-answers
     :claim "The VERSION file holds a SemVer 2 string, and OPEN-BLACKFIRE, BLACKFIRE and OPEN-BLACKFIRE/TEST all report it")
  (let ((version (version-file-form)))
    (expect (semver-core-p version) (format nil "VERSION holds ~S, a SemVer 2 string" version))
    (dolist (system '("open-blackfire" "blackfire" "open-blackfire/test"))
      (expect-equal version (asdf:component-version (asdf:find-system system))
                    :description (format nil "~A reports the VERSION file's version" system)))))

(deftest systems-have-their-dependencies
    (:suite known-answers
     :claim "OPEN-BLACKFIRE depends only on HYPERLATTICES, CL-ISAAC, PROTOCOL-PHI and CLOSER-MOP, BLACKFIRE only on OPEN-BLACKFIRE, and the test system on OPEN-BLACKFIRE and CL-FALSIFY, and on COMPUTABLE-REALS where that runs")
  (expect-equal '("hyperlattices" "cl-isaac" "protocol-phi" "closer-mop") (dependency-names "open-blackfire"))
  (expect-equal '("open-blackfire") (dependency-names "blackfire"))
  (expect-equal '("open-blackfire" "cl-falsify" "computable-reals")
                (dependency-names "open-blackfire/test")))

(deftest semver-check-known-answers
    (:suite known-answers
     :claim "SEMVER-CORE-P accepts the SemVer 2 examples and refuses 0.0.1's VERSION form, a symbol")
  (dolist (good '("0.0.0" "0.1.0" "1.0.0" "2.10.37"))
    (expect (semver-core-p good) (format nil "~S is accepted" good)))
  (dolist (bad (list '|0.0.1| "01.0.0" "1.0" "1.0.0.0" "1..0" "" "v1.0.0" "1.0.0-" nil 100))
    (expect (not (semver-core-p bad)) (format nil "~S is refused" bad))))

;;; ------------------------------------------------------------------
;;; Properties

(deftest semver-check-properties
    (:suite properties :trials 300 :evidence (:max-failure-rate 1/100)
     :claim "SEMVER-CORE-P accepts every MAJOR.MINOR.PATCH made from non-negative integers, and refuses the same string with a leading zero added to any part")
  (with-factors ((major (integers 0 999))
                 (minor (integers 0 999))
                 (patch (integers 0 999))
                 (padded (integers 0 2)))
    (let* ((parts (list major minor patch))
           (good (format nil "~{~D~^.~}" parts))
           (bad (format nil "~{~A~^.~}"
                        (loop for p in parts for i from 0
                              collect (if (= i padded) (format nil "0~D" p) (format nil "~D" p))))))
      (expect (semver-core-p good) (format nil "~S is accepted" good))
      (expect (not (semver-core-p bad)) (format nil "~S is refused" bad)))))
