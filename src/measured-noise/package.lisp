;;;; src/measured-noise/package.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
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
                #:make-quantum-register
                #:run-quantum-circuit
                #:maps
                #:noise-names
                #:gate
                #:gate-error-bound
                #:%bound-after
                #:%check-count
                #:%check-exact-entries
                #:%combined
                #:%move-operation
                #:%no-negative-eigenvalue-p
                #:%operation-of
                #:%operation-sampling-bound
                #:%operation-sources
                #:%placed-maps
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
  (:import-from #:blackfire/samples
                #:fidelity
                #:fidelity-axes
                #:part-samples
                #:sampled-fidelity
                #:seen-means
                #:shown-process
                #:state-samples
                #:+unit+
                #:%axes-masks
                #:%as-axes
                #:%axis-gate
                #:%bias-length
                #:%check-plain-axes
                #:%grid-bias-factors
                #:%grid-of
                #:%plain-axes-p
                #:%same-grid-p
                #:%check-chance
                #:%check-determined
                #:%check-no-process
                #:%check-options
                #:%check-readout
                #:%through
                #:%as-shown
                #:%bound-by-parts
                #:%context-axes
                #:%context-counts
                #:%context-means
                #:%eigenpairs
                #:%eigenvalues-within
                #:%fidelity-from-counts
                #:%fixed
                #:%logarithm-above
                #:%matrix-of-means
                #:%means-rows
                #:%means-spread
                #:%process-samples-p
                #:%readout-biases
                #:%as-likely-p
                #:%proved-likeliest
                #:%nearest-parts
                #:%result-counts
                #:%product-phase
                #:%root-above
                #:%samples-contexts
                #:%samples-qubits
                #:%seen-means
                #:%sign-sums
                #:%size-above
                #:%squared-size
                #:%statistical-square
                #:%target-products)
  (:import-from #:hyperlattices
                #:exact-conjugate
                #:exact-difference
                #:exact-equal-p
                #:exact-product
                #:exact-quotient
                #:exact-rational-part
                #:exact-root-part
                #:exact-sign
                #:exact-sum
                #:linear-map-terms)
  (:export #:quantum-process
           #:make-quantum-process
           #:quantum-process-choi-matrix
           #:quantum-process-pauli-matrix
           #:average-gate-fidelity
           #:sampled-quantum-process
           #:noise-map
           #:make-noise-map
           #:noise-map-matrix
           #:noise-map-bound
           #:noise-maps-equal-p
           #:compose-noise-maps
           #:noise-map-distance
           #:quantum-circuit-noise-map
           #:prepared-quantum-circuit
           #:sampled-noise
           #:noise-model
           #:make-noise-model
           #:noise-model-parts
           #:move-noise-model
           #:quantum-circuit-steps
           #:system-settings
           #:sampled-noise-model
           #:noise-model-excess
           #:system-noise))

(setf (documentation (find-package '#:blackfire/noise) t)
      "What a step of a program does as an object: a map on the states of some qubits, by name, as a matrix or from samples, its fidelity to a gate, noise by itself, and the model that a whole system
has, which QUANTUM-CHAOTIC of PROTOCOL-PHI applies to a function.")
