;;;; src/samples/readout.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Errors of reading. Detectors find the bits K as J with a probability L(J, K), which a model has for each group of qubits that are read together, as the share of the runs that
;;;; were prepared as K. The shares Q of what is found are then L P for those P of what was there, and P is found as the inverse of L times Q. A run that the detectors lose is one
;;;; row more of L. It adds 0 to all that is corrected.
;;;;
;;;; For a product of bits with the signs S let U be S times the inverse of L, and W the difference of its largest and its smallest number. What is found is then off by chance, as
;;;; any mean of numbers with the range W is, and because L was found from a finite number of runs. Let t be such that no event in any column of L is off by more, but with a chance.
;;;; One group adds W t to the second error at most, and groups together the product of all 1 + W t, less 1. docs/tomography.md has the proofs.

(in-package #:blackfire/samples)

(defclass readout-part ()
  ((qubits :initarg :qubits :reader %part-qubits
           :documentation "The list of the qubits that are read together.")
   (matrix :initarg :matrix :reader %part-matrix
           :documentation "L, with a row for each list of bits that is found, and one for lost runs if there are any, and a column for each that was prepared.")
   (inverse :initarg :inverse :reader %part-inverse
            :documentation "The inverse of L without the row of lost runs.")
   (extremes :initarg :extremes :reader %part-extremes
             :documentation "For the number of each set of the qubits the cons of the smallest and the largest number in U, for the product of their bits as signs.")
   (least :initarg :least :reader %part-least
          :documentation "The runs of the prepared bits that had the fewest."))
  (:documentation "What is known of the errors of reading of qubits that are read together."))

(defclass readout-model ()
  ((qubits :initarg :qubits :reader %readout-qubits
           :documentation "The number of qubits.")
   (parts :initarg :parts :reader %readout-parts
          :documentation "The list of a READOUT-PART for each group of qubits.")
   (lossy-p :initarg :lossy-p :reader %readout-lossy-p
            :documentation "True when the detectors lose runs."))
  (:documentation "The errors that detectors make when they read qubits, for each group of qubits that are read together, as samples showed them. Make instances with SAMPLED-READOUT."))

(defmethod print-object ((readout readout-model) stream)
  "Print the numbers of qubits and groups."
  (print-unreadable-object (readout stream :type t)
    (format stream "of ~D qubit~:P in ~D group~:P" (%readout-qubits readout) (length (%readout-parts readout)))))

(defgeneric sampled-readout (contexts &key &allow-other-keys)
  (:documentation "The READOUT-MODEL that CONTEXTS show: what the detectors find for each list of bits that was prepared. CONTEXTS is a list of contexts, or a STATE-SAMPLES, of twice as many qubits as are
read, as for SAMPLED-QUANTUM-PROCESS. The ones that count have the axis :Z for all: the first half of the bits was prepared, and the other half was found at once. So samples of an empty quantum
circuit serve. In PROCESS-CONTEXTs the runs that the detectors lost are counted, and are then part of the model.
The option GROUPS is a list of lists that have each qubit once, those of one list being read together, with errors that they may share. Without it each qubit is read by itself. When runs were lost there is one
group, of all qubits, since nobody knows which one lost them. A group has 5 qubits at most. Signals an OPERATION-ERROR when some bits of a group were never prepared, or when what is found doesn't tell
what was prepared."))

(defgeneric readout-model-parts (readout)
  (:documentation "The groups of qubits that the READOUT-MODEL READOUT has, and the errors of each: a fresh list of conses (QUBITS . MATRIX). The matrix has the probability that the bits with the number of its row are found
when those with the number of its column were prepared, the first of QUBITS being the highest digit, and one row more for the runs that are lost, if there are any."))

(defgeneric corrected-mean (counts readout qubits &key &allow-other-keys)
  (:documentation "The mean of the product of the bits of the list QUBITS, as the signs 1 for 0 and -1 for 1, in COUNTS with the errors of reading of READOUT taken back, and a bound on how far off it is, which is wrong with the
chance of the option CHANCE at most, a rational between 0 and 1, by default 1/1000. COUNTS is a list of conses (BITS . COUNT) for all qubits of READOUT, as SAMPLE-QUBITS returns it, or a SAMPLE-CONTEXT, which is needed when the
detectors lose runs. The mean is linear in the counts, so it can be a little above 1 or below -1. Signals an OPERATION-ERROR when these don't fit each other."))

(defgeneric corrected-shares (counts readout)
  (:documentation "The share of each list of bits in COUNTS, with the errors of reading of READOUT taken back: a fresh list of conses (BITS . SHARE) of all lists of bits, 12 at most, in increasing order. COUNTS are
those of CORRECTED-MEAN. The shares are rationals that add up to 1, but when runs are lost only nearly. They are no counts, and some can be below 0."))

(defgeneric readout-model-excess (readout contexts &key &allow-other-keys)
  (:documentation "How far CONTEXTS, which are those of SAMPLED-READOUT, are from groups that are read apart as READOUT says, over what chance allows. When they are, this is above 1 with a probability of the option CHANCE at most,
a rational between 0 and 1, by default 1/1000. So more than 1 refutes the groups, and less proves nothing. The second value is the list of the qubits where it is largest. Each product of bits of two groups
is looked at. These can be the same samples that READOUT was made from."))

;;; The numbers of a group

(defun %inverse-matrix (matrix)
  "The inverse of the square MATRIX of rationals, or NIL when there is none."
  (let* ((size (array-dimension matrix 0))
         (left (%tabulated size size (lambda (i j) (aref matrix i j))))
         (right (%tabulated size size (lambda (i j) (if (= i j) 1 0)))))
    (dotimes (column size right)
      (let ((pivot-row (loop for row from column below size
                             unless (zerop (aref left row column)) return row)))
        (unless pivot-row
          (return nil))
        (dotimes (j size)
          (rotatef (aref left column j) (aref left pivot-row j))
          (rotatef (aref right column j) (aref right pivot-row j)))
        (let ((pivot (aref left column column)))
          (dotimes (j size)
            (setf (aref left column j) (/ (aref left column j) pivot)
                  (aref right column j) (/ (aref right column j) pivot))))
        (dotimes (row size)
          (let ((factor (aref left row column)))
            (unless (or (= row column) (zerop factor))
              (dotimes (j size)
                (decf (aref left row j) (* factor (aref left column j)))
                (decf (aref right row j) (* factor (aref right column j)))))))))))

(defun %signed-rows (matrix)
  "S times MATRIX for the signs S of the product of the bits in each set, as an array with a row for the number of the set."
  (let* ((size (array-dimension matrix 0))
         (rows (make-array (list size (array-dimension matrix 1)))))
    (dotimes (column (array-dimension matrix 1) rows)
      (let ((sums (%sign-sums (coerce (loop for row below size collect (aref matrix row column)) 'simple-vector) #'+ #'-)))
        (dotimes (set size)
          (setf (aref rows set column) (svref sums set)))))))

(defun %readout-part-of (qubits table lossy-p contexts)
  "The READOUT-PART of QUBITS for TABLE, the counts of what was found, a row each and a last one for lost runs, for each of what was prepared. CONTEXTS are for the error."
  (let* ((size (array-dimension table 1))
         (runs (loop for column below size
                     collect (loop for row to size sum (aref table row column))))
         (matrix (progn
                   (when (member 0 runs)
                     (%refuse contexts "qubits ~{~D~^ and ~} were never prepared as ~S, along z and read at once" qubits (%number-bits (position 0 runs) (length qubits))))
                   (%tabulated (if lossy-p (1+ size) size) size
                               (lambda (row column) (/ (aref table row column) (nth column runs))))))
         (inverse (or (%inverse-matrix (%tabulated size size (lambda (i j) (aref matrix i j))))
                      (%refuse contexts "what is found of qubits ~{~D~^ and ~} doesn't tell what was prepared" qubits)))
         (rows (%signed-rows inverse)))
    (make-instance 'readout-part
                   :qubits qubits :matrix matrix :inverse inverse
                   :extremes (coerce (loop for set below size
                                           collect (cons (loop for j below size minimize (aref rows set j))
                                                         (loop for j below size maximize (aref rows set j))))
                                     'simple-vector)
                   :least (reduce #'min runs))))

(defconstant +most-read-together+ 5
  "The most qubits in a group of a READOUT-MODEL.")

(defun %read-along-z (contexts)
  "Those of CONTEXTS that have the axis z for all qubits, and half the number of these. Signal an error when there is none."
  (let* ((contexts (etypecase contexts
                     (state-samples (%samples-contexts contexts))
                     (list contexts)))
         (width (and contexts (length (%context-axes (first contexts)))))
         (chosen (remove-if-not (lambda (context) (every (lambda (axis) (eq :z axis)) (%context-axes context))) contexts)))
    (unless (and width (evenp width)
                 (every (lambda (context) (= width (length (%context-axes context)))) contexts))
      (%refuse contexts "the contexts are of 2 N qubits for N that are read: those that were prepared, and those that were measured"))
    (unless chosen
      (%refuse contexts "no context has the axis z for all that was prepared and measured"))
    (values chosen (/ width 2))))

(defun %readings-table (contexts bits width)
  "The counts of CONTEXTS, each of 2 WIDTH qubits, for the group with the list BITS of the bits of its qubits: a row for each number that was found, and a last one for lost runs, and a column
for each that was prepared."
  (let* ((size (ash 1 (length bits)))
         (table (make-array (list (1+ size) size) :initial-element 0)))
    (dolist (context contexts table)
      (loop for (found . count) in (%context-counts context)
            for number = (%bits-number found)
            do (incf (aref table (%gathered number bits) (%gathered (ash number (- width)) bits)) count))
      (when (typep context 'process-context)
        (loop for (prepared . number) in (%context-lost context)
              do (incf (aref table size (%gathered (%bits-number prepared) bits)) number))))))

(defun %qubit-bits (qubits width)
  "The list of the bits that each of QUBITS has in a number for WIDTH of them."
  (loop for qubit in qubits collect (ash 1 (- width qubit 1))))

(defmethod sampled-readout ((contexts state-samples) &rest options)
  "Take its contexts."
  (apply #'sampled-readout (%samples-contexts contexts) options))

(defmethod sampled-readout ((contexts list) &rest options &key groups)
  "Count what was found for what was prepared, in each group."
  (%check-options options :groups)
  (unless (and (%proper-list-p contexts) (every (lambda (context) (typep context 'sample-context)) contexts))
    (%refuse contexts "the contexts are a list of one context at least"))
  (multiple-value-bind (contexts width) (%read-along-z contexts)
    (let* ((lossy-p (loop for context in contexts
                            thereis (and (typep context 'process-context) (%context-lost context) t)))
           (groups (or groups
                       (if lossy-p
                           (list (loop for qubit below width collect qubit))
                           (loop for qubit below width collect (list qubit))))))
      (%check-groups groups width)
      (when (and lossy-p (rest groups))
        (%refuse groups "runs were lost, and nobody knows which qubit lost them, so all qubits are one group"))
      (when (> (reduce #'max groups :key #'length) +most-read-together+)
        (%refuse groups "~D qubits are the most that a group has" +most-read-together+))
      (make-instance 'readout-model
                     :qubits width :lossy-p lossy-p
                     :parts (loop for group in groups
                                  collect (%readout-part-of (copy-list group) (%readings-table contexts (%qubit-bits group width) width)
                                                            lossy-p contexts))))))

(defmethod readout-model-parts ((readout readout-model))
  "Copies."
  (loop for part in (%readout-parts readout)
        for matrix = (%part-matrix part)
        collect (cons (copy-list (%part-qubits part))
                      (%tabulated (array-dimension matrix 0) (array-dimension matrix 1) (lambda (i j) (aref matrix i j))))))

(defun %chosen-readout (readout qubits)
  "READOUT for the list QUBITS alone, in its order, or NIL when READOUT is NIL. Signal an error when a group is only in part among them."
  (when readout
    (make-instance 'readout-model
                   :qubits (length qubits) :lossy-p (%readout-lossy-p readout)
                   :parts (loop for part in (%readout-parts readout)
                                for places = (loop for qubit in (%part-qubits part) collect (position qubit qubits))
                                when (some #'identity places)
                                  do (unless (every #'identity places)
                                       (%refuse readout "qubits ~{~D~^ and ~} are read together, so a group of the state has all of them or none" (%part-qubits part)))
                                  and collect (make-instance 'readout-part
                                                             :qubits places :matrix (%part-matrix part) :inverse (%part-inverse part)
                                                             :extremes (%part-extremes part) :least (%part-least part))))))

;;; Correcting

(defun %check-readout (readout qubits)
  "Signal an error unless READOUT is NIL or a READOUT-MODEL of QUBITS qubits."
  (when readout
    (unless (typep readout 'readout-model)
      (%refuse readout "a readout model is what SAMPLED-READOUT returns"))
    (unless (= qubits (%readout-qubits readout))
      (%refuse readout "it reads ~D qubit~:P, and ~D ~:*~[are~;is~:;are~] measured" (%readout-qubits readout) qubits))))

(defun %lost-count-p (context readout)
  "True when the lost runs of CONTEXT are part of what it shows, since it is that of a process that counts them or the detectors of READOUT, unless it is NIL, lose runs. Signal an error when they
are needed and weren't counted."
  (let ((lossy-p (and readout (%readout-lossy-p readout))))
    (when (and lossy-p (null (%number-lost context)))
      (%refuse context "the detectors lose runs, and how many were lost here isn't said"))
    (or lossy-p (typep context 'process-context))))

(defun %correct (vector readout &optional values-p)
  "Change VECTOR, with a number for each list of bits, those of READOUT being the last ones. Shares of what was found become those of what was there. When VALUES-P is true the numbers are values in place of shares:
those of what was there become the ones to give to what is found, so that the mean stays the same."
  (let ((width (%readout-qubits readout)))
    (dolist (part (%readout-parts readout) vector)
      (let* ((inverse (%part-inverse part))
             (size (array-dimension inverse 0))
             (bits (%qubit-bits (%part-qubits part) width))
             (mask (reduce #'+ bits))
             (places (loop for number below size collect (%scattered number bits))))
        (dotimes (base (length vector))
          (unless (logtest mask base)
            (let ((found (loop for place in places collect (svref vector (+ base place)))))
              (unless (every #'zerop found)
                (loop for place in places
                      for row from 0
                      do (setf (svref vector (+ base place))
                               (loop for number in found
                                     for column from 0
                                     sum (* (if values-p (aref inverse column row) (aref inverse row column)) number))))))))))))

(defun %set-extremes (readout set)
  "The smallest and the largest number that one run adds to the mean of the product of the bits of SET, for READOUT."
  (let ((width (%readout-qubits readout))
        (least 1)
        (most 1))
    (dolist (part (%readout-parts readout))
      (destructuring-bind (low . high) (svref (%part-extremes part) (%gathered set (%qubit-bits (%part-qubits part) width)))
        (let ((ends (list (* least low) (* least high) (* most low) (* most high))))
          (setf least (reduce #'min ends)
                most (reduce #'max ends)))))
    (values least most)))

(defun %mean-ranges (readout results lost-p)
  "For each set of the qubits that are measured, which have RESULTS lists of bits, the difference of the largest and the smallest number that one run adds to the mean of their product, by the
READOUT-MODEL READOUT or as they are. A lost run adds 0 when LOST-P is true."
  (let ((ranges (make-array results)))
    (dotimes (set results ranges)
      (multiple-value-bind (least most)
          (cond (readout (%set-extremes readout set))
                ((zerop set) (values 1 1))
                (t (values -1 1)))
        (setf (svref ranges set)
              (if lost-p (- (max most 0) (min least 0)) (- most least)))))))

(defun %readout-slacks (readout chance)
  "For each part of READOUT a rational that no event in a column of its matrix is off by more than, but for the CHANCE for all of them. That is Hoeffding's inequality for each event but the sure and the
impossible one."
  (let ((events (loop for part in (%readout-parts readout)
                      sum (* (array-dimension (%part-matrix part) 1)
                             (- (ash 1 (array-dimension (%part-matrix part) 0)) 2)))))
    (loop with logarithm = (%logarithm-above (/ events chance))
          for part in (%readout-parts readout)
          collect (%root-above (/ logarithm (* 2 (%part-least part)))))))

(defun %set-bias (readout set slacks)
  "A rational that the mean of the product of the bits of SET is not off by more than, because READOUT was found from a finite number of runs, for its %READOUT-SLACKS. It is for any state."
  (let ((width (%readout-qubits readout))
        (product 1))
    (loop for part in (%readout-parts readout)
          for slack in slacks
          do (destructuring-bind (low . high) (svref (%part-extremes part) (%gathered set (%qubit-bits (%part-qubits part) width)))
               (when (%readout-lossy-p readout)
                 (setf low (min 0 low)
                       high (max 0 high)))
               (setf product (* product (1+ (* slack (- high low)))))))
    (1- product)))

(defun %readout-biases (readout chance)
  "The vector of the %SET-BIAS for each set of the qubits of READOUT, all but for the CHANCE together."
  (let ((slacks (%readout-slacks readout chance)))
    (coerce (loop for set below (ash 1 (%readout-qubits readout)) collect (%set-bias readout set slacks)) 'simple-vector)))

(defun %bias-length (biases known-p &optional (factors (make-list (1- (integer-length (length biases))) :initial-element '(1 1 1))))
  "A rational that the root of the sum of the squared errors of all means is not above, for the vector BIASES. The set of N qubits has 3^N products of Pauli matrices. The mean of the empty one is known when KNOWN-P is true.
FACTORS has for each qubit a list of three numbers, as %GRID-BIAS-FACTORS returns them: how much the mean of X, Y and Z takes over of the errors along its axes."
  (let ((squares (loop for three in (reverse factors) collect (loop for factor in three sum (* factor factor)))))
    (%root-above (loop for bias across biases
                       for set from 0
                       unless (and known-p (zerop set))
                         sum (* bias bias (loop with product = 1
                                                for square in squares
                                                for place from 0
                                                when (logbitp place set) do (setf product (* product square))
                                                finally (return product)))))))

;;; The mean of a product, and shares

(defun %read-counts (counts readout)
  "The list of conses (BITS . COUNT) of COUNTS, a list of them or a context, for READOUT, and how many runs there were. Lost ones are among these when the detectors lose runs."
  (%check-readout readout (if (typep readout 'readout-model) (%readout-qubits readout) 0))
  (if (typep counts 'sample-context)
      (progn
        (when (typep counts 'process-context)
          (%refuse counts "it is of a process, and this is for the bits of a state"))
        (%check-readout readout (length (%context-axes counts)))
        (values (%context-counts counts)
                (+ (context-size counts) (if (%lost-count-p counts readout) (%context-lost counts) 0))))
      (progn
        (when (%readout-lossy-p readout)
          (%refuse counts "the detectors lose runs, and a list of counts doesn't say how many were lost: give a context"))
        (%merged-counts counts (%readout-qubits readout)))))

(defmethod corrected-mean (counts (readout readout-model) qubits &rest options &key (chance 1/1000))
  "Add up what each run says about the product. Each of two errors has half of the CHANCE."
  (%check-options options :chance)
  (%check-chance chance)
  (unless (and (%proper-list-p qubits) qubits)
    (%refuse qubits "the qubits of a product are a list of one at least"))
  (let ((width (%readout-qubits readout)))
    (%check-qubits qubits qubits width)
    (multiple-value-bind (counts size) (%read-counts counts readout)
      (let* ((set (reduce #'+ (%qubit-bits qubits width)))
             (rows (loop for part in (%readout-parts readout)
                         for bits = (%qubit-bits (%part-qubits part) width)
                         collect (cons bits
                                       (let ((signed (%signed-rows (%part-inverse part)))
                                             (own (%gathered set bits)))
                                         (coerce (loop for j below (array-dimension signed 1) collect (aref signed own j)) 'simple-vector)))))
             (sum (loop for (bits . count) in counts
                        for number = (%bits-number bits)
                        sum (* count (loop with product = 1
                                           for (bits . row) in rows
                                           do (setf product (* product (svref row (%gathered number bits))))
                                           finally (return product))))))
        (multiple-value-bind (least most) (%set-extremes readout set)
          (when (%readout-lossy-p readout)
            (setf least (min least 0)
                  most (max most 0)))
          (values (/ sum size)
                  (%in-millionths (+ (* (- most least) (%root-above (/ (%logarithm-above (/ 4 chance)) (* 2 size))))
                                     (%set-bias readout set (%readout-slacks readout (/ chance 2)))))))))))

(defmethod corrected-shares (counts (readout readout-model))
  "The inverse of each group's matrix, in turn."
  (let ((width (%readout-qubits readout)))
    (when (> width +most-qubits+)
      (%refuse readout "this makes a list of all bits, of ~D qubits at most" +most-qubits+))
    (multiple-value-bind (counts size) (%read-counts counts readout)
      (let ((shares (make-array (ash 1 width) :initial-element 0)))
        (loop for (bits . count) in counts
              do (setf (svref shares (%bits-number bits)) (/ count size)))
        (%correct shares readout)
        (loop for share across shares
              for number from 0
              collect (cons (%number-bits number width) share))))))

;;; Are the groups apart?

(defmethod readout-model-excess ((readout readout-model) (contexts state-samples) &rest options)
  "Take its contexts."
  (apply #'readout-model-excess readout (%samples-contexts contexts) options))

(defmethod readout-model-excess ((readout readout-model) (contexts list) &rest options &key (chance 1/1000))
  "Compare the mean of each product of bits of two groups, for all that was prepared, with the product of the means that READOUT says. What was found has half of the CHANCE, and READOUT the other half."
  (%check-options options :chance)
  (%check-chance chance)
  (multiple-value-bind (contexts width) (%read-along-z contexts)
    (%check-readout readout width)
    (let* ((parts (loop for part in (%readout-parts readout)
                        for slack in (%readout-slacks readout (/ chance 2))
                        ;; The mean of a sign is off by twice what an event is.
                        collect (list part (%signed-rows (%part-matrix part)) (* 2 slack))))
           (pairs (loop for (first . rest) on parts
                        append (loop for second in rest collect (list first second))))
           (tests (loop for ((first) (second)) in pairs
                        for sizes = (list (ash 1 (length (%part-qubits first))) (ash 1 (length (%part-qubits second))))
                        sum (* (reduce #'* sizes) (reduce #'* (mapcar #'1- sizes)))))
           (logarithm (if pairs (%logarithm-above (/ (* 4 tests) chance)) 0))
           (excess 0)
           (worst '()))
      (loop for ((first first-rows first-off) (second second-rows second-off)) in pairs
            for bits = (%qubit-bits (append (%part-qubits first) (%part-qubits second)) width)
            for table = (%readings-table contexts bits width)
            for size = (array-dimension table 1)
            for inner = (array-dimension second-rows 1)
            ;; The means of two groups are off by these, and their product by this.
            for off = (+ first-off second-off (* first-off second-off))
            for signed = (%signed-rows (%tabulated size size (lambda (i j) (aref table i j))))
            do (dotimes (prepared size)
                 (let ((runs (aref signed 0 prepared)))
                   (when (zerop runs)
                     (%refuse contexts "qubits ~{~D~^ and ~} were never prepared as ~S, along z and read at once"
                              (append (%part-qubits first) (%part-qubits second)) (%number-bits prepared (length bits))))
                   (multiple-value-bind (first-prepared second-prepared) (floor prepared inner)
                     (dotimes (set size)
                       (multiple-value-bind (first-set second-set) (floor set inner)
                         (unless (or (zerop first-set) (zerop second-set))
                           (let ((ratio (/ (abs (- (/ (aref signed set prepared) runs)
                                                   (* (aref first-rows first-set first-prepared) (aref second-rows second-set second-prepared))))
                                           (+ off (%root-above (/ (* 2 logarithm) runs))))))
                             (when (> ratio excess)
                               (setf excess ratio
                                     worst (append (loop for qubit in (%part-qubits first)
                                                         for place downfrom (1- (length (%part-qubits first)))
                                                         when (logbitp place first-set) collect qubit)
                                                   (loop for qubit in (%part-qubits second)
                                                         for place downfrom (1- (length (%part-qubits second)))
                                                         when (logbitp place second-set) collect qubit))))))))))))
      (values (%in-millionths excess) worst))))
