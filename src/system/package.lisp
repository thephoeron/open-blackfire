;;;; src/system/package.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The virtual quantum system: a quantum register that also answers to the generic interface of
;;;; PROTOCOL-PHI. The names of PROTOCOL-PHI are written with their package, PHI, since both
;;;; libraries have a QUANTUM-OPERATION.

(in-package #:cl-user)

(defpackage #:blackfire/system
  (:use #:cl)
  (:import-from #:blackfire/quantum-register
                #:quantum-register
                #:make-quantum-register
                #:quantum-register-hyperlattice
                #:quantum-register-qubits
                #:run-quantum-circuit
                #:sample-quantum-circuit
                #:sample-runs
                #:operation-outcomes
                #:apply-operation
                #:measure-qubits
                #:*angle-tolerance*
                #:%check-seed
                #:%move-operation
                #:%proper-list-p
                #:%rational-of
                #:%refuse
                #:%take-state)
  (:import-from #:blackfire/noise
                #:noise-model
                #:noise-model-parts
                #:system-noise
                #:%noisy-operators
                #:%noisy-system)
  (:export #:virtual-quantum-system
           #:make-virtual-quantum-system
           #:system-angle-tolerance
           #:function-quantum-circuit))

(setf (documentation (find-package '#:blackfire/system) t)
      "The hyperlattice virtual quantum system: a quantum register whose gates, measurements and functors are also those
of PROTOCOL-PHI.")
