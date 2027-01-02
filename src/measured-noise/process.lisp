;;;; src/measured-noise/process.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; What a step of a program does, as an object of its own: from a gate, from a matrix in any of three forms, or from samples. The forms of a process E on N qubits, which have the dimension
;;;; D = 2^N, are these, and each follows exactly from any other.
;;;;
;;;;   The one matrix of NOISE-MAP-MATRIX takes a density matrix, as the list of its entries, to the one after.
;;;;   The Choi matrix over D is the state that E leaves of N Bell pairs, when it acts on one half of each. The qubits that it didn't act on come first.
;;;;   The Pauli transfer matrix has tr(A E(B))/D in the row A and the column B, for the products A and B of Pauli matrices.
;;;;
;;;; The fidelity to a gate is that of the two states of Bell pairs. docs/tomography.md has the reasons, and those for the two bounds of a process from samples.

(in-package #:blackfire/noise)

(defgeneric make-quantum-process (process &key bound chance form)
  (:documentation "The QUANTUM-PROCESS of PROCESS: what a step of a program does, its noise included. In a program it takes the time of a gate. PROCESS is one of these:
a gate with its qubits, such as (:CNOT 0 1), on the qubits up to its highest one;
a quantum circuit, a list of such operations with noise among them, as QUANTUM-CIRCUIT-NOISE-MAP takes it;
all that MAKE-NOISE-MAP takes: a name of noise with its parameters, such as (:DAMP 19/100), a QUANTUM-OPERATION, a list of outcomes, or the matrix that NOISE-MAP-MATRIX returns;
with FORM :CHOI the matrix that QUANTUM-PROCESS-CHOI-MATRIX returns, and with :PAULI that of QUANTUM-PROCESS-PAULI-MATRIX.
BOUND and CHANCE are those of MAKE-NOISE-MAP, and a QUANTUM-PROCESS keeps its own without them. Signals an OPERATION-ERROR when PROCESS is none of these, is not exact, or is no process, as a matrix that makes a
probability negative or more than 1."))

(defgeneric quantum-process-choi-matrix (process)
  (:documentation "The Choi matrix of PROCESS over the dimension of its qubits, as a fresh array of exact numbers: the density matrix that it leaves of Bell pairs of which it acts on one half each. The
qubits before the process come first. Its trace is how often a run gets through from the even mixture. For 4 qubits at most."))

(defgeneric quantum-process-pauli-matrix (process)
  (:documentation "The Pauli transfer matrix of PROCESS, as a fresh array of exact real numbers: in the row A and the column B the mean of A after the process for the matrix B before it, tr(A E(B))/D. A and B are the products of
the matrices 1, X, Y and Z in this order, that of the first qubit being the highest digit. For 4 qubits at most."))

(defgeneric average-gate-fidelity (process target)
  (:documentation "How near PROCESS comes to the gate TARGET on average over all pure states before it, exactly: the mean of the probability of finding the state that TARGET would have left. TARGET is a gate with its qubits
such as (:CNOT 0 1), or a list of such gates. It is (D F + P)/(D + 1) for the two values F and P of FIDELITY, so a run that gets lost is a failure."))

(defgeneric sampled-quantum-process (samples &key &allow-other-keys)
  (:documentation "The QUANTUM-PROCESS that is nearest to what SAMPLES show, and a rational that says how much of its first bound is the way from the samples to it. If that is most of it, no process fits
the samples well, as when preparing or reading has errors. SAMPLES, EMPTY, READOUT, CHANCE and DIGITS are those of SAMPLED-NOISE, and so is the NOISE-MAP-BOUND of the process.
A process can lose some states more often than others. MAKE-PROCESS-CONTEXT takes the lost runs of each prepared state, and how often each gets through is then kept as SAMPLES show it. Without them only the runs that were found count, which is
right when all states are lost alike.
ESTIMATE says which process it is. With :NEAREST, the default, it is the nearest one to what the samples show. With :LIKELIHOOD it is the one that makes what was counted likeliest, for 2 qubits at most, with the lost runs and
the errors of READOUT taken into account. No other process is likelier by more than the factor exp(1/10), which is proved, with up to 10^9 runs and without DIGITS. In trials it came nearer to the true one on average, clearly so
for processes near a gate and by little for others. It can't be had with EMPTY, and the bounds hold for both.
The bound holds whatever preparing and measuring do. When FAITHFUL is true, the caller knows that they have no errors, or only such as are noise of the same kind for every setting, which then belong to
the process. There is a second bound in that case, which is much smaller for a process near a gate, and the lesser one counts. It is not for samples that are divided by EMPTY or corrected by READOUT, and when lost runs are counted,
or there are other axes than x, y and z or not all six states, there is only the first bound.
Signals an UNDETERMINED-STATE error when a setting is missing, and an OPERATION-ERROR when a prepared state had no run, or the samples are too few to divide by."))

;;; The three forms

(defun %one-matrix-of-choi (choi)
  "The one matrix of the process with the matrix CHOI, which is the Choi matrix over the dimension."
  (let* ((size (array-dimension choi 0))
         (dimension (isqrt size)))
    (%tabulated size size
                (lambda (row column)
                  (multiple-value-bind (i j) (floor row dimension)
                    (multiple-value-bind (k l) (floor column dimension)
                      (exact-product dimension (aref choi (+ (* dimension k) i) (+ (* dimension l) j)))))))))

(defmethod quantum-process-choi-matrix ((process quantum-process))
  "The entries of the one matrix in another order."
  (let ((matrix (noise-map-matrix process)))
    (%times (/ (isqrt (array-dimension matrix 0))) (%reshuffled matrix))))

(defun %pauli-entry (number row qubits)
  "The column and the value of the one entry other than 0 in the ROW of the product of Pauli matrices with the NUMBER, whose digits to the base 4 are 0 for 1, 1 for X, 2 for Y and 3 for Z, on QUBITS qubits."
  (let ((column 0)
        (value 1))
    (loop for place from (1- qubits) downto 0
          for bit = (ldb (byte 1 place) row)
          do (ecase (ldb (byte 2 (* 2 place)) number)
               (0 (setf column (+ column column bit)))
               (1 (setf column (+ column column (- 1 bit))))
               (2 (setf column (+ column column (- 1 bit))
                        value (* value (if (zerop bit) #C(0 -1) #C(0 1)))))
               (3 (setf column (+ column column bit)
                        value (if (zerop bit) value (- value))))))
    (values column value)))

(defun %pauli-entries (qubits)
  "For each product of Pauli matrices on QUBITS qubits, a list of conses (PLACE . VALUE) of the entries that are not 0, the matrix being the list of its rows."
  (let ((dimension (expt 2 qubits)))
    (coerce (loop for number below (* dimension dimension)
                  collect (loop for row below dimension
                                collect (multiple-value-bind (column value) (%pauli-entry number row qubits)
                                          (cons (+ (* dimension row) column) value))))
            'simple-vector)))

(defun %in-pauli-basis (matrix qubits)
  "The sums of conj(A) MATRIX B over the entries of the products A and B of Pauli matrices on QUBITS qubits, for each A in a row and each B in a column."
  (let* ((entries (%pauli-entries qubits))
         (size (length entries))
         ;; First the columns, and then the rows, each with few entries.
         (half (%tabulated size size
                           (lambda (row b)
                             (%sum (loop for (place . value) in (svref entries b)
                                         collect (exact-product value (aref matrix row place))))))))
    (%tabulated size size
                (lambda (a b)
                  (%sum (loop for (place . value) in (svref entries a)
                              collect (exact-product (conjugate value) (aref half place b))))))))

(defun %out-of-pauli-basis (matrix qubits)
  "The matrix with the sum of MATRIX(A, B) A conj(B) over all products A and B of Pauli matrices on QUBITS qubits, the product A being a column of its entries."
  (let* ((entries (%pauli-entries qubits))
         (size (length entries))
         (half (make-array (list size size) :initial-element 0))
         (sum (make-array (list size size) :initial-element 0)))
    (flet ((add (array row column number)
             (setf (aref array row column) (exact-sum (aref array row column) number))))
      (dotimes (b size)
        (loop for (place . value) in (svref entries b)
              do (dotimes (a size)
                   (unless (%zero-p (aref matrix a b))
                     (add half a place (exact-product (conjugate value) (aref matrix a b)))))))
      (dotimes (a size sum)
        (loop for (place . value) in (svref entries a)
              do (dotimes (column size)
                   (unless (%zero-p (aref half a column))
                     (add sum place column (exact-product value (aref half a column))))))))))

(defmethod quantum-process-pauli-matrix ((process quantum-process))
  "Change the basis, with exact numbers."
  (let* ((qubits (quantum-operation-qubits process)))
    (%times (/ (expt 2 qubits)) (%in-pauli-basis (noise-map-matrix process) qubits))))

(defun %one-matrix-of (matrix form)
  "The one matrix of the process that has the exact MATRIX in the FORM, NIL, :CHOI or :PAULI."
  (let* ((size (and (typep matrix '(array * 2)) (array-dimension matrix 0)))
         (width (and size (1- (integer-length size)))))
    (unless (and size (= size (array-dimension matrix 1)) (plusp width) (evenp width) (= size (ash 1 width)))
      (%refuse matrix "the matrix of a process on N qubits has 4^N rows and columns, for N from 1"))
    (%check-exact-entries matrix)
    (ecase form
      ((nil) matrix)
      (:choi (%one-matrix-of-choi matrix))
      (:pauli (let ((qubits (/ width 2)))
                (%times (/ (expt 2 qubits)) (%out-of-pauli-basis matrix qubits)))))))

;;; Making processes

(defun %check-form (form process)
  "Signal an error unless FORM is one that PROCESS can have."
  (unless (member form '(nil :choi :pauli))
    (%refuse form "the form of a matrix is :CHOI or :PAULI, or NIL for that of NOISE-MAP-MATRIX"))
  (when (and form (not (arrayp process)))
    (%refuse process "only a matrix has a form")))

(defmethod make-quantum-process :before (process &key bound chance form)
  "Look at FORM."
  (declare (ignore bound chance))
  (%check-form form process))

(defmethod make-quantum-process (process &key bound chance form)
  "Refuse PROCESS."
  (declare (ignore bound chance form))
  (%refuse process "a process is a gate with its qubits, a quantum circuit, noise as MAKE-NOISE-MAP takes it, a quantum operation or a matrix"))

(defmethod make-quantum-process ((process quantum-operation) &key (bound 0 bound-p) (chance 0 chance-p) form)
  "PROCESS itself when it is one that takes a step and there is nothing to change, and otherwise one that does the same."
  (declare (ignore form))
  (let ((new-p (or bound-p chance-p)))
    (if (and (not new-p) (typep process 'quantum-process) (not (typep process 'noise-map)))
        process
        (%process-as 'quantum-process (make-noise-map process) new-p bound chance))))

(defun %quantum-circuit-p (list)
  "True when LIST is a list of operations, and neither a name with its parameters nor outcomes."
  (and (consp (first list))
       (or (symbolp (first (first list)))
           (typep (first (first list)) 'quantum-operation))))

(defun %noise-name-p (name)
  "True when NAME is one that MAKE-NOISE-MAP takes with parameters alone: that of noise, or an object."
  (or (member name (noise-names))
      (typep name 'quantum-operation)))

(defun %highest-qubit (quantum-circuit)
  "The highest qubit that the list QUANTUM-CIRCUIT names. Signal an error when it isn't below 3, or an operation is malformed."
  (loop for operation in quantum-circuit
        maximize (reduce #'max (nth-value 1 (%quantum-operation operation 3)))))

(defmethod make-quantum-process ((process list) &rest options &key bound chance form)
  "A quantum circuit, a gate with its qubits, or noise."
  (declare (ignore bound chance form))
  (unless (and process (%proper-list-p process))
    (%refuse process "a process as a list is a gate with its qubits, a quantum circuit, a name of noise with its parameters, or outcomes"))
  (apply #'make-quantum-process
         (cond ((%quantum-circuit-p process)
                (quantum-circuit-noise-map process (1+ (%highest-qubit process))))
               ((or (consp (first process)) (%noise-name-p (first process)))
                (make-noise-map process))
               (t
                (quantum-circuit-noise-map (list process) (1+ (%highest-qubit (list process))))))
         options))

(defmethod make-quantum-process ((process array) &rest options &key bound chance form)
  "Take the FORM to that of NOISE-MAP-MATRIX, which has to be that of some noise."
  (declare (ignore bound chance))
  (apply #'make-quantum-process (make-noise-map (%one-matrix-of process form)) :form nil options))

;;; Fidelity

(defun %check-gates (target)
  "The list of the operations of TARGET, one with its qubits or a list of such."
  (unless (and (%proper-list-p target) target)
    (%refuse target "the target is a gate with its qubits, such as (:CNOT 0 1), or a list of such gates"))
  (if (consp (first target)) target (list target)))

(defun %target-process (target qubits)
  "The noise map that TARGET, a gate with its qubits or a list of such, is on QUBITS qubits."
  (let ((gates (%check-gates target)))
    (dolist (gate gates)
      (unless (typep (%quantum-operation gate qubits) 'gate)
        (%refuse gate "the target has gates alone, and this is noise")))
    (quantum-circuit-noise-map gates qubits)))

(defmethod fidelity ((object quantum-process) (target list))
  "The mean of the state that TARGET leaves of Bell pairs, in the one that OBJECT leaves, and the trace of this."
  (let* ((matrix (noise-map-matrix object))
         (goal (noise-map-matrix (%target-process target (quantum-operation-qubits object))))
         (size (array-dimension matrix 0))
         (dimension (isqrt size)))
    (values (exact-quotient (%sum (loop for k below (array-total-size matrix)
                                        for entry = (row-major-aref goal k)
                                        unless (%zero-p entry)
                                          collect (exact-product (exact-conjugate entry) (row-major-aref matrix k))))
                            size)
            (exact-quotient (%sum (loop for i below dimension
                                        append (loop for k below dimension
                                                     collect (aref matrix (* i (1+ dimension)) (* k (1+ dimension))))))
                            dimension))))

(defmethod average-gate-fidelity ((process quantum-process) target)
  "From the two values of FIDELITY."
  (let ((dimension (expt 2 (quantum-operation-qubits process))))
    (multiple-value-bind (fidelity through) (fidelity process target)
      (exact-quotient (exact-sum (exact-product dimension fidelity) through) (1+ dimension)))))

(defun %bell-pairs-after (target qubits)
  "A quantum register with QUBITS Bell pairs, each of a qubit K and the one at QUBITS + K, after TARGET has acted on the second ones."
  (let ((gates (%check-gates target)))
    ;; This refuses what is no exact gate.
    (%target-process target qubits)
    (run-quantum-circuit (make-quantum-register (* 2 qubits) :seed 0)
                         (append (loop for qubit below qubits
                                       append (list (list :h qubit) (list :cnot qubit (+ qubits qubit))))
                                 (loop for gate in gates
                                       collect (%move-operation gate (lambda (qubit) (+ qubits qubit))))))))

(defmethod fidelity-axes ((target list) &optional qubits)
  "Those of the state that TARGET leaves of Bell pairs."
  (fidelity-axes (%bell-pairs-after target (or qubits (1+ (%highest-qubit (%check-gates target)))))))

(defmethod sampled-fidelity ((samples state-samples) (target list) &rest options &key (chance 1/1000) empty readout)
  "Add up what each run says about the products that count, or take the table that is divided by that of EMPTY."
  (%check-options options :chance :empty :readout)
  (%check-chance chance)
  (let ((qubits (%check-noise-samples samples)))
    (if empty
        ;; The table of TARGET has the length of the dimension, so the sum of its products with any other table changes by at most that times the length of the change.
        (multiple-value-bind (table off through-off) (%found-table samples empty chance readout)
          (let* ((size (array-dimension table 0))
                 (goal (%table-of-noise (%target-process target qubits)))
                 (found (/ (loop for k below (array-total-size table) sum (* (row-major-aref goal k) (row-major-aref table k)))
                           (* +unit+ +unit+ size)))
                 (shown (/ (round (* 1000000 (min 1 (max 0 found)))) 1000000))
                 (bound (%as-shown (+ (/ off (isqrt size)) (* 2 +slack+) 1/2000000))))
            (if through-off
                (values shown bound (/ (aref table 0 0) +unit+) (%as-shown through-off))
                (values shown bound))))
        (%fidelity-from-counts samples (%target-products (%bell-pairs-after target qubits)) qubits chance readout))))

;;; From samples

(defun %state-of-outcomes (outcomes)
  "The density matrix in units of 2^-48, rounded, that a process with OUTCOMES, conses (WEIGHT . MATRIX) of rationals, leaves of Bell pairs."
  (let* ((dimension (array-dimension (cdr (first outcomes)) 0))
         (size (* dimension dimension))
         (sum (make-array (list size size) :initial-element 0)))
    (loop for (weight . matrix) in outcomes
          for entries = (loop for (i k x) in (%entries matrix) collect (cons (+ (* dimension k) i) x))
          do (loop for (row . x) in entries
                   do (loop for (column . y) in entries
                            do (incf (aref sum row column) (* weight x (conjugate y))))))
    (%tabulated size size (lambda (i j) (%fixed (/ (aref sum i j) dimension))))))

(defun %lost-before (state)
  "The matrix, in units of 2^-48, on the qubits before a process of what it loses, when it leaves STATE of Bell pairs: what that lacks there of the even mixture."
  (let* ((size (array-dimension state 0))
         (before (isqrt size)))
    (%tabulated before before
                (lambda (k l)
                  (- (if (= k l) (/ +unit+ before) 0)
                     (loop for i below before sum (aref state (+ (* before k) i) (+ (* before l) i))))))))

(defun %largest-excess (samples qubits chance)
  "A rational that the largest eigenvalue of the state that SAMPLES of a process on QUBITS qubits show is not above that of the true one by, but with the CHANCE, or NIL when that can't be said. It is proved for the
axes x, y and z alone, with all six states. The runs of a
setting are as many times those of the prepared state with the fewest as there are states."
  (let* ((states (expt 2 qubits))
         (least (loop for context in (%samples-contexts samples)
                      minimize (let ((runs (make-array states :initial-element 0)))
                                 (loop for (bits . number) in (%context-counts context)
                                       do (incf (svref runs (loop with state = 0
                                                                  for k below qubits
                                                                  do (setf state (+ state state (sbit bits k)))
                                                                  finally (return state)))
                                                number))
                                 (* states (reduce #'min runs)))))
         (root (%root-above (/ (* 8 (%logarithm-above (/ (* states states) chance))) (* 3 least)))))
    (if (> root 1) nil root)))

(defmethod sampled-quantum-process ((samples state-samples) &rest options &key (chance 1/1000) empty digits faithful readout (estimate :nearest))
  "Find the table, divide or correct, find the nearest process or the likeliest one, and take the lesser of two bounds, each with half of the CHANCE, or the first alone."
  (%check-options options :chance :empty :digits :faithful :readout :estimate)
  (unless (member estimate '(:nearest :likelihood))
    (%refuse estimate "an estimate of a process is :NEAREST or :LIKELIHOOD"))
  (%check-chance chance)
  (%check-digits digits)
  (let* ((qubits (%check-noise-samples samples))
         (second-p (and faithful (not (%process-samples-p samples)) (not (%grid-of samples qubits))))
         (share (if second-p (/ chance 2) chance)))
    (when (and faithful (or empty readout))
      (%refuse (or empty readout) "samples that are divided by those of an empty quantum circuit, or corrected for errors of reading, have no second bound, so they can't be faithful"))
    (when (and empty (eq :likelihood estimate))
      (%refuse empty "after a division there are no counts left to be likely, so the likelihood takes no samples of an empty quantum circuit"))
    (multiple-value-bind (table off through-off) (%found-table samples empty share readout)
      (multiple-value-bind (outcomes distance way)
          (if (eq :likelihood estimate)
              (multiple-value-bind (likely lost counts) (%proved-likeliest samples qubits readout)
                (flet ((as-likely-p (outcomes)
                         (let ((state (%state-of-outcomes outcomes)))
                           (%as-likely-p counts (if lost (list likely lost) (list likely)) (if lost (list state (%lost-before state)) (list state))))))
                  (%noise-near table off qubits digits through-off likely (and lost t) #'as-likely-p)))
              (%noise-near table off qubits digits through-off))
        (let ((other (and second-p
                          (%bound-by-parts (%shown-process-of (%state-of-table table) (expt (/ off (expt 2 qubits)) 2)
                                                              (%largest-excess samples qubits share))
                                           (%state-of-outcomes outcomes)))))
          (values (%noise-of-outcomes outcomes qubits :bound (%millionths (if other (min other distance) distance))
                                                      :sources (list (list chance)) :kind 'quantum-process)
                  (%millionths way)))))))
