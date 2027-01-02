;;;; src/samples/parts.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Some of the qubits of a quantum register, and states that are products of groups of qubits. The samples of some
;;;; qubits are those of all, with the other bits left out. So the bounds for few qubits hold for any few of many, and
;;;; the settings needed are those of the few.
;;;;
;;;; Let S(i) be the estimate for the group I, and T(i) its bound. When the groups are known to be apart, the true
;;;; state is a product, and the distance of the product of all S(i) from it is at most the sum of the T(i). When that isn't
;;;; known, let each S(i) be pure. The group I is then missed with a chance of T(i) at most. The events that a group
;;;; is in its S(i) commute, and their meet is the product. So the product is missed with a chance of the sum of the T(i) at
;;;; most, and the distance is at most the root of that. Nothing about the groups is assumed.

(in-package #:blackfire/samples)

(defgeneric part-samples (samples qubits)
  (:documentation "The STATE-SAMPLES of the qubits in the list QUBITS alone, in the order of the list, from SAMPLES of
all. The first of them is qubit 0 of the new samples, and so on. Signals an OPERATION-ERROR unless QUBITS are
different qubits of SAMPLES, one at least."))

(defmethod part-samples ((samples state-samples) qubits)
  "Leave out the other bits and axes."
  (unless (and (%proper-list-p qubits) qubits)
    (%refuse qubits "the qubits of a part are a list of one at least"))
  (%check-qubits qubits qubits (%samples-qubits samples))
  (%chosen samples qubits))

;;; Groups

(defun %joined-groups (links count)
  "The groups of COUNT qubits that LINKS, lists of qubits, join, each in increasing order, by their first qubits."
  (let ((groups (loop for qubit below count collect (list qubit))))
    (dolist (link links)
      (let ((touched (remove-if-not (lambda (group) (intersection group link)) groups)))
        (when (rest touched)
          (setf groups (cons (reduce #'append touched) (set-difference groups touched))))))
    (sort (loop for group in groups collect (sort (copy-list group) #'<)) #'< :key #'first)))

(defun quantum-circuit-groups (quantum-circuit qubits)
  "The groups of QUBITS qubits that QUANTUM-CIRCUIT keeps apart, a fresh list of lists of qubits: no operation, noise
included, is on qubits of two groups. After it their states are independent, as long as a device does no more than the
quantum circuit says."
  (%check-count qubits)
  (%joined-groups (mapcar #'step-qubits (%quantum-circuit-steps quantum-circuit qubits)) qubits))

(defun %check-groups (groups count)
  "Signal an error unless the lists GROUPS have each of COUNT qubits once."
  (unless (and (%proper-list-p groups)
               (every (lambda (group) (and group (%proper-list-p group))) groups))
    (%refuse groups "groups are a list of lists of one qubit at least"))
  (let ((all (reduce #'append groups)))
    (%check-qubits all groups count)
    (unless (= count (length all))
      (%refuse groups "the groups have ~D qubit~:P, and the samples have ~D" (length all) count))))

(defconstant +most-parts+ 1024
  "The most vectors that a product of the states of groups is made of.")

(defun %parts-for-each (groups)
  "The most parts that the state of each of GROUPS may have, so that their product has +MOST-PARTS+ at most."
  (loop for parts from 1
        while (<= (expt (1+ parts) (length groups)) +most-parts+)
        finally (return parts)))

(defun %grouped-quantum-register (samples groups apart chance seed estimate &optional readout)
  "A quantum register in the product of the states of GROUPS, each found from its own part of
SAMPLES. APART is true when they are known to be independent. The CHANCE is shared among the
groups. ESTIMATE is that of SAMPLED-QUANTUM-REGISTER. SAMPLES are corrected by READOUT unless it is NIL."
  (when (not (or apart (eq :smallest-bound estimate)))
    (%refuse groups "groups that are not known to be apart are found as pure states, so they can't keep all parts"))
  (let ((most (cond ((null apart) 1)
                    ;; Fewer parts are a matter of size. The bound holds for any number.
                    ((rest groups) (%parts-for-each groups))))
        (parts (loop for group in groups collect (%chosen samples group)))
        (readouts (loop for group in groups collect (%chosen-readout readout group)))
        (state nil)
        (sum 0))
    ;; First look whether all have what they need, since the estimates take longer.
    (mapc #'%check-determined parts)
    (loop for part in parts
          for own-readout in readouts
          do (multiple-value-bind (mixture bound) (%estimate part (/ chance (length groups)) :most most :estimate estimate :readout own-readout)
               (let ((next (%hyperlattice-of mixture (%samples-qubits part))))
                 (setf state (if state (tensor-product state next) next))
                 (incf sum bound))))
    (%quantum-register-in (make-quantum-register (%samples-qubits samples) :seed seed :order (reduce #'append groups))
                          state
                          (%as-shown (if apart sum (%root-above (min 1 sum))))
                          chance)))
