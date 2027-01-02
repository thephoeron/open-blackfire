;;;; src/samples/likelihood.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The state, or the process, that makes what was counted likeliest. Let C be its density matrix, for a process that of the state that it leaves of Bell pairs, and P(K) the chance
;;;; of the result K in it, which is linear in C: d tr(C E(K)), for the dimension d of what was prepared, or 1. Then the logarithm of the likelihood is the sum of N(K) log P(K) over the counts
;;;; N(K). It is concave in C, so there is one largest value. For the matrix R, the sum of N(K)/(N P(K)) d E(K), with N runs in all, the trace of R C is 1, and where the likelihood is
;;;; largest R C is C, or for a process (Y x 1) C with some Y on the qubits before it.
;;;;
;;;; A round goes from C to (1 + e (R - Y)) C (1 + e (R - Y)), over its trace, or for a process divided from both sides by the root of what it leaves before the process. For a state Y is 1, and
;;;; for a process it is that matrix on the qubits before it, as C has it now. With e = 1 that is R C R for a state, the step of Rehacek and others. That of Anis and Lvovsky for processes leads to
;;;; the same place. It can go around in a circle. So each step has to pass a test that proves that the likelihood didn't fall, and is tried
;;;; again with half of e when it doesn't pass. Small steps always rise. After one that passes e grows.
;;;;
;;;; It stops when no other state or process can be likelier by more than a factor near 1, which is proved as well, or after many rounds. The bounds on how far off it is don't ask for either.
;;;;
;;;; Lost runs are one more result of each setting, and errors of reading go into the chances, so the counts stay as they are. When a process can lose runs there is a second matrix for these, on
;;;; the qubits before it, and both together leave the even mixture there. docs/tomography.md has the proofs. All numbers are integers in units of 2^-48, so every Lisp finds the same.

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

;;; From a state to chances, and back to the matrix R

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
          (let ((entry (svref entries j)))
            (setf (aref matrix (logxor j x) j) (complex (values (round (realpart entry) scale))
                                                        (values (round (imagpart entry) scale))))))))))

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

(defun %result-chances (counts matrix lost-matrix)
  "The chances of what was found in the state MATRIX, and of losing the runs of each group, two vectors of integers above 0. LOST-MATRIX is that of the runs that the process loses, or NIL."
  (flet ((whole (vector scale)
           (map 'simple-vector (lambda (number) (values (round number scale))) vector))
         (above-0 (vector)
           (map 'simple-vector (lambda (number) (max 1 number)) vector)))
    (let* ((chances (whole (%turned (%whole-means matrix) (%counts-rows counts)) (%counts-scale counts)))
           (readout (%counts-readout counts))
           (losing (%lost-row readout))
           (lost-before (when lost-matrix
                          (whole (%turned (%whole-means lost-matrix) (%rows-before counts)) (%scale-before counts))))
           (lost (loop for group in (%counts-groups counts)
                       for places = (%group-places group)
                       for own = (map 'simple-vector (lambda (place) (svref chances place)) places)
                       collect (+ (if lost-before (svref lost-before (%group-state group)) 0)
                                  (if losing (ash (reduce #'+ (map 'vector #'* losing own)) (- +fraction-bits+)) 0))
                       when readout
                         do (loop for chance across (%read-vector own readout nil)
                                  for place across places
                                  do (setf (svref chances place) chance)))))
      (values (above-0 chances) (above-0 (coerce lost 'simple-vector))))))

(defun %likelihood-matrices (counts chances lost-chances)
  "The matrix R for the vectors CHANCES and LOST-CHANCES of %RESULT-CHANCES, and the one for the runs that the process loses, or NIL."
  (flet ((weight (count chance)
           (values (round (* count +unit+ +unit+) (* chance (%counts-total counts))))))
    (let* ((weights (map 'simple-vector #'weight (%counts-found counts) chances))
           (readout (%counts-readout counts))
           (losing (%lost-row readout))
           (before (make-array (reduce #'* (%rows-before counts) :key (lambda (matrix) (array-dimension matrix 0))) :initial-element 0)))
      (loop for group in (%counts-groups counts)
            for chance across lost-chances
            for weight = (weight (%group-lost group) chance)
            for places = (%group-places group)
            do (incf (svref before (%group-state group)) weight)
               (when readout
                 (loop for number across (%read-vector (map 'simple-vector (lambda (place) (svref weights place)) places) readout t)
                       for place across places
                       for k from 0
                       do (setf (svref weights place)
                                (+ number (if losing (ash (* weight (svref losing k)) (- +fraction-bits+)) 0))))))
      (values (%matrix-from-means (%turned weights (mapcar #'%flipped (%counts-rows counts))) (%counts-scale counts))
              (when (%counts-lossy-p counts)
                (%matrix-from-means (%turned before (mapcar #'%flipped (%rows-before counts))) (%scale-before counts)))))))

;;; One step

(defun %matrix-product (first second)
  "The product of two matrices in units of 2^-48, in these units."
  (let ((size (array-dimension second 0))
        (half (/ +unit+ 2)))
    (%tabulated (array-dimension first 0) (array-dimension second 1)
                (lambda (i j)
                  (let ((real 0)
                        (imaginary 0))
                    ;; Half of a unit is added, so that rounding down goes to the nearest.
                    (dotimes (k size (complex (ash (+ real half) (- +fraction-bits+)) (ash (+ imaginary half) (- +fraction-bits+))))
                      (let* ((x (aref first i k))
                             (y (aref second k j)))
                        (unless (or (eql 0 x) (eql 0 y))
                          (incf real (- (* (realpart x) (realpart y)) (* (imagpart x) (imagpart y))))
                          (incf imaginary (+ (* (realpart x) (imagpart y)) (* (imagpart x) (realpart y))))))))))))

(defun %hermitian (matrix)
  "MATRIX, which is Hermitian but for rounding, as one that is."
  (%tabulated (array-dimension matrix 0) (array-dimension matrix 1)
              (lambda (i j)
                (cond ((< i j) (aref matrix i j))
                      ((= i j) (realpart (aref matrix i i)))
                      (t (conjugate (aref matrix j i)))))))

(defun %part-before (matrix before)
  "What MATRIX leaves on its first factor, of the dimension BEFORE."
  (let ((after (/ (array-dimension matrix 0) before)))
    (%tabulated before before
                (lambda (k l) (loop for i below after sum (aref matrix (+ (* after k) i) (+ (* after l) i)))))))

(defun %spread-before (matrix size)
  "MATRIX on the first factor, and nothing done on the other, for SIZE rows in all."
  (let ((after (/ size (array-dimension matrix 0))))
    (%tabulated size size
                (lambda (i j)
                  (multiple-value-bind (k own) (floor i after)
                    (multiple-value-bind (l other) (floor j after)
                      (if (= own other) (aref matrix k l) 0)))))))

(defun %turned-by (matrix direction size)
  "T MATRIX T for T = 1 + SIZE DIRECTION, with a Hermitian DIRECTION and a rational SIZE."
  (let ((factor (%tabulated (array-dimension matrix 0) (array-dimension matrix 0)
                            (lambda (i j)
                              (let ((entry (aref direction i j)))
                                (complex (+ (if (= i j) +unit+ 0) (values (round (* size (realpart entry)))))
                                         (values (round (* size (imagpart entry))))))))))
    (%matrix-product (%matrix-product factor matrix) factor)))

(defun %inverse-root (part before)
  "Nearly a matrix W for which W PART W* is the unit matrix over BEFORE, for the positive PART, in units of 2^-48."
  (let* ((pairs (%eigenpairs part))
         (root (%tabulated before before
                           (lambda (k l)
                             (let ((entry (loop for (value . vector) in pairs
                                                sum (* (svref vector k) (conjugate (svref vector l))
                                                       (isqrt (floor (expt +unit+ 3) (* before (max 1 value))))))))
                               (complex (ash (realpart entry) (* -2 +fraction-bits+)) (ash (imagpart entry) (* -2 +fraction-bits+))))))))
    ;; This is right to some digits. When BEFORE W PART W* is off by D, it is off by about the square of D for (1 - D/2) W in place of W.
    (let ((rest (%matrix-product (%matrix-product root part) (%adjoint-of root))))
      (%matrix-product (%tabulated before before
                                   (lambda (k l)
                                     (let ((entry (- (if (= k l) (* 3 +unit+) 0) (* before (aref rest k l)))))
                                       (complex (ash (realpart entry) -1) (ash (imagpart entry) -1)))))
                       root))))

(defun %adjoint-of (matrix)
  "The conjugate transpose of MATRIX."
  (%tabulated (array-dimension matrix 1) (array-dimension matrix 0) (lambda (i j) (conjugate (aref matrix j i)))))

(defun %back-to-even (matrix lost-matrix before)
  "MATRIX and LOST-MATRIX, or NIL, multiplied by a matrix on the first factor from the left, and by its adjoint from the right, of the dimension BEFORE, so that both together leave the even mixture there. For BEFORE = 1 that is the trace 1."
  (let* ((part (if lost-matrix
                   (%sum-of-matrices (%part-before matrix before) lost-matrix)
                   (%part-before matrix before)))
         (root (%inverse-root (%hermitian part) before))
         (wide (%spread-before root (array-dimension matrix 0))))
    (values (%hermitian (%matrix-product (%matrix-product wide matrix) (%adjoint-of wide)))
            (when lost-matrix
              (%hermitian (%matrix-product (%matrix-product root lost-matrix) (%adjoint-of root)))))))

(defun %no-fall-p (counts chances lost-chances new-chances new-lost-chances)
  "True when it is proved that the likelihood with the last two vectors of chances is no smaller than with the first two, but for what rounding did to these."
  ;; The logarithm is concave, so it rises by the sum of N(K) (1 - old/new) at least.
  (flet ((part (count old new)
           (if (zerop count) 0 (floor (* count (1- old) +unit+) (1+ new)))))
    (<= (+ (loop for count across (%counts-found counts)
                 for old across chances
                 for new across new-chances
                 sum (part count old new))
           (loop for group in (%counts-groups counts)
                 for old across lost-chances
                 for new across new-lost-chances
                 sum (part (%group-lost group) old new)))
        (* +unit+ (%counts-total counts)))))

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
                       for product = (* factor (conjugate (aref rest j k)))
                       do (decf (aref rest i j) (complex (values (round (realpart product) pivot))
                                                         (values (round (imagpart product) pivot))))))))))

(defconstant +likelihood-slack+ 1/10
  "What the logarithm of the likelihood may still gain when the search stops.")

(defun %likely-enough-p (counts directions)
  "True when no other state or process can have a logarithm of the likelihood that is larger by more than +LIKELIHOOD-SLACK+ than the one that DIRECTIONS, those of %LIKELIHOOD-DIRECTIONS, are for."
  ;; It is concave, so another one C' gains N (tr(R C') - 1) at most. The trace of Y over BEFORE is that of R C, so 1. When R is at most (Y + m) x 1, and the matrix for lost runs at most Y + m, then tr(R C')
  ;; is at most the trace of Y + m over BEFORE, so the gain is at most N m.
  (let ((more (floor (* +unit+ +likelihood-slack+) (%counts-total counts))))
    (loop for direction in directions
          always (or (null direction)
                     (%positive-definite-p (%tabulated (array-dimension direction 0) (array-dimension direction 0)
                                                       (lambda (i j) (- (if (= i j) more 0) (aref direction i j)))))))))

(defun %likelihood-directions (counts matrix lost-matrix r lost-r)
  "R - Y x 1, and the same for lost runs or NIL, as a list. Y is BEFORE times what R C leaves before the process, its Hermitian part, for the state or process C of MATRIX and LOST-MATRIX, and R and LOST-R are
the matrices of %LIKELIHOOD-MATRICES. Where the likelihood is largest both are 0 on what C has."
  (let* ((before (ash 1 (%counts-prepared counts)))
         (part (let ((part (%part-before (%matrix-product r matrix) before)))
                 (if lost-matrix (%sum-of-matrices part (%matrix-product lost-r lost-matrix)) part)))
         (limit (%tabulated before before
                            (lambda (k l)
                              (let ((entry (* before (+ (aref part k l) (conjugate (aref part l k))))))
                                (complex (ash (realpart entry) -1) (ash (imagpart entry) -1)))))))
    (list (%difference r (%spread-before limit (array-dimension matrix 0)))
          (when lost-matrix (%difference lost-r limit)))))

(defconstant +most-likelihood-rounds+ 2000
  "The most rounds that the search for the largest likelihood takes.")

(defconstant +longest-step+ 4
  "The largest factor e of a step.")

(defconstant +shortest-step+ (expt 2 -20)
  "A factor e below which rounding hides what a step does, so that the search ends.")

(defun %likeliest (counts &optional (rounds +most-likelihood-rounds+))
  "The density matrix, in units of 2^-48, of the state or process that makes COUNTS likeliest, nearly, after ROUNDS rounds at most. The second value is the one for runs that the process loses, on the qubits before it, or NIL, the third
how many rounds it took, and the fourth is true when it is proved to be likely enough."
  (let* ((before (ash 1 (%counts-prepared counts)))
         (size (ash 1 (length (%counts-rows counts))))
         (lossy-p (%counts-lossy-p counts))
         (matrix (%times (floor +unit+ (if lossy-p (* 2 size) size)) (%unit-matrix size)))
         (lost-matrix (when lossy-p (%times (floor +unit+ (* 2 before)) (%unit-matrix before))))
         (step 1))
    (multiple-value-bind (chances lost-chances) (%result-chances counts matrix lost-matrix)
      (dotimes (round rounds (values matrix lost-matrix rounds nil))
        (destructuring-bind (direction lost-direction)
            (multiple-value-call #'%likelihood-directions counts matrix lost-matrix (%likelihood-matrices counts chances lost-chances))
          (when (%likely-enough-p counts (list direction lost-direction))
            (return (values matrix lost-matrix round t)))
          (loop
            (multiple-value-bind (next next-lost)
                (%back-to-even (%turned-by matrix direction step) (when lossy-p (%turned-by lost-matrix lost-direction step)) before)
              (multiple-value-bind (new-chances new-lost-chances) (%result-chances counts next next-lost)
                (when (%no-fall-p counts chances lost-chances new-chances new-lost-chances)
                  (setf matrix next
                        lost-matrix next-lost
                        chances new-chances
                        lost-chances new-lost-chances
                        ;; A fraction of 2^20 as well, so that its digits don't grow.
                        step (min +longest-step+ (* +shortest-step+ (round (* 5/4 step) +shortest-step+))))
                  (return))))
            (setf step (/ step 2))
            (when (< step +shortest-step+)
              (return-from %likeliest (values matrix lost-matrix round nil)))))))))
