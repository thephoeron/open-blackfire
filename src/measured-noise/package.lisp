;;;; src/measured-noise/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The package of noise as an object of its own: by name or from samples, for some qubits or for a whole system.
;;;; It shares some internal functions with BLACKFIRE/QUANTUM-REGISTER and BLACKFIRE/SAMPLES.

(in-package #:cl-user)

(defpackage #:blackfire/noise
  (:use #:cl)
  (:import-from #:blackfire/quantum-register
                #:quantum-operation
                #:make-quantum-operation
                #:quantum-operation-qubits
                #:quantum-operation-maps
                #:find-operation
                #:gate
                #:gate-error-bound
                #:%check-count
                #:%combined
                #:%no-negative-eigenvalue-p
                #:%operation-of
                #:%proper-list-p
                #:%quantum-operation
                #:%refuse
                #:%same-matrix-p
                #:%sum
                #:%tabulated
                #:%terms-matrix
                #:%times
                #:%unit-matrix
                #:%weighted-squares
                #:%zero-matrix-p
                #:%zero-p)
  (:import-from #:hyperlattices
                #:exact-conjugate
                #:exact-difference
                #:exact-product
                #:exact-quotient
                #:exact-sign
                #:exact-sum
                #:linear-map-terms)
  (:export #:noise-map
           #:make-noise-map
           #:noise-model
           #:make-noise-model
           #:noise-model-parts
           #:move-noise-model
           #:quantum-circuit-steps
           #:system-noise))

(setf (documentation (find-package '#:blackfire/noise) t)
      "Noise as an object: a map on the states of some qubits, by name or from samples, and the model that a whole system
has, which QUANTUM-CHAOTIC of PROTOCOL-PHI applies to a function.")
