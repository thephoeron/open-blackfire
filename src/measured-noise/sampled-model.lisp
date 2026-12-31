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
  "The table that SAMPLES of a whole system show for the qubits in the list PLACES, divided by what the samples EMPTY show for them, if these are not NIL."
  (flet ((seen (samples)
           (let ((qubits (floor (%samples-qubits samples) 2)))
             (%seen-table (part-samples samples (append places (loop for place in places collect (+ qubits place))))
                          (length places)))))
    (if empty
        (%divide-tables (seen samples) (seen empty) samples)
        (values (seen samples)))))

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

(defun %natural-logarithm (number)
  "Nearly the natural logarithm of the rational NUMBER above 0."
  (if (< number 1)
      (- (%logarithm-above (/ number)))
      (%logarithm-above number)))

(defun %decay (number)
  "Nearly e to the power of -NUMBER, for a rational NUMBER from 0 to 100, in units of 2^-48."
  (flet ((short (x) (/ (round (* x +unit+ +unit+)) (* +unit+ +unit+))))
    (let* ((x (short (/ number 256)))
           (power (loop for k from 0 to 16
                        for term = 1 then (short (/ (* term (- x)) k))
                        sum term)))
      (loop repeat 8 do (setf power (short (* power power))))
      (values (round (* power +unit+))))))

(defun %shared-numbers (table)
  "For the noise of TABLE on two qubits, two lists for the *SHARED-PRODUCTS*: the rate of errors by each, and the angle of a small turn about each, in units of 2^-48.
Errors by A with the rate H keep the products that commute with A, and take the others times e to the power of -2 H. So rates add up in the logarithms, and what each qubit has by itself adds nothing here.
A turn by the angle W about A takes a product B of the others to cos(W) B + sin(W) C, for C = -i A B."
  (loop with logarithms = (let ((logarithms (make-array 16)))
                            ;; An entry that isn't above 0 is chance, or noise that is no small noise.
                            (dotimes (b 16 logarithms)
                              (setf (svref logarithms b) (%natural-logarithm (max 1/1024 (/ (aref table b b) +unit+))))))
        for a in *shared-products*
        collect (let ((sum 0))
                  (dotimes (b 16 (* +unit+ (/ sum 16)))
                    (if (%commute-p a b 4) (incf sum (svref logarithms b)) (decf sum (svref logarithms b)))))
          into rates
        collect (let ((sum 0))
                  (dotimes (b 16 (/ sum 8))
                    (unless (%commute-p a b 4)
                      (multiple-value-bind (c power) (%product-of-products a b 4)
                        ;; -i times i^POWER is 1 or -1.
                        (if (= 1 power) (incf sum (aref table c b)) (decf sum (aref table c b)))))))
          into angles
        finally (return (values rates angles))))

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

(defun %error-chances (rates)
  "The chance of an error by each of the 16 products of two Pauli matrices, in units of 2^-48, when errors by the *SHARED-PRODUCTS* come with RATES, each by itself."
  (let ((kept (make-array 16))
        (chances (make-array 16)))
    (dotimes (b 16)
      (setf (svref kept b) (%decay (/ (* 2 (loop for rate in rates
                                                 for a in *shared-products*
                                                 unless (%commute-p a b 4) sum rate))
                                      +unit+))))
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

(defun %without-own (table first second samples)
  "What is left of the TABLE of two qubits when the noise that comes before, with the table FIRST on the first and SECOND on the other, is divided out."
  (%transposed (%divide-tables (%transposed table) (%transposed (%side-by-side first second)) samples)))

(defun %shared-noise (table first second samples)
  "Conses (W . V) of the noise that two qubits share, for the TABLE of both, and FIRST and SECOND of each by itself."
  (multiple-value-bind (wanted-rates wanted-angles) (%shared-numbers (%without-own table first second samples))
    (let ((rates (loop for rate in wanted-rates collect (max 0 rate)))
          (angles wanted-angles))
      ;; Rates alone would be right at once. But a turn also makes the numbers smaller, as errors do. So both are moved until noise that is made of them shows the wanted ones.
      (loop repeat 12
            for made = (%table-of-pairs (%shared-pairs rates angles))
            do (multiple-value-bind (found-rates found-angles)
                   (%shared-numbers (%without-own made (%part-table made 0) (%part-table made 1) samples))
                 (flet ((moved (numbers wanted found)
                          (loop for number in numbers for x in wanted for y in found collect (round (+ number (- x y))))))
                   (let ((new-rates (loop for rate in (moved rates wanted-rates found-rates) collect (max 0 rate)))
                         (new-angles (moved angles wanted-angles found-angles)))
                     (when (loop for new in (append new-rates new-angles)
                                 for old in (append rates angles)
                                 always (< (abs (- new old)) (expt 2 20)))
                       (return))
                     (setf rates new-rates
                           angles new-angles)))))
      (%shared-pairs rates angles))))

;;; The model

(defun %check-system-samples (samples)
  "The number of qubits of the system that SAMPLES are of."
  (unless (typep samples 'state-samples)
    (%refuse samples "samples are what MAKE-STATE-SAMPLES returns"))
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
    (let* ((single (coerce (loop for qubit below qubits collect (%places-table samples empty (list qubit))) 'simple-vector))
           (own (copy-seq single))
           (shared (loop for (a b) in pairs
                         collect (%shared-noise (%places-table samples empty (list a b)) (svref single a) (svref single b) samples))))
      (loop for pair in pairs
            for noise in shared
            for table = (%table-of-pairs noise)
            do (loop for qubit in pair
                     for place from 0
                     do (setf (svref own qubit) (%divide-tables (svref own qubit) (%part-table table place) samples))))
      (flet ((part (pairs qubits)
               (%noise-of-outcomes (%short-noise pairs (expt 2 qubits) digits) qubits :bound 1)))
        (make-noise-model
         :parts (append (loop for table across own
                              for qubit from 0
                              collect (list (part (%nearest-outcomes (%state-of-table table)) 1) qubit))
                        (loop for pair in pairs
                              for noise in shared
                              collect (cons (part noise 2) pair))))))))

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
      (multiple-value-bind (means share) (%context-means context width)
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
                    (incf (fourth entry) share)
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
         (parts (loop for (noise . places) in (noise-model-parts model qubits)
                      collect (cons (%rows-of (%table-of-noise noise)) places)))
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
