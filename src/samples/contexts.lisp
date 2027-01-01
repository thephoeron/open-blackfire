;;;; src/samples/contexts.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Groups of samples. A context is what was measured, one axis for each qubit, and what came out, with
;;;; the counts that SAMPLE-QUBITS, SAMPLE-RUNS and the back ends return. The contexts of one state
;;;; determine a set of states, those that agree with them, and every context more makes it smaller.
;;;;
;;;; A setting shows the products of Pauli matrices that have the matrix of its axis, or 1, on each
;;;; qubit. A product is a pair of numbers with one bit for each qubit, that of qubit 0 the highest: X
;;;; with a 1 for the matrices X and Y, and Z with a 1 for Z and Y.

(in-package #:blackfire/samples)

(defgeneric context-axes (context)
  (:documentation "A fresh list of the axis, :X, :Y or :Z, that each qubit of CONTEXT was measured along,
qubit 0 first."))

(defgeneric context-counts (context)
  (:documentation "The counts of CONTEXT as a fresh list of conses (BITS . COUNT), with a bit for each qubit,
in increasing order of the bits."))

(defgeneric context-size (context)
  (:documentation "The number of samples in CONTEXT."))

(defgeneric add-context (samples context)
  (:documentation "The STATE-SAMPLES with those of SAMPLES and those of CONTEXT. SAMPLES stays as it is.
Counts along the same axes are added up. Signals an OPERATION-ERROR when CONTEXT is about another number of
qubits."))

(defgeneric unseen-axes (samples &key limit)
  (:documentation "The settings of x, y and z that SAMPLES has no context for, as a list of at most LIMIT
lists of axes, and as the second value how many there are. As long as there is one, two states can agree
with all probabilities along the settings that were seen."))

(defgeneric agrees-p (state samples chance)
  (:documentation "True when STATE, that of a quantum register or hyperlattice, is one that SAMPLES leave
possible: when the squares of the differences between the means of the products of Pauli matrices that
SAMPLES show, and those in STATE, add up to less than a bound. The bound is such that the state that the
samples come from agrees with them, but for the CHANCE, a rational between 0 and 1. So a state that doesn't
agree is refuted, and one that does is not proved. The samples need not have all settings. The second value
is the sum of the squares, and the third the bound."))

;;; Contexts

(defclass sample-context ()
  ((axes :initarg :axes :reader %context-axes
         :documentation "The list of the axis that each qubit was measured along.")
   (counts :initarg :counts :reader %context-counts
           :documentation "Conses (BITS . COUNT), each of the bits once, in increasing order.")
   (size :initarg :size :reader context-size
         :documentation "The sum of the counts."))
  (:documentation "What measurements along one axis for each qubit found. Make instances with
MAKE-SAMPLE-CONTEXT."))

(defmethod print-object ((context sample-context) stream)
  "Print the number of samples and the axes."
  (print-unreadable-object (context stream :type t)
    (format stream "of ~D along ~{~(~A~)~^ ~}" (context-size context) (%context-axes context))))

(defun %check-axes (axes)
  "Signal an error unless AXES is a list with one axis for each qubit."
  (unless (and (%proper-list-p axes) axes)
    (%refuse axes "the axes are a list with one for each qubit"))
  (dolist (axis axes)
    (unless (member axis '(:x :y :z))
      (%refuse axes "~S is none of the axes :X, :Y and :Z" axis))))

(defun %bits-number (bits)
  "The number with the binary digits of the sequence BITS."
  (reduce (lambda (number bit) (+ number number bit)) bits :initial-value 0))

(defun %number-bits (number count)
  "The bit vector of the COUNT binary digits of NUMBER."
  (let ((bits (make-array count :element-type 'bit)))
    (dotimes (k count bits)
      (setf (sbit bits k) (ldb (byte 1 (- count k 1)) number)))))

(defun %merged-counts (counts width)
  "The list COUNTS of conses (BITS . COUNT) with the bits in increasing order, each once, for WIDTH
qubits, and the sum of the counts. Signal an error when it is no such list."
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
    (when (zerop size)
      (%refuse counts "a context has a sample at least"))
    (values (loop for number in (sort (loop for number being the hash-keys of sums collect number) #'<)
                  collect (cons (%number-bits number width) (gethash number sums)))
            size)))

(defun make-sample-context (axes counts)
  "A context: what was found when each qubit was measured along the one of the list AXES, :X, :Y or :Z,
that has its number. COUNTS is a list of conses (BITS . COUNT) as SAMPLE-QUBITS and SAMPLE-RUNS return it
for all qubits in increasing order, after the gates of AXES-QUANTUM-CIRCUIT. Signals an OPERATION-ERROR
when they don't fit each other, or when there is no sample."
  (%check-axes axes)
  (multiple-value-bind (merged size) (%merged-counts counts (length axes))
    (make-instance 'sample-context :axes (copy-list axes) :counts merged :size size)))

(defmethod context-axes ((context sample-context))
  "A copy."
  (copy-list (%context-axes context)))

(defmethod context-counts ((context sample-context))
  "A copy, bits included."
  (loop for (bits . count) in (%context-counts context) collect (cons (copy-seq bits) count)))

(defun axes-quantum-circuit (axes)
  "The quantum circuit that takes the list AXES, one of :X, :Y and :Z for each qubit, to z. What a
measurement along z finds after it is what one along AXES finds before it."
  (%check-axes axes)
  (loop for axis in axes
        for qubit from 0
        append (ecase axis
                 (:x (list (list :h qubit)))
                 (:y (list (list :sdg qubit) (list :h qubit)))
                 (:z '()))))

(defun %numbered-axes (number count)
  "The setting with the NUMBER, from 0 and below 3^COUNT, of COUNT qubits: x, y and z are the digits 0, 1
and 2, that of qubit 0 first."
  (let ((axes '()))
    (loop repeat count
          do (multiple-value-bind (rest digit) (floor number 3)
               (push (nth digit '(:x :y :z)) axes)
               (setf number rest)))
    axes))

(defun all-axes (qubits)
  "The list of all 3^QUBITS settings that measure each of QUBITS qubits along x, y or z."
  (%check-count qubits)
  (loop for number below (expt 3 qubits) collect (%numbered-axes number qubits)))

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
                      (make-sample-context axes (loop for context in group
                                                      append (%context-counts context)))
                      (first group)))))

(defun make-state-samples (contexts)
  "The samples in the list CONTEXTS, at least one, all of the same state. Signals an OPERATION-ERROR when
they are about different numbers of qubits."
  (unless (and (%proper-list-p contexts)
               contexts
               (every (lambda (context) (typep context 'sample-context)) contexts))
    (%refuse contexts "samples of a state are a list of one context at least"))
  (let ((qubits (length (%context-axes (first contexts)))))
    (dolist (context contexts)
      (unless (= qubits (length (%context-axes context)))
        (%refuse context "it has ~D qubit~:P, where the first context has ~D"
                 (length (%context-axes context)) qubits)))
    (make-instance 'state-samples :qubits qubits :contexts (%joined-contexts contexts))))

(defmethod add-context ((samples state-samples) (context sample-context))
  "Make new ones."
  (make-state-samples (append (%samples-contexts samples) (list context))))

(defmethod unseen-axes ((samples state-samples) &key (limit 1000))
  "Go through the settings in the order of ALL-AXES until there are enough."
  (unless (typep limit '(integer 0))
    (%refuse limit "a limit is an integer from 0"))
  (let* ((qubits (%samples-qubits samples))
         (seen (make-hash-table :test 'equal))
         (missing (- (expt 3 qubits) (length (%samples-contexts samples)))))
    (dolist (context (%samples-contexts samples))
      (setf (gethash (%context-axes context) seen) t))
    (values (loop with wanted = (min limit missing)
                  for number from 0
                  while (plusp wanted)
                  for axes = (%numbered-axes number qubits)
                  unless (gethash axes seen)
                    do (decf wanted)
                    and collect axes)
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

(defun %context-means (context &optional (prepared 0))
  "The vector of the mean of the product of the bits in M, as signs, for each number M, and a bound on the variance of each. The first PREPARED bits say
which of so many states was prepared, and each of these counts the same, however many runs it had. Signals an OPERATION-ERROR when one had none."
  (let* ((width (length (%context-axes context)))
         (sums (make-array (expt 2 width) :initial-element 0))
         (states (expt 2 prepared))
         (sizes (make-array states :initial-element 0)))
    (flet ((state-of (number) (ash number (- prepared width))))
      (loop for (bits . count) in (%context-counts context)
            do (let ((number (%bits-number bits)))
                 (setf (svref sums number) count)
                 (incf (svref sizes (state-of number)) count)))
      (when (find 0 sizes)
        (%refuse context "it has no run from the state prepared as ~S" (%number-bits (position 0 sizes) prepared)))
      (dotimes (number (length sums))
        (setf (svref sums number) (/ (svref sums number) (* states (svref sizes (state-of number)))))))
    (values (%sign-sums sums #'+ #'-)
            (/ (loop for size across sizes sum (/ size)) (* states states)))))

(defclass seen-means ()
  ((dimension :initarg :dimension :reader %means-dimension
              :documentation "The dimension of the space.")
   (rows :initarg :rows :reader %means-rows
         :documentation "The vector with NIL or a row for each number X, a vector of the mean of the product
of X and Z for each number Z, or NIL where no setting shows it.")
   (spread :initarg :spread :reader %means-spread
           :documentation "The sum over the products but 1 of a bound on the variance of the mean."))
  (:documentation "The means of the products of Pauli matrices that samples show. When several settings
show one, its mean is the mean of theirs, each with the same weight."))

(defun %seen-means (samples &optional (prepared 0))
  "The SEEN-MEANS of SAMPLES. The first PREPARED qubits were not measured: they say which state was prepared, and each state counts the same."
  (let* ((dimension (expt 2 (%samples-qubits samples)))
         (measured (1- (ash dimension (- prepared))))
         (rows (make-array dimension :initial-element nil))
         (spread 0))
    ;; First each place holds a list of the sum of the means, that of 1/size, and how many settings.
    (dolist (context (%samples-contexts samples))
      (multiple-value-bind (means share) (%context-means context prepared)
        (multiple-value-bind (x z) (%axes-masks (%context-axes context))
          (dotimes (mask dimension)
            (let ((row (or (svref rows (logand mask x))
                           (setf (svref rows (logand mask x))
                                 (make-array dimension :initial-element nil)))))
              (destructuring-bind (&optional (sum 0) (shares 0) (number 0)) (svref row (logand mask z))
                (setf (svref row (logand mask z))
                      (list (+ sum (svref means mask)) (+ shares share) (1+ number)))))))))
    (loop for x below dimension
          for row = (svref rows x)
          when row
            do (loop for z below dimension
                     for (sum shares number) = (svref row z)
                     when number
                       do (setf (svref row z) (/ sum number))
                          ;; A product that is 1 on all measured qubits has the mean that the prepared states give it, exactly.
                          (unless (zerop (logand measured (logior x z)))
                            (incf spread (/ shares number number)))))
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
  (let ((dimension (reduce #'* (factor-dimensions hyperlattice)))
        (means (%seen-means samples)))
    (unless (= dimension (%means-dimension means))
      (%refuse samples "they are of ~D qubit~:P, and the state has the dimension ~D"
               (%samples-qubits samples) dimension))
    (let ((sum (%squared-differences (density-matrix hyperlattice) means plus minus times))
          (bound (%statistical-square (%means-spread means) chance)))
      (values (funcall at-most-p sum bound) sum bound))))

(defmethod agrees-p ((state projection-quantum-hyperlattice) (samples state-samples) chance)
  "The entries of the density matrix are complex rationals."
  (%agreement state samples chance #'+ #'- #'* #'<=))

(defmethod agrees-p ((state root-two-quantum-hyperlattice) (samples state-samples) chance)
  "The entries of the density matrix can have the root of 2 in them."
  (%agreement state samples chance #'exact-sum #'exact-difference #'exact-product
              (lambda (sum bound) (not (exact-less-p bound sum)))))

(defun %chosen (samples qubits)
  "SAMPLES with only the qubits in the list QUBITS, in its order."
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
