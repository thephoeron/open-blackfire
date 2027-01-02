;;;; src/samples/confirm.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Confirming that samples come from the state of a quantum register. Along a setting, the parity of some of the bits
;;;; can be certain in the state, as that of all bits along x is in a GHZ state. It is then the value of a product of
;;;; Pauli matrices, and a sample with another is a failure. When as many products as there are qubits are certain, and
;;;; none of them is a product of others, the state is the only one that has all their values. The events that a setting
;;;; has no failure commute, and their meet is the state. So the state is missed with at most the sum of the chances of
;;;; a failure, and the trace distance is at most the root of that.
;;;;
;;;; A set of qubits is a number, with the bit of qubit 0 the highest.

(in-package #:blackfire/samples)

(defun %reduced (number rows)
  "NUMBER without the highest bit of any of ROWS, numbers each of whose highest bits is in no other."
  (dolist (row rows number)
    (when (logbitp (1- (integer-length row)) number)
      (setf number (logxor number row)))))

(defun %with-row (number rows)
  "ROWS, as for %REDUCED, with one more when NUMBER is no sum of them."
  (let ((new (%reduced number rows)))
    (if (zerop new)
        rows
        (let ((head (1- (integer-length new))))
          (cons new (loop for row in rows
                          collect (if (logbitp head row) (logxor row new) row)))))))

(defun %steady-parities (numbers count)
  "Sets of qubits, none of them a sum of others, whose parity is the same in each of NUMBERS, the bits of COUNT qubits. All
sets with this property are sums of them."
  (let* ((rows (reduce (lambda (rows number) (%with-row (logxor (first numbers) number) rows))
                       (rest numbers) :initial-value '()))
         (heads (loop for row in rows collect (1- (integer-length row)))))
    (loop for free below count
          unless (member free heads)
            collect (loop with set = (ash 1 free)
                          for row in rows
                          for head in heads
                          when (logbitp free row)
                            do (setf set (logior set (ash 1 head)))
                          finally (return set)))))

(defun %parity (set number)
  "The parity of the bits of NUMBER in SET."
  (mod (logcount (logand set number)) 2))

(defun %certain-p (turned set)
  "True when the state of the quantum register TURNED, a pure one, is sure of the parity of the
qubits in SET."
  ;; The product of the matrices Z of these qubits then takes its vector to 1 or -1 times itself.
  (let ((count (quantum-register-qubits turned)))
    (equal-states-p (quantum-register-hyperlattice turned)
                    (quantum-register-hyperlattice
                     (run-quantum-circuit (%copied-quantum-register turned)
                                          (loop for qubit below count
                                                when (logbitp (- count qubit 1) set)
                                                  collect (list :z qubit)))))))

(defun %certain-parities (quantum-register axes)
  "Conses (SET . PARITY) of sets of qubits whose parity along AXES is certain in the state of
QUANTUM-REGISTER, a pure one, none of the sets a sum of others. They are guessed from samples, and
each is then proved."
  (let* ((count (quantum-register-qubits quantum-register))
         (turned (run-quantum-circuit (%copied-quantum-register quantum-register) (axes-quantum-circuit axes)))
         (numbers (loop for (bits) in (sample-qubits turned
                                                     (loop for qubit below count collect qubit)
                                                     (+ 20 (* 2 count)))
                        collect (%bits-number bits))))
    (loop for set in (%steady-parities numbers count)
          when (%certain-p turned set)
            collect (cons set (%parity set (first numbers))))))

(defun %failures (context parities)
  "The number of samples of CONTEXT without one of PARITIES, conses (SET . PARITY)."
  (loop for (bits . count) in (%context-counts context)
        for number = (%bits-number bits)
        unless (loop for (set . parity) in parities
                     always (= parity (%parity set number)))
          sum count))

(defun %products (context parities)
  "The products of Pauli matrices along the axes of CONTEXT on the sets of PARITIES, each as one number of the bits X
and then Z."
  (let ((width (length (%context-axes context))))
    (multiple-value-bind (x z) (%axes-masks (%context-axes context))
      (loop for (set) in parities
            collect (logior (ash (logand set x) width) (logand set z))))))

(defgeneric confirm-quantum-register (quantum-register contexts &key chance quantum-circuit)
  (:documentation "A bound on the trace distance between the present state of QUANTUM-REGISTER and the one that
CONTEXTS, a list of SAMPLE-CONTEXTs or a STATE-SAMPLES, come from, and as the second value a bound on the chance that
the samples' state is not found to be that of QUANTUM-REGISTER. The bounds are wrong with the CHANCE at most, a
rational between 0 and 1. Few settings are enough, two for a GHZ state of any size, and QUANTUM-REGISTER stays as it
is. When they don't show that there is no other state, it returns NIL and a string that says why. That is so for
every state that is mixed, or that has fewer certain products of Pauli matrices than qubits, as after most T gates and
turns.
With QUANTUM-CIRCUIT, the one of gates that takes a new quantum register to the state of QUANTUM-REGISTER, it uses
what the quantum circuit does to the matrix Z of each qubit. That works for any gates as long as the quantum circuit
is shallow, with samples along CONFIRMING-AXES, but takes more of them. Signals an OPERATION-ERROR when the quantum
circuit makes another state."))

(defmethod confirm-quantum-register ((quantum-register quantum-register) (contexts list)
                                     &key (chance 1/1000) quantum-circuit)
  "Put contexts along the same axes together."
  (confirm-quantum-register quantum-register (make-state-samples contexts)
                            :chance chance :quantum-circuit quantum-circuit))

(defmethod confirm-quantum-register ((quantum-register quantum-register) (samples state-samples)
                                     &key (chance 1/1000) quantum-circuit)
  "Count the samples without a certain parity in each setting that has one, and share the CHANCE among these."
  (%check-chance chance)
  (let ((count (quantum-register-qubits quantum-register))
        (rows '())
        (shown '()))
    (unless (= count (%samples-qubits samples))
      (%refuse samples "they are of ~D qubit~:P, and the quantum register has ~D" (%samples-qubits samples) count))
    (%check-plain-axes samples "a confirmation")
    (when quantum-circuit
      (return-from confirm-quantum-register
        (%confirmed-by-quantum-circuit quantum-register samples quantum-circuit chance)))
    (if (exact-equal-p 1 (purity (quantum-register-hyperlattice quantum-register)))
        (dolist (context (%samples-contexts samples))
          (let ((parities (%certain-parities quantum-register (%context-axes context))))
            (dolist (product (%products context parities))
              (setf rows (%with-row product rows)))
            (when parities
              (push (cons context parities) shown))))
        (return-from confirm-quantum-register (values nil "The state of the quantum register is mixed.")))
    (if (= count (length rows))
        (let ((missed (loop for (context . parities) in shown
                            sum (%failure-bound (%failures context parities)
                                                (context-size context)
                                                (/ chance (length shown))))))
          (values (%as-shown (%root-above (min 1 missed))) (%as-shown missed)))
        (values nil
                (format nil "The settings show ~D of the ~D certain products of Pauli matrices that it takes."
                        (length rows) count)))))
