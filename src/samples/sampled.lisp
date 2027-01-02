;;;; src/samples/sampled.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; A quantum register in a state that is found from samples along all settings of x, y and z: the nearest state to what
;;;; they show, or its largest parts, with the lesser of the bounds of shown.lisp. Each bound has half of the chance to be wrong.

(in-package #:blackfire/samples)

(define-condition undetermined-state (operation-error)
  ()
  (:documentation "Signalled for samples that leave more than one state possible, because settings are missing.
OPERATION-ERROR-OPERATION is the samples, for UNSEEN-AXES and AGREES-P, and the reason names some of the settings."))

(defun %check-determined (samples)
  "Signal an UNDETERMINED-STATE error when a setting is missing in SAMPLES."
  (multiple-value-bind (some missing) (unseen-axes samples :limit 3)
    (when (plusp missing)
      (error 'undetermined-state
             :operation samples
             :reason (let ((*print-pretty* nil))
                       (format nil "~D of the ~D settings are missing,~{ ~S~}~:[~; and others~], ~A"
                               missing (+ missing (length (%samples-contexts samples))) some
                               (> missing (length some))
                               "so more than one state is possible"))))))

;;; The parts of the state

(defun %best-rank (values weights square threshold most)
  "How many of the parts with WEIGHTS to keep, MOST of them if it isn't NIL, so that the lesser bound is least, as far as the eigenvalues VALUES of L, in
units of 2^-48, tell. THRESHOLD is T, or NIL when there is none."
  (let ((dimension (length values))
        (values (loop for value in values collect (/ value +unit+)))
        (best 1)
        (least nil))
    (loop for rank from 1 to (if most (min most (length weights)) (length weights))
          do (let* ((shares (%shares-of (subseq weights 0 rank)))
                    (rest (loop for value in values
                                for k from 0
                                collect (- value (if (< k rank) (nth k shares) 0))))
                    (first (%length-bound rank dimension square
                                          (loop for x in rest sum (* x x))
                                          (- (reduce #'max rest)
                                             (loop for x in rest for share in shares sum (* x share)))))
                    (second (and threshold (* rank (- threshold (reduce #'min rest)))))
                    (bound (if second (min first second) first)))
               (when (or (null least) (< bound least))
                 (setf least bound
                       best rank))))
    best))

;;; The bounds

(defun %largest-deviation (samples dimension chance)
  "A rational T that the largest eigenvalue of L - R is not above, but with the CHANCE, or NIL when that can't be said: the
root of 8/3 log(D/CHANCE)/N, for the least number N of SAMPLES along a setting, when it is at most 1. It is proved for the axes x, y and z alone."
  (let ((root (%root-above (/ (* 8 (%logarithm-above (/ dimension chance)))
                              3 (reduce #'min (%samples-contexts samples) :key #'context-size)))))
    (if (or (> root 1) (not (%plain-axes-p samples))) nil root)))

(defun %shown-state (samples chance &optional readout)
  "What SAMPLES, which have all settings, show of a state, corrected by the READOUT-MODEL READOUT unless it is NIL. Each of its two numbers is wrong with half of the CHANCE at most. With READOUT
there is only the first, and the halves are for what chance did to SAMPLES and to READOUT. For other axes than x, y and z there is only the first as well, and without READOUT it has all of the CHANCE."
  (let* ((means (%seen-means samples 0 readout))
         (grid (%grid-of samples 0))
         (dimension (%means-dimension means))
         (square (%statistical-square (%means-spread means) (if (and grid (not readout)) chance (/ chance 2)))))
    (make-instance 'shown-state
                   :matrix (%matrix-of-means means)
                   :square (/ (if readout
                                  (expt (+ (%root-above square) (let ((biases (%readout-biases readout (/ chance 2))))
                                                                (if grid (%bias-length biases t (%grid-bias-factors grid)) (%bias-length biases t))))
                                        2)
                                  square)
                              dimension)
                   :threshold (if readout nil (%largest-deviation samples dimension (/ chance 2))))))

(defun %estimate (samples chance &key most (estimate :smallest-bound) readout)
  "The state that SAMPLES, which have all settings, are nearest to, or its largest parts, or the one that makes them likeliest, as ESTIMATE says, as a mixture, and a rational that
its trace distance from the true one is not above, but with the CHANCE. For the nearest one it has MOST parts at most, if that is given. SAMPLES are corrected by READOUT unless it is NIL."
  (let ((shown (%shown-state samples chance readout)))
    (if (eq :likelihood estimate)
        (multiple-value-bind (matrix lost-matrix counts) (%proved-likeliest samples 0 readout)
          (declare (ignore lost-matrix))
          (%likely-estimate shown matrix (lambda (state) (%as-likely-p counts (list matrix) (list state)))))
        (%estimate-shown shown :most most :whole (eq :nearest estimate)))))

(defun %likely-estimate (shown matrix as-likely-p)
  "The state with the density MATRIX in units of 2^-48 as a mixture, and a bound on its trace distance from the true one, by what SHOWN says. Its numbers have as few digits as the other estimates, or as many more as it takes until
AS-LIKELY-P, a function of its density matrix in the same units, is true."
  (let* ((pairs (remove-if-not #'plusp (%eigenpairs matrix) :key #'car))
         (shares (%shares-of (mapcar #'car pairs)))
         (vectors (mapcar #'cdr pairs)))
    (loop for bits from +short-bits+ to +fraction-bits+ by 4
          for mixture = (%mixture shares vectors bits)
          for state = (%mixture-matrix mixture (%shown-dimension shown))
          when (or (= bits +fraction-bits+) (funcall as-likely-p state))
            return (values mixture (%bound-of-any shown state (length mixture) (length mixture))))))

(defun %bound-of-any (shown matrix rank rounded)
  "The least of three bounds on the trace distance of any state from the true one, by what SHOWN says. The state has the density MATRIX in units of 2^-48, of RANK parts at most, and each part of an entry
is off by half of ROUNDED units at most. The third bound is that of the state with the smallest one, and the way from there to this one."
  (%as-shown (%least-bound
              ;; The rest has other eigenvectors than what the samples show.
              (%bound-by-rank matrix rank (%shown-matrix shown) (mapcar #'cdr (%eigenpairs (%difference (%shown-matrix shown) matrix)))
                              (%shown-square shown) (%shown-threshold shown) rounded)
              (%bound-by-parts shown matrix)
              (multiple-value-bind (mixture bound) (%estimate-shown shown)
                (+ bound
                   (%half-trace-norm-above (%difference matrix (%mixture-matrix mixture (%shown-dimension shown))))
                   ;; More than rounding both matrices can do to half a trace norm, for 2 units or for up to 64 dimensions.
                   (/ (* 2 (expt (%shown-dimension shown) 2) (1+ (length mixture))) +unit+))))))

(defun %estimate-shown (shown &key most whole)
  "%ESTIMATE for the SHOWN-STATE SHOWN."
  (let* ((matrix (%shown-matrix shown))
         (square (%shown-square shown))
         (threshold (%shown-threshold shown))
         (vectors (mapcar #'cdr (%shown-pairs shown)))
         (weights (mapcar #'car (%nearest-parts shown)))
         (rank (if whole (length weights) (%best-rank (mapcar #'car (%shown-pairs shown)) weights square threshold most)))
         (mixture (%mixture (%shares-of (subseq weights 0 rank)) vectors))
         (bound (%distance-bound mixture matrix vectors square threshold)))
    (values mixture
            (%as-shown (if whole
                           (%least-bound bound (%bound-by-parts shown (%mixture-matrix mixture (%shown-dimension shown))))
                           bound)))))

(defun %least-bound (&rest bounds)
  "The least of BOUNDS, which are rationals, or NIL where there is none."
  (reduce #'min (remove nil bounds)))

(defun %hyperlattice-of (mixture qubits)
  "The projection hyperlattice of QUBITS qubits with the state MIXTURE."
  (make-projection-quantum-hyperlattice
   (make-projection-hyperlattice (make-list qubits :initial-element 2))
   mixture))

(defgeneric sampled-quantum-register (samples &key &allow-other-keys)
  (:documentation "A new quantum register in the state that SAMPLES, along every setting of x, y and z, are nearest to. Other axes do as well, as long as each qubit has three that are in no plane, and all combinations of those of all
qubits are there.
ESTIMATE says which parts of it are kept. With :SMALLEST-BOUND, the default, small ones are left out where that makes the bound smaller, which is good for states that are
nearly pure. With :NEAREST all are kept, but for those of a millionth and less, which is better for states that are known to be mixed. With :LIKELIHOOD it is the state that makes what was counted likeliest instead, for 4 qubits at most,
or groups of so many. No other state is likelier by more than the factor exp(1/10), which is proved, with up to 10^9 runs. In trials it came nearer to the true one than :NEAREST on average, clearly so for states
that are nearly pure and by little for mixed ones, with about the same bound. QUANTUM-REGISTER-SAMPLING-BOUND is a bound on its
trace distance from the true state, which is the most that the probability of anything differs. It is wrong with the
CHANCE at most, a rational between 0 and 1. SEED is that of MAKE-QUANTUM-REGISTER. The state is exact, so the quantum
register goes on like any other. Signals an UNDETERMINED-STATE error when a setting is missing. It takes 3^N settings
for N qubits, and up to ten times as many samples for each qubit more, so this is for about 6 qubits at most, or for
groups of so many.
GROUPS is a list of lists that have each qubit once. The state is then the product of those of the groups, and takes the settings
of each group alone, which can be measured at the same time. When APART is true, the caller knows that the groups are independent,
as QUANTUM-CIRCUIT-GROUPS says, and the bound is the sum of theirs. Otherwise the product is of pure states, and the
bound is the root of that sum. It then proves that the groups are nearly independent, if it is small. The samples that
gave the idea of the groups can't be used for that.
READOUT is a READOUT-MODEL of the qubits, whose errors of reading are then taken back. The bound has a part for how well READOUT is known, and is larger. Qubits that are read together have to be in one group."))

(defmethod sampled-quantum-register ((samples state-samples) &rest options &key (chance 1/1000) seed groups apart (estimate :smallest-bound) readout)
  "Put the estimate, or those of GROUPS, on a hyperlattice."
  (%check-options options :chance :seed :groups :apart :estimate :readout)
  (%check-chance chance)
  (%check-no-process samples)
  (%check-readout readout (%samples-qubits samples))
  (unless (member estimate '(:smallest-bound :nearest :likelihood))
    (%refuse estimate "an estimate is :SMALLEST-BOUND, :NEAREST or :LIKELIHOOD"))
  (cond (groups
         (%check-groups groups (%samples-qubits samples))
         (%grouped-quantum-register samples groups apart chance seed estimate readout))
        (apart
         (%refuse samples "only groups can be apart, and none are given"))
        (t
         (%check-determined samples)
         (multiple-value-bind (mixture bound) (%estimate samples chance :estimate estimate :readout readout)
           (let ((qubits (%samples-qubits samples)))
             (%quantum-register-in (make-quantum-register qubits :seed seed)
                                   (%hyperlattice-of mixture qubits)
                                   bound
                                   chance))))))
