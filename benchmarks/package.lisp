;;;; benchmarks/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The benchmark of OPEN-BLACKFIRE, and the comparison of its results with published ones.
;;;; benchmarks/README.md says how to run both.

(in-package #:cl-user)

(defpackage #:blackfire/benchmarks
  (:use #:cl)
  (:import-from #:blackfire/quantum-register
                #:make-quantum-register
                #:quantum-register-hyperlattice
                #:run-quantum-circuit
                #:sample-quantum-circuit
                #:sample-runs
                #:measure-qubits
                #:sample-qubits
                #:find-operation)
  (:import-from #:hyperlattices
                #:probability
                #:product-vector
                #:projection-onto
                #:schmidt-ranks
                #:state-support
                #:write-element
                #:exact-rational-part
                #:exact-root-part
                #:tensor-train
                #:flat-basis)
  (:export #:*benchmark-number*
           #:*run-limit*
           #:*memory-limit*
           #:make-draw
           #:ghz
           #:ghz-chain
           #:bernstein-vazirani
           #:linear-networks
           #:fourier
           #:fouriers
           #:google-quantum-circuits
           #:clifford-gate
           #:turn-gate
           #:drawn-quantum-circuits
           #:with-noise
           #:workload
           #:quantum-register-workload
           #:runs-workload
           #:runs-together-workload
           #:samples-workload
           #:workload-name
           #:workload-task
           #:workload-sizes
           #:workload-limit
           #:trials
           #:findings
           #:too-long-p
           #:workloads
           #:run-benchmark
           #:read-records
           #:comparison
           #:write-comparison
           #:changes
           #:band
           #:slower
           #:confirmed
           #:read-pair
           #:run-pair
           #:course
           #:profile-last-run
           #:chart-svg
           #:progress-chart
           #:growth-chart
           #:change-chart
           #:strengths-chart
           #:page-files
           #:write-pages))

(setf (documentation (find-package '#:blackfire/benchmarks) t)
      "The benchmark of OPEN-BLACKFIRE, and the comparison of its results with
those that others have published for their simulators.")
