;;;; src/samples/contexts.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Groups of samples. A context is what was measured, one axis for each qubit, and what came out, with
;;;; the counts that SAMPLE-QUBITS, SAMPLE-RUNS and the back ends return. The contexts of one state
;;;; determine a set of states, those that agree with them, and every context more makes it smaller.
;;;;
;;;; A setting shows the products of Pauli matrices that have the matrix of its axis, or 1, on each
;;;; qubit. A product is a pair of numbers with one bit for each qubit, that of qubit 0 the highest: X
;;;; with a 1 for the matrices X and Y, and Z with a 1 for Z and Y.
;;;;
;;;; A run that was started and found nothing is lost. For a state the runs that were found are enough, as long as all results are lost alike. A process can lose some states more
;;;; often than others, and what it does to them is then seen only with the lost runs counted. So these are one more result, which adds 0 to every mean.

(in-package #:blackfire/samples)

(defgeneric context-axes (context)
  (:documentation "A fresh list of the axis that each qubit of CONTEXT was measured along, qubit 0 first: :X, :Y or :Z, or a list of three rationals for any other."))

(defgeneric context-counts (context)
  (:documentation "The counts of CONTEXT as a fresh list of conses (BITS . COUNT), with a bit for each qubit,
in increasing order of the bits."))

(defgeneric context-size (context)
  (:documentation "The number of samples in CONTEXT. Lost runs are none."))

(defgeneric context-lost (context)
  (:documentation "The runs that CONTEXT lost, in the form that it was made with: for a SAMPLE-CONTEXT a number, or NIL when nobody counted them, and for a PROCESS-CONTEXT a fresh list of conses
(BITS . NUMBER) with the bits that were prepared, in increasing order, without those that lost none."))

(defgeneric add-context (samples context)
  (:documentation "The STATE-SAMPLES with those of SAMPLES and those of CONTEXT. SAMPLES stays as it is.
Counts along the same axes are added up. Signals an OPERATION-ERROR when CONTEXT is about another number of
qubits."))

(defgeneric unseen-axes (samples &key limit)
  (:documentation "The settings of x, y and z that SAMPLES has no context for, as a list of at most LIMIT
lists of axes, and as the second value how many there are. As long as there is one, two states can agree
with all probabilities along the settings that were seen. For a qubit that was measured along any other axis the settings are of all axes that it was measured along, and of as many of x, y and z as they need to
tell every state."))

(defgeneric agrees-p (state samples chance)
  (:documentation "True when STATE, that of a quantum register or hyperlattice, is one that SAMPLES leave
possible: when the squares of the differences between the means of the products of Pauli matrices, or of the same along other axes, that
SAMPLES show, and those in STATE, add up to less than a bound. The bound is such that the state that the
samples come from agrees with them, but for the CHANCE, a rational between 0 and 1. So a state that doesn't
agree is refuted, and one that does is not proved. The samples need not have all settings. The second value
is the sum of the squares, and the third the bound."))

;;; Contexts

(defclass sample-context ()
  ((axes :initarg :axes :reader %context-axes
         :documentation "The list of the axis that each qubit was measured along, as %AS-AXIS returns it.")
   (counts :initarg :counts :reader %context-counts
           :documentation "Conses (BITS . COUNT), each of the bits once, in increasing order.")
   (size :initarg :size :reader context-size
         :documentation "The sum of the counts.")
   (lost :initarg :lost :initform nil :reader %context-lost
         :documentation "The number of runs that found nothing, or NIL when they weren't counted. For a PROCESS-CONTEXT it is a list of conses of bits and a number."))
  (:documentation "What measurements along one axis for each qubit found. Make instances with
MAKE-SAMPLE-CONTEXT."))

(defclass process-context (sample-context)
  ()
  (:documentation "What a process did to known states, with the runs that it lost. The first half of the axes and bits say what was prepared, and the others what was found, as for
SAMPLED-QUANTUM-PROCESS. Make instances with MAKE-PROCESS-CONTEXT."))

(defun %number-lost (context)
  "How many runs CONTEXT lost in all, or NIL when they weren't counted."
  (let ((lost (%context-lost context)))
    (if (or lost (typep context 'process-context))
        (if (listp lost) (reduce #'+ lost :key #'cdr) lost)
        nil)))

(defmethod print-object ((context sample-context) stream)
  "Print the number of samples, the axes, and the number of lost runs if there are any."
  (print-unreadable-object (context stream :type t)
    (format stream "of ~D along ~{~(~A~)~^ ~}~@[, and ~D lost~]" (context-size context) (%context-axes context)
            (let ((lost (%number-lost context))) (if (eql 0 lost) nil lost)))))

(defun %as-axis (axis axes)
  "AXIS as a fresh one: :X, :Y or :Z, also for the list of their three numbers, or a list of three rationals whose squares add up to 1. Signal an error about AXES when it is none."
  (cond ((member axis '(:x :y :z)) axis)
        ((not (consp axis))
         (%refuse axes "~S is none of the axes :X, :Y and :Z, and no list of three numbers" axis))
        ((not (and (%proper-list-p axis) (= 3 (length axis)) (every #'rationalp axis) (= 1 (loop for x in axis sum (* x x)))))
         (%refuse axes "~S is no axis: that is three rationals whose squares add up to 1, such as (3/5 0 4/5)" axis))
        ((equal axis '(1 0 0)) :x)
        ((equal axis '(0 1 0)) :y)
        ((equal axis '(0 0 1)) :z)
        (t (copy-list axis))))

(defun %as-axes (axes)
  "AXES as a fresh list of what %AS-AXIS returns. Signal an error unless it is a list with one axis for each qubit."
  (unless (and (%proper-list-p axes) axes)
    (%refuse axes "the axes are a list with one for each qubit"))
  (loop for axis in axes collect (%as-axis axis axes)))

(defun %axis-numbers (axis)
  "The three numbers of AXIS."
  (case axis
    (:x '(1 0 0))
    (:y '(0 1 0))
    (:z '(0 0 1))
    (t axis)))

(defun %axis-gate (numbers)
  "The gate that takes the axis of the list NUMBERS to z, and z to it: Z + V over its length, for V the sum of X, Y and Z times NUMBERS. For -z, where that is 0, it is X."
  (destructuring-bind (x y z) numbers
    (if (= -1 z)
        :x
        (make-gate (make-array '(2 2) :initial-contents (list (list (1+ z) (complex x (- y)))
                                                              (list (complex x y) (- (1+ z)))))))))

(defun %bits-number (bits)
  "The number with the binary digits of the sequence BITS."
  (reduce (lambda (number bit) (+ number number bit)) bits :initial-value 0))

(defun %number-bits (number count)
  "The bit vector of the COUNT binary digits of NUMBER."
  (let ((bits (make-array count :element-type 'bit)))
    (dotimes (k count bits)
      (setf (sbit bits k) (ldb (byte 1 (- count k 1)) number)))))

(defun %merged-counts (counts width &optional none-p)
  "The list COUNTS of conses (BITS . COUNT) with the bits in increasing order, each once, for WIDTH
qubits, and the sum of the counts. Signal an error when it is no such list, or when nothing was counted, unless NONE-P is true."
  (unless (%proper-list-p counts)
    (%refuse counts "counts are a list of conses of bits and a number"))
  (let ((sums (make-hash-table))
        (size 0))
    (dolist (pair counts)
      (unless (and (consp pair)
                   (typep (car pair) 'bit-vector)
                   (= width (length (car pair)))
                   (typep (cdr pair) '(integer 0)))
        (%refuse pair "a count is a cons of a bit vector of the length ~D and an integer from 0" width))
      (unless (zerop (cdr pair))
        (incf (gethash (%bits-number (car pair)) sums 0) (cdr pair))
        (incf size (cdr pair))))
    (when (and (zerop size) (not none-p))
      (%refuse counts "a context has a sample at least"))
    (values (loop for number in (sort (loop for number being the hash-keys of sums collect number) #'<)
                  collect (cons (%number-bits number width) (gethash number sums)))
            size)))

(defun make-sample-context (axes counts &key lost)
  "A context: what was found when each qubit was measured along the one of the list AXES that has its number. An axis is :X, :Y or :Z, or a list of three rationals whose squares add up to 1, such as
(3/5 0 4/5): the parts of it along x, y and z. COUNTS is a list of conses (BITS . COUNT) as SAMPLE-QUBITS and SAMPLE-RUNS return it
for all qubits in increasing order, after the gates of AXES-QUANTUM-CIRCUIT. LOST is the number of runs that were started and found nothing, or NIL when nobody counted them. Only a
READOUT-MODEL that loses runs looks at it. Signals an OPERATION-ERROR
when they don't fit each other, or when there is no sample."
  (unless (typep lost '(or null (integer 0)))
    (%refuse lost "the lost runs are an integer from 0, or NIL when they weren't counted"))
  (let ((axes (%as-axes axes)))
    (multiple-value-bind (merged size) (%merged-counts counts (length axes))
      (make-instance 'sample-context :axes axes :counts merged :size size :lost lost))))

(defun make-process-context (before after counts &key (lost nil lost-p))
  "A context of a process that can lose runs: what was found along the axes of the list AFTER, one for each qubit, when the qubits had been prepared along those of BEFORE, by
PREPARED-QUANTUM-CIRCUIT. COUNTS is a list of conses (BITS . COUNT), with the bits that were prepared first and then those that were found. LOST is a list of conses (BITS . NUMBER), with the bits
that were prepared and how many of their runs found nothing. It is () when none did. It has to be given, since without it nobody can say how often a state gets through. Signals an OPERATION-ERROR when
it is not, or when these don't fit each other."
  (setf before (%as-axes before)
        after (%as-axes after))
  (unless (= (length before) (length after))
    (%refuse after "as many qubits are measured as are prepared, which are ~D" (length before)))
  (unless lost-p
    (%refuse before "the lost runs have to be counted: LOST is how many each prepared state had, and () when there were none"))
  (multiple-value-bind (merged size) (%merged-counts counts (* 2 (length before)) t)
    (let ((lost (%merged-counts lost (length before) t)))
      (when (and (zerop size) (null lost))
        (%refuse counts "a context has a run at least"))
      (make-instance 'process-context :axes (append before after) :counts merged :size size :lost lost))))

(defmethod context-axes ((context sample-context))
  "A copy."
  (copy-tree (%context-axes context)))

(defmethod context-counts ((context sample-context))
  "A copy, bits included."
  (loop for (bits . count) in (%context-counts context) collect (cons (copy-seq bits) count)))

(defmethod context-lost ((context sample-context))
  "The number."
  (%context-lost context))

(defmethod context-lost ((context process-context))
  "A copy, bits included."
  (loop for (bits . number) in (%context-lost context) collect (cons (copy-seq bits) number)))

(defun axes-quantum-circuit (axes)
  "The quantum circuit that takes the list AXES, one for each qubit as MAKE-SAMPLE-CONTEXT has them, to z. What a
measurement along z finds after it is what one along AXES finds before it. Every gate in it is exact: an axis of three rationals gets one from MAKE-GATE."
  (loop for axis in (%as-axes axes)
        for qubit from 0
        append (case axis
                 (:x (list (list :h qubit)))
                 (:y (list (list :sdg qubit) (list :h qubit)))
                 (:z '())
                 (t (list (list (%axis-gate axis) qubit))))))

(defun %numbered-axes (number choices)
  "The setting with the NUMBER, from 0, of those that take one axis of each of CHOICES, a list of a list for each qubit. The places in these are the digits of NUMBER, that of qubit 0 first."
  (let ((axes '()))
    (loop for choice in (reverse choices)
          do (multiple-value-bind (rest digit) (floor number (length choice))
               (push (nth digit choice) axes)
               (setf number rest)))
    axes))

(defun all-axes (qubits &optional (axes '(:x :y :z)))
  "The list of all settings that measure each of QUBITS qubits along one of the list AXES: 3^QUBITS for x, y and z, which are the default."
  (%check-count qubits)
  (let ((axes (%as-axes axes)))
    (loop for number below (expt (length axes) qubits)
          collect (%numbered-axes number (make-list qubits :initial-element axes)))))

;;; The contexts of one state

(defclass state-samples ()
  ((qubits :initarg :qubits :reader %samples-qubits
           :documentation "The number of qubits.")
   (contexts :initarg :contexts :reader %samples-contexts
             :documentation "The list of the contexts, each of them along other axes."))
  (:documentation "Contexts of one state, and so the set of the states that agree with all of them. Make
instances with MAKE-STATE-SAMPLES and ADD-CONTEXT."))

(defmethod print-object ((samples state-samples) stream)
  "Print the numbers of samples, settings and qubits."
  (print-unreadable-object (samples stream :type t)
    (format stream "of ~D qubit~:P, ~D along ~D setting~:P"
            (%samples-qubits samples)
            (reduce #'+ (%samples-contexts samples) :key #'context-size)
            (length (%samples-contexts samples)))))

(defgeneric %joined-context (first contexts)
  (:documentation "The context with all runs of CONTEXTS, a list of two at least, all along the axes of FIRST, which is one of them."))

(defmethod %joined-context ((first sample-context) contexts)
  "The lost runs are counted when all have counted theirs."
  (let ((lost (mapcar #'%context-lost contexts)))
    (make-sample-context (%context-axes first) (mapcan (lambda (context) (copy-list (%context-counts context))) contexts)
                         :lost (if (member nil lost) nil (reduce #'+ lost)))))

(defmethod %joined-context ((first process-context) contexts)
  "Those that each prepared state lost are added up."
  (let* ((axes (%context-axes first))
         (half (/ (length axes) 2)))
    (make-process-context (subseq axes 0 half) (subseq axes half)
                          (loop for context in contexts append (%context-counts context))
                          :lost (loop for context in contexts append (%context-lost context)))))

(defun %joined-contexts (contexts)
  "The list CONTEXTS with those along the same axes put together, in the order of the first of each."
  (let ((groups (make-hash-table :test 'equal))
        (order '()))
    (dolist (context contexts)
      (let ((axes (%context-axes context)))
        (unless (gethash axes groups)
          (push axes order))
        (push context (gethash axes groups))))
    (loop for axes in (reverse order)
          for group = (gethash axes groups)
          collect (if (rest group)
                      (%joined-context (first group) group)
                      (first group)))))

(defun %process-samples-p (samples)
  "True when SAMPLES are those of a process with its lost runs counted."
  (typep (first (%samples-contexts samples)) 'process-context))

(defun %check-no-process (samples)
  "Signal an error when SAMPLES are those of a process with its lost runs counted, for a function about states."
  (when (%process-samples-p samples)
    (%refuse samples "they are of a process, with the runs that it lost, and this is for samples of a state")))

(defun make-state-samples (contexts)
  "The samples in the list CONTEXTS, at least one, all of the same state. Signals an OPERATION-ERROR when
they are about different numbers of qubits, or when some are PROCESS-CONTEXTs and others not."
  (unless (and (%proper-list-p contexts)
               contexts
               (every (lambda (context) (typep context 'sample-context)) contexts))
    (%refuse contexts "samples of a state are a list of one context at least"))
  (let ((qubits (length (%context-axes (first contexts)))))
    (dolist (context contexts)
      (unless (= qubits (length (%context-axes context)))
        (%refuse context "it has ~D qubit~:P, where the first context has ~D"
                 (length (%context-axes context)) qubits))
      (unless (eq (typep context 'process-context) (typep (first contexts) 'process-context))
        (%refuse context "the lost runs of a process are counted in all contexts or in none")))
    (make-instance 'state-samples :qubits qubits :contexts (%joined-contexts contexts))))

(defmethod add-context ((samples state-samples) (context sample-context))
  "Make new ones."
  (make-state-samples (append (%samples-contexts samples) (list context))))

(defun %axes-by-qubit (samples)
  "The list of the axes that each qubit of SAMPLES was measured along, in the order in which they come."
  (loop for qubit below (%samples-qubits samples)
        collect (let ((axes '()))
                  (dolist (context (%samples-contexts samples) (reverse axes))
                    (pushnew (elt (%context-axes context) qubit) axes :test #'equal)))))

(defun %axes-to-see (samples)
  "For each qubit of SAMPLES the list of the axes that it has to be measured along, in all combinations with those of the others: x, y and z, or when it has any other axis those that it has, and as many of x,
y and z as it takes that no axis is at right angles to all."
  (loop for axes in (%axes-by-qubit samples)
        collect (if (every #'keywordp axes)
                    '(:x :y :z)
                    (loop for axis in '(:x :y :z)
                          for rank = (%rank (mapcar #'%axis-numbers axes))
                          while (< rank 3)
                          do (let ((more (append axes (list axis))))
                               (when (> (%rank (mapcar #'%axis-numbers more)) rank)
                                 (setf axes more)))
                          finally (return axes)))))

(defmethod unseen-axes ((samples state-samples) &key (limit 1000))
  "Go through the settings in the order of ALL-AXES until there are enough."
  (unless (typep limit '(integer 0))
    (%refuse limit "a limit is an integer from 0"))
  (let* ((choices (%axes-to-see samples))
         (seen (make-hash-table :test 'equal))
         (missing (- (reduce #'* choices :key #'length) (length (%samples-contexts samples)))))
    (dolist (context (%samples-contexts samples))
      (setf (gethash (%context-axes context) seen) t))
    (values (loop with wanted = (min limit missing)
                  for number from 0
                  while (plusp wanted)
                  for axes = (%numbered-axes number choices)
                  unless (gethash axes seen)
                    do (decf wanted)
                    and collect (copy-tree axes))
            missing)))

;;; Means of products of Pauli matrices

(defun %axes-masks (axes)
  "The numbers X and Z of the product of the Pauli matrices of AXES on all qubits."
  (values (%bits-number (loop for axis in axes collect (if (eq :z axis) 0 1)))
          (%bits-number (loop for axis in axes collect (if (eq :x axis) 0 1)))))

(defun %sign-sums (vector plus minus)
  "Change VECTOR, whose length is a power of 2, to the sums of its elements with the sign (-1)^(K . M) for
the element K, at each M, where K . M counts the common ones. PLUS and MINUS add and subtract."
  (loop with length = (length vector)
        for step = 1 then (* 2 step)
        while (< step length)
        do (loop for i below length
                 when (zerop (logand i step))
                   do (let ((first (svref vector i))
                            (second (svref vector (+ i step))))
                        (setf (svref vector i) (funcall plus first second)
                              (svref vector (+ i step)) (funcall minus first second)))))
  vector)

(defun %context-runs (context prepared lost-p)
  "The vector of how many runs of CONTEXT each of the states had that the first PREPARED bits tell. The lost ones are among them when LOST-P is true."
  (let* ((width (length (%context-axes context)))
         (sizes (make-array (expt 2 prepared) :initial-element 0)))
    (loop for (bits . count) in (%context-counts context)
          do (incf (svref sizes (ash (%bits-number bits) (- prepared width))) count))
    (when lost-p
      (let ((lost (%context-lost context)))
        (if (listp lost)
            (loop for (bits . number) in lost do (incf (svref sizes (%bits-number bits)) number))
            (incf (svref sizes 0) lost))))
    sizes))

(defun %check-runs (sizes context prepared)
  "Signal an error about CONTEXT when one of SIZES, as %CONTEXT-RUNS returns them for PREPARED bits, is 0."
  (when (find 0 sizes)
    (%refuse context "it has no run from the state prepared as ~S" (%number-bits (position 0 sizes) prepared))))

(defun %context-means (context &optional (prepared 0) readout)
  "The vector of the mean of the product of the bits in M, as signs, for each number M, and that of a bound on the variance of each. The first PREPARED bits say
which of so many states was prepared, and each of these counts the same, however many runs it had. The others are corrected by the READOUT-MODEL READOUT unless it is NIL. Signals an
OPERATION-ERROR when a state had no run."
  (let* ((width (length (%context-axes context)))
         (sums (make-array (expt 2 width) :initial-element 0))
         (states (expt 2 prepared))
         (results (ash 1 (- width prepared)))
         (lost-p (%lost-count-p context readout))
         (sizes (let ((sizes (%context-runs context prepared lost-p)))
                  (%check-runs sizes context prepared)
                  sizes))
         (share (/ (loop for size across sizes sum (/ size)) (* states states)))
         (ranges (%mean-ranges readout results lost-p)))
    (loop for (bits . count) in (%context-counts context)
          do (let ((number (%bits-number bits)))
               (setf (svref sums number) (/ count (* states (svref sizes (ash number (- prepared width))))))))
    (when readout
      (%correct sums readout))
    (values (%sign-sums sums #'+ #'-)
            ;; The variance of a number is at most the square of half its range.
            (let ((variances (make-array (length sums))))
              (dotimes (mask (length sums) variances)
                (setf (svref variances mask) (* share (/ (expt (svref ranges (logand mask (1- results))) 2) 4))))))))

(defclass seen-means ()
  ((dimension :initarg :dimension :reader %means-dimension
              :documentation "The dimension of the space.")
   (rows :initarg :rows :reader %means-rows
         :documentation "The vector with NIL or a row for each number X, a vector of the mean of the product
of X and Z for each number Z, or NIL where no setting shows it.")
   (spread :initarg :spread :reader %means-spread
           :documentation "The sum over the products of a bound on the variance of the mean. It is 0 for a mean that is known."))
  (:documentation "The means of the products of Pauli matrices that samples show. When several settings
show one, its mean is the mean of theirs, each with the same weight."))

(defun %seen-means (samples &optional (prepared 0) readout)
  "The SEEN-MEANS of SAMPLES. The first PREPARED qubits were not measured: they say which state was prepared, and each state counts the same. The bits that were measured are corrected by the
READOUT-MODEL READOUT unless it is NIL. When there are other axes than x, y and z, or a state of theirs wasn't prepared, %GRID-MEANS finds them."
  (%check-readout readout (- (%samples-qubits samples) prepared))
  (when (zerop prepared)
    (%check-no-process samples))
  (let ((grid (%grid-of samples prepared)))
    (if grid
        (%grid-means samples grid readout)
        (%plain-means samples prepared readout))))

(defun %plain-means (samples prepared readout)
  "%SEEN-MEANS for axes of x, y and z alone, with every state of theirs prepared. Settings can be missing."
  (let* ((dimension (expt 2 (%samples-qubits samples)))
         (rows (make-array dimension :initial-element nil))
         (spread 0))
    ;; First each place holds a list of the sum of the means, that of 1/size, and how many settings.
    (dolist (context (%samples-contexts samples))
      (multiple-value-bind (means variances) (%context-means context prepared readout)
        (multiple-value-bind (x z) (%axes-masks (%context-axes context))
          (dotimes (mask dimension)
            (let ((row (or (svref rows (logand mask x))
                           (setf (svref rows (logand mask x))
                                 (make-array dimension :initial-element nil)))))
              (destructuring-bind (&optional (sum 0) (shares 0) (number 0)) (svref row (logand mask z))
                (setf (svref row (logand mask z))
                      (list (+ sum (svref means mask)) (+ shares (svref variances mask)) (1+ number)))))))))
    (loop for x below dimension
          for row = (svref rows x)
          when row
            do (loop for z below dimension
                     for (sum shares number) = (svref row z)
                     when number
                       do (setf (svref row z) (/ sum number))
                          ;; A product that is 1 on all measured qubits has the mean that the prepared states give it, exactly, unless runs are lost.
                          (unless (and (zerop prepared) (zerop x) (zerop z))
                            (incf spread (/ shares number number)))))
    (when (and (zerop prepared) (svref rows 0))
      ;; The trace of a state is known, though counts that are corrected for lost runs give it with an error.
      (setf (svref (svref rows 0) 0) 1))
    (make-instance 'seen-means :dimension dimension :rows rows :spread spread)))

(defun %product-phase (x z)
  "The number i^Y, for the number Y of matrices Y in the product of X and Z. The product takes |J> to this times
(-1)^(Z . J) times |J xor X>."
  (svref #(1 #C(0 1) -1 #C(0 -1)) (mod (logcount (logand x z)) 4)))

;;; The set of states

(defun %statistical-square (spread chance)
  "A rational that the sum of the squared differences between the means of products, whose variances add up to
SPREAD at most, and the true ones, is not above, but with the CHANCE: SPREAD (1 + root(2 log(1/CHANCE)))^2.
The mean of the root of the sum is at most the root of SPREAD, and the inequality of McDiarmid gives the
rest."
  (* spread (expt (1+ (%root-above (* 2 (%logarithm-above (/ chance))))) 2)))

(defun %squared-differences (matrix means plus minus times)
  "The sum of the squares of the differences between MEANS and those of the products in the state with the
density MATRIX. PLUS, MINUS and TIMES are the functions for its entries."
  (let ((dimension (%means-dimension means))
        (sum 0))
    (dotimes (x dimension sum)
      (let ((row (svref (%means-rows means) x)))
        (when row
          (let ((true (%sign-sums (coerce (loop for j below dimension
                                                collect (aref matrix j (logxor j x)))
                                          'simple-vector)
                                  plus minus)))
            (dotimes (z dimension)
              (when (svref row z)
                (let ((difference (funcall minus
                                           (svref row z)
                                           (funcall times (%product-phase x z) (svref true z)))))
                  (setf sum (funcall plus sum (funcall times difference difference))))))))))))

(defconstant +most-qubits+ 12
  "The most qubits whose density matrix AGREES-P looks at. It has 4^12 entries then.")

(defun %agreement (hyperlattice samples chance plus minus times at-most-p)
  "The values of AGREES-P. PLUS, MINUS, TIMES and AT-MOST-P are the functions for the entries of the density
matrix. Signal an error when SAMPLES don't fit HYPERLATTICE, or are of too many qubits, or when CHANCE is none."
  (%check-chance chance)
  (when (> (%samples-qubits samples) +most-qubits+)
    (%refuse samples "this looks at the whole density matrix, of ~D qubits at most" +most-qubits+))
  (let ((dimension (reduce #'* (factor-dimensions hyperlattice))))
    (unless (= dimension (expt 2 (%samples-qubits samples)))
      (%refuse samples "they are of ~D qubit~:P, and the state has the dimension ~D"
               (%samples-qubits samples) dimension))
    (%check-no-process samples)
    (multiple-value-bind (sum spread)
        (if (%plain-axes-p samples)
            (let ((means (%plain-means samples 0 nil)))
              (values (%squared-differences (density-matrix hyperlattice) means plus minus times)
                      (%means-spread means)))
            (%other-differences (density-matrix hyperlattice) samples plus minus times))
      (let ((bound (%statistical-square spread chance)))
        (values (funcall at-most-p sum bound) sum bound)))))

(defmethod agrees-p ((state projection-quantum-hyperlattice) (samples state-samples) chance)
  "The entries of the density matrix are complex rationals."
  (%agreement state samples chance #'+ #'- #'* #'<=))

(defmethod agrees-p ((state root-two-quantum-hyperlattice) (samples state-samples) chance)
  "The entries of the density matrix can have the root of 2 in them."
  (%agreement state samples chance #'exact-sum #'exact-difference #'exact-product
              (lambda (sum bound) (not (exact-less-p bound sum)))))

(defun %chosen (samples qubits)
  "SAMPLES with only the qubits in the list QUBITS, in its order. Lost runs are left out, since nobody knows which qubit lost them."
  (%check-no-process samples)
  (flet ((chosen (list) (loop for qubit in qubits collect (elt list qubit))))
    (make-state-samples
     (loop for context in (%samples-contexts samples)
           collect (make-sample-context
                    (chosen (%context-axes context))
                    (loop for (bits . count) in (%context-counts context)
                          collect (cons (coerce (chosen bits) 'simple-bit-vector) count)))))))

(defmethod agrees-p ((quantum-register quantum-register) (samples state-samples) chance)
  "The present state, with the qubits of SAMPLES in the order of the factors."
  (unless (= (quantum-register-qubits quantum-register) (%samples-qubits samples))
    (%refuse samples "they are of ~D qubit~:P, and the quantum register has ~D"
             (%samples-qubits samples) (quantum-register-qubits quantum-register)))
  (agrees-p (quantum-register-hyperlattice quantum-register)
            (%chosen samples (quantum-register-order quantum-register))
            chance))
