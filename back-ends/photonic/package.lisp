;;;; back-ends/photonic/package.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The photonic back end: cl-photonic's devices as a source of samples of
;;;; dual-rail qubits.  It uses cl-photonic's device, matrix and photon
;;;; layers and nothing of cl-photonic's internals, and cl-photonic knows
;;;; nothing of OPEN-BLACKFIRE.  Gate-model control through PROTOCOL-PHI
;;;; comes in a later release.

(in-package #:cl-user)

(defpackage #:blackfire/back-ends/photonic
  (:use #:cl)
  (:import-from #:cl-photonic/matrices
                #:make-complex-matrix
                #:identity-matrix
                #:matrix*)
  (:import-from #:cl-photonic/photons
                #:make-fock-state)
  (:import-from #:cl-photonic/hardware
                #:make-processor)
  (:import-from #:cl-photonic/devices
                #:device
                #:device-name
                #:device-modes
                #:device-detection
                #:program-device
                #:inject
                #:detect
                #:exact-distribution
                #:make-simulated-device
                #:sample-record-pattern)
  (:import-from #:hyperlattices
                #:exact-rational-part
                #:exact-root-part
                #:linear-map-terms)
  (:import-from #:blackfire/quantum-register
                #:gate
                #:gate-map
                #:gate-qubits
                #:%terms-matrix)
  (:import-from #:blackfire/samples
                #:make-process-context)
  (:export #:photonic-operation-error
           #:photonic-operation-error-operation
           #:photonic-operation-error-reason
           #:operation-names
           #:operations-unitary
           #:decode-pattern
           #:photonic-sample-source
           #:make-photonic-sample-source
           #:sample-source-qubits
           #:sample-source-device
           #:sample-source-detection
           #:sample
           #:sample-p
           #:sample-pattern
           #:sample-basis-state
           #:sample-record
           #:sample-group
           #:sample-group-p
           #:sample-group-operations
           #:sample-group-runs
           #:sample-group-samples
           #:sample-group-accepted
           #:sample-group-acceptance-rate
           #:sample-group-frequencies
           #:sample-group-programming-distance
           #:sample-group-device-name
           #:sample-group-detection
           #:take-sample-group
           #:process-context-of-group
           #:exact-basis-distribution))

(setf (documentation (find-package '#:blackfire/back-ends/photonic) t)
      "The photonic back end of OPEN-BLACKFIRE: runs of dual-rail qubit
operations on a cl-photonic device, taken as groups of basis-state samples.")
