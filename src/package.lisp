;;;; src/package.lisp

;;;; Copyright (c) 2022--2026, "the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com>
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The packages of the OPEN-BLACKFIRE system.  BLACKFIRE exports nothing yet
;;;; (version 0.1.0 removed everything 0.0.1 held, see CHANGELOG.md).
;;;; BLACKFIRE/QUANTUM-REGISTER is the first part of the hyperlattice virtual quantum
;;;; system: a quantum register of qubits with its exact gates, measurement and noise.
;;;; BLACKFIRE/SAMPLES is the second: states from samples.  BLACKFIRE/SYSTEM is the third: a quantum
;;;; register that also answers to the generic interface of PROTOCOL-PHI. BLACKFIRE/NOISE, the noise of
;;;; such a system, by name or from samples, has a package file of its own, as BLACKFIRE/SYSTEM has.
;;;;
;;;; The docstrings come from SETF DOCUMENTATION rather than DEFPACKAGE's
;;;; :DOCUMENTATION option, which ABCL 1.9.2 drops.

(in-package #:cl-user)

(defpackage #:blackfire
  (:use #:cl))

(setf (documentation (find-package '#:blackfire) t)
      "OPEN-BLACKFIRE, a vendor-agnostic quantum computing framework for
Common Lisp.  It exports nothing yet: its virtual quantum system is in
BLACKFIRE/SYSTEM, the quantum register under it in BLACKFIRE/QUANTUM-REGISTER, states from samples
in BLACKFIRE/SAMPLES, noise from samples in BLACKFIRE/NOISE, and each back end in a package of its own.")

(defpackage #:blackfire/quantum-register
  (:use #:cl)
  (:import-from #:hyperlattices
                #:tensor-train
                #:make-projection-hyperlattice
                #:make-projection-quantum-hyperlattice
                #:product-vector
                #:make-linear-map
                #:linear-map-terms
                #:place-linear-map
                #:unitary-factor
                #:transform #:transform-in-turn
                #:draw-values
                #:mix-states
                #:root-two-number
                #:make-root-two-number
                #:exact-rational-part
                #:exact-root-part
                #:exact-sum
                #:exact-difference
                #:exact-product
                #:exact-quotient
                #:exact-conjugate
                #:exact-equal-p
                #:exact-less-p
                #:exact-sign
                #:exact-floor
                #:hyperlattice-error)
  (:import-from #:cl-isaac
                #:make-isaac-ctx
                #:isaac-ctx-randrsl
                #:scramble
                #:rand-bits)
  (:export #:quantum-register
           #:make-quantum-register
           #:quantum-register-qubits
           #:quantum-register-hyperlattice
           #:quantum-register-order
           #:suggest-order
           #:quantum-register-seed
           #:quantum-register-success-probability
           #:quantum-register-error-bound
           #:quantum-register-sampling-bound
           #:apply-operation
           #:run-quantum-circuit
           #:sample-quantum-circuit
           #:measure-qubits
           #:sample-qubits
           #:sample-runs
           #:operation-outcomes
           #:operation-maps
           #:quantum-operation
           #:make-quantum-operation
           #:quantum-operation-qubits
           #:quantum-operation-maps
           #:find-operation
           #:operation-parameter-count
           #:noise-names
           #:gate
           #:monomial-gate
           #:diagonal-gate
           #:permutation-gate
           #:identity-gate
           #:make-gate
           #:gate-qubits
           #:gate-map
           #:gate-error-bound
           #:gate-adjoint
           #:gate-conjugate
           #:controlled-gate
           #:find-gate
           #:gate-angle-count
           #:gate-names
           #:nearest-turn
           #:*angle-tolerance*
           #:operation-error
           #:operation-error-operation
           #:operation-error-reason
           #:inexact-operation))

(setf (documentation (find-package '#:blackfire/quantum-register) t)
      "A quantum register of qubits on a projection hyperlattice of HYPERLATTICES, with
the quantum gates that are exact over the complex rationals and the root of 2, turns by any angle to an
error that is known, measurement, and noise with exact chances.")
