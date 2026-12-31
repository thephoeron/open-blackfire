;;;; src/samples/images.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Confirming the state of a circuit by what the circuit does to the matrix Z of each qubit. For a circuit U let A(q) be
;;;; U Z(q) U*. These matrices commute, each has the eigenvalues 1 and -1, and the state U|0...0> is the only one in which all
;;;; have the value 1, since |0...0> is the only one in which all Z(q) have. The projection onto the states where A(q) isn't
;;;; 1 is (1 - A(q))/2, and all of them commute. So the state is missed with at most the sum of (1 - <A(q)>)/2, in any state.
;;;;
;;;; A(q) is a sum of products of Pauli matrices, on the qubits that q can reach through the circuit. A shallow circuit has
;;;; few of them, and then few settings show all. Gates such as T and turns by any angle are no different from others here.
;;;;
;;;; A product is an integer: the number X of its matrices, as in contexts.lisp, times 2^N, and the number Z.

(in-package #:blackfire/samples)

(defconstant +most-products+ 20000
  "The most products of Pauli matrices that the images of a circuit may have.")

(defun %conjugated-entry (matrix i j x z)
  "The entry at I and J of K P K*, for the MATRIX K and the product P of X and Z, but for the phase of P."
  (loop with sum = 0
        for k below (array-dimension matrix 0)
        for term = (exact-product (aref matrix i (logxor k x)) (exact-conjugate (aref matrix j k)))
        do (setf sum (if (evenp (logcount (logand z k)))
                         (exact-sum sum term)
                         (exact-difference sum term)))
        finally (return sum)))

(defun %product-image (matrix factor x z)
  "Lists (COEFFICIENT X . Z) of the products whose sum is K P K* over FACTOR, for the MATRIX K with K* K = FACTOR, and the
product P of X and Z."
  (let* ((size (array-dimension matrix 0))
         (scale (exact-product factor size))
         (terms '()))
    (dotimes (x2 size terms)
      ;; The coefficient of a product Q is the trace of K P K* Q over the dimension.
      (let ((sums (%sign-sums (coerce (loop for j below size
                                            collect (%conjugated-entry matrix j (logxor j x2) x z))
                                      'simple-vector)
                              #'exact-sum #'exact-difference)))
        (dotimes (z2 size)
          (unless (exact-equal-p 0 (svref sums z2))
            (push (list* (exact-quotient (exact-product (* (%product-phase x z) (%product-phase x2 z2))
                                                        (svref sums z2))
                                         scale)
                         x2 z2)
                  terms)))))))

(defclass conjugation ()
  ((qubits :initarg :qubits :reader conjugation-qubits
           :documentation "The list of the bits of the qubits that the gate is on, the first qubit first.")
   (mask :initarg :mask :reader conjugation-mask
         :documentation "The sum of these bits.")
   (matrix :initarg :matrix :reader conjugation-matrix
           :documentation "The exact matrix of the gate, which can be a multiple of a unitary one.")
   (factor :initarg :factor :reader conjugation-factor
           :documentation "The number that the product of its adjoint and the matrix is.")
   (images :initform (make-hash-table) :reader conjugation-images
           :documentation "The images that were worked out, by the products on the qubits of the gate."))
  (:documentation "What a gate does to products of Pauli matrices."))

(defun %conjugations (circuit count)
  "The CONJUGATIONs of the gates of CIRCUIT on COUNT qubits. Signal an error for an operation that is no gate."
  (loop for step in (%circuit-steps circuit count)
        for ((weight . map) . others) = (step-maps step)
        for factor = (unitary-factor map)
        for bits = (loop for qubit in (step-qubits step) collect (ash 1 (- count qubit 1)))
        do (unless (and (null others) factor (exact-equal-p 1 (exact-product weight factor)))
             (%refuse (step-operation step) "only gates confirm a state, and this has other outcomes"))
        collect (make-instance 'conjugation
                               :qubits bits
                               :mask (reduce #'+ bits)
                               :matrix (%terms-matrix (linear-map-terms map) (length bits))
                               :factor factor)))

(defun %gathered (number bits)
  "The bits of NUMBER at the list BITS, as a number, the first the highest."
  (loop with gathered = 0
        for bit in bits
        do (setf gathered (+ gathered gathered (if (logtest bit number) 1 0)))
        finally (return gathered)))

(defun %scattered (number bits)
  "The number with the digits of NUMBER at the list BITS, the reverse of %GATHERED."
  (loop for bit in (reverse bits)
        for k from 0
        when (logbitp k number) sum bit))

(defun %local-image (conjugation x z)
  "The %PRODUCT-IMAGE of the product of X and Z on the qubits of CONJUGATION, worked out once."
  (let ((key (+ (* x (array-dimension (conjugation-matrix conjugation) 0)) z))
        (images (conjugation-images conjugation)))
    (or (gethash key images)
        (setf (gethash key images)
              (%product-image (conjugation-matrix conjugation) (conjugation-factor conjugation) x z)))))

(defun %image-under (conjugation terms count)
  "The hash table of the coefficients of the image of TERMS, one from products on COUNT qubits to coefficients, under
CONJUGATION."
  (let ((new (make-hash-table))
        (bits (conjugation-qubits conjugation))
        (mask (conjugation-mask conjugation))
        (low (1- (ash 1 count))))
    (flet ((add (product coefficient)
             (let ((sum (exact-sum coefficient (gethash product new 0))))
               (if (exact-equal-p 0 sum)
                   (remhash product new)
                   (setf (gethash product new) sum)))))
      (loop for product being the hash-keys of terms using (hash-value coefficient)
            for x = (ash product (- count))
            for z = (logand product low)
            do (if (logtest mask (logior x z))
                   (loop for (part . (x2 . z2)) in (%local-image conjugation (%gathered x bits) (%gathered z bits))
                         do (add (logior (ash (logior (logandc2 x mask) (%scattered x2 bits)) count)
                                         (logandc2 z mask) (%scattered z2 bits))
                                 (exact-product coefficient part)))
                   (add product coefficient))))
    new))

(defun %image-of-z (qubit conjugations count)
  "The products and coefficients of U Z U* for Z on QUBIT, one of COUNT, and the circuit U of CONJUGATIONS, as a hash table, or
NIL when there are more than +MOST-PRODUCTS+ on the way."
  (let ((terms (make-hash-table)))
    (setf (gethash (ash 1 (- count qubit 1)) terms) 1)
    (dolist (conjugation conjugations terms)
      (setf terms (%image-under conjugation terms count))
      (when (> (hash-table-count terms) +most-products+)
        (return nil)))))

(defun %circuit-products (circuit count)
  "Conses (PRODUCT . COEFFICIENT) of the sum of U Z U* over all of COUNT qubits, for the circuit U, in increasing order, or NIL
when there are too many."
  (let ((conjugations (%conjugations circuit count))
        (sums (make-hash-table)))
    (dotimes (qubit count)
      (let ((image (%image-of-z qubit conjugations count)))
        (unless image
          (return-from %circuit-products nil))
        (loop for product being the hash-keys of image using (hash-value coefficient)
              do (setf (gethash product sums) (exact-sum coefficient (gethash product sums 0)))))
      (when (> (hash-table-count sums) +most-products+)
        (return-from %circuit-products nil)))
    (sort (loop for product being the hash-keys of sums using (hash-value coefficient)
                unless (exact-equal-p 0 coefficient) collect (cons product coefficient))
          #'< :key #'car)))

;;; Settings

(defun %product-axes (product count)
  "The list of the axis that PRODUCT needs on each of COUNT qubits, NIL where any will do."
  (loop for qubit below count
        for bit = (- count qubit 1)
        for x-p = (logbitp (+ bit count) product)
        for z-p = (logbitp bit product)
        collect (cond ((and x-p z-p) :y) (x-p :x) (z-p :z))))

(defun %covering-axes (products count)
  "Settings of COUNT qubits that together show all PRODUCTS. Each takes in as many as fit, those on more qubits first."
  (let ((left (stable-sort (loop for product in products collect (%product-axes product count))
                           #'> :key (lambda (axes) (count nil axes :test-not #'eq))))
        (settings '()))
    (loop
      while left
      do (let ((setting (make-list count :initial-element nil))
               (others '()))
           (dolist (axes left)
             (if (every (lambda (have need) (or (null have) (null need) (eq have need))) setting axes)
                 (setf setting (mapcar (lambda (have need) (or have need)) setting axes))
                 (push axes others)))
           (push (substitute :z nil setting) settings)
           (setf left (reverse others))))
    (reverse settings)))

(defun confirming-axes (circuit qubits)
  "Settings whose samples CONFIRM-REGISTER can confirm the state after CIRCUIT on QUBITS qubits with, given the circuit: a
fresh list of lists of axes. There are few for a shallow circuit, whatever its gates. Signals an OPERATION-ERROR for an
operation that is no gate, and for a circuit that needs too many products of Pauli matrices."
  (%check-count qubits)
  (let ((products (%circuit-products circuit qubits)))
    (unless products
      (%refuse circuit "its images have more than ~D products of Pauli matrices" +most-products+))
    (%covering-axes (mapcar #'car products) qubits)))

;;; The bound

(defun %units-below (number)
  "The exact NUMBER in units of 2^-48, rounded down."
  (values (exact-floor (exact-product number +unit+))))

(defun %shown-products (context products)
  "For each of PRODUCTS, conses (PRODUCT . COEFFICIENT), whether CONTEXT shows it: a bit vector."
  (let ((count (length (%context-axes context))))
    (multiple-value-bind (x z) (%axes-masks (%context-axes context))
      (let ((low (1- (ash 1 count)))
            (shown (make-array (length products) :element-type 'bit :initial-element 0)))
        (loop for (product) in products
              for place from 0
              for mask = (logior (ash product (- count)) (logand product low))
              when (= product (logior (ash (logand mask x) count) (logand mask z)))
                do (setf (sbit shown place) 1))
        shown))))

(defun %shuffled-values (counts parts generator)
  "A vector of a value for each sample of COUNTS in an order that GENERATOR draws. PARTS are conses
(MASK . NUMBER), and a value is the sum of the numbers, less twice those whose mask has an odd number of ones of the sample."
  (let* ((size (reduce #'+ counts :key #'cdr))
         (values (make-array size))
         (place 0))
    (loop for (bits . count) in counts
          for number = (%bits-number bits)
          for value = (loop for (mask . part) in parts
                            sum (if (evenp (logcount (logand mask number))) part (- part)))
          do (fill values value :start place :end (incf place count)))
    (loop for last from (1- size) above 0
          do (rotatef (svref values last) (svref values (%random-below (1+ last) generator))))
    values))

(defun %missed-by-circuit (contexts products chance count)
  "A rational that the sum of (1 - <A(q)>)/2 over all of COUNT qubits is not above in the state that CONTEXTS come from, but with
the CHANCE. PRODUCTS, conses (PRODUCT . COEFFICIENT), add up to the sum of the A(q). Each is shown by one of CONTEXTS or more.
The second value is NIL, or how many of PRODUCTS none shows, and then the first is NIL."
  (let* ((shown (loop for context in contexts collect (%shown-products context products)))
         (numbers (loop for place below (length products)
                        collect (loop for bits in shown sum (sbit bits place))))
         (missing (count 0 numbers))
         (rounds (reduce #'min contexts :key #'context-size))
         (low (1- (ash 1 count)))
         (generator (%seeded-generator 0)))
    (cond
      ((plusp missing) (values nil missing))
      ((< rounds 2) (values count nil))
      (t
       ;; The samples of a setting are independent, and in what order they came is not known. Any order that doesn't
       ;; depend on them makes ROUNDS rounds, of one share of the samples of each setting, that are independent and alike.
       (let ((sums (make-array rounds :initial-element 0))
             (off 0)
             (width 0))
         (loop for context in contexts
               for bits in shown
               for share = (floor (context-size context) rounds)
               for parts = (loop for (product . coefficient) in products
                                 for number in numbers
                                 for bit across bits
                                 when (= 1 bit)
                                   collect (cons (logior (ash product (- count)) (logand product low))
                                                 (floor (%units-below coefficient) number)))
               when parts
                 do (let ((values (%shuffled-values (%context-counts context) parts generator)))
                      ;; Each part is rounded down by less than 2 units, and the mean of a share by less than 1.
                      (incf off (1+ (* 2 (length parts))))
                      (incf width (* 2 (loop for (nil . part) in parts sum (+ 2 (abs part)))))
                      (dotimes (round rounds)
                        (incf (svref sums round)
                              (floor (loop for place from (* round share)
                                           repeat share
                                           sum (svref values place))
                                     share)))))
         (let* ((sum (reduce #'+ sums))
                (mean (/ sum rounds +unit+))
                (variance (/ (- (* rounds (loop for x across sums sum (* x x))) (* sum sum))
                             (* rounds (1- rounds) +unit+ +unit+)))
                (logarithm (%logarithm-above (/ 2 chance)))
                ;; Maurer and Pontil, theorem 4. The rounded sums differ from the true ones by OFF at most, and so
                ;; does the root of their variance, but for a factor that is below 2.
                (slack (+ (%root-above (/ (* 2 logarithm (expt (+ (%root-above variance) (/ (* 2 off) +unit+)) 2))
                                          rounds))
                          (/ (* 7 (/ width +unit+) logarithm) (* 3 (1- rounds)))
                          (/ off +unit+))))
           (values (max 0 (/ (- count (- mean slack)) 2)) nil)))))))

(defun %confirmed-by-circuit (register samples circuit chance)
  "The values of CONFIRM-REGISTER for REGISTER, which has to be in the state after CIRCUIT."
  (let* ((count (register-qubits register))
         (products (%circuit-products circuit count)))
    (unless (equal-states-p (register-hyperlattice (run-circuit (%started-register register) circuit))
                            (register-hyperlattice register))
      (%refuse circuit "the register is not in the state that this circuit makes"))
    (if (null products)
        (values nil (format nil "The circuit needs more than ~D products of Pauli matrices." +most-products+))
        (multiple-value-bind (missed missing)
            (%missed-by-circuit (%samples-contexts samples) products chance count)
          (if missing
              (values nil (format nil "The settings leave out ~D of the ~D products of Pauli matrices that the circuit needs."
                                  missing (length products)))
              (values (%as-shown (%root-above (min 1 missed))) (%as-shown missed)))))))
