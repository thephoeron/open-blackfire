;;;; src/samples/likelihood.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The state, or the process, that makes what was counted likeliest. Let C be its density matrix, for a process that of the state that it leaves of Bell pairs, and P(K) the chance
;;;; of the result K in it, which is linear in C: d tr(C E(K)), for the dimension d of what was prepared, or 1. Then the logarithm of the likelihood is the sum of N(K) log P(K) over the counts
;;;; N(K). It is concave in C, so there is one largest value. For the matrix R, the sum of N(K)/(N P(K)) d E(K), with N runs in all, the trace of R C is 1, and where the likelihood is
;;;; largest R C is C, or for a process (Y x 1) C with some Y on the qubits before it.
;;;;
;;;; The search goes for the largest value of 2^POWER times the logarithm of the likelihood over N, plus the logarithm of the determinant of C. That has one top, inside of all states, and the larger POWER is, the
;;;; nearer the top is to the likeliest C. A round is a step of Newton's method on C = F F*, to F (1 + t X) F* with what C leaves before a process kept, where the method of conjugate gradients finds X. A short
;;;; enough step always rises, and POWER grows when a step was short.
;;;;
;;;; It stops when no other state or process can be likelier by more than a factor near 1, which is proved for the C that it has. If it runs out of rounds before that, that is an error, and no
;;;; estimate is returned. What is returned has shorter numbers, with as many digits as it takes to keep the likelihood but for a factor near 1.
;;;;
;;;; Lost runs are one more result of each setting, and errors of reading go into the chances, so the counts stay as they are. When a process can lose runs there is a second matrix for these, on
;;;; the qubits before it, and both together leave the even mixture there. docs/tomography.md has the proofs. All numbers of the
;;;; search are integers, in units of 2^-96, or of less with very many runs, and its result is in units of 2^-48. So every Lisp finds the same.

(in-package #:blackfire/samples)

;;; What was counted

(defclass run-group ()
  ((places :initarg :places :reader %group-places
           :documentation "The vector of the place of each list of bits that can be found, in a vector of all choices of the grid.")
   (state :initarg :state :reader %group-state
          :documentation "The place of the prepared state among all of them.")
   (lost :initarg :lost :reader %group-lost
         :documentation "How many runs were lost, or 0 when nobody asks."))
  (:documentation "The runs of one prepared state along one setting."))

(defclass result-counts ()
  ((prepared :initarg :prepared :reader %counts-prepared
             :documentation "How many qubits were prepared. They come first.")
   (rows :initarg :rows :reader %counts-rows
         :documentation "The matrices of %GRID-ROWS, each times a number that makes its entries integers.")
   (scale :initarg :scale :reader %counts-scale
          :documentation "The product of these numbers.")
   (found :initarg :found :reader %counts-found
          :documentation "The vector of how often each choice of the grid was found.")
   (groups :initarg :groups :reader %counts-groups
           :documentation "The list of the RUN-GROUPs, or () when they aren't needed, without lost runs and errors of reading.")
   (readout :initarg :readout :reader %counts-readout
            :documentation "The list of conses (BITS . MATRIX) of the groups of qubits that are read together, with the bits of each in a number of all, and its chances in units of 2^-48, or ().")
   (lossy-p :initarg :lossy-p :reader %counts-lossy-p
            :documentation "True when the process can lose runs.")
   (total :initarg :total :reader %counts-total
          :documentation "How many runs there are, with the lost ones that count."))
  (:documentation "What samples counted, for the likelihood."))

(defconstant +most-likely-qubits+ 4
  "The most qubits of a state that is found by its likelihood. A process has twice its own.")

(defun %whole-matrix (matrix)
  "MATRIX of rationals times the least number that makes its entries integers, and that number."
  (let ((scale (loop with scale = 1
                     for k below (array-total-size matrix)
                     do (setf scale (lcm scale (denominator (row-major-aref matrix k))))
                     finally (return scale))))
    (values (%tabulated (array-dimension matrix 0) (array-dimension matrix 1) (lambda (i j) (* scale (aref matrix i j))))
            scale)))

(defun %whole-readout (readout)
  "The list of %COUNTS-READOUT for the READOUT-MODEL READOUT, or () for NIL."
  (when readout
    (loop for part in (%readout-parts readout)
          for matrix = (%part-matrix part)
          collect (cons (%qubit-bits (%part-qubits part) (%readout-qubits readout))
                        (%tabulated (array-dimension matrix 0) (array-dimension matrix 1)
                                    (lambda (i j) (values (round (* +unit+ (aref matrix i j))))))))))

(defun %result-counts (samples prepared &optional readout)
  "The RESULT-COUNTS of SAMPLES, whose first PREPARED qubits were prepared, and which READOUT read unless it is NIL."
  (%check-determined samples)
  (when (> (%samples-qubits samples) +most-likely-qubits+)
    (%refuse samples "a state on ~D qubits is the largest that is found by its likelihood, and a process on ~D" +most-likely-qubits+ (floor +most-likely-qubits+ 2)))
  (let* ((grid (%setting-grid samples prepared))
         (found (make-array (%grid-size grid) :initial-element 0))
         (measured (reduce #'* (nthcdr prepared (%grid-rows grid)) :key (lambda (matrix) (array-dimension matrix 0))))
         (results (ash 1 (- (%samples-qubits samples) prepared)))
         (counted-p (or (%process-samples-p samples) (and readout (%readout-lossy-p readout))))
         (groups '()))
    (dolist (context (%samples-contexts samples))
      (let* ((places (%grid-places context grid))
             (lost-p (%lost-count-p context readout))
             (lost (if lost-p (%context-lost context) 0)))
        (loop for (bits . count) in (%context-counts context)
              do (incf (svref found (svref places (%bits-number bits))) count))
        (when (or counted-p readout)
          (dolist (state (%context-states context prepared))
            (let ((own (subseq places (* state results) (* (1+ state) results))))
              (push (make-instance 'run-group
                                   :places own
                                   :state (floor (svref own 0) measured)
                                   :lost (if (listp lost)
                                             (or (cdr (assoc state lost :key #'%bits-number)) 0)
                                             lost))
                    groups))))))
    (let ((missed (reduce #'+ groups :key #'%group-lost))
          (whole (loop for matrix in (%grid-rows grid) collect (multiple-value-list (%whole-matrix matrix)))))
      (make-instance 'result-counts
                     :prepared prepared
                     :rows (mapcar #'first whole)
                     :scale (reduce #'* whole :key #'second)
                     :found found
                     :groups (if (or readout (plusp missed)) groups '())
                     :readout (%whole-readout readout)
                     :lossy-p (and (%process-samples-p samples) (plusp missed))
                     :total (+ missed (reduce #'+ found))))))

;;; From a state to chances, and back to the matrix R. All numbers are in units of 2^-*SEARCH-BITS* from here on, but those of readings.

(defvar *search-bits* 96
  "The binary digits after the point in the search for the likeliest. It divides by chances that can be as small as one in the number of runs, so for very many runs %LIKELIEST makes them more.")

(defun %search-unit ()
  "1 in the units of the search."
  (ash 1 *search-bits*))

(defun %real-part-of-product (x z number)
  "The real part of NUMBER times the %PRODUCT-PHASE of X and Z."
  (ecase (mod (logcount (logand x z)) 4)
    (0 (realpart number))
    (1 (- (imagpart number)))
    (2 (- (realpart number)))
    (3 (imagpart number))))

(defun %whole-means (matrix)
  "The vector of the means of all products of Pauli matrices in the Hermitian MATRIX, in its units, as integers."
  (let* ((dimension (array-dimension matrix 0))
         (qubits (1- (integer-length dimension)))
         (sums (make-array dimension))
         (means (make-array (* dimension dimension))))
    (dotimes (x dimension)
      (setf (svref sums x)
            (%sign-sums (coerce (loop for j below dimension collect (aref matrix j (logxor j x))) 'simple-vector) #'+ #'-)))
    (dotimes (number (length means) means)
      (multiple-value-bind (x z) (%product-masks number qubits)
        (setf (svref means number) (%real-part-of-product x z (svref (svref sums x) z)))))))

(defun %matrix-from-means (means scale)
  "The matrix with the sum of MEANS, one for each product of Pauli matrices, times the product, over SCALE, each part of an entry rounded."
  (let* ((qubits (floor (1- (integer-length (length means))) 2))
         (dimension (ash 1 qubits))
         (rows (make-array dimension))
         (matrix (make-array (list dimension dimension))))
    (dotimes (x dimension)
      (setf (svref rows x) (make-array dimension)))
    (dotimes (number (length means))
      (multiple-value-bind (x z) (%product-masks number qubits)
        (setf (svref (svref rows x) z) (* (svref means number) (%product-phase x z)))))
    (dotimes (x dimension matrix)
      (let ((entries (%sign-sums (svref rows x) #'+ #'-)))
        (dotimes (j dimension)
          (setf (aref matrix (logxor j x) j) (%scaled (svref entries j) 1 scale)))))))

(defun %read-vector (vector readout back-p)
  "VECTOR, a number for each list of bits that are measured, as the detectors of READOUT, a %COUNTS-READOUT, read it: chances of what is there become those of what is found. When BACK-P is true it is the transpose,
and numbers for what is found become those for what is there."
  (let ((vector (copy-seq vector)))
    (loop for (bits . matrix) in readout
          for mask = (reduce #'+ bits)
          for size = (array-dimension matrix 1)
          for places = (loop for number below size collect (%scattered number bits))
          do (dotimes (base (length vector))
               (unless (logtest mask base)
                 (let ((numbers (loop for place in places collect (svref vector (+ base place)))))
                   (loop for place in places
                         for row from 0
                         do (setf (svref vector (+ base place))
                                  (ash (loop for number in numbers
                                             for column from 0
                                             sum (* number (if back-p (aref matrix column row) (aref matrix row column))))
                                       (- +fraction-bits+))))))))
    vector))

(defun %lost-row (readout)
  "The chance to lose each list of bits, as a vector, by READOUT, a %COUNTS-READOUT, or NIL when its detectors lose none. Those that do are one group."
  (let* ((matrix (cdr (first readout)))
         (size (and matrix (array-dimension matrix 1))))
    (if (and matrix (< size (array-dimension matrix 0)))
        (coerce (loop for column below size collect (aref matrix size column)) 'simple-vector)
        nil)))

(defun %rows-before (counts)
  "The matrices of COUNTS for the prepared qubits."
  (subseq (%counts-rows counts) 0 (%counts-prepared counts)))

(defun %scale-before (counts)
  "What %WHOLE-MATRIX multiplied those of %ROWS-BEFORE by: their first column has the number 1."
  (reduce #'* (%rows-before counts) :key (lambda (matrix) (aref matrix 0 0))))

(defun %result-chances (counts blocks)
  "The chances of what was found in the state BLOCKS, and of losing the runs of each group, a list of two vectors. BLOCKS is a list of the matrix of a state or process, and when this loses runs that of the lost ones, on the
qubits before it. They can be those of a change as well: the result is linear in them."
  (flet ((chances (matrix rows scale)
           (map 'simple-vector (lambda (number) (values (round number scale))) (%turned (%whole-means matrix) rows))))
    (let* ((chances (chances (first blocks) (%counts-rows counts) (%counts-scale counts)))
           (readout (%counts-readout counts))
           (losing (%lost-row readout))
           (lost-before (when (rest blocks)
                          (chances (second blocks) (%rows-before counts) (%scale-before counts))))
           (lost (loop for group in (%counts-groups counts)
                       for places = (%group-places group)
                       for own = (map 'simple-vector (lambda (place) (svref chances place)) places)
                       collect (+ (if lost-before (svref lost-before (%group-state group)) 0)
                                  (if losing (ash (reduce #'+ (map 'vector #'* losing own)) (- +fraction-bits+)) 0))
                       when readout
                         do (loop for chance across (%read-vector own readout nil)
                                  for place across places
                                  do (setf (svref chances place) chance)))))
      (list chances (coerce lost 'simple-vector)))))

(defun %result-matrices (counts weights)
  "The sum of the matrix of each result times its number in WEIGHTS, a list of two vectors as %RESULT-CHANCES returns them, as blocks. It is the transpose of that function."
  (let* ((found (copy-seq (first weights)))
         (readout (%counts-readout counts))
         (losing (%lost-row readout))
         (before (make-array (reduce #'* (%rows-before counts) :key (lambda (matrix) (array-dimension matrix 0))) :initial-element 0)))
    (loop for group in (%counts-groups counts)
          for weight across (second weights)
          for places = (%group-places group)
          do (incf (svref before (%group-state group)) weight)
             (when readout
               (loop for number across (%read-vector (map 'simple-vector (lambda (place) (svref found place)) places) readout t)
                     for place across places
                     for k from 0
                     do (setf (svref found place)
                              (+ number (if losing (ash (* weight (svref losing k)) (- +fraction-bits+)) 0))))))
    (cons (%matrix-from-means (%turned found (mapcar #'%flipped (%counts-rows counts))) (%counts-scale counts))
          (when (%counts-lossy-p counts)
            (list (%matrix-from-means (%turned before (mapcar #'%flipped (%rows-before counts))) (%scale-before counts)))))))

(defun %result-weights (function counts &rest vectors)
  "A list of two vectors, as %RESULT-CHANCES returns them: FUNCTION of how often each result was found, and of its numbers in VECTORS, which are such lists, or 0 when it was never found."
  (flet ((own (count &rest numbers)
           (if (zerop count) 0 (apply function count numbers))))
    (list (apply #'map 'simple-vector #'own (%counts-found counts) (mapcar #'first vectors))
          (apply #'map 'simple-vector #'own (mapcar #'%group-lost (%counts-groups counts)) (mapcar #'second vectors)))))

;;; Matrices in these units

(defun %scaled (number over under)
  "NUMBER, an integer or a complex one, times OVER / UNDER, rounded to the nearest."
  (if (complexp number)
      (complex (values (round (* over (realpart number)) under)) (values (round (* over (imagpart number)) under)))
      (values (round (* over number) under))))

(defun %shifted (number bits)
  "NUMBER times 2^BITS, rounded to the nearest."
  (flet ((own (x)
           (if (minusp bits) (ash (+ x (ash 1 (- -1 bits))) bits) (ash x bits))))
    (if (complexp number)
        (complex (own (realpart number)) (own (imagpart number)))
        (own number))))

(defun %with-more-digits (number)
  "NUMBER in units that are as much smaller as the unit is than 1."
  (* number (%search-unit)))

(defun %entrywise (function &rest blocks)
  "FUNCTION of the entries at each place of BLOCKS, lists of matrices, as such a list."
  (apply #'mapcar
         (lambda (&rest matrices)
           (let ((result (make-array (array-dimensions (first matrices)))))
             (dotimes (k (array-total-size result) result)
               (setf (row-major-aref result k) (apply function (mapcar (lambda (matrix) (row-major-aref matrix k)) matrices))))))
         blocks))

(defun %inner-product (first second)
  "The trace of the product of two lists of Hermitian matrices, before it is rounded to one."
  (loop for one in first
        for other in second
        sum (loop for k below (array-total-size one)
                  for x = (row-major-aref one k)
                  for y = (row-major-aref other k)
                  sum (+ (* (realpart x) (realpart y)) (* (imagpart x) (imagpart y))))))

(defun %product-entry (first i second j &optional adjoint-p)
  "The entry in the row I and the column J of the product of FIRST and SECOND, or of FIRST and the adjoint of SECOND when ADJOINT-P is true, before it is rounded."
  (let ((real 0)
        (imaginary 0))
    (dotimes (k (array-dimension first 1) (complex real imaginary))
      (let ((x (aref first i k))
            (y (if adjoint-p (aref second j k) (aref second k j))))
        (unless (or (eql 0 x) (eql 0 y))
          (let ((a (realpart x))
                (b (imagpart x))
                (c (realpart y))
                (d (if adjoint-p (- (imagpart y)) (imagpart y))))
            (incf real (- (* a c) (* b d)))
            (incf imaginary (+ (* a d) (* b c)))))))))

(defun %matrix-product (first second)
  "The product of two matrices."
  (%tabulated (array-dimension first 0) (array-dimension second 1)
              (lambda (i j) (%shifted (%product-entry first i second j) (- *search-bits*)))))

(defun %adjoint-of (matrix)
  "The conjugate transpose of MATRIX."
  (%tabulated (array-dimension matrix 1) (array-dimension matrix 0) (lambda (i j) (conjugate (aref matrix j i)))))

(defun %around (factors blocks)
  "F M F* for each F of FACTORS and the Hermitian matrix M in its place of BLOCKS, or F F* when BLOCKS is NIL."
  (loop for factor in factors
        for rest = blocks then (rest rest)
        collect (let* ((size (array-dimension factor 0))
                       (half (if blocks (%matrix-product factor (first rest)) factor))
                       (result (make-array (list size size))))
                  (dotimes (i size result)
                    (dotimes (j (1+ i))
                      (let ((entry (%shifted (%product-entry half i factor j t) (- *search-bits*))))
                        (setf (aref result i j) (if (= i j) (realpart entry) entry)
                              (aref result j i) (if (= i j) (realpart entry) (conjugate entry)))))))))

(defun %lower-root (matrix)
  "The matrix K with nothing above the diagonal for which K K* is the positive Hermitian MATRIX, nearly."
  (let* ((size (array-dimension matrix 0))
         (root (make-array (list size size) :initial-element 0)))
    (flet ((rest-of (i j)
             (let ((entry (%with-more-digits (aref matrix i j))))
               (dotimes (k j entry)
                 (decf entry (* (aref root i k) (conjugate (aref root j k))))))))
      (dotimes (j size root)
        (let ((own (isqrt (max 1 (realpart (rest-of j j))))))
          (setf (aref root j j) own)
          (loop for i from (1+ j) below size
                do (setf (aref root i j) (%scaled (rest-of i j) 1 own))))))))

(defun %solved (root vector)
  "The vector V for which K K* V is VECTOR, for K the ROOT of %LOWER-ROOT."
  (let* ((size (length vector))
         (result (copy-seq vector)))
    (dotimes (i size)
      (let ((rest (%with-more-digits (svref result i))))
        (dotimes (k i)
          (decf rest (* (aref root i k) (svref result k))))
        (setf (svref result i) (%scaled rest 1 (aref root i i)))))
    (loop for i from (1- size) downto 0
          do (let ((rest (%with-more-digits (svref result i))))
               (loop for k from (1+ i) below size
                     do (decf rest (* (conjugate (aref root k i)) (svref result k))))
               (setf (svref result i) (%scaled rest 1 (aref root i i)))))
    result))

(defun %inverse-below (root)
  "The inverse of ROOT, which has nothing above the diagonal."
  (let* ((size (array-dimension root 0))
         (inverse (make-array (list size size) :initial-element 0)))
    (dotimes (j size inverse)
      (loop for i from j below size
            do (let ((rest (if (= i j) (%with-more-digits (%search-unit)) 0)))
                 (loop for k from j below i
                       do (decf rest (* (aref root i k) (aref inverse k j))))
                 (setf (aref inverse i j) (%scaled rest 1 (aref root i i))))))))

(defun %spread-before (matrix size)
  "MATRIX on the first factor, and nothing done on the other, for SIZE rows in all."
  (let ((after (/ size (array-dimension matrix 0))))
    (%tabulated size size
                (lambda (i j)
                  (multiple-value-bind (k own) (floor i after)
                    (multiple-value-bind (l other) (floor j after)
                      (if (= own other) (aref matrix k l) 0)))))))

(defun %before-product (first second before)
  "What the products of the matrices of FIRST and SECOND in the same place leave on the first factor, of the dimension BEFORE, added up."
  (let ((after (/ (array-dimension (first first) 0) before)))
    (%tabulated before before
                (lambda (k l)
                  (%shifted (+ (loop for i below after
                                     sum (%product-entry (first first) (+ (* after k) i) (first second) (+ (* after l) i)))
                               (if (rest first) (%product-entry (second first) k (second second) l) 0))
                            (- *search-bits*))))))

;;; When to stop

(defun %positive-definite-p (matrix)
  "True when elimination finds no eigenvalue of the Hermitian MATRIX of integers that is 0 or less."
  (let* ((size (array-dimension matrix 0))
         (rest (%tabulated size size (lambda (i j) (aref matrix i j)))))
    (dotimes (k size t)
      (let ((pivot (realpart (aref rest k k))))
        (unless (plusp pivot)
          (return nil))
        (loop for i from (1+ k) below size
              for factor = (aref rest i k)
              do (loop for j from (1+ k) to i
                       do (decf (aref rest i j) (%scaled (* factor (conjugate (aref rest j k))) 1 pivot))))))))

(defconstant +likelihood-slack+ 1/20
  "What the logarithm of the likelihood may still gain when the search stops. Rounding what was found may take as much again.")

(defun %likely-enough-p (counts slope limit)
  "True when no other state or process can have a logarithm of the likelihood that is larger by more than +LIKELIHOOD-SLACK+ than that of the one for which SLOPE has the matrices R. LIMIT is a Hermitian matrix Y on the qubits before the process."
  ;; It is concave, so another one C' gains N (tr(R C') - 1) at most. When R is at most Y x 1, and the matrix for lost runs at most Y, then tr(R C') is at most the trace of Y over the dimension before.
  (and (<= (* (%counts-total counts) (- (/ (loop for k below (array-dimension limit 0) sum (realpart (aref limit k k))) (array-dimension limit 0)) (%search-unit)))
           (* +likelihood-slack+ (%search-unit)))
       (loop for matrix in slope
             always (%positive-definite-p (%difference (%spread-before limit (array-dimension matrix 0)) matrix)))))

;;; The search
;;;
;;; A state C is kept as F F*, so it can't get an eigenvalue below 0. The search goes for the largest value of 2^K times the logarithm of the likelihood over the number of runs, plus the logarithm of the determinant of C: that
;;; has one top, inside of all states. For K = 0 it is near the even mixture, and the larger K is, the nearer it comes to the likeliest state. Each round makes a step of Newton's method, and K grows when it was a short one.

(defun %part-before (matrix before)
  "What MATRIX leaves on its first factor, of the dimension BEFORE."
  (let ((after (/ (array-dimension matrix 0) before)))
    (%tabulated before before
                (lambda (k l) (loop for i below after sum (aref matrix (+ (* after k) i) (+ (* after l) i)))))))

(defun %left-before (blocks before)
  "What the matrices of BLOCKS leave on the qubits before the process, of the dimension BEFORE, added up."
  (let ((part (%part-before (first blocks) before)))
    (if (rest blocks)
        (%sum-of-matrices part (second blocks))
        part)))

(defun %keeps-before (factors state before)
  "A function of blocks M and a matrix PART, which returns F* (M - Z x 1) F for the FACTORS F of STATE. Z is the one for which the change F X F* of STATE leaves nothing before the process, of the dimension BEFORE, when X is
the result and what else leaves PART there. Z is the second value."
  (let* ((main (first state))
         (lost (second state))
         (size (array-dimension main 0))
         (after (/ size before))
         (turned (mapcar #'%adjoint-of factors))
         ;; What C (Z x 1) C leaves there is linear in Z, with a positive matrix.
         (root (%lower-root
                (%tabulated (* before before) (* before before)
                            (lambda (i j)
                              (multiple-value-bind (k l) (floor i before)
                                (multiple-value-bind (m n) (floor j before)
                                  (%shifted (+ (loop for a below after
                                                     sum (loop for b below after
                                                               sum (* (aref main (+ (* after k) a) (+ (* after m) b))
                                                                      (aref main (+ (* after n) b) (+ (* after l) a)))))
                                               (if lost (* (aref lost k m) (aref lost n l)) 0))
                                            (- *search-bits*)))))))))
    (lambda (blocks &optional part)
      (let* ((own (%before-product (mapcar #'%matrix-product state blocks) state before))
             (all (if part (%sum-of-matrices own part) own))
             (numbers (%solved root (coerce (loop for k below (* before before) collect (row-major-aref all k)) 'simple-vector)))
             (rest (%tabulated before before (lambda (k l) (svref numbers (+ (* before k) l))))))
        (values (%around turned
                         (loop for matrix in blocks
                               collect (%difference matrix (%spread-before rest (array-dimension matrix 0)))))
                rest)))))

(defun %ones (blocks)
  "The unit matrices of the sizes of BLOCKS."
  (loop for matrix in blocks collect (%times (%search-unit) (%unit-matrix (array-dimension matrix 0)))))

(defconstant +most-directions+ 1000
  "The most directions that a step of Newton's method is put together from.")

(defun %raised (blocks power)
  "BLOCKS times 2^POWER."
  (%entrywise (lambda (x) (* x (ash 1 power))) blocks))

(defun %newton-change (counts factors chances keep start power)
  "The step of Newton's method from the state with FACTORS F and CHANCES, for K = POWER: a list of blocks X, for the change F X F*. KEEP is the function of %KEEPS-BEFORE, and START the slope in X. The second value is the length of the step, a
rational, as the curvature measures it."
  ;; The method of conjugate gradients. In X the logarithm of the determinant has the curvature 1, and all of it at least that. So what is missing in the square of the length is at most the square of what is left of the slope.
  (let ((total (%counts-total counts)))
    (labels ((curvature (count chance change)
               (values (round (ash (* count change) (* 2 *search-bits*)) (* chance chance total))))
             (curved (x)
               (let ((changes (%result-chances counts (%around factors x))))
                 (%entrywise #'+ x (values (funcall keep (%raised (%result-matrices counts (%result-weights #'curvature counts chances changes)) power)))))))
      (let* ((x (%entrywise (constantly 0) start))
             (rest start)
             (direction start)
             (square (%inner-product rest rest))
             (long 0))
        (loop repeat +most-directions+
              while (> square (floor (max long (expt (%search-unit) 2)) 4))
              do (let* ((curved (curved direction))
                        (under (%inner-product direction curved)))
                   (setf x (%entrywise (lambda (a b) (+ a (%scaled b square under))) x direction)
                         rest (%entrywise (lambda (a b) (- a (%scaled b square under))) rest curved))
                   (incf long (floor (expt square 2) under))
                   (let ((next (%inner-product rest rest)))
                     (setf direction (%entrywise (lambda (a b) (+ a (%scaled b next square))) rest direction)
                           square next))))
        (values x (/ (isqrt long) (%search-unit)))))))

(defun %rises-p (counts chances changes change size power)
  "True when the step SIZE times CHANGE, blocks X that take CHANCES to these and CHANGES, leads to a state from where the sum that the search goes for, for K = POWER, still rises along X. It has one top on this way, so then it rose all the way."
  (let* ((over (numerator size))
         (under (denominator size))
         (next (%entrywise (lambda (one x) (+ one (%scaled x over under))) (%ones change) change)))
    (and (every #'%positive-definite-p next)
         ;; The determinant adds the trace of X (1 + S X)^-1, and that is (the trace of 1, less that of (1 + S X)^-1) / S.
         (let ((inverses (loop for matrix in next
                               collect (let ((root (%inverse-below (%lower-root matrix))))
                                         (loop for k below (array-total-size root)
                                               for entry = (row-major-aref root k)
                                               sum (+ (expt (realpart entry) 2) (expt (imagpart entry) 2))))))
               (rise (reduce #'+ (%result-weights (lambda (count chance change)
                                                    (let ((new (+ chance (%scaled change over under))))
                                                      (if (plusp new)
                                                          (values (floor (ash (* count change) *search-bits*) new))
                                                          (return-from %rises-p nil))))
                                                  counts chances changes)
                             :key (lambda (vector) (reduce #'+ vector)))))
           (plusp (+ (* rise (/ (ash 1 power) (%counts-total counts)))
                     (/ (- (* (%search-unit) (reduce #'+ change :key (lambda (matrix) (array-dimension matrix 0)))) (ash (reduce #'+ inverses) (- *search-bits*)))
                        size)))))))

(defun %step-size (counts chances changes change length power)
  "How much of CHANGE the search takes, 1 at most. 1/(1 + LENGTH) is never too much, and twice as much is better as long as %RISES-P says so."
  (loop with size = (/ 1 (1+ (ceiling length)))
        for next = (min 1 (* 2 size))
        while (and (< size 1) (%rises-p counts chances changes change next power))
        do (setf size next)
        finally (return size)))

(defun %moved (factors change size before)
  "The factors of the state that SIZE times CHANGE, blocks X, makes of the one with FACTORS F: F times the root of 1 + SIZE X.
What the state leaves before the process is the even mixture of the dimension BEFORE again."
  (let* ((next (loop for factor in factors
                     for matrix in (%entrywise (lambda (one x) (+ one (%scaled x (numerator size) (denominator size)))) (%ones change) change)
                     collect (%matrix-product factor (%lower-root matrix))))
         ;; Rounding has moved it a little.
         (back (%inverse-below (%lower-root (%times before (%left-before (%around next nil) before))))))
    (loop for factor in next
          collect (%matrix-product (%spread-before back (array-dimension factor 0)) factor))))

(defconstant +power-step+ 4
  "By how much the power K grows at once.")

(defconstant +most-likelihood-rounds+ 500
  "The most rounds that the search for the largest likelihood takes.")

(defun %likeliest (counts &optional (rounds +most-likelihood-rounds+))
  "The density matrix, in units of 2^-48, of the state or process that makes COUNTS likeliest, nearly, after ROUNDS rounds at most. The second value is the one for runs that the process loses, on the qubits before it, or NIL, the third
how many rounds it took, and the fourth is true when it is proved to be likely enough."
  (let* ((before (ash 1 (%counts-prepared counts)))
         (size (ash 1 (length (%counts-rows counts))))
         (sizes (if (%counts-lossy-p counts) (list size before) (list size)))
         (total (%counts-total counts))
         ;; At the top for this K the logarithm of the likelihood can gain N/2^K times the sum of SIZES at most, so less than half of the slack.
         (last (integer-length (ceiling (* 2 total (reduce #'+ sizes)) +likelihood-slack+)))
         (*search-bits* (max *search-bits* (+ 24 (* 2 last))))
         (power 0)
         (factors (loop for own in sizes
                        collect (%times (isqrt (floor (expt (%search-unit) 2) (* (length sizes) own))) (%unit-matrix own)))))
    (flet ((result (state round proved-p)
             (destructuring-bind (matrix &optional lost) (%entrywise (lambda (x) (%shifted x (- +fraction-bits+ *search-bits*))) state)
               (values matrix lost round proved-p))))
      (dotimes (round rounds (result (%around factors nil) rounds nil))
        (let* ((state (%around factors nil))
               (chances (loop for vector in (%result-chances counts state) collect (map 'simple-vector (lambda (chance) (max 1 chance)) vector)))
               (slope (%result-matrices counts (%result-weights (lambda (count chance) (values (round (ash count (* 2 *search-bits*)) (* chance total)))) counts chances))))
          (let ((keep (%keeps-before factors state before)))
            (multiple-value-bind (start limit) (funcall keep (%raised slope power) (%left-before state before))
              (when (and (= power last)
                         (%likely-enough-p counts slope (first (%entrywise (lambda (x) (%shifted x (- power))) (list limit)))))
                (return (result state round t)))
              (multiple-value-bind (change length) (%newton-change counts factors chances keep (%entrywise #'+ (%ones state) start) power)
                (setf factors (%moved factors change
                                      (if (< length 1/4) 1 (%step-size counts chances (%result-chances counts (%around factors change)) change length power))
                                      before))
                (when (< length 1)
                  (setf power (min last (+ power +power-step+))))))))))))

(defun %proved-likeliest (samples prepared readout &optional (rounds +most-likelihood-rounds+))
  "The first two values of %LIKELIEST for SAMPLES whose first PREPARED qubits were prepared, and which READOUT read unless it is NIL, and as the third what was counted. Signal an error when it isn't proved that nothing is much likelier, so what is
returned always is."
  (let ((counts (%result-counts samples prepared readout)))
    (multiple-value-bind (matrix lost-matrix rounds proved-p) (%likeliest counts rounds)
      (unless proved-p
        (%refuse samples "the search for what makes them likeliest did not get there in ~D rounds. The estimate :NEAREST needs no search" rounds))
      (values matrix lost-matrix counts))))

(defun %as-likely-p (counts blocks next)
  "True when NEXT, a list of blocks in units of 2^-48, has a logarithm of the likelihood of COUNTS that is smaller by no more than 4/5 of +LIKELIHOOD-SLACK+ than that of BLOCKS."
  ;; That of a chance falls by the logarithm of old/new, which is at most old/new - 1. The last fifth is for rounding BLOCKS themselves, which costs less with up to 10^9 runs.
  (loop with sum = (- (* +unit+ (%counts-total counts)))
        for vector in (%result-weights (lambda (count old new) (values (ceiling (* count (max 1 old) +unit+) (max 1 new))))
                                       counts (%result-chances counts blocks) (%result-chances counts next))
        do (incf sum (reduce #'+ vector))
        finally (return (<= sum (* 4/5 +likelihood-slack+ +unit+)))))
