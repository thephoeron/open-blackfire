;;;; src/measured-noise/sampled-model.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The noise of a whole system from samples. What the noise does to one qubit or two, with the others in the even mixture, is a part of the
;;;; table for the whole system, and samples along 81 settings show it for all pairs of up to 10 qubits. Noise that a pair shares is what is left of
;;;; the table of the pair when what each qubit has by itself is divided out. It is put together from turns about the nine products of two Pauli
;;;; matrices and errors by these products, each with a rate of its own.
;;;;
;;;; There is no proved bound for this. Three qubits can share noise that no pair shows, and a pair can have shared noise of other kinds.
;;;; NOISE-MODEL-EXCESS compares a model with samples, and can refute it.

(in-package #:blackfire/noise)

;;; Settings

(defun %field-sum (a b)
  "The sum of A and B in the field of 9 elements: 3 A1 + A0 stands for A1 i + A0, modulo 3, with i i = -1."
  (+ (* 3 (mod (+ (floor a 3) (floor b 3)) 3))
     (mod (+ a b) 3)))

(defun %field-product (a b)
  "The product of A and B in the field of 9 elements."
  (multiple-value-bind (a1 a0) (floor a 3)
    (multiple-value-bind (b1 b0) (floor b 3)
      (+ (* 3 (mod (+ (* a1 b0) (* a0 b1)) 3))
         (mod (- (* a0 b0) (* a1 b1)) 3)))))

(defun system-settings (qubits)
  "The settings for SAMPLED-NOISE-MODEL with QUBITS qubits, as a list of lists of axes: first those along which the qubits are prepared, by PREPARED-QUANTUM-CIRCUIT, and then
those along which they are measured. Every two qubits have each of the 81 choices of their four axes in one setting or more. There are 9 settings for one qubit, 81 for up to 10,
161 for up to 100 and so on."
  (%check-count qubits)
  ;; The points (X, Y) of the plane over the field with 9 elements: a qubit with the digit K below 9 has X + K Y, and one with 9 has Y. Two such numbers of different digits
  ;; have each pair of values once. So two qubits need a round in which they have different digits.
  (let ((settings (loop for power = 1 then (* 10 power)
                        append (loop for x below 9
                                     append (loop for y below 9
                                                  collect (loop for qubit below qubits
                                                                for digit = (mod (floor qubit power) 10)
                                                                collect (if (= 9 digit) y (%field-sum x (%field-product digit y))))))
                        while (< (* 10 power) qubits))))
    (flet ((axis (number) (nth number '(:x :y :z))))
      (loop for setting in (remove-duplicates settings :test #'equal :from-end t)
            collect (append (loop for number in setting collect (axis (floor number 3)))
                            (loop for number in setting collect (axis (mod number 3))))))))

;;; Tables of some of the qubits

(defun %part-table (table place)
  "What the noise of TABLE, on two qubits, does to the one at PLACE, 0 or 1, when the other is in the even mixture and nobody looks at it."
  (let ((shift (- 1 place)))
    (flet ((number (k) (+ (* 4 (ash (ash k -1) shift)) (ash (logand k 1) shift))))
      (%tabulated 4 4 (lambda (a b) (aref table (number a) (number b)))))))

(defun %side-by-side (first second)
  "The table of the noise with the table FIRST on the first of two qubits, and SECOND on the other."
  (flet ((digit (number shift) (+ (* 2 (ldb (byte 1 (+ 2 shift)) number)) (ldb (byte 1 shift) number))))
    (%tabulated 16 16
                (lambda (a b)
                  (values (round (* (aref first (digit a 1) (digit b 1)) (aref second (digit a 0) (digit b 0))) +unit+))))))

(defun %divide-tables (table by samples)
  "Nearly the table X for which BY times X is TABLE."
  (or (%quotient-table table by)
      (%refuse samples "the samples show too little of what was prepared")))

(defun %places-table (samples empty places)
  "The table that SAMPLES of a whole system show for the qubits in the list PLACES, divided by what the samples EMPTY show for them, if these are not NIL. The second
value is a bound on the sum of the variances of the entries that SAMPLES show."
  (flet ((seen (samples)
           (let ((qubits (floor (%samples-qubits samples) 2)))
             (%seen-table (part-samples samples (append places (loop for place in places collect (+ qubits place))))
                          (length places)))))
    (multiple-value-bind (table spread) (seen samples)
      (values (if empty (%divide-tables table (seen empty) samples) table)
              spread))))

;;; What two qubits share

(defparameter *shared-products*
  (loop for a from 1 below 4
        append (loop for b from 1 below 4
                     collect (flet ((bits (shift) (+ (* 2 (ldb (byte 1 shift) a)) (ldb (byte 1 shift) b))))
                               (+ (* 4 (bits 1)) (bits 0)))))
  "The numbers in a table of the nine products of two Pauli matrices that aren't 1 on either qubit.")

(defun %commute-p (a b dimension)
  "True if the products with the numbers A and B in a table commute."
  (multiple-value-bind (xa za) (floor a dimension)
    (multiple-value-bind (xb zb) (floor b dimension)
      (evenp (+ (logcount (logand xa zb)) (logcount (logand za xb)))))))

(defun %product-of-products (a b dimension)
  "The number of the product of the products A and B, and the power of i that it comes with."
  (multiple-value-bind (xa za) (floor a dimension)
    (multiple-value-bind (xb zb) (floor b dimension)
      (let ((x (logxor xa xb))
            (z (logxor za zb)))
        ;; A product is i^Y X Z, for Y places with both. Moving ZA past XB gives a sign for each place that they share.
        (values (+ (* dimension x) z)
                (mod (- (+ (logcount (logand xa za)) (logcount (logand xb zb)) (* 2 (logcount (logand za xb))))
                        (logcount (logand x z)))
                     4))))))

(defun %decay (number)
  "Nearly e to the power of -NUMBER, for a rational NUMBER from 0 to 100, in units of 2^-48."
  (flet ((short (x) (/ (round (* x +unit+ +unit+)) (* +unit+ +unit+))))
    (let* ((x (short (/ number 256)))
           (power (loop for k from 0 to 16
                        for term = 1 then (short (/ (* term (- x)) k))
                        sum term)))
      (loop repeat 8 do (setf power (short (* power power))))
      (values (round (* power +unit+))))))

(defun %product-matrix (number)
  "The matrix of the product with NUMBER in a table of two qubits."
  (multiple-value-bind (x z) (floor number 4)
    (%tabulated 4 4 (lambda (i j)
                      (if (= i (logxor j x))
                          (* (%product-phase x z) (if (evenp (logcount (logand z j))) 1 -1))
                          0)))))

(defun %matrix-product (first second)
  "The product of FIRST and SECOND, both in units of 2^-48, rounded."
  (let ((size (array-dimension first 0)))
    (%tabulated size size
                (lambda (i j)
                  (%fixed (/ (loop for k below size sum (* (aref first i k) (aref second k j)))
                             (* +unit+ +unit+)))))))

(defun %turn-matrix (angles)
  "The matrix exp(-i/2 times the sum of ANGLES times the *SHARED-PRODUCTS*), in units of 2^-48, as they are, by the first terms of its series."
  (let* ((exponent (%times 0 (%unit-matrix 4)))
         (term (%unit-table 4))
         (sum term))
    (loop for angle in angles
          for product in *shared-products*
          do (setf exponent (%combined 1 exponent (* #C(0 -1/2) angle) (%product-matrix product))))
    (loop for k from 1 to 24
          do (setf term (%times (/ k) (%matrix-product exponent term))
                   sum (%combined 1 sum 1 term)))
    sum))

(defun %kept-products (rates)
  "A vector of what errors by the *SHARED-PRODUCTS* with RATES, each by itself, leave of each of the 16 products of two Pauli matrices, in units of 2^-48."
  (let ((kept (make-array 16)))
    (dotimes (b 16 kept)
      (setf (svref kept b) (%decay (/ (* 2 (loop for rate in rates
                                                 for a in *shared-products*
                                                 unless (%commute-p a b 4) sum rate))
                                      +unit+))))))

(defun %error-chances (rates)
  "The chance of an error by each of the 16 products of two Pauli matrices, in units of 2^-48, when errors by the *SHARED-PRODUCTS* come with RATES, each by itself."
  (let ((kept (%kept-products rates))
        (chances (make-array 16)))
    (dotimes (a 16)
      (setf (svref chances a)
            (max 0 (round (loop for b below 16 sum (if (%commute-p a b 4) (svref kept b) (- (svref kept b)))) 16))))
    ;; No error has what is left, so that they add up to 1.
    (setf (svref chances 0) (- +unit+ (loop for a from 1 below 16 sum (svref chances a))))
    chances))

(defun %shared-pairs (rates angles)
  "The turns by ANGLES and then the errors with RATES, both in units of 2^-48, as conses (W . V) as %NEAREST-OUTCOMES returns them."
  (let ((turn (%turn-matrix angles)))
    (loop for chance across (%error-chances rates)
          for a from 0
          when (plusp chance)
            collect (cons (/ chance +unit+)
                          (let ((product (%product-matrix a))
                                (entries (make-array 16)))
                            (dotimes (k 4 entries)
                              (dotimes (i 4)
                                (setf (svref entries (+ (* 4 k) i))
                                      (%fixed (/ (loop for j below 4 sum (* (aref product i j) (aref turn j k))) +unit+))))))))))

(defun %table-of-pairs (pairs)
  "The table of noise with PAIRS, conses (W . V), on two qubits."
  (let ((state (%times 0 (%unit-matrix 16))))
    (loop for (weight . vector) in pairs
          do (dotimes (i 16)
               (dotimes (j 16)
                 (incf (aref state i j) (* weight (svref vector i) (conjugate (svref vector j)))))))
    (%table-of-choi (%times (/ (* +unit+ +unit+)) state))))

;;; Rates and angles are found by least squares, after K. Levenberg and D. W. Marquardt. A step is taken only when it brings noise with these numbers nearer to what the samples show. So
;;; what is found is never farther from that than no shared noise at all is.

(defun %sum-of-squares (table)
  "The sum of the squares of the entries of TABLE."
  (loop for k below (array-total-size table) sum (expt (row-major-aref table k) 2)))

(defun %shared-fit (numbers table first second)
  "What noise with NUMBERS, 9 rates and 9 angles that two qubits share, is off by from the TABLE of both, when FIRST and SECOND are the tables of each by itself: a table. The second value is
what its turns make of what each qubit has by itself, and the third the vector of %KEPT-PRODUCTS. NIL when the numbers leave nothing of a qubit."
  (let* ((rates (subseq numbers 0 9))
         (angles (nthcdr 9 numbers))
         (shared (%table-of-pairs (%shared-pairs rates angles)))
         (own (loop for single in (list first second)
                    for place from 0
                    collect (or (%quotient-table single (%part-table shared place))
                                (return-from %shared-fit nil))))
         (kept (%kept-products rates))
         (turned (%table-times (%table-of-pairs (%shared-pairs (make-list 9 :initial-element 0) angles))
                               (%side-by-side (first own) (second own)))))
    (values (%tabulated 16 16 (lambda (a b)
                                (- (round (* (svref kept a) (aref turned a b)) +unit+) (aref table a b))))
            turned
            kept)))

(defun %shared-slopes (turned kept)
  "How much the table of noise changes with each of 9 rates and then of 9 angles, nearly, as a list of tables. TURNED and KEPT are as %SHARED-FIT returns them."
  (flet ((entry (a b)
           (values (round (* (svref kept a) (aref turned a b)) +unit+)))
         (on-both-p (a b)
           ;; True if A and B don't commute on either of the two qubits.
           (loop for place from 0 to 1
                 never (flet ((digit (number) (+ (* 2 (ldb (byte 1 (+ 2 place)) number)) (ldb (byte 1 place) number))))
                         (%commute-p (digit a) (digit b) 2)))))
    (append
     ;; What each qubit shows by itself is given. So errors by A leave the products that don't commute with it on one qubit as they are, and what they take from each qubit
     ;; is given back twice to those that don't on either.
     (loop for product in *shared-products*
           collect (let ((product product))
                     (%tabulated 16 16 (lambda (a b) (if (on-both-p product a) (* 4 (entry a b)) 0)))))
     ;; A small turn takes a product B to -i A B, which is C or -C.
     (loop for product in *shared-products*
           collect (let ((slope (%tabulated 16 16 (constantly 0))))
                     (dotimes (b 16 slope)
                       (unless (%commute-p product b 4)
                         (multiple-value-bind (c power) (%product-of-products product b 4)
                           (dotimes (column 16)
                             (setf (aref slope c column)
                                   (* (if (= 1 power) 1 -1)
                                      (round (* (svref kept c) (aref turned b column)) +unit+))))))))))))

(defun %shared-step (numbers off slopes damping)
  "NUMBERS moved to where the squares of the table OFF have the least sum, if it changed with SLOPES alone. The larger the rational DAMPING is, the shorter the step. NIL when there is no such place."
  (flet ((product (first second)
           (values (round (loop for k below 256 sum (* (row-major-aref first k) (row-major-aref second k))) +unit+))))
    (let* ((slopes (coerce slopes 'simple-vector))
           (down (map 'simple-vector (lambda (slope) (- (product slope off))) slopes))
           ;; A rate of 0 that would go below it stays.
           (stays (coerce (loop for number in numbers
                                for k from 0
                                collect (and (< k 9) (zerop number) (<= (svref down k) 0)))
                          'simple-vector))
           (squares (%tabulated 18 18
                                (lambda (i j)
                                  (cond ((or (svref stays i) (svref stays j)) (if (= i j) +unit+ 0))
                                        ((> i j) 0)
                                        (t (product (svref slopes i) (svref slopes j))))))))
      (dotimes (i 18)
        (dotimes (j i) (setf (aref squares i j) (aref squares j i)))
        ;; and a little more, so that there is always a pivot
        (incf (aref squares i i) (+ 1024 (round (* damping (aref squares i i))))))
      (let ((moves (%quotient-table (%tabulated 18 18 (lambda (i j) (if (and (zerop j) (not (svref stays i))) (svref down i) 0)))
                                    squares)))
        (when moves
          (loop for number in numbers
                for k from 0
                for new = (+ number (aref moves k 0))
                collect (if (< k 9) (max 0 new) new)))))))

(defun %shared-numbers-found (table first second)
  "The 9 rates and 9 angles of shared noise that is nearest to the TABLE of two qubits, as far as this finds them, with FIRST and SECOND of each by itself.
The second value is the sum of the squares of what it is off by."
  (let ((none (make-list 9 :initial-element 0))
        (damping 1/1000)
        (best nil)                      ; the numbers, and what %SHARED-FIT says of them
        (least nil))                    ; the sum of squares that they leave
    (flet ((nearer-p (numbers)
             ;; Rates and angles above 20 aren't noise any more, and would take long.
             (when (every (lambda (number) (< (abs number) (* 20 +unit+))) numbers)
               (multiple-value-bind (off turned kept) (%shared-fit numbers table first second)
                 (when off
                   (let ((squares (%sum-of-squares off)))
                     (when (or (null least) (< squares least))
                       (setf least squares
                             best (list numbers off turned kept)))))))))
      (nearer-p (append none none))
      (loop repeat 24
            for before = least
            while (< damping 1000)
            do (destructuring-bind (numbers off turned kept) best
                 (let ((new (%shared-step numbers off (%shared-slopes turned kept) damping)))
                   (cond ((not (and new (nearer-p new))) (setf damping (max 1/100 (* 8 damping))))
                         ((< (* 10000 (- before least)) before) (return))
                         (t (setf damping (/ damping 4))))))))
    (values (first best) least)))

(defun %shared-noise (table spread singles single-spread pair samples)
  "Conses (W . V) of the noise that the qubits of the list PAIR share, for the TABLE of both and the list SINGLES of the table of each by itself. SPREAD and SINGLE-SPREAD bound the sum of the variances of the
entries of these. Signals an OPERATION-ERROR about SAMPLES when they don't show which noise is shared, and which a qubit has by itself."
  (multiple-value-bind (numbers squares) (%shared-numbers-found table (first singles) (second singles))
    (let* ((pairs (%shared-pairs (subseq numbers 0 9) (nthcdr 9 numbers)))
           (made (%table-of-pairs pairs))
           ;; What a qubit has by itself is found by a division. When less than this is left to divide by, chance makes more than a tenth of what is found.
           (least (min 1/2 (* 10 (%root-above single-spread))))
           ;; More than chance leaves
           (off-p (> squares (* +unit+ +unit+ (%statistical-square spread 1/1000)))))
      (flet ((gone-p (table)
               (loop for k from 1 below 4 thereis (< (abs (aref table k k)) (* least +unit+)))))
        (loop for place from 0
              for single in singles
              for qubit in pair
              when (or (gone-p (%part-table made place))
                       ;; When nothing is left of a qubit at all, the noise that did that may not have been found.
                       (and off-p (gone-p single)))
                do (%refuse samples "the qubits ~{~D and ~D~} share so much noise that these samples don't show what qubit ~D has by itself" pair qubit)))
      pairs)))

;;; The model

(defun %check-system-samples (samples)
  "The number of qubits of the system that SAMPLES are of. Signal an error when they have other axes than x, y and z."
  (unless (typep samples 'state-samples)
    (%refuse samples "samples are what MAKE-STATE-SAMPLES returns"))
  (%check-no-process samples)
  (%check-plain-axes samples "a noise model")
  (multiple-value-bind (qubits odd) (floor (%samples-qubits samples) 2)
    (unless (zerop odd)
      (%refuse samples "samples of the noise of N qubits have 2 N: those that were prepared, and those that were measured"))
    qubits))

(defun %check-pairs (pairs qubits)
  "Signal an error unless PAIRS is a list of lists of two different qubits below QUBITS, each pair once."
  (unless (and (%proper-list-p pairs)
               (loop for pair in pairs
                     always (and (%proper-list-p pair) (= 2 (length pair)) (/= (first pair) (second pair))
                                 (every (lambda (qubit) (and (integerp qubit) (< -1 qubit qubits))) pair)))
               (= (length pairs)
                  (length (remove-duplicates pairs :test (lambda (first second) (null (set-exclusive-or first second)))))))
    (%refuse pairs "the pairs are a list of lists of two different qubits, each pair once")))

(defgeneric sampled-noise-model (samples &key pairs empty digits)
  (:documentation "A NOISE-MODEL from SAMPLES of what a whole system of N qubits does in one step. They have 2 N qubits, as for SAMPLED-NOISE, along the SYSTEM-SETTINGS at least, and each prepared
state should have as many runs as the others in its setting, or be drawn with the same chance. Each qubit has noise of its own, and then each of PAIRS, a list of lists of
two qubits, has shared noise: small turns about products of two Pauli matrices, and errors by them that come independently.
EMPTY is samples of the same kind without the step. The errors of preparing and measuring are then divided out, which takes them to be those of each qubit, and none that qubits share. DIGITS is the number of binary digits
after the point in the numbers of the noise, from 1 to 40.
The second value is how far the model is from what the samples show of a qubit or of one of PAIRS, for the one where that is most, as half of |M| for the difference M of the tables. The third
value is the list of these qubits. A distance that more samples don't make small says that the pair shares noise of another kind.
There is no proved bound: noise that three qubits share, or that a pair shares which isn't in PAIRS, is left out. So the NOISE-MAP-BOUND of every part is 1, which says nothing. Check the model with NOISE-MODEL-EXCESS and
other samples."))

(defmethod sampled-noise-model ((samples state-samples) &key pairs empty (digits 12))
  "Find the tables of single qubits and of PAIRS, the shared noise, and then what is left for each qubit."
  (unless (typep digits `(integer 1 ,+most-digits+))
    (%refuse digits "the digits are an integer from 1 to ~D" +most-digits+))
  (let ((qubits (%check-system-samples samples)))
    (%check-pairs pairs qubits)
    (unless (or (null empty) (= qubits (%check-system-samples empty)))
      (%refuse empty "the samples of the empty quantum circuit are of another number of qubits"))
    (let* ((spread 0)
           (single (coerce (loop for qubit below qubits
                                 collect (multiple-value-bind (table own-spread) (%places-table samples empty (list qubit))
                                           (setf spread (max spread own-spread))
                                           table))
                           'simple-vector))
           (own (copy-seq single))
           (tables (loop for pair in pairs collect (multiple-value-list (%places-table samples empty pair))))
           (shared (loop for pair in pairs
                         for (table pair-spread) in tables
                         collect (%shared-noise table pair-spread (loop for qubit in pair collect (svref single qubit)) spread pair samples))))
      (loop for pair in pairs
            for noise in shared
            for table = (%table-of-pairs noise)
            do (loop for qubit in pair
                     for place from 0
                     do (setf (svref own qubit) (%divide-tables (svref own qubit) (%part-table table place) samples))))
      (flet ((part (pairs qubits)
               (%noise-of-outcomes (%short-noise pairs (expt 2 qubits) digits) qubits :bound 1)))
        (let ((model (make-noise-model
                      :parts (append (loop for table across own
                                           for qubit from 0
                                           collect (list (part (%nearest-outcomes (%state-of-table table)) 1) qubit))
                                     (loop for pair in pairs
                                           for noise in shared
                                           collect (cons (part noise 2) pair))))))
          (multiple-value-call #'values model
            (%way-to-model model
                           (append (loop for table across single for qubit from 0 collect (cons table (list qubit)))
                                   (loop for (table) in tables for pair in pairs collect (cons table pair)))
                           qubits)))))))

;;; The check
;;;
;;; The mean of a product after a step is a sum over the products before it. So take a product back through the parts, the last one first. A sum is a hash table from
;;; numbers (X Z) in one integer to numbers in units of 2^-48. What is very small is left out, and counted.

(defun %rows-of (table)
  "For each row of TABLE, a list of conses (COLUMN . NUMBER) of the entries that are not 0."
  (coerce (loop for a below (array-dimension table 0)
                collect (loop for b below (array-dimension table 1)
                              for entry = (aref table a b)
                              unless (zerop entry) collect (cons b entry)))
          'simple-vector))

(defun %taken-back (sum rows places qubits)
  "SUM before a part of the noise on PLACES, whose table has ROWS, on a system of QUBITS qubits, and the size of what was left out."
  (let* ((new (make-hash-table))
         (width (length places))
         (bits (loop for place in places collect (- qubits 1 place))) ; of Z, and of X QUBITS places higher
         (mask (loop for bit in bits sum (+ (ash 1 bit) (ash 1 (+ bit qubits)))))
         (lost 0))
    (flet ((inner (number)
             (loop with x = 0 and z = 0
                   for bit in bits
                   do (setf x (+ x x (ldb (byte 1 (+ bit qubits)) number))
                            z (+ z z (ldb (byte 1 bit) number)))
                   finally (return (+ (ash x width) z))))
           (outer (number)
             (loop for bit in bits
                   for place downfrom (1- width)
                   sum (+ (ash (ldb (byte 1 place) number) bit)
                          (ash (ldb (byte 1 (+ width place)) number) (+ bit qubits))))))
      (loop for number being the hash-keys of sum using (hash-value value)
            for rest = (logandc2 number mask)
            do (loop for (column . entry) in (svref rows (inner number))
                     do (incf (gethash (+ rest (outer column)) new 0) (* value entry)))))
    (let ((least (floor (* +unit+ +unit+) (expt 2 24))))
      (loop for number in (loop for number being the hash-keys of new collect number)
            for value = (gethash number new)
            do (cond ((< (abs value) least)
                      (incf lost (abs value))
                      (remhash number new))
                     (t (setf (gethash number new) (values (round value +unit+)))))))
    (values new (/ lost (* +unit+ +unit+)))))

(defun %places-of (number qubits)
  "The list of the qubits, of QUBITS, on which the product with NUMBER isn't 1."
  (let ((bits (logior (ash number (- qubits)) (ldb (byte qubits 0) number))))
    (loop for place below qubits when (logbitp (- qubits 1 place) bits) collect place)))

(defun %sets-of (qubits most)
  "The lists of 1 to MOST numbers below QUBITS, each in increasing order."
  (labels ((from (least size)
             (if (zerop size)
                 '(())
                 (loop for first from least below qubits
                       append (loop for rest in (from (1+ first) (1- size)) collect (cons first rest))))))
    (loop for size from 1 to (min qubits most) append (from 0 size))))

(defun %shown-entries (samples places)
  "What SAMPLES show for the products on the list PLACES of a system: a list of lists (A B MEAN V) for the products A after and B before that are different from 1 on all of PLACES, one
or the other, but A not 1. V is the sum of the squares of the weights that the runs have in MEAN. A and B are numbers for as many qubits as PLACES."
  (let* ((qubits (floor (%samples-qubits samples) 2))
         (width (length places))
         (all (1- (ash 1 width)))
         (entries (make-hash-table)))
    (dolist (context (%samples-contexts (part-samples samples (append places (loop for place in places collect (+ qubits place))))))
      (multiple-value-bind (means variances) (%context-means context width)
        (multiple-value-bind (x z) (%axes-masks (%context-axes context))
          (dotimes (mask (length means))
            (let ((after (logand mask all))
                  (before (ash mask (- width))))
              (when (and (plusp after) (= all (logior after before)))
                (flet ((product (set shift)
                         (+ (ash (logand set (ash x shift)) width) (logand set (ash z shift)))))
                  (let* ((a (product after 0))
                         (b (product before (- width)))
                         (sign (if (evenp (logcount (logand (ash b (- width)) b all))) 1 -1))
                         (entry (or (gethash (+ (ash a (* 2 width)) b) entries)
                                    (setf (gethash (+ (ash a (* 2 width)) b) entries) (list a b 0 0 0)))))
                    (incf (third entry) (* sign (svref means mask)))
                    (incf (fourth entry) (svref variances mask))
                    (incf (fifth entry))))))))))
    (loop for (a b sum shares number) being the hash-values of entries
          collect (list a b (/ sum number) (/ shares (* number number))))))

(defun %spread-product (number places qubits)
  "The product with NUMBER on the list PLACES as a number for all QUBITS qubits."
  (loop with width = (length places)
        for place in places
        for k downfrom (1- width)
        for bit = (- qubits 1 place)
        sum (+ (ash (ldb (byte 1 k) number) bit)
               (ash (ldb (byte 1 (+ width k)) number) (+ bit qubits)))))

(defun %model-rows (model qubits)
  "The parts of MODEL on QUBITS qubits as conses (ROWS . PLACES), as %BEFORE-PARTS takes them."
  (loop for (noise . places) in (noise-model-parts model qubits)
        collect (cons (%rows-of (%table-of-noise noise)) places)))

(defun %way-to-model (model tables qubits)
  "How far MODEL is from TABLES, conses (TABLE . PLACES) of what samples show of some of QUBITS qubits: the largest |M|/2 for the difference M, rounded up to a millionth, and the places where it is."
  (let ((parts (%model-rows model qubits))
        (most -1)
        (worst '()))
    (loop for (table . places) in tables
          do (let ((squares 0)
                   (size (array-dimension table 0)))
               (dotimes (a size)
                 (let ((sum (first (%before-parts (%spread-product a places qubits) parts nil qubits))))
                   (dotimes (b size)
                     (incf squares (expt (- (gethash (%spread-product b places qubits) sum 0) (aref table a b)) 2)))))
               (when (> squares most)
                 (setf most squares
                       worst places))))
    (values (%millionths (/ (%root-above most) (* 2 +unit+))) worst)))

(defgeneric noise-model-excess (model samples &key chance empty most)
  (:documentation "How far SAMPLES of a whole system are from what MODEL says, over what chance allows. When the noise of a step is MODEL, this is above 1 with a probability of CHANCE at most, a rational between 0 and 1. So more than 1
refutes the model, and less proves nothing. A model from samples is never quite the noise, since it has their errors of chance. So with many more runs than it was made from it is refuted too. The second value is the list of the qubits where it is largest.
SAMPLES are as for SAMPLED-NOISE-MODEL, along any settings, but not those that MODEL was made from. For all products of Pauli matrices before and after the step that are on MOST qubits together at most, and that a setting shows, the
mean is compared. Settings with one axis for all, before and after, show what many qubits share with the fewest runs. EMPTY is samples without the step, as for SAMPLED-NOISE-MODEL. What they leave open is allowed for."))

(defmethod noise-model-excess ((model noise-model) (samples state-samples) &key (chance 1/1000) empty (most 3))
  "Compare each mean with the inequality of Hoeffding."
  (%check-chance chance)
  (unless (typep most '(integer 1))
    (%refuse most "the products are on 1 qubit or more"))
  (let* ((qubits (%check-system-samples samples))
         (parts (%model-rows model qubits))
         (sets (loop for places in (%sets-of qubits most) collect (cons places (%shown-entries samples places))))
         (tests (reduce #'+ sets :key (lambda (set) (length (rest set)))))
         (share (if empty (/ chance 2) chance))
         (factor (* 2 (%logarithm-above (/ (* 2 tests) share))))
         (readings (when empty
                     (unless (= qubits (%check-system-samples empty))
                       (%refuse empty "the samples of the empty quantum circuit are of another number of qubits"))
                     (%readings empty qubits share)))
         (said (make-hash-table))       ; what MODEL says about a product after the step, by its number
         (excess 0)
         (worst '()))
    (flet ((said (product)
             (or (gethash product said)
                 (setf (gethash product said) (%before-parts product parts readings qubits)))))
      (loop for (places . entries) in sets
            do (loop for (a b mean squares) in entries
                     do (destructuring-bind (sum . open) (said (%spread-product a places qubits))
                          (let* ((expected (/ (gethash (%spread-product b places qubits) sum 0) +unit+))
                                 (ratio (/ (abs (- mean expected))
                                           (+ open (%root-above (* factor squares))))))
                            (when (> ratio excess)
                              (setf excess ratio
                                    worst places)))))))
    (values (%millionths excess) worst)))

(defun %readings (empty qubits chance)
  "For each of QUBITS qubits what the samples EMPTY show of it, as the rows of its table, and for each row what no sum of the errors in it is above, but for the CHANCE for all."
  (let ((factor (* 2 (%logarithm-above (/ (* 2 12 qubits) chance)))))
    (coerce (loop for qubit below qubits
                  collect (let ((off (make-array 4 :initial-element 0)))
                            (loop for (a nil nil squares) in (%shown-entries empty (list qubit))
                                  do (incf (svref off a) (%root-above (* factor squares))))
                            (cons (%rows-of (%places-table empty nil (list qubit))) off)))
            'simple-vector)))

(defun %before-parts (product parts readings qubits)
  "A cons of the sum that PRODUCT, a number for QUBITS qubits, is before PARTS, conses (ROWS . PLACES), and then READINGS or NIL, and of a number that no term is off by more than."
  (let ((sum (make-hash-table))
        (open +slack+))
    (setf (gethash product sum) +unit+)
    (flet ((back (rows places)
             (multiple-value-bind (new lost) (%taken-back sum rows places qubits)
               (setf sum new)
               (incf open lost))))
      (when readings
        ;; The rows of the qubits are multiplied. With sizes S and errors E they are off by the product of S + E less that of S.
        (let ((sizes 1)
              (with-errors 1))
          (dolist (place (%places-of product qubits))
            (destructuring-bind (rows . off) (svref readings place)
              (let* ((bit (- qubits 1 place))
                     (row (+ (* 2 (ldb (byte 1 (+ bit qubits)) product)) (ldb (byte 1 bit) product)))
                     (size (/ (loop for (nil . entry) in (svref rows row) sum (abs entry)) +unit+)))
                (setf sizes (* sizes size)
                      with-errors (* with-errors (+ size (svref off row))))
                (back rows (list place)))))
          (incf open (- with-errors sizes))))
      (loop for (rows . places) in (reverse parts)
            do (back rows places)))
    (cons sum open)))
