;;;; src/samples/axes.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Samples along any axes, and of any prepared states. Each qubit has a list of axes, or of states, and all combinations of them have samples: that is a grid. The results are
;;;; then found with chances that are linear in the means of the products of Pauli matrices, and the matrix of that is a product with a small one for each qubit:
;;;;
;;;;   a qubit that is measured along the axis V is found as 0 with the chance (1 + V . R)/2, for the means R of X, Y and Z, and as 1 with the rest;
;;;;   a qubit that was prepared in the state with the three numbers S takes the means (1, R) of the state of Bell pairs to those of the results, 1 + S . R.
;;;;
;;;; So the means are found by least squares for each qubit: for each of x, y and z a weight for each axis, such that the weights times the axes add up to it. Weights are also what a run
;;;; adds, so the sum of their squares bounds how far off chance takes the means, as for x, y and z. docs/tomography.md has the proof.
;;;;
;;;; Vectors here have a number for each choice at every qubit, the choice at qubit 0 counting most. For the means the choices are 1, X, Y and Z.

(in-package #:blackfire/samples)

;;; One small matrix for each qubit

(defun %turned (vector matrices &optional (plus #'+) (times #'*))
  "VECTOR after each of MATRICES was applied at its own qubit. A matrix has a row for each choice afterwards, and a column for each before. PLUS and TIMES are the functions for the numbers."
  (dolist (matrix matrices vector)
    (destructuring-bind (rows columns) (array-dimensions matrix)
      ;; The first place is taken off in front, and the new one comes last, so after all of them the order is that of the qubits again.
      (let* ((rest (/ (length vector) columns))
             (next (make-array (* rest rows))))
        (dotimes (r rest)
          (dotimes (row rows)
            (let ((sum 0))
              (dotimes (column columns)
                (let ((factor (aref matrix row column))
                      (number (svref vector (+ (* column rest) r))))
                  (unless (or (eql 0 factor) (eql 0 number))
                    (setf sum (funcall plus sum (if (eql 1 factor) number (funcall times factor number)))))))
              (setf (svref next (+ (* r rows) row)) sum))))
        (setf vector next)))))

(defun %flipped (matrix)
  "MATRIX with rows and columns exchanged."
  (%tabulated (array-dimension matrix 1) (array-dimension matrix 0) (lambda (i j) (aref matrix j i))))

(defun %rank (vectors)
  "How many of the lists VECTORS of rationals, all of one length, are independent."
  (let ((rows '()))                     ; conses (PLACE . VECTOR), with a 1 at PLACE and 0 at that of those before
    (dolist (vector vectors (length rows))
      (loop for (place . row) in (reverse rows)
            for factor = (nth place vector)
            do (setf vector (mapcar (lambda (x y) (- x (* factor y))) vector row)))
      (let ((place (position 0 vector :test-not #'=)))
        (when place
          (push (cons place (let ((first (nth place vector))) (mapcar (lambda (x) (/ x first)) vector)))
                rows))))))

(defun %least-squares (rows)
  "The matrix B for which B times the matrix of ROWS, lists of rationals, is 1, and whose own rows are as short as can be. NIL when ROWS are too few or too much alike."
  (let* ((count (length rows))
         (width (length (first rows)))
         (matrix (make-array (list count width) :initial-contents rows))
         (inverse (%inverse-matrix (%tabulated width width (lambda (i j) (loop for k below count sum (* (aref matrix k i) (aref matrix k j))))))))
    (when inverse
      (%tabulated width count (lambda (i k) (loop for j below width sum (* (aref inverse i j) (aref matrix k j))))))))

;;; The grid

(defclass setting-grid ()
  ((prepared :initarg :prepared :reader %grid-prepared
             :documentation "How many qubits were prepared. They come first, and the others were measured.")
   (choices :initarg :choices :reader %grid-choices
            :documentation "A list for each qubit: conses (AXIS . BIT) for one that was prepared, and axes for one that was measured.")
   (rows :initarg :rows :reader %grid-rows
         :documentation "For each qubit the matrix that takes the means of 1, X, Y and Z to the chances of its choices, which for one that was measured are both bits along each axis.")
   (backs :initarg :backs :reader %grid-backs
          :documentation "For each qubit the matrix that takes shares in place of these chances to the means: the weights."))
  (:documentation "What was prepared and measured, when all combinations of some choices at each qubit were."))

(defun %signed-axis (axis bit)
  "The three numbers of AXIS, or for the BIT 1 those of its opposite."
  (if (zerop bit)
      (%axis-numbers axis)
      (mapcar #'- (%axis-numbers axis))))

(defun %plain-axes-p (samples)
  "True when SAMPLES have no other axes than x, y and z."
  (loop for context in (%samples-contexts samples) always (every #'keywordp (%context-axes context))))

(defun %check-plain-axes (samples what)
  "Signal an error that WHAT takes no others unless all axes of SAMPLES are x, y and z."
  (unless (%plain-axes-p samples)
    (%refuse samples "~A takes samples along x, y and z alone, and these have other axes" what)))

(defun %context-states (context prepared)
  "The numbers of the states that CONTEXT has a run for, the first PREPARED bits telling them. A run that is lost is one when they are counted."
  (loop for size across (%context-runs context prepared (typep context 'process-context))
        for state from 0
        unless (zerop size) collect state))

(defun %grid-of (samples prepared)
  "The SETTING-GRID of SAMPLES whose first PREPARED qubits were prepared, or NIL when all axes are x, y and z, and every state of theirs was prepared, for which there are shorter ways."
  (if (and (%plain-axes-p samples)
           (loop for context in (%samples-contexts samples)
                 always (or (zerop prepared) (= (ash 1 prepared) (length (%context-states context prepared))))))
      nil
      (%setting-grid samples prepared)))

(defun %prepared-choices (samples prepared)
  "For each of the first PREPARED qubits of SAMPLES the list of conses (AXIS . BIT) of the states that it was prepared in, in the order in which they come, and how many combinations of a state of all and a setting
there are."
  (let ((choices (make-list prepared :initial-element '()))
        (number 0))
    (dolist (context (%samples-contexts samples))
      (let ((axes (%context-axes context)))
        (dolist (state (%context-states context prepared))
          (incf number)
          (setf choices (loop for choice in choices
                              for axis in axes
                              for place downfrom (1- prepared)
                              collect (adjoin (cons axis (ldb (byte 1 place) state)) choice :test #'equal))))))
    (values (mapcar #'reverse choices) number)))

(defun %setting-grid (samples prepared)
  "%GRID-OF for any axes. Signal an UNDETERMINED-STATE error when a combination is missing, or when the axes or states of a qubit don't tell everything."
  (multiple-value-bind (states number) (%prepared-choices samples prepared)
    (let* ((axes (nthcdr prepared (%axes-by-qubit samples)))
           (all (* (reduce #'* states :key #'length) (reduce #'* axes :key #'length))))
      (flet ((lack (control &rest arguments)
               (error 'undetermined-state :operation samples :reason (apply #'format nil control arguments))))
        (unless (= all number)
          (lack "~D of the ~D combinations of the prepared states and the axes of all qubits have no run, and with other axes than x, y and z, or fewer states, each is needed" (- all number) all))
        (loop for qubit from 0
              for choice in (append states axes)
              for prepared-p = (< qubit prepared)
              for vectors = (if prepared-p
                                (loop for (axis . bit) in choice collect (cons 1 (%signed-axis axis bit)))
                                (mapcar #'%axis-numbers choice))
              for back = (or (%least-squares vectors)
                             (lack "the ~:[axes~;prepared states~] of qubit ~D leave something open: it takes ~:*~:*~:[three axes that are in no plane~;four states that are in no plane~]" prepared-p qubit))
              collect (if prepared-p
                          (make-array (list (length vectors) 4) :initial-contents vectors)
                          (make-array (list (* 2 (length choice)) 4)
                                      :initial-contents (loop for axis in choice
                                                              append (loop for bit below 2
                                                                           collect (loop for x in (cons 1 (%signed-axis axis bit)) collect (/ x 2))))))
                into rows
              collect (if prepared-p
                          back
                          (%tabulated 4 (* 2 (length choice))
                                      (lambda (product column)
                                        (multiple-value-bind (axis bit) (floor column 2)
                                          (cond ((zerop product) (/ (length choice)))
                                                ((zerop bit) (aref back (1- product) axis))
                                                (t (- (aref back (1- product) axis))))))))
                into backs
              finally (return (make-instance 'setting-grid :prepared prepared :choices (append states axes) :rows rows :backs backs)))))))

(defun %grid-size (grid)
  "How many numbers a vector of the choices of GRID has."
  (reduce #'* (%grid-rows grid) :key (lambda (matrix) (array-dimension matrix 0))))

(defun %grid-places (context grid)
  "The vector of the place of each list of bits of CONTEXT among the choices of GRID, or NIL for bits that were not prepared."
  (let* ((axes (%context-axes context))
         (width (length axes))
         (places (make-array (ash 1 width))))
    (dotimes (bits (length places) places)
      (setf (svref places bits)
            (loop with place = 0
                  for axis in axes
                  for choice in (%grid-choices grid)
                  for matrix in (%grid-rows grid)
                  for qubit from 0
                  for bit = (ldb (byte 1 (- width qubit 1)) bits)
                  for own = (if (< qubit (%grid-prepared grid))
                                (position (cons axis bit) choice :test #'equal)
                                (+ bit (* 2 (position axis choice :test #'equal))))
                  unless own return nil
                  do (setf place (+ own (* place (array-dimension matrix 0))))
                  finally (return place))))))

;;; The means

(defun %product-masks (number qubits)
  "The bits X and Z of the product of Pauli matrices with the NUMBER, whose digits to the base 4 are 0 to 3 for 1, X, Y and Z, on QUBITS qubits."
  (let ((x 0)
        (z 0))
    (loop for place from (1- qubits) downto 0
          for digit = (ldb (byte 2 (* 2 place)) number)
          do (setf x (+ x x (if (<= 1 digit 2) 1 0))
                   z (+ z z (if (<= 2 digit) 1 0))))
    (values x z)))

(defun %set-weights (context grid state)
  "The vector with a number for each set of the qubits that were measured: the sum of the squares of the weights that the mean of the product of its bits has in all means, for the runs of CONTEXT from the STATE with
this number."
  (let* ((axes (%context-axes context))
         (prepared (%grid-prepared grid))
         (factor 1)
         (pairs '()))                   ; for each qubit that was measured, the last one first, conses of the squares for a set without it and with it
    (loop for axis in axes
          for qubit from 0
          for choice in (%grid-choices grid)
          for back in (%grid-backs grid)
          do (flet ((square (products column) (loop for product in products sum (expt (aref back product column) 2))))
               (if (< qubit prepared)
                   (let ((bit (ldb (byte 1 (- prepared qubit 1)) state)))
                     (setf factor (* factor (square '(0 1 2 3) (position (cons axis bit) choice :test #'equal)))))
                   (let ((column (* 2 (position axis choice :test #'equal))))
                     (push (cons (square '(0) column) (square '(1 2 3) column)) pairs)))))
    (coerce (loop for set below (ash 1 (- (length axes) prepared))
                  collect (loop with product = factor
                                for (without . with) in pairs
                                for place from 0
                                do (setf product (* product (if (logbitp place set) with without)))
                                finally (return product)))
            'simple-vector)))

(defconstant +share-bits+ 96
  "The binary digits after the point of a share of runs. Numbers of runs that all differ would make fractions of any length.")

(defun %shares-by-state (context prepared readout)
  "The vector of the share that each list of bits of CONTEXT has in the runs of its prepared state, which the first PREPARED bits tell, corrected by READOUT unless it is NIL, and the vector of how many runs each of
these states had. Lost runs are among them when they are counted."
  (let* ((sizes (%context-runs context prepared (%lost-count-p context readout)))
         (shares (make-array (ash 1 (length (%context-axes context))) :initial-element 0))
         (results (/ (length shares) (length sizes))))
    (loop for (bits . count) in (%context-counts context)
          for number = (%bits-number bits)
          do (setf (svref shares number) (/ count (svref sizes (floor number results)))))
    (when readout
      (%correct shares readout))
    (values shares sizes)))

(defun %grid-means (samples grid readout)
  "%SEEN-MEANS for SAMPLES with the SETTING-GRID GRID: least squares for each qubit."
  (let* ((qubits (%samples-qubits samples))
         (prepared (%grid-prepared grid))
         (dimension (ash 1 qubits))
         (results (ash 1 (- qubits prepared)))
         (shares (make-array (%grid-size grid) :initial-element 0))
         (rows (make-array dimension))
         (spread 0))
    (dolist (context (%samples-contexts samples))
      (multiple-value-bind (own sizes) (%shares-by-state context prepared readout)
        (loop for share across own
              for place across (%grid-places context grid)
              when place do (setf (svref shares place) (values (round (* share (ash 1 +share-bits+))))))
        (loop with ranges = (%mean-ranges readout results (%lost-count-p context readout))
              for size across sizes
              for state from 0
              unless (zerop size)
                do (incf spread (/ (loop for weight across (%set-weights context grid state)
                                         for range across ranges
                                         for set from 0
                                         ;; The trace of a state is known, though counts that are corrected for lost runs give it with an error.
                                         unless (and (zerop prepared) (zerop set))
                                           sum (* weight range range))
                                   (* 4 size))))))
    (let ((means (%turned shares (%grid-backs grid))))
      (dotimes (x dimension)
        (setf (svref rows x) (make-array dimension)))
      (dotimes (number (length means))
        (multiple-value-bind (x z) (%product-masks number qubits)
          (setf (svref (svref rows x) z) (/ (svref means number) (ash 1 +share-bits+))))))
    (when (zerop prepared)
      (setf (svref (svref rows 0) 0) 1))
    ;; Each share is rounded by half of the last digit at most. The root of a sum of squares doesn't grow by more than the product of those of all weights of each qubit.
    (let ((rounding (/ (%root-above (* (length shares)
                                       (reduce #'* (%grid-backs grid)
                                               :key (lambda (matrix) (loop for k below (array-total-size matrix) sum (expt (row-major-aref matrix k) 2))))))
                       (ash 1 (1+ +share-bits+)))))
      (make-instance 'seen-means :dimension dimension :rows rows
                                 :spread (expt (+ (%root-above spread) rounding) 2)))))

(defun %grid-bias-factors (grid)
  "For each qubit of GRID that was measured the sizes of the weights, added up over the axes, for each of x, y and z, as a list. They are 1 when the axes are x, y and z."
  (loop for back in (nthcdr (%grid-prepared grid) (%grid-backs grid))
        collect (loop for product from 1 to 3
                      collect (loop for column below (array-dimension back 1) by 2 sum (abs (aref back product column))))))

(defun %grid-through-weights (context grid)
  "The weight that the share of the runs of CONTEXT that get through has in the whole, for each of the prepared states, as a vector. It is 0 for those that weren't prepared."
  (let* ((prepared (%grid-prepared grid))
         (share (/ (reduce #'* (nthcdr prepared (%grid-choices grid)) :key #'length)))
         (weights (make-array (ash 1 prepared))))
    (dotimes (state (length weights) weights)
      (setf (svref weights state)
            (loop with weight = share
                  for axis in (%context-axes context)
                  for qubit below prepared
                  for choice in (%grid-choices grid)
                  for back in (%grid-backs grid)
                  for place = (position (cons axis (ldb (byte 1 (- prepared qubit 1)) state)) choice :test #'equal)
                  unless place return 0
                  do (setf weight (* weight (aref back 0 place)))
                  finally (return weight))))))

(defun %same-grid-p (first second)
  "True when FIRST and SECOND, grids or NIL for that of x, y and z, have the same states and axes at each qubit."
  (if (and first second)
      (every (lambda (one other)
               (and (subsetp one other :test #'equal) (subsetp other one :test #'equal)))
             (%grid-choices first) (%grid-choices second))
      (eq first second)))

;;; Some settings of any axes, and a given state

(defun %means-of-state (matrix plus minus times)
  "The vector of the means of all products of Pauli matrices in the state with the density MATRIX, for its numbers and the functions PLUS, MINUS and TIMES of them."
  (let* ((dimension (array-dimension matrix 0))
         (qubits (1- (integer-length dimension)))
         (sums (make-array dimension))
         (means (make-array (* dimension dimension))))
    (dotimes (x dimension)
      (setf (svref sums x)
            (%sign-sums (coerce (loop for j below dimension collect (aref matrix j (logxor j x))) 'simple-vector) plus minus)))
    (dotimes (number (length means) means)
      (multiple-value-bind (x z) (%product-masks number qubits)
        (setf (svref means number) (funcall times (%product-phase x z) (svref (svref sums x) z)))))))

(defun %other-differences (matrix samples plus minus times)
  "The sum of the squares of the differences between the means of products of bits that SAMPLES show and those in the state with the density MATRIX, and a bound on the sum of the variances of the first ones. A product
along the same axes of the same qubits counts once, with the mean of all settings that have it. PLUS, MINUS and TIMES are the functions for the numbers of MATRIX."
  (let ((means (%means-of-state matrix plus minus times))
        (products (make-hash-table :test 'equal)) ; from the list of axes, NIL for a qubit without, to a list of the sum, that of the variances, how many settings, and the true mean
        (sum 0)
        (spread 0))
    (dolist (context (%samples-contexts samples))
      (let* ((axes (%context-axes context))
             (width (length axes))
             (true (%turned means
                            (loop for axis in axes
                                  collect (make-array '(2 4) :initial-contents (list '(1 0 0 0) (cons 0 (%axis-numbers axis)))))
                            plus times)))
        (multiple-value-bind (seen variances) (%context-means context)
          (loop for set from 1 below (ash 1 width)
                do (let* ((key (loop for axis in axes
                                     for place downfrom (1- width)
                                     collect (if (logbitp place set) axis nil)))
                          (entry (or (gethash key products)
                                     (setf (gethash key products) (list 0 0 0 (svref true set))))))
                     (incf (first entry) (svref seen set))
                     (incf (second entry) (svref variances set))
                     (incf (third entry)))))))
    (loop for (seen variances number true) being the hash-values of products
          do (let ((difference (funcall minus (/ seen number) true)))
               (setf sum (funcall plus sum (funcall times difference difference)))
               (incf spread (/ variances number number))))
    (values sum spread)))
