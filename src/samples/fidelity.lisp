;;;; src/samples/fidelity.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; How near two states are. The fidelity to a pure state is the probability of finding that one. With R(A) and U(A) for the means of the product A of Pauli matrices in the
;;;; state and in the pure one, and D for the dimension, it is the sum of R(A) U(A) over all A, over D. So it is linear in what samples count: each run adds a number that its axes and
;;;; its bits fix, and no state has to be found first. Only products whose mean in the pure state isn't 0 count, so few settings can be enough.
;;;;
;;;; The same serves for a gate, whose state is the one that it leaves of Bell pairs. The first qubits are then those that were prepared, and the runs of each prepared state are a group of
;;;; their own. A run that is lost adds 0, and one that is found then has its share of the 1 in the sum as well. Errors of reading are taken back from what a run adds, in place of the counts.
;;;; docs/tomography.md has the proofs.

(in-package #:blackfire/samples)

(defgeneric fidelity (object target)
  (:documentation "How near OBJECT is to TARGET, exactly, from 0 up to 1, which means equal.
For two quantum registers, one of them in a pure state at least, it is the probability of finding the one in the state of the other, a number that can have the root of 2 in it. For a
QUANTUM-PROCESS, or noise, and a gate with its qubits such as (:CNOT 0 1) it is that of the states that both leave of Bell pairs, of which they act on one half each. Runs that get lost count as
failures there, and the second value is how often a run gets through from the even mixture. Signals an OPERATION-ERROR when both states are mixed, or the two have
different qubits."))

(defgeneric sampled-fidelity (samples target &key &allow-other-keys)
  (:documentation "The fidelity to TARGET of the state or the process that SAMPLES come from, a rational, found from the counts alone, and a bound on how far off it is, in both directions, which is
wrong with the CHANCE at most, a rational between 0 and 1. That is much nearer than the fidelity of an estimate.
TARGET is a quantum register in a pure state, of 10 qubits at most, or for samples of a process, as SAMPLED-QUANTUM-PROCESS takes them, a gate with its qubits such as (:CNOT 0 1), or a list
of such gates. The settings of FIDELITY-AXES are enough. EMPTY is for a gate alone: samples of the same kind without it, by which the errors of preparing and measuring
are divided out. That takes all settings, and the bound is then much larger. READOUT is a READOUT-MODEL of the qubits that are measured, whose errors of reading are then taken back, for a state as well. Only one of
the two can be given.
For samples of PROCESS-CONTEXTs a lost run is a failure. The third and the fourth value are then how often a run gets through from the even mixture, and a bound on how far off that is, which is wrong with the CHANCE at most
by itself. The first value over the third is the fidelity of the runs that got through. Signals an UNDETERMINED-STATE error when a setting is missing that is needed."))

(defgeneric fidelity-axes (target &optional qubits)
  (:documentation "Settings that are enough for SAMPLED-FIDELITY with TARGET: a fresh list of lists of axes. They show every product of Pauli matrices whose mean in the state of TARGET isn't 0. There are 3
for a Bell state, and all 3^N for a state without such zeros. For a gate, or a list of gates, on the first QUBITS qubits, or those up to its highest one, the first half of the axes is for preparing, as in
SAMPLED-QUANTUM-PROCESS."))

(defgeneric quantum-register-distance (first second)
  (:documentation "The trace distance of the states of the quantum registers FIRST and SECOND, rounded up to a millionth: the most that the probability of anything differs. It is 0 when they are equal
exactly. Of two states with one mixed at least it takes 8 qubits at most, and that many take minutes."))

(defgeneric state-samples-bound (samples state &key chance)
  (:documentation "A bound on the trace distance of STATE, that of a quantum register or hyperlattice, and the state that SAMPLES come from, which is wrong with the CHANCE at most, a rational between 0 and 1. STATE can
come from anywhere, such as from another program's estimate, or from these samples. Signals an UNDETERMINED-STATE error when a setting is missing."))

;;; States in the order of the qubits

(defun %pure-p (quantum-register)
  "True when the state of QUANTUM-REGISTER is pure, exactly."
  (exact-equal-p 1 (purity (quantum-register-hyperlattice quantum-register))))

(defun %density-by-qubits (quantum-register most)
  "The density matrix of QUANTUM-REGISTER, with qubit 0 as the highest digit of its rows and columns. Signal an error when it has more than MOST qubits."
  (let* ((count (quantum-register-qubits quantum-register))
         (order (quantum-register-order quantum-register)))
    (when (> count most)
      (%refuse quantum-register "this looks at the whole density matrix, of ~D qubits at most" most))
    (let ((matrix (density-matrix (quantum-register-hyperlattice quantum-register)))
          (size (expt 2 count)))
      (if (loop for qubit in order for place from 0 always (= qubit place))
          matrix
          (let ((rows (make-array size))
                (ordered (make-array (list size size))))
            (dotimes (row size)
              (setf (svref rows row)
                    (loop with number = 0
                          for qubit in order
                          do (setf number (+ number number (ldb (byte 1 (- count qubit 1)) row)))
                          finally (return number))))
            (dotimes (i size ordered)
              (dotimes (j size)
                (setf (aref ordered i j) (aref matrix (svref rows i) (svref rows j))))))))))

(defun %check-as-many-qubits (first second)
  "Signal an error unless the quantum registers FIRST and SECOND have as many qubits."
  (unless (= (quantum-register-qubits first) (quantum-register-qubits second))
    (%refuse second "it has ~D qubit~:P, and the other one ~D" (quantum-register-qubits second) (quantum-register-qubits first))))

;;; Two given states

(defun %event-of (quantum-register)
  "The projection on the pure state of QUANTUM-REGISTER, or NIL when it has the root of 2 in it. Every event of the hyperlattice has a basis of complex rationals, so none is that state alone."
  (let ((event (state-support (quantum-register-hyperlattice quantum-register))))
    (when (= 1 (projection-rank event))
      event)))

(defun %overlap (quantum-register pure)
  "The probability of finding QUANTUM-REGISTER in the state of PURE, which is a pure one."
  (let* ((event-p (equal (quantum-register-order quantum-register) (quantum-register-order pure)))
         (event (and event-p (%event-of pure)))
         ;; Two pure states can change places.
         (other (and event-p (not event) (%pure-p quantum-register) (%event-of quantum-register))))
    (cond
      (event (probability (quantum-register-hyperlattice quantum-register) event))
      (other (probability (quantum-register-hyperlattice pure) other))
      (t
       (let ((first (%density-by-qubits quantum-register +most-qubits+))
             (second (%density-by-qubits pure +most-qubits+))
             (sum 0))
         ;; The trace of the product of two Hermitian matrices is real.
         (dotimes (i (array-dimension first 0) sum)
           (dotimes (j (array-dimension first 0))
             (let ((number (aref second j i)))
               (unless (exact-equal-p 0 number)
                 (setf sum (exact-sum sum (exact-product (aref first i j) number))))))))))))

(defmethod fidelity ((object quantum-register) (target quantum-register))
  "The mean of the projection on the one that is pure, in the state of the other."
  (%check-as-many-qubits object target)
  (cond ((%pure-p target) (%overlap object target))
        ((%pure-p object) (%overlap target object))
        (t (%refuse object "both states are mixed, and this fidelity takes one that is pure"))))

(defconstant +most-distance-qubits+ 8
  "The most qubits whose density matrices QUANTUM-REGISTER-DISTANCE subtracts.")

(defun %matrix-in-units (matrix)
  "The Hermitian MATRIX of exact numbers in units of 2^-48. Each part of an entry is rounded by less than one of them."
  (let* ((size (array-dimension matrix 0))
         (units (make-array (list size size))))
    (flet ((part (number) (%units-below number)))
      (dotimes (i size units)
        (loop for j from i below size
              for entry = (aref matrix i j)
              for conjugate = (exact-conjugate entry)
              for real = (part (exact-quotient (exact-sum entry conjugate) 2))
              for imaginary = (part (exact-quotient (exact-difference entry conjugate) #C(0 2)))
              do (setf (aref units i j) (complex real imaginary)
                       (aref units j i) (complex real (- imaginary))))))))

(defmethod quantum-register-distance ((first quantum-register) (second quantum-register))
  "The root of what the fidelity of two pure states lacks to 1, or half the trace norm of the difference."
  (%check-as-many-qubits first second)
  (if (and (%pure-p first) (%pure-p second))
      (let ((lack (- 1 (/ (%units-below (%overlap first second)) +unit+))))
        ;; The fidelity of equal ones is the number 1 exactly.
        (if (zerop lack) 0 (%as-shown (%root-above lack))))
      (let* ((matrix (%difference (%matrix-in-units (%density-by-qubits first +most-distance-qubits+))
                                  (%matrix-in-units (%density-by-qubits second +most-distance-qubits+))))
             (size (array-dimension matrix 0)))
        (if (and (loop for k below (array-total-size matrix) always (zerop (row-major-aref matrix k)))
                 (%same-states-p first second))
            0
            ;; The length of what rounding changed is at most 2 SIZE units, and its trace norm at most the root of SIZE times that.
            (%as-shown (+ (%half-trace-norm-above matrix) (/ (* 2 size size) +unit+)))))))

(defun %same-states-p (first second)
  "True when the quantum registers FIRST and SECOND have the same density matrix exactly."
  (let ((first (%density-by-qubits first +most-distance-qubits+))
        (second (%density-by-qubits second +most-distance-qubits+)))
    (loop for k below (array-total-size first)
          always (exact-equal-p (row-major-aref first k) (row-major-aref second k)))))

;;; A given state and samples

(defun %bound-for-state (samples matrix rank chance)
  "STATE-SAMPLES-BOUND for SAMPLES and the state with the density MATRIX in units of 2^-48, which has RANK parts at most."
  (%check-chance chance)
  (%check-determined samples)
  (let ((shown (%shown-state samples chance)))
    (unless (= (array-dimension matrix 0) (%shown-dimension shown))
      (%refuse samples "they are of ~D qubit~:P, and the state has the dimension ~D" (%samples-qubits samples) (array-dimension matrix 0)))
    (let ((rest (%difference (%shown-matrix shown) matrix)))
      (%as-shown (%least-bound
                  (%bound-by-rank matrix rank (%shown-matrix shown) (mapcar #'cdr (%eigenpairs rest))
                                  (%shown-square shown) (%shown-threshold shown) 2)
                  (%bound-by-parts shown matrix)
                  (multiple-value-bind (mixture bound) (%estimate-shown shown)
                    (+ bound
                       (%half-trace-norm-above (%difference matrix (%mixture-matrix mixture (%shown-dimension shown))))
                       (/ (* 2 (expt (%shown-dimension shown) 2) (1+ (length mixture))) +unit+))))))))

(defun %hyperlattice-bound (samples hyperlattice chance)
  "STATE-SAMPLES-BOUND for SAMPLES and the state of HYPERLATTICE, whose factors are the qubits in increasing order."
  (%bound-for-state samples
                    (%matrix-in-units (density-matrix hyperlattice))
                    (if (exact-equal-p 1 (purity hyperlattice)) 1 (reduce #'* (factor-dimensions hyperlattice)))
                    chance))

(defmethod state-samples-bound ((samples state-samples) (state projection-quantum-hyperlattice) &key (chance 1/1000))
  "Look at its density matrix."
  (%hyperlattice-bound samples state chance))

(defmethod state-samples-bound ((samples state-samples) (state root-two-quantum-hyperlattice) &key (chance 1/1000))
  "Look at its density matrix, rounded to units of 2^-48, which the bound takes into account."
  (%hyperlattice-bound samples state chance))

(defmethod state-samples-bound ((samples state-samples) (state quantum-register) &key (chance 1/1000))
  "Look at the density matrix of the present state, with the qubits in increasing order."
  (%bound-for-state samples
                    (%matrix-in-units (%density-by-qubits state +most-distance-qubits+))
                    (if (%pure-p state) 1 (expt 2 (quantum-register-qubits state)))
                    chance))

;;; The fidelity from counts

(defconstant +most-target-qubits+ 10
  "The most qubits of a target whose products of Pauli matrices are all looked at. There are 4^10 then.")

(defun %target-products (quantum-register)
  "Conses (PRODUCT . MEAN) for the products of Pauli matrices other than 1 whose mean in the pure state of QUANTUM-REGISTER isn't 0. A product is the number of its bits X and
then Z, and the mean is in units of 2^-48, rounded down."
  (unless (%pure-p quantum-register)
    (%refuse quantum-register "the target of a fidelity from samples is a pure state, and this one is mixed"))
  (let* ((matrix (%density-by-qubits quantum-register +most-target-qubits+))
         (size (array-dimension matrix 0)))
    (loop for x below size
          for sums = (%sign-sums (coerce (loop for j below size collect (aref matrix j (logxor j x))) 'simple-vector)
                                 #'exact-sum #'exact-difference)
          append (loop for z below size
                       for sum = (svref sums z)
                       unless (or (= 0 x z) (exact-equal-p 0 sum))
                         collect (cons (+ (* size x) z)
                                       (%units-below (exact-product (%product-phase x z) sum)))))))

(defmethod fidelity-axes ((target quantum-register) &optional qubits)
  "Cover the products that count."
  (unless (or (null qubits) (eql qubits (quantum-register-qubits target)))
    (%refuse qubits "the quantum register has ~D qubit~:P" (quantum-register-qubits target)))
  (let ((count (quantum-register-qubits target)))
    (%covering-axes (mapcar #'car (%target-products target)) count)))

(defun %shown-product (mask x z width)
  "The product of Pauli matrices that a setting of WIDTH qubits with the numbers X and Z shows on the qubits in MASK."
  (logior (ash (logand mask x) width) (logand mask z)))

(defun %times-shown (products samples)
  "A table from each of PRODUCTS, conses (PRODUCT . MEAN), to the number of the settings of SAMPLES that show it. Signal an UNDETERMINED-STATE error when that is 0 for one."
  (let* ((width (%samples-qubits samples))
         (times (make-hash-table :size (1+ (length products)))))
    (loop for (product) in products do (setf (gethash product times) 0))
    (dolist (context (%samples-contexts samples))
      (multiple-value-bind (x z) (%axes-masks (%context-axes context))
        (loop for mask from 1 below (ash 1 width)
              for product = (%shown-product mask x z width)
              when (gethash product times)
                do (incf (gethash product times)))))
    (let ((missing (count 0 products :key (lambda (pair) (gethash (car pair) times)))))
      (when (plusp missing)
        (error 'undetermined-state
               :operation samples
               :reason (format nil "the settings leave out ~D of the ~D products of Pauli matrices that this fidelity needs: FIDELITY-AXES has settings that show all"
                               missing (length products)))))
    times))

(defun %group-statistics (values counts &optional runs)
  "For the numbers VALUES of the results and the COUNTS of each, two vectors: how many runs there are, the mean, the variance that it has as it is usually estimated, or NIL for
one run, and the difference of the largest and the smallest number, as four values. With RUNS, the number of those that were started, each one that was lost has the number 0."
  (when runs
    (setf values (concatenate 'simple-vector values '(0))
          counts (concatenate 'simple-vector counts (list (- runs (reduce #'+ counts))))))
  (let ((size (reduce #'+ counts))
        (range (- (reduce #'max values) (reduce #'min values))))
    (cond ((zerop range) (values size (svref values 0) 0 0))
          ((zerop size) (values 0 nil nil range))
          (t (loop for value across values
                   for number across counts
                   sum (* number value) into sum
                   sum (* number value value) into squares
                   finally (return (values size
                                           (/ sum size)
                                           (and (> size 1)
                                                (/ (- (* size squares) (* sum sum)) (* size size (1- size))))
                                           range)))))))

(defun %through (samples prepared chance &optional readout)
  "How often a run of SAMPLES of a process gets through from the even mixture, for which the first PREPARED bits say what was prepared, and a rational that this is not off by more than, but with the CHANCE. Each
setting and each prepared state count the same, for x, y and z, and otherwise with their weights in least squares. The counts are corrected by READOUT unless it is NIL, and what that is off by isn't in the second value."
  (let* ((contexts (%samples-contexts samples))
         (states (ash 1 prepared))
         (grid (%grid-of samples prepared))
         (weight (/ (* states (length contexts))))
         (range (svref (%mean-ranges readout (ash 1 (- (%samples-qubits samples) prepared)) t) 0))
         (sum 0)
         (squares 0))
    (dolist (context contexts)
      (multiple-value-bind (shares sizes) (%shares-by-state context prepared readout)
        (loop with results = (/ (length shares) states)
              for runs across sizes
              for state from 0
              for own across (if grid (%grid-through-weights context grid) (make-array states :initial-element weight))
              unless (zerop own)
                do (incf sum (* own (loop for k from (* state results) below (* (1+ state) results) sum (svref shares k))))
                   (incf squares (/ (expt (* own range) 2) runs)))))
    ;; Hoeffding's inequality for both directions, since a run adds numbers of this range, times its weight.
    (values sum (%root-above (/ (* (%logarithm-above (/ 2 chance)) squares) 2)))))

(defun %setting-share (number settings exact-p)
  "The share that each of SETTINGS has in NUMBER, rounded unless EXACT-P is true, as when it is rounded later."
  (if exact-p (/ number settings) (values (round number settings))))

(defun %product-factor (product width factors)
  "How much the mean of PRODUCT, a number of the bits X and then Z of WIDTH qubits, takes over of the errors along the axes: the product of the numbers in FACTORS, a list for each of the last qubits, for its own matrices on them."
  (loop with factor = 1
        for three in (reverse factors)
        for place from 0
        for x-p = (logbitp (+ width place) product)
        for z-p = (logbitp place product)
        do (when (or x-p z-p)
             (setf factor (* factor (nth (cond ((not z-p) 0) (x-p 1) (t 2)) three))))
        finally (return factor)))

(defun %grid-values (products grid samples counted-p)
  "The vector of the number that each choice of GRID adds to the sum of PRODUCTS, conses (PRODUCT . MEAN) with the means in units of 2^-48, when its share of the runs of SAMPLES is 1. The product 1 is among them when COUNTED-P is true.
It is the transpose of what least squares do. The numbers are rationals."
  (let* ((qubits (%samples-qubits samples))
         (means (make-hash-table))
         (vector (make-array (expt 4 qubits))))
    (loop for (product . mean) in products do (setf (gethash product means) mean))
    (when counted-p
      (setf (gethash 0 means) +unit+))
    (dotimes (number (length vector))
      (multiple-value-bind (x z) (%product-masks number qubits)
        (setf (svref vector number) (gethash (logior (ash x qubits) z) means 0))))
    (%turned vector (mapcar #'%flipped (%grid-backs grid)))))

(defun %plain-values (context means times settings counted-p exact-p)
  "The vector of the number that each list of bits of CONTEXT, along x, y and z, adds to the sum of the products in the table MEANS. Each of these is shared among as many settings as the table TIMES says, and the product 1
among all SETTINGS when COUNTED-P is true. The numbers are integers unless EXACT-P is true."
  (let* ((axes (%context-axes context))
         (width (length axes))
         (values (make-array (ash 1 width) :initial-element 0)))
    (multiple-value-bind (x z) (%axes-masks axes)
      (when counted-p
        (setf (svref values 0) (%setting-share +unit+ settings exact-p)))
      (loop for mask from 1 below (length values)
            for product = (%shown-product mask x z width)
            for mean = (gethash product means)
            when mean
              do (setf (svref values mask) (%setting-share mean (gethash product times) exact-p))))
    ;; What a run adds is a sum with the signs of its bits.
    (%sign-sums values #'+ #'-)))

(defun %fidelity-from-counts (samples products prepared chance &optional readout)
  "The values of SAMPLED-FIDELITY for SAMPLES and the target with PRODUCTS, as %TARGET-PRODUCTS returns them. The first PREPARED qubits say which state was prepared, and each of these
counts the same. The bits that were measured are corrected by READOUT unless it is NIL."
  (%check-chance chance)
  (%check-readout readout (- (%samples-qubits samples) prepared))
  (let* ((width (%samples-qubits samples))
         (counted-p (%process-samples-p samples)) ; or the trace is known
         (share (if readout (/ chance 2) chance)) ; for what chance did to SAMPLES
         (dimension (ash 1 width))
         (states (ash 1 prepared))
         (results (/ dimension states))
         (grid (%grid-of samples prepared))
         (grid-values (when grid
                        (%check-determined samples)
                        (%grid-values products grid samples counted-p)))
         (times (if grid nil (%times-shown products samples)))
         (settings (length (%samples-contexts samples)))
         (means (make-hash-table :size (1+ (length products))))
         (sum 0)                        ; of the means of all groups
         (variance 0)                   ; of this sum, or NIL
         (squares 0)                    ; the sum of (what one run can change)^2 (runs of its group)
         (step 0)                       ; the most that one run can change
         (least nil)                    ; the runs of the smallest group
         (bias 0))                      ; what READOUT can make the sum wrong by
    (loop for (product . mean) in products do (setf (gethash product means) mean))
    (dolist (context (%samples-contexts samples))
      (let ((values (if grid
                        ;; Each state that was prepared has the share 1/STATES below.
                        (map 'simple-vector (lambda (place) (if place (* states (svref grid-values place)) 0)) (%grid-places context grid))
                        (%plain-values context means times settings counted-p readout)))
            (counts (make-array dimension :initial-element 0))
            (runs (when (%lost-count-p context readout) (%context-runs context prepared t)))
            (prepared-states (when grid (%context-states context prepared))))
        (when readout
          (%correct values readout t))
        (when (or grid readout)
          (setf values (map 'simple-vector (lambda (value) (values (round value))) values)))
        (loop for (bits . number) in (%context-counts context)
              do (setf (svref counts (%bits-number bits)) number))
        (dotimes (state states)
          (when (or (null grid) (member state prepared-states))
            (multiple-value-bind (size mean own range)
                (%group-statistics (subseq values (* state results) (* (1+ state) results))
                                   (subseq counts (* state results) (* (1+ state) results))
                                   (and runs (svref runs state)))
              (unless mean
                (%refuse context "it has no run from the state prepared as ~S" (%number-bits state prepared)))
              (incf sum (/ mean states))
              (unless (zerop range)
                (setf variance (and variance own (+ variance (/ own (* states states)))))
                (incf squares (/ (* range range) (* states states size)))
                (setf step (max step (/ range (* states size)))
                      least (if least (min least size) size))))))))
    (when readout
      (let ((biases (%readout-biases readout (/ chance 2)))
            (low (1- (ash 1 width)))
            (factors (if grid (%grid-bias-factors grid) (make-list (- width prepared) :initial-element '(1 1 1)))))
        (setf bias (+ (if counted-p (* +unit+ (svref biases 0)) 0)
                      (loop for (product . mean) in products
                            sum (* (abs mean)
                                     (svref biases (logand (1- results) (logior (ash product (- width)) (logand product low))))
                                     (%product-factor product width factors)))))))
    (let* ((unit (* dimension +unit+))
           (found (min 1 (max 0 (/ (if counted-p sum (+ +unit+ sum)) unit))))
           (shown (/ (round (* 1000000 found)) 1000000))
           ;; Of two bounds, each with half of the CHANCE for both directions, the lesser.
           (bound (%least-bound
                   (%root-above (/ (* (%logarithm-above (/ 4 share)) squares) (* 2 unit unit)))
                   (when (and variance least)
                     (let ((logarithm (%logarithm-above (/ 8 share))))
                       (+ (%root-above (/ (* 2 logarithm variance) (* unit unit)))
                          (* (/ step unit) logarithm
                             (+ 1/3 (* 2 (%root-above (/ least (1- least)))))))))))
           ;; Each product is off by a unit, and by half of one in each setting that shows it, and so is the 1 when it is counted.
           (slack (/ (+ (length products) (* dimension (length (%samples-contexts samples)))) unit)))
      (let ((off (%as-shown (+ bound slack (/ bias unit) (abs (- shown found))))))
        (if counted-p
            (multiple-value-bind (through through-off) (%through samples prepared share readout)
              (values shown off through
                      (%as-shown (+ through-off (if readout (svref (%readout-biases readout (/ chance 2)) 0) 0)))))
            (values shown off))))))

(defmethod sampled-fidelity ((samples state-samples) (target quantum-register) &rest options &key (chance 1/1000) empty readout)
  "Add up what each run says about the products that count."
  (%check-options options :chance :empty :readout)
  (%check-no-process samples)
  (when empty
    (%refuse empty "samples of an empty quantum circuit are for the fidelity to a gate, and not to a state"))
  (unless (= (%samples-qubits samples) (quantum-register-qubits target))
    (%refuse samples "they are of ~D qubit~:P, and the quantum register has ~D" (%samples-qubits samples) (quantum-register-qubits target)))
  (%fidelity-from-counts samples (%target-products target) 0 chance readout))
