;;;; tests/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:cl-user)

(defpackage #:open-blackfire-test
  (:use #:cl #:cl-falsify #:blackfire/register)
  (:import-from #:hyperlattices
                #:decoherence
                #:density-matrix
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
