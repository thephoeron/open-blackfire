;;;; src/samples/package.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The package of states from samples. It comes after the files of BLACKFIRE/QUANTUM-REGISTER,
;;;; because it shares some internal functions with it.

(in-package #:cl-user)

(defpackage #:blackfire/samples
  (:use #:cl)
  (:import-from #:blackfire/quantum-register
                #:quantum-register
                #:make-quantum-register
                #:quantum-register-qubits
                #:quantum-register-hyperlattice
                #:quantum-register-order
                #:run-quantum-circuit
                #:sample-qubits
                #:make-gate
                #:operation-error
                #:step-operation
                #:step-qubits
                #:step-maps
                #:%check-count
                #:%check-qubits
                #:%quantum-circuit-steps
                #:%copied-quantum-register
                #:%proper-list-p
                #:%refuse
                #:%quantum-register-in
                #:%started-quantum-register
                #:%tabulated
                #:%times
                #:%unit-matrix
                #:%terms-matrix)
  (:import-from #:hyperlattices
                #:density-matrix
                #:equal-states-p
                #:exact-difference
                #:exact-conjugate
                #:exact-equal-p
                #:exact-floor
                #:exact-less-p
                #:exact-product
                #:exact-quotient
                #:exact-sum
                #:factor-dimensions
                #:linear-map-terms
                #:make-projection-hyperlattice
                #:make-root-two-number
                #:make-projection-quantum-hyperlattice
                #:probability
                #:projection-quantum-hyperlattice
                #:projection-rank
                #:purity
                #:root-two-quantum-hyperlattice
                #:state-support
                #:tensor-product
                #:unitary-factor)
  (:export #:sample-context
           #:make-sample-context
           #:process-context
           #:make-process-context
           #:context-lost
           #:context-axes
           #:context-counts
           #:context-size
           #:axes-quantum-circuit
           #:all-axes
           #:state-samples
           #:make-state-samples
           #:add-context
           #:agrees-p
           #:unseen-axes
           #:part-samples
           #:quantum-circuit-groups
           #:sampled-order
           #:sampled-groups
           #:sampled-quantum-register
           #:confirming-axes
           #:confirm-quantum-register
           #:fidelity
           #:sampled-fidelity
           #:fidelity-axes
           #:quantum-register-distance
           #:state-samples-bound
           #:readout-model
           #:sampled-readout
           #:readout-model-parts
           #:readout-model-excess
           #:corrected-mean
           #:corrected-shares
           #:undetermined-state))

(setf (documentation (find-package '#:blackfire/samples) t)
      "States of quantum registers from samples, those of a quantum register or of a back end: the states that agree
with them, the nearest one with a bound on its error, a bound for a state that is already known, and how near two states are.")
