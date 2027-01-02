;; Copyright (c) 2022--2027, "the Phoeron" Colin J.E. Lupton <thephoeron@me.com>
;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;; No DEFPACKAGE here: in 0.0.1 this file and blackfire.asd both made a
;;; package named BLACKFIRE/ASDF (here as a nickname), so loading both
;;; files clashed.  Plain ASDF:DEFSYSTEM forms need no package of their own.

;;; hyperlattices 2.4.0 is not in Quicklisp, which has an older version: clone
;;; https://github.com/thephoeron/hyperlattices into ~/quicklisp/local-projects/.
;;; The same goes for cl-isaac 2.0.0, from https://github.com/thephoeron/cl-isaac:
;;; version 1.0.8 of Quicklisp signals an error on SBCL after 256 numbers.
;;; And for protocol-phi 2.0.0 and no later version, from https://github.com/thephoeron/protocol-phi at its tag v2.0.0.

(asdf:defsystem "open-blackfire"
  :name "OPEN-BLACKFIRE"
  :description "Vendor-agnostic quantum computing framework for Common Lisp."
  :author "\"the Phoeron\" Colin J.E. Lupton"
  :source-control (:git "https://github.com/thephoeron/open-blackfire.git")
  :bug-tracker "https://github.com/thephoeron/open-blackfire/issues/"
  :mailto "thephoeron@me.com"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ((:version "hyperlattices" "2.4.0")
               (:version "cl-isaac" "2.0.0")
               (:version "protocol-phi" "2.0.0")
               "closer-mop")
  :components ((:module "src"
                :serial t
                :components ((:file "package")
                             (:file "conditions")
                             (:file "numbers")
                             (:file "gate")
                             (:file "angles")
                             (:file "gates")
                             (:file "noise")
                             (:file "operations")
                             (:file "chance")
                             (:file "quantum-register")
                             (:file "runs")
                             (:file "order")
                             (:module "samples"
                              :serial t
                              :components ((:file "package")
                                           (:file "bounds")
                                           (:file "contexts")
                                           (:file "readout")
                                           (:file "axes")
                                           (:file "eigenvectors")
                                           (:file "shown")
                                           (:file "likelihood")
                                           (:file "sampled")
                                           (:file "parts")
                                           (:file "layout")
                                           (:file "confirm")
                                           (:file "images")
                                           (:file "fidelity")))
                             (:module "measured-noise"
                              :serial t
                              :components ((:file "package")
                                           (:file "noise-map")
                                           (:file "sampled")
                                           (:file "process")
                                           (:file "model")
                                           (:file "sampled-model")))
                             (:module "system"
                              :serial t
                              :components ((:file "package")
                                           (:file "system")
                                           (:file "gates")
                                           (:file "functors"))))))
  :perform (asdf:load-op :after (op c)
             (provide :blackfire)
             (pushnew :blackfire *features*))
  :in-order-to ((asdf:test-op (asdf:test-op "open-blackfire/test"))))

;;; cl-falsify is not in Quicklisp: clone https://github.com/thephoeron/cl-falsify
;;; into ~/quicklisp/local-projects/ (or anywhere ASDF looks) first.
(asdf:defsystem "open-blackfire/test"
  :name "OPEN-BLACKFIRE/TEST"
  :description "The cl-falsify test suite for OPEN-BLACKFIRE."
  :author "\"the Phoeron\" Colin J.E. Lupton"
  :mailto "thephoeron@me.com"
  :version (:read-file-form "VERSION")
  :license "MIT"
  ;; COMPUTABLE-REALS is a second reference for the tests of angles, on the Lisps where it is known
  ;; to run. Elsewhere the one test that needs it is skipped.
  :depends-on ("open-blackfire" "cl-falsify"
               (:feature (:or :sbcl :ccl :ecl :abcl :clasp :clisp :cmu) "computable-reals"))
  :pathname "tests/"
  :serial t
  :components ((:file "package")
               (:file "suite")
               (:file "binomial")
               (:file "quantum-register")
               (:file "gates")
               (:file "noise")
               (:file "whole-quantum-circuits")
               (:file "order")
               (:file "encodings")
               (:file "runs")
               (:file "root-two")
               (:file "angles")
               (:file "states")
               (:file "samples")
               (:file "system")
               (:file "measured-noise")
               (:file "noise-maps")
               (:file "sampled-noise")
               (:file "tomography")
               (:file "readout")
               (:file "axes")
               (:file "likelihood")
               (:file "quantum-statistics")
               (:file "wrong-systems"))
  :perform (asdf:test-op (op c)
             (uiop:symbol-call '#:cl-falsify '#:test-system "OPEN-BLACKFIRE-TEST:ALL")))

;;; A second opinion on the matrix of noise. CL-OQS is not in Quicklisp: clone https://github.com/thephoeron/cl-oqs
;;; into ~/quicklisp/local-projects/ first. CI doesn't run it.
(asdf:defsystem "open-blackfire/test/cl-oqs"
  :name "OPEN-BLACKFIRE/TEST/CL-OQS"
  :description "Tests that compare the noise maps of OPEN-BLACKFIRE with the quantum channels of CL-OQS."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@me.com>"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire/test" "cl-oqs")
  :pathname "tests/"
  :components ((:file "cl-oqs"))
  :perform (asdf:test-op (op c)
             (uiop:symbol-call '#:cl-falsify '#:test-system "OPEN-BLACKFIRE-OQS-TEST:ALL")))

;;; The back ends, each its own system, so that OPEN-BLACKFIRE itself pulls
;;; in no hardware library.  cl-photonic is not in Quicklisp: clone
;;; https://github.com/thephoeron/cl-photonic into ~/quicklisp/local-projects/.
(asdf:defsystem "open-blackfire/back-ends/photonic"
  :name "OPEN-BLACKFIRE/BACK-ENDS/PHOTONIC"
  :description "The photonic back end of OPEN-BLACKFIRE: dual-rail qubits on cl-photonic devices, as a source of samples."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@me.com>"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire" "cl-photonic")
  :pathname "back-ends/photonic/"
  :serial t
  :components ((:file "package")
               (:file "photonic"))
  :in-order-to ((asdf:test-op (asdf:test-op "open-blackfire/back-ends/photonic/test"))))

(asdf:defsystem "open-blackfire/back-ends/photonic/test"
  :name "OPEN-BLACKFIRE/BACK-ENDS/PHOTONIC/TEST"
  :description "The cl-falsify test suite for the photonic back end of OPEN-BLACKFIRE."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@me.com>"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire/back-ends/photonic" "open-blackfire/test" "cl-photonic"
               "cl-falsify")
  :pathname "tests/"
  :components ((:file "photonic"))
  :perform (asdf:test-op (op c)
             (uiop:symbol-call '#:cl-falsify '#:test-system "OPEN-BLACKFIRE-PHOTONIC-TEST:ALL")))

;;; The benchmark and the comparison with published results.
(asdf:defsystem "open-blackfire/benchmarks"
  :name "OPEN-BLACKFIRE/BENCHMARKS"
  :description "The benchmark of OPEN-BLACKFIRE, and the comparison with published results."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@me.com>"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire" (:version "cl-isaac" "2.0.0"))
  :pathname "benchmarks/"
  :serial t
  :components ((:file "package")
               (:file "files")
               (:file "quantum-circuits")
               (:file "machine")
               (:file "timing")
               (:file "workloads")
               (:file "comparison")
               (:file "inside")
               (:file "pairs")
               (:file "drawing")
               (:file "charts")
               (:file "pages"))
  :in-order-to ((asdf:test-op (asdf:test-op "open-blackfire/benchmarks/test"))))

(asdf:defsystem "open-blackfire/benchmarks/test"
  :name "OPEN-BLACKFIRE/BENCHMARKS/TEST"
  :description "The cl-falsify test suite for the benchmark of OPEN-BLACKFIRE."
  :author "Claude (Anthropic)"
  :maintainer "\"the Phoeron\" Colin J.E. Lupton <thephoeron@me.com>"
  :version (:read-file-form "VERSION")
  :license "MIT"
  :depends-on ("open-blackfire/benchmarks" "cl-falsify")
  :pathname "tests/"
  :components ((:file "benchmarks"))
  :perform (asdf:test-op (op c)
             (uiop:symbol-call '#:cl-falsify '#:test-system "OPEN-BLACKFIRE-BENCHMARKS-TEST:ALL")))
