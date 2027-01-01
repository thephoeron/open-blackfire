;;;; src/measured-noise/sampled.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Noise from samples. A machine prepares N qubits in known states, does what has the noise, and measures them. The samples are those
;;;; of 2 N qubits: the bits of the first N say which states were prepared, as if each of these had been one half of a Bell pair and had been measured. So the
;;;; noise is found as the state of 2 N qubits is, from the means of products of Pauli matrices.
;;;;
;;;; A table has the row A and the column B for two products of Pauli matrices on N qubits, and in them the mean of A after the noise for the product B before
;;;; it, as an integer in units of 2^-48. It is the one matrix of the noise in another basis of the same lengths, so tables multiply as the noises follow one
;;;; another, and |M|, the root of the sum of the squares, is the same for both. For what was seen, F, and the true table F0:
;;;;
;;;;   |F - F0| <= f, but for a chance, by the inequality of McDiarmid;
;;;;   for any noise Y the states of Bell pairs are apart by (|Y - F| + f)/2 at most.
;;;;
;;;; Y needs to be nowhere near F for that, and F0 needs to be no noise. docs/measured-noise.md has the reasons.

(in-package #:blackfire/noise)

(defconstant +slack+ (expt 2 -36)
  "More than the rounding to units of 2^-48 can add to |M| for a table of up to 3 qubits.")

(defun prepared-quantum-circuit (axes bits)
  "The gates that prepare a qubit for each member of the list AXES, :X, :Y or :Z, and of the list BITS, 0 or 1, from |0>: the state that one half of a Bell pair
is in when a measurement of the other half along that axis found that bit. Along x and z that is the state with this bit, and along y the one with the other bit."
  (%check-axes axes)
  (unless (and (%proper-list-p bits) (= (length axes) (length bits)) (every (lambda (bit) (typep bit 'bit)) bits))
    (%refuse bits "the bits are a list of 0 and 1, one for each axis"))
  (loop for axis in axes
        for bit in bits
        for qubit from 0
        append (loop for name in (ecase axis
                                   (:z (if (zerop bit) '() '(:x)))
                                   (:x (if (zerop bit) '(:h) '(:x :h)))
                                   (:y (if (zerop bit) '(:h :sdg) '(:h :s))))
                     collect (list name qubit))))

;;; Tables
;;;
;;; The product with the matrices X and Z of the qubits in the numbers X and Z, and Y for both, has the number X D + Z, for the dimension D.

(defun %table (rows columns function)
  "An array of ROWS and COLUMNS with the FUNCTION of both numbers, rounded to units of 2^-48."
  (%tabulated rows columns (lambda (i j) (values (round (* +unit+ (funcall function i j)))))))

(defun %table-times (first second)
  "The product of the tables FIRST and SECOND, rounded."
  (let ((size (array-dimension second 0)))
    (%tabulated (array-dimension first 0) (array-dimension second 1)
                (lambda (i j)
                  (values (round (loop for k below size sum (* (aref first i k) (aref second k j))) +unit+))))))

(defun %unit-table (size)
  "The table of SIZE rows of what does nothing."
  (%times +unit+ (%unit-matrix size)))

(defun %transposed (table)
  "TABLE with rows and columns exchanged."
  (%tabulated (array-dimension table 1) (array-dimension table 0) (lambda (i j) (aref table j i))))

(defun %length-above (table)
  "A rational that |TABLE| is not above."
  (/ (1+ (isqrt (loop for k below (array-total-size table) sum (expt (row-major-aref table k) 2)))) +unit+))

(defun %signed-place (a b dimension)
  "For the products A after and B before, the numbers X and Z of the product of both on twice as many qubits, those before first, and the sign that
the mean of it has for the mean of A: the state of the prepared half is the conjugate one, which is the opposite for each Y in B."
  (multiple-value-bind (x-after z-after) (floor a dimension)
    (multiple-value-bind (x-before z-before) (floor b dimension)
      (values (+ (* dimension x-before) x-after)
              (+ (* dimension z-before) z-after)
              (if (evenp (logcount (logand x-before z-before))) 1 -1)))))

(defun %seen-table (samples qubits)
  "The table F that SAMPLES of twice QUBITS qubits show, and a bound on the sum of the variances of its entries."
  (%check-determined samples)
  (let* ((means (%seen-means samples qubits))
         (rows (%means-rows means))
         (dimension (expt 2 qubits))
         (size (* dimension dimension)))
    (values (%table size size
                    (lambda (a b)
                      (multiple-value-bind (x z sign) (%signed-place a b dimension)
                        (* sign (svref (svref rows x) z)))))
            (%means-spread means))))

(defun %state-of-table (table)
  "The density matrix that the noise of TABLE leaves of Bell pairs, in units of 2^-48."
  (let* ((size (array-dimension table 0))
         (dimension (isqrt size))
         (rows (%tabulated size size (constantly 0))))
    (dotimes (a size)
      (dotimes (b size)
        (multiple-value-bind (x z sign) (%signed-place a b dimension)
          (setf (aref rows x z) (/ (* sign (aref table a b)) +unit+)))))
    (%matrix-of-means
     (make-instance 'seen-means :dimension size
                                :rows (coerce (loop for x below size
                                                    collect (coerce (loop for z below size collect (aref rows x z)) 'simple-vector))
                                              'simple-vector)))))

(defun %table-of-choi (state)
  "The table of the noise whose Choi matrix is STATE, in exact numbers, rounded."
  (let* ((size (array-dimension state 0))
         (dimension (isqrt size))
         (sums (make-array size)))
    ;; The product with X and Z takes |J> to a phase times (-1)^(Z . J) |J xor X>, so its mean is a sum with signs.
    (dotimes (x size)
      (setf (svref sums x)
            (%sign-sums (coerce (loop for j below size collect (aref state j (logxor j x))) 'simple-vector)
                        #'exact-sum #'exact-difference)))
    (%table size size
            (lambda (a b)
              (multiple-value-bind (x z sign) (%signed-place a b dimension)
                (/ (* sign (%near (exact-product (%product-phase x z) (svref (svref sums x) z)))) dimension))))))

(defun %table-of-noise (noise)
  "The table of the noise map NOISE, rounded."
  (%table-of-choi (%reshuffled (noise-map-matrix noise))))

(defun %near (number)
  "A rational within 2^-60 times its size of the exact real NUMBER."
  (+ (exact-rational-part number) (* (exact-root-part number) (- (%root-above 2) (expt 2 -63)))))

;;; Dividing by what an empty quantum circuit shows

(defun %stretches (table)
  "Two rationals: TABLE makes the length of a vector no smaller than the first times it, and no larger than the second times it. The first is 0 when
that can't be said."
  (let ((squares (%table-times (%transposed table) table)))
    (multiple-value-bind (least largest) (%eigenvalues-within squares (mapcar #'cdr (%eigenpairs squares)))
      ;; SQUARES is rounded, by less than this much in |M|.
      (values (let ((square (- least +slack+)))
                (if (plusp square) (/ (isqrt (floor (* square (expt 4 60)))) (expt 2 60)) 0))
              (%root-above (+ (max 0 largest) +slack+))))))

(defun %quotient-table (table by)
  "Nearly the table X for which BY times X is TABLE, by elimination with the largest pivot. How near it is doesn't matter, since what is left is measured. NIL when
there is no pivot."
  (let* ((size (array-dimension table 0))
         (scale (expt 2 32))            ; for as many more digits on the way
         (left (%times scale by))
         (right (%times scale table))
         (unit (* scale +unit+)))
    (dotimes (column size (%tabulated size size (lambda (i j) (values (round (aref right i j) scale)))))
      (let ((pivot-row (loop with best = column
                             for row from column below size
                             when (> (abs (aref left row column)) (abs (aref left best column)))
                               do (setf best row)
                             finally (return best))))
        (when (zerop (aref left pivot-row column))
          (return nil))
        (dotimes (j size)
          (rotatef (aref left column j) (aref left pivot-row j))
          (rotatef (aref right column j) (aref right pivot-row j)))
        (let ((pivot (aref left column column)))
          (flet ((change (array j)
                   (setf (aref array column j) (values (round (* unit (aref array column j)) pivot)))))
            (dotimes (j size)
              (change left j)
              (change right j))))
        (dotimes (row size)
          (let ((factor (aref left row column)))
            (unless (or (= row column) (zerop factor))
              (flet ((change (array j)
                       (decf (aref array row j) (values (round (* factor (aref array column j)) unit)))))
                (dotimes (j size)
                  (change left j)
                  (change right j))))))))))

(defun %divided-table (table off empty empty-off samples)
  "The table X for which EMPTY times X is TABLE, and a rational x that |X - X0| is not above, when that of TABLE is OFF at most, and of EMPTY it is EMPTY-OFF. Signals an
OPERATION-ERROR about SAMPLES when these are too few to say."
  ;; For the least stretch 1/b of EMPTY and what is left R = EMPTY X - TABLE, EMPTY (X - X0) = R + (TABLE - TABLE0) - (EMPTY - EMPTY0) X0, and X0 = X - (X - X0).
  ;; So |X - X0| <= b (|R| + OFF + EMPTY-OFF (|X| + |X - X0|)).
  (let ((least (%stretches empty)))
    (unless (> least empty-off)
      (%refuse samples "these samples of the empty quantum circuit are too few to divide by"))
    (let* ((quotient (or (%quotient-table table empty)
                         (%refuse samples "nothing of the prepared states is left in the samples of the empty quantum circuit")))
           (rest (%length-above (%combined 1 (%table-times empty quotient) -1 table)))
           (stretch (nth-value 1 (%stretches quotient))))
      (values quotient (/ (+ rest +slack+ off (* empty-off stretch)) (- least empty-off))))))

;;; The nearest noise

(defun %shown-process-of (state square &optional threshold)
  "The SHOWN-PROCESS of STATE, a density matrix of Bell pairs with noise in units of 2^-48, which is off by the root of SQUARE at most, and whose largest eigenvalue is at most THRESHOLD too large."
  (make-instance 'shown-process :matrix state :square square :threshold threshold :before (isqrt (array-dimension state 0))))

(defun %nearest-outcomes (state &optional (square 0))
  "The noise nearest to STATE, a density matrix of Bell pairs with noise in units of 2^-48, before it is made to be noise exactly: a list of conses (W . V), of a rational and a vector
in units of 2^-48. V has the entry (I, K) of an outcome's matrix at D K + I. STATE is off by the root of SQUARE from what it shows, so what is much smaller needn't be found."
  (let* ((size (array-dimension state 0)))
    (loop for (value . vector) in (%nearest-parts (%shown-process-of state square))
          collect (cons (/ (* (isqrt size) value) (loop for entry across vector sum (/ (%squared-size entry) (* +unit+ +unit+))))
                        vector))))

(defun %most-in-all (pairs dimension)
  "A rational that no state has a larger sum of the probabilities of the outcomes PAIRS, as %NEAREST-OUTCOMES returns them."
  (let ((sum (make-array (list dimension dimension) :initial-element 0)))
    (loop for (weight . vector) in pairs
          do (dotimes (k dimension)
               (dotimes (l dimension)
                 (incf (aref sum k l)
                       (* weight (loop for i below dimension
                                       sum (* (conjugate (svref vector (+ (* dimension k) i)))
                                              (svref vector (+ (* dimension l) i)))))))))
    (let ((units (%tabulated dimension dimension (lambda (k l) (%fixed (/ (aref sum k l) (* +unit+ +unit+)))))))
      (+ (nth-value 1 (%eigenvalues-within units (mapcar #'cdr (%eigenpairs units)))) +slack+))))

(defun %short-noise (pairs dimension digits)
  "Outcomes, conses (WEIGHT . MATRIX), near those of PAIRS, as %NEAREST-OUTCOMES returns them, whose probabilities add up to exactly 1 in every state. Each entry of a matrix is a
whole number over 2^DIGITS. The weights go into the matrices, by roots that are rounded. What is missing to 1 then becomes outcomes of its own: when each diagonal
entry of it is no smaller than the sizes of the others in its row, it is a sum of matrices u u* with entries 0, 1, -1, i and -i in u."
  (let* ((unit (expt 2 digits))
         (most (%most-in-all pairs dimension))
         (shrink 0))
    (loop
      (let* ((kept (loop for (weight . vector) in pairs
                         for root = (isqrt (floor (* (expt 4 60) (/ weight most) (- 1 shrink))))
                         for matrix = (flet ((part (x) (values (round (* x root unit) (* +unit+ (expt 2 60))))))
                                        (%tabulated dimension dimension
                                                    (lambda (i k)
                                                      (let ((entry (svref vector (+ (* dimension k) i))))
                                                        (complex (part (realpart entry)) (part (imagpart entry)))))))
                         unless (%zero-matrix-p matrix) collect (cons 1 matrix)))
             (missing (%combined (* unit unit) (%unit-matrix dimension)
                                 -1 (if kept (%weighted-squares kept) (%times 0 (%unit-matrix dimension)))))
             (left (loop for i below dimension
                         collect (- (aref missing i i)
                                    (loop for j below dimension
                                          unless (= i j) sum (%size-above (aref missing i j)))))))
        (when (notany #'minusp left)
          (return (append (loop for (nil . matrix) in kept collect (cons 1 (%times (/ unit) matrix)))
                          (%filling missing left (/ (* unit unit)) dimension))))
        (setf shrink (if (zerop shrink) (/ unit) (* 3/2 shrink)))
        (unless (< shrink 1)
          (setf shrink 1))))))

(defun %filling (missing left scale dimension)
  "Outcomes whose sum of W K* K is SCALE times MISSING, whose diagonal has LEFT more than the sizes of the others in each row."
  (flet ((outcome (weight row &rest entries)
           ;; The matrix with one row, the conjugate of the vector with ENTRIES, conses (PLACE . NUMBER).
           (cons (* scale weight)
                 (%tabulated dimension dimension
                             (lambda (i j) (if (= i row) (conjugate (or (cdr (assoc j entries)) 0)) 0))))))
    (append (loop for i below dimension
                  for more in left
                  when (plusp more) collect (outcome more i (cons i 1)))
            (loop for i below dimension
                  append (loop for j from (1+ i) below dimension
                               for entry = (aref missing i j)
                               for x = (realpart entry)
                               for y = (imagpart entry)
                               unless (zerop x) collect (outcome (abs x) i (cons i 1) (cons j (signum x)))
                               unless (zerop y) collect (outcome (abs y) i (cons i 1) (cons j (complex 0 (- (signum y))))))))))

(defun %gap-above (outcomes state)
  "A rational that |Y - F| is not above, for the noise Y of OUTCOMES, in rationals, and the F with STATE, in units of 2^-48."
  (let* ((size (array-dimension state 0))
         (dimension (isqrt size))
         (rest (%tabulated size size (lambda (i j) (- (* dimension (aref state i j)))))))
    (loop for (weight . matrix) in outcomes
          do (let ((entries (loop for (i k x) in (%entries matrix) collect (cons (+ (* dimension k) i) x))))
               (loop for (row . x) in entries
                     do (loop for (column . y) in entries
                              do (incf (aref rest row column) (* +unit+ weight x (conjugate y)))))))
    (+ +slack+ (%root-above (/ (loop for k below (array-total-size rest) sum (%squared-size (row-major-aref rest k)))
                               (* +unit+ +unit+))))))

(defconstant +most-digits+ 40
  "The most binary digits after the point that a noise map from samples has.")

(defun %noise-near (table off qubits digits)
  "Outcomes that are noise near TABLE, on QUBITS qubits, a rational that the distance to the true noise is not above, when |TABLE - F0| is not above OFF, and the part
of it that is the way from TABLE to noise. The numbers have DIGITS binary digits after the point, or if that is NIL as few as make the distance larger by less than a hundredth."
  (let* ((state (%state-of-table table))
         (dimension (expt 2 qubits))
         ;; The table of a state has the length of its matrix, times the dimension.
         (pairs (%nearest-outcomes state (expt (/ off dimension) 2))))
    (flet ((try (digits)
             (let* ((outcomes (%short-noise pairs dimension digits))
                    (way (/ (%gap-above outcomes state) 2)))
               (values outcomes (+ way (/ off 2)) way))))
      (if digits
          (try digits)
          (let ((enough (* 101/100 (nth-value 1 (try +most-digits+)))))
            (loop for digits from 2 to +most-digits+
                  do (multiple-value-bind (outcomes distance way) (try digits)
                       (when (<= distance enough)
                         (return (values outcomes distance way))))))))))

(defun %check-noise-samples (samples)
  "The number of qubits with the noise that SAMPLES are about, 1 to 3."
  (unless (typep samples 'state-samples)
    (%refuse samples "samples are what MAKE-STATE-SAMPLES returns"))
  (multiple-value-bind (qubits odd) (floor (%samples-qubits samples) 2)
    (unless (and (zerop odd) (<= 1 qubits 3))
      (%refuse samples "samples of noise on N qubits, 1 to 3, have 2 N qubits: those that were prepared, and those that were measured"))
    qubits))

(defun %gate-table (gate qubits)
  "The table of GATE, an operation on QUBITS qubits such as (:CNOT 0 1)."
  (unless (typep (%quantum-operation gate qubits) 'gate)
    (%refuse gate "only a gate can be taken out of the noise"))
  (%table-of-noise (quantum-circuit-noise-map (list gate) qubits)))

(defgeneric sampled-noise (samples &key chance empty gate digits)
  (:documentation "The noise map that SAMPLES are nearest to, and a rational that says how much of its NOISE-MAP-BOUND is the way from the samples to the nearest noise. If that is
most of it, no noise fits the samples well, as when preparing or reading has errors.
SAMPLES have 2 N qubits for noise on N, 1 to 3: for each of the 9^N settings of ALL-AXES the first N axes say how qubits were prepared, by PREPARED-QUANTUM-CIRCUIT with the first N bits, and the
others along which axes they were measured after the noise. Each of the 2^N states of a setting counts the same, so the numbers of runs needn't be equal. Samples from N real Bell pairs, one half of each with the noise, serve as well.
EMPTY is samples of the same kind without what has the noise: prepare, and measure at once. The errors of preparing and measuring are then divided out. What is left of
them is a change of view that no samples can tell from noise. GATE is an exact operation on the N qubits, such as (:CNOT 0 1), whose noise is looked for, when SAMPLES are of the gate with its noise after it.
CHANCE is that of a wrong bound, a rational between 0 and 1. The result is noise exactly, with small parts kept. DIGITS is the number of binary digits after the point in its numbers, 1 to 40. Without it these
are as few as make the bound larger by less than a hundredth. Signals an UNDETERMINED-STATE error when a setting is missing, and an OPERATION-ERROR when a prepared state had
no run, or when the samples are too few to divide by."))

(defun %check-digits (digits)
  "Signal an error unless DIGITS is a number of binary digits, or NIL."
  (unless (typep digits `(or null (integer 1 ,+most-digits+)))
    (%refuse digits "the digits are an integer from 1 to ~D, or NIL" +most-digits+)))

(defun %found-table (samples empty chance)
  "The table that SAMPLES show, divided by that of EMPTY unless this is NIL, and a rational that |F - F0| is not above, but with the CHANCE."
  (let* ((qubits (%check-noise-samples samples))
         (share (if empty (/ chance 2) chance)))
    (unless (or (null empty) (= qubits (%check-noise-samples empty)))
      (%refuse empty "the samples of the empty quantum circuit are of other qubits"))
    (flet ((seen (samples)
             (multiple-value-bind (table spread) (%seen-table samples qubits)
               (values table (+ (%root-above (%statistical-square spread share)) +slack+)))))
      (multiple-value-bind (table off) (seen samples)
        (when empty
          (multiple-value-bind (empty-table empty-off) (seen empty)
            (multiple-value-setq (table off) (%divided-table table off empty-table empty-off empty))))
        (values table off)))))

(defmethod sampled-noise ((samples state-samples) &key (chance 1/1000) empty gate digits)
  "Find the table, divide, take the gate out, and find the nearest noise."
  (%check-chance chance)
  (%check-digits digits)
  (let ((qubits (%check-noise-samples samples)))
    (multiple-value-bind (table off) (%found-table samples empty chance)
      (when gate
        ;; The table of a gate changes no length, so its inverse is the transposed one.
        (setf off (+ off (* +slack+ (+ 1 (%length-above table))))
              table (%table-times table (%transposed (%gate-table gate qubits)))))
      (multiple-value-bind (outcomes distance way) (%noise-near table off qubits digits)
        (values (%noise-of-outcomes outcomes qubits :bound (%millionths distance) :sources (list (list chance)))
                (%millionths way))))))
