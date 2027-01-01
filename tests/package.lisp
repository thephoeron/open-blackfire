;;;; tests/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:cl-user)

(defpackage #:open-blackfire-test
  (:use #:cl #:cl-falsify #:blackfire/quantum-register)
  ;; AGREES-P is not here, since the tests have a function of that name.
  (:import-from #:blackfire/samples
                #:add-context
                #:all-axes
                #:axes-quantum-circuit
                #:quantum-circuit-groups
                #:confirming-axes
                #:confirm-quantum-register
                #:context-axes
                #:context-counts
                #:context-size
                #:make-sample-context
                #:make-state-samples
                #:part-samples
                #:sampled-groups
                #:sampled-order
                #:sampled-quantum-register
                #:undetermined-state
                #:unseen-axes)
  (:import-from #:blackfire/noise
                #:compose-noise-maps
                #:make-noise-map
                #:make-noise-model
                #:move-noise-model
                #:noise-map
                #:noise-map-bound
                #:noise-map-distance
                #:noise-map-matrix
                #:noise-maps-equal-p
                #:noise-model
                #:noise-model-excess
                #:noise-model-parts
                #:prepared-quantum-circuit
                #:quantum-circuit-noise-map
                #:quantum-circuit-steps
                #:sampled-noise
                #:sampled-noise-model
                #:system-noise
                #:system-settings)
  (:import-from #:blackfire/system
                #:function-quantum-circuit
                #:make-virtual-quantum-system
                #:system-angle-tolerance
                #:virtual-quantum-system)
  (:import-from #:hyperlattices
                #:commutes-p
                #:decoherence
                #:density-matrix
                #:equal-elements-p
                #:equal-states-p
                #:exact-conjugate
                #:exact-difference
                #:exact-equal-p
                #:exact-float
                #:exact-product
                #:exact-quotient
                #:exact-rational-part
                #:exact-root-part
                #:exact-sign
                #:exact-sum
                #:flat-basis
                #:horizontal-lattice
                #:in-join-p
                #:linear-map-terms
                #:make-projection-hyperlattice
                #:make-projection-quantum-hyperlattice
                #:make-quantum-lattice
                #:make-root-two-number
                #:meet
                #:meet-lattice
                #:mix-states
                #:probability
                #:product-vector
                #:projection-basis
                #:projection-onto
                #:projection-rank
                #:purity
                #:reduced-state
                #:root-two-number
                #:root-two-quantum-hyperlattice
                #:schmidt-ranks
                #:state-support
                #:tensor-train
                #:transform
                #:unitary-factor)
  (:export #:agrees-p #:all #:semver-core-p))
