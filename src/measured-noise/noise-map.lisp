;;;; src/measured-noise/noise-map.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Processes and noise as operations. A QUANTUM-PROCESS is a QUANTUM-OPERATION, so it runs in every quantum circuit as the noise by name
;;;; does. It is never a gate, even when only one thing can happen, as for a turn that goes too far, since nothing undoes it. There are two kinds. A NOISE-MAP is noise, which takes no time of its
;;;; own. Any other QUANTUM-PROCESS is a step of a program together with its noise, such as a gate that was measured, and takes the time of a gate.
;;;;
;;;; A process on N qubits, which have the dimension D = 2^N, is also one matrix of 16^N entries. With R as a list of its entries row
;;;; by row, the row (I, J) and the column (K, L) say how much of the entry (K, L) before goes into the entry (I, J) after. For the outcomes (W . K)
;;;; it is the sum of W K (x) conjugate K. The same entries in another order, with the row (K, I) and the column (L, J), are the Choi matrix, and that over D is
;;;; the state that the noise leaves when it acts on one half of N Bell pairs. It has no negative eigenvalue exactly when there are outcomes.

(in-package #:blackfire/noise)

(defclass quantum-process (quantum-operation)
  ((matrix :initform nil
           :documentation "What NOISE-MAP-MATRIX returns, or NIL before anyone asks.")
   (found-maps :initform nil
               :documentation "The outcomes of a process that was made from its matrix alone, or NIL before anyone asks.")
   (bound :initarg :bound :initform 0
          :documentation "The first value of NOISE-MAP-BOUND.")
   (sources :initarg :sources :initform '() :reader %operation-sources
            :documentation "A list of conses (CHANCE), one for each set of samples."))
  (:documentation "What a step of a program does to some qubits, its noise included, as a list of outcomes. In a program it takes a step as a gate does, so the noise of a system comes after it. Nothing
undoes it, and it can't have a control. It is an operation, so an instance is a name of itself in a quantum circuit, as in (PROCESS 0 1). Make instances with MAKE-QUANTUM-PROCESS, or from samples
with SAMPLED-QUANTUM-PROCESS. What is said of noise maps holds for processes, but for the step."))

(defclass noise-map (quantum-process)
  ()
  (:documentation "Noise on some qubits: what it can do to them, as a list of outcomes. It is an operation, so an
instance is a name of itself in a quantum circuit, as in (NOISE 0 1). Make instances with MAKE-NOISE-MAP."))

(defgeneric make-noise-map (noise &key bound chance)
  (:documentation "The NOISE-MAP of NOISE: a name with its parameters, such as (:DAMP 19/100), or (:DEPOLARIZE 1/50 2) for
two qubits, a QUANTUM-OPERATION, a QUANTUM-PROCESS included, a list of outcomes as MAKE-QUANTUM-OPERATION takes it, or the matrix that NOISE-MAP-MATRIX returns. A noise map is
returned as it is when no other argument is given, and a QUANTUM-PROCESS keeps its bound. A gate is noise too, such as a turn that a machine adds. BOUND is a rational that says how far off the
noise can be because it was found from samples, as NOISE-MAP-BOUND has it, and CHANCE a rational from 0 up to 1, the chance that this is wrong. Signals an
OPERATION-ERROR when NOISE is none of these, or is not exact."))

(defgeneric noise-map-bound (noise-map)
  (:documentation "The most that the trace distance can be between the state that NOISE-MAP leaves of Bell pairs when it acts on one half of
each, and the one that the true noise leaves, because NOISE-MAP was found from a finite number of samples, and as the second value the chance that this is
wrong. Both are 0 for noise that is given. The probability of anything that a run finds is off by at most the dimension times the bound for each time that
the noise is done, which QUANTUM-REGISTER-SAMPLING-BOUND adds up."))

(defgeneric noise-map-matrix (noise-map)
  (:documentation "The one matrix of NOISE-MAP on N qubits, N at most 4: with a density matrix as the list of its entries, row by row, it takes the one before to the one
after. It has 4^N rows and columns, as a fresh array of exact numbers."))

(defmethod noise-map-bound ((noise-map quantum-process))
  "The slot, and the sum of the chances."
  (with-slots (bound sources) noise-map
    (values bound (min 1 (reduce #'+ sources :key #'car)))))

(defmethod %operation-sampling-bound ((operation quantum-process))
  "The dimension times the bound."
  (* (expt 2 (quantum-operation-qubits operation)) (slot-value operation 'bound)))

;;; What noise is made of

(defun %noise-of (operation bound sources &optional (kind 'noise-map))
  "The process of the class KIND with the outcomes of the quantum OPERATION, and with BOUND and SOURCES."
  (make-instance kind :qubits (quantum-operation-qubits operation) :maps (quantum-operation-maps operation)
                            :bound bound :sources sources))

(defun %check-bound (bound chance)
  "The list of sources for CHANCE, if BOUND and CHANCE are what MAKE-NOISE-MAP takes."
  (unless (and (typep bound '(rational 0)) (typep chance '(rational 0 (1))))
    (%refuse (list bound chance) "the bound is a rational from 0, and the chance that it is wrong one from 0 up to 1"))
  (if (zerop chance) '() (list (list chance))))

(defmethod make-noise-map (noise &key bound chance)
  "Refuse NOISE."
  (declare (ignore bound chance))
  (%refuse noise "noise is a list of a name and its parameters, a quantum operation, a list of outcomes, or a matrix"))

(defmethod make-noise-map ((noise noise-map) &key (bound 0 bound-p) (chance 0 chance-p))
  "NOISE itself, or the same outcomes with BOUND and CHANCE."
  (if (or bound-p chance-p)
      (%noise-of noise bound (%check-bound bound chance))
      noise))

(defmethod make-noise-map ((noise quantum-process) &key (bound 0 bound-p) (chance 0 chance-p))
  "The same process as noise, with its own bound unless there is another."
  (%process-as 'noise-map noise (or bound-p chance-p) bound chance))

(defmethod make-noise-map ((noise quantum-operation) &key (bound 0) (chance 0))
  "The same outcomes."
  (%noise-of noise bound (%check-bound bound chance)))

(defmethod make-noise-map ((noise gate) &key bound chance)
  "The one outcome, unless NOISE stands for another gate."
  (declare (ignore bound chance))
  (unless (zerop (gate-error-bound noise))
    (%refuse noise "noise has to be exact, and this gate stands for another one: give an exact angle"))
  (call-next-method))

(defmethod make-noise-map ((noise list) &rest options &key bound chance)
  "A name with its parameters, or outcomes."
  (declare (ignore bound chance))
  (unless (and noise (%proper-list-p noise))
    (%refuse noise "noise is a list of a name and its parameters, or a list of outcomes"))
  (apply #'make-noise-map
         (if (consp (first noise))
             (make-quantum-operation noise)
             (apply #'find-operation noise))
         options))

(defmethod make-noise-map ((noise array) &rest options &key bound chance)
  "Outcomes that have the matrix NOISE."
  (declare (ignore bound chance))
  (let* ((size (and (= 2 (array-rank noise)) (array-dimension noise 0)))
         (width (and size (1- (integer-length size)))))
    (unless (and size (= size (array-dimension noise 1)) (plusp width) (evenp width) (= size (ash 1 width)))
      (%refuse noise "the matrix of noise on N qubits has 4^N rows and columns, for N from 1"))
    (%check-exact-entries noise)
    (apply #'make-noise-map
           (make-quantum-operation (or (%outcomes-of-matrix noise)
                                       (%refuse noise "it is the matrix of no noise: no outcomes have it")))
           options)))

(defun %process-as (kind process new-p bound chance)
  "PROCESS as an instance of the class KIND, with BOUND and CHANCE if NEW-P is true, and with those that it has otherwise."
  (with-slots (matrix found-maps (own bound) (own-sources sources) (own-maps maps)) process
    (let ((new (make-instance kind :qubits (quantum-operation-qubits process) :maps own-maps
                                   :bound (if new-p bound own)
                                   :sources (if new-p (%check-bound bound chance) own-sources))))
      (setf (slot-value new 'matrix) matrix
            (slot-value new 'found-maps) found-maps)
      new)))

(defun %outcomes (noise)
  "The outcomes of the quantum operation NOISE, as a list of conses (WEIGHT . MATRIX)."
  (loop with qubits = (quantum-operation-qubits noise)
        for (weight . map) in (quantum-operation-maps noise)
        collect (cons weight (%terms-matrix (linear-map-terms map) qubits))))

(defun %noise-of-outcomes (outcomes qubits &key (bound 0) sources (kind 'noise-map))
  "The process of the class KIND on QUBITS qubits with OUTCOMES, conses (WEIGHT . MATRIX), which are known to be one."
  (%noise-of (%operation-of qubits outcomes) bound sources kind))

(defun %noise-of-matrix (matrix qubits bound sources &optional (kind 'noise-map))
  "The process of the class KIND on QUBITS qubits with the one MATRIX, which is known to be that of one. Its outcomes are found when they are needed, since their numbers are
much longer than those of MATRIX."
  (let ((noise-map (make-instance kind :qubits qubits :maps '() :bound bound :sources sources)))
    (setf (slot-value noise-map 'matrix) matrix)
    noise-map))

(defmethod quantum-operation-maps ((operation quantum-process))
  "The outcomes, which are found from the matrix if that came first."
  (or (call-next-method)
      (with-slots (matrix found-maps) operation
        (or found-maps
            (setf found-maps (quantum-operation-maps (%operation-of (quantum-operation-qubits operation)
                                                                    (%outcomes-of-matrix matrix))))))))

(defmethod print-object ((noise-map quantum-process) stream)
  "Print the number of qubits, and the bound if there is one."
  (print-unreadable-object (noise-map stream :type t :identity t)
    (with-slots (bound) noise-map
      (format stream "on ~D qubit~:P~:[, off by ~,6F at most~;~]" (quantum-operation-qubits noise-map) (zerop bound) bound))))

;;; The one matrix, and back

(defun %entries (matrix)
  "The entries of MATRIX that are not 0, as a list of lists (ROW COLUMN NUMBER)."
  (loop for i below (array-dimension matrix 0)
        append (loop for j below (array-dimension matrix 1)
                     for entry = (aref matrix i j)
                     unless (%zero-p entry) collect (list i j entry))))

(defun %times-outcomes (outcomes matrix)
  "The product of the one matrix of OUTCOMES, conses (WEIGHT . MATRIX), and MATRIX, or that matrix itself when MATRIX is NIL."
  (let* ((dimension (array-dimension (cdr (first outcomes)) 0))
         (size (* dimension dimension))
         (columns (if matrix (array-dimension matrix 1) size))
         (product (make-array (list size columns) :initial-element 0)))
    (flet ((add (number row from)
             ;; NUMBER times the row FROM of MATRIX
             (if matrix
                 (dotimes (column columns)
                   (let ((entry (aref matrix from column)))
                     (unless (%zero-p entry)
                       (setf (aref product row column)
                             (exact-sum (aref product row column) (exact-product number entry))))))
                 (setf (aref product row from) (exact-sum (aref product row from) number)))))
      (loop for (weight . outcome) in outcomes
            for entries = (%entries outcome)
            do (loop for (i k x) in entries
                     for first = (exact-product weight x)
                     do (loop for (j l y) in entries
                              do (add (exact-product first (exact-conjugate y))
                                      (+ (* dimension i) j)
                                      (+ (* dimension k) l))))))
    product))

(defmethod noise-map-matrix ((noise-map quantum-process))
  "Make it once, and return a copy."
  (when (> (quantum-operation-qubits noise-map) 4)
    (%refuse noise-map "its matrix would have 16^~D entries, and 4 qubits are the most" (quantum-operation-qubits noise-map)))
  (with-slots (matrix) noise-map
    (unless matrix
      (setf matrix (%times-outcomes (%outcomes noise-map) nil)))
    (%times 1 matrix)))

(defun %reshuffled (matrix)
  "The Choi matrix of the one MATRIX of some noise, whose rows (K, I) have the qubits before the noise first."
  (let* ((size (array-dimension matrix 0))
         (dimension (isqrt size)))
    (%tabulated size size
                (lambda (row column)
                  (multiple-value-bind (k i) (floor row dimension)
                    (multiple-value-bind (l j) (floor column dimension)
                      (aref matrix (+ (* dimension i) j) (+ (* dimension k) l))))))))

(defun %weights-and-vectors (matrix)
  "The Hermitian MATRIX as a list of conses (W . V) of a positive number and a vector: the sum of W V V* is MATRIX. Eliminate one row after another, which takes
no roots. The second value is false when MATRIX has a negative eigenvalue or is not Hermitian, so that there is no such list."
  (let ((size (array-dimension matrix 0))
        (rest (%times 1 matrix))
        (pairs '()))
    (unless (dotimes (i size t)
              (unless (loop for j to i
                            always (exact-equal-p (aref matrix i j) (exact-conjugate (aref matrix j i))))
                (return nil)))
      (return-from %weights-and-vectors (values '() nil)))
    (dotimes (k size (values (reverse pairs) t))
      (let* ((pivot (aref rest k k))
             (sign (exact-sign pivot)))
        (cond ((plusp sign)
               (let ((vector (make-array size :initial-element 0)))
                 (loop for i from k below size
                       do (setf (svref vector i) (exact-quotient (aref rest i k) pivot)))
                 (push (cons pivot vector) pairs)
                 (loop for i from k below size
                       for number = (exact-product pivot (svref vector i))
                       unless (%zero-p number)
                         do (loop for j from k below size
                                  do (setf (aref rest i j)
                                           (exact-difference (aref rest i j)
                                                             (exact-product number (exact-conjugate (svref vector j)))))))))
              ((or (minusp sign)
                   (loop for j from k below size thereis (not (%zero-p (aref rest k j)))))
               (return (values '() nil))))))))

(defun %outcomes-of-matrix (matrix)
  "Outcomes, conses (WEIGHT . MATRIX), whose one matrix is MATRIX, or NIL when there are none."
  (loop with dimension = (isqrt (array-dimension matrix 0))
        for (weight . vector) in (%weights-and-vectors (%reshuffled matrix))
        collect (cons weight
                      (let ((vector vector))
                        (%tabulated dimension dimension (lambda (i k) (svref vector (+ (* dimension k) i))))))))

;;; Two noise maps, and more

(defun %check-same-qubits (first second)
  "Signal an error unless the noise maps FIRST and SECOND have as many qubits."
  (unless (= (quantum-operation-qubits first) (quantum-operation-qubits second))
    (%refuse second "it has ~D qubit~:P, and the other noise ~D" (quantum-operation-qubits second) (quantum-operation-qubits first))))

(defgeneric noise-maps-equal-p (first second)
  (:documentation "True if the noise maps FIRST and SECOND do the same to every state, exactly, whatever their outcomes are. Their bounds don't count.")
  (:method ((first quantum-process) (second quantum-process))
    "Compare the matrices."
    (%check-same-qubits first second)
    (%same-matrix-p (noise-map-matrix first) (noise-map-matrix second))))

(defun %rational-above (number)
  "A rational that is not below the exact real NUMBER, by less than 2^-60 times its part with the root of 2."
  (let ((root-part (exact-root-part number)))
    (+ (exact-rational-part number)
       (if (minusp root-part)
           (* root-part (- (%root-above 2) (expt 2 -62)))
           (* root-part (%root-above 2))))))

(defun %squared-length (matrix)
  "A rational that the sum of the squared absolute values of the entries of the exact MATRIX is not above."
  (%rational-above (%sum (loop for k below (array-total-size matrix)
                               for entry = (row-major-aref matrix k)
                               unless (%zero-p entry)
                                 collect (exact-product entry (exact-conjugate entry))))))

(defun %millionths (number)
  "The rational NUMBER, rounded up to a millionth."
  (/ (ceiling (* 1000000 number)) 1000000))

(defgeneric noise-map-distance (first second)
  (:documentation "A rational that the trace distance of the states that the noise maps FIRST and SECOND leave of Bell pairs, of which they act on one half each, is
not above. It is 0 when they are equal, and no program that has one in place of the other in one place gives a probability that is off by more than the dimension times
that. The bounds of both, if they come from samples, are to be added.")
  (:method ((first quantum-process) (second quantum-process))
    "Half the length of the difference of the matrices. The Choi matrix has the same entries. Its trace norm is at most the length times the root of the number D^2 of
its rows, and the state is this matrix over D."
    (%check-same-qubits first second)
    (let ((square (%squared-length (%combined 1 (noise-map-matrix first) -1 (noise-map-matrix second)))))
      (if (zerop square) 0 (%millionths (/ (%root-above square) 2))))))

(defun %takes-step-p (operation)
  "True when the quantum operation OPERATION is a gate, or a process that is no noise, so that it takes a step of a program."
  (or (typep operation 'gate)
      (and (typep operation 'quantum-process) (not (typep operation 'noise-map)))))

(defun %folded-bound (bound noise)
  "What BOUND, that of some noise, is after the quantum operation NOISE."
  (%bound-after bound (%operation-sampling-bound noise)))

(defgeneric compose-noise-maps (first &rest more)
  (:documentation "The noise map that does FIRST and then each of MORE, all on the same qubits, and has as few outcomes as there can be. They are found when the noise is done to a state. Its bound follows from theirs.
When one of them is a QUANTUM-PROCESS that takes a step, the result is one too.")
  (:method ((first quantum-process) &rest more)
    "The product of the matrices."
    (dolist (next more)
      (unless (typep next 'quantum-process)
        (%refuse next "it is no noise map and no process: make one with MAKE-NOISE-MAP or MAKE-QUANTUM-PROCESS"))
      (%check-same-qubits first next))
    (let ((matrix (noise-map-matrix first))
          (bound (slot-value first 'bound))
          (sources (%operation-sources first)))
      (dolist (next more)
        (setf matrix (%times-outcomes (%outcomes next) matrix)
              bound (%folded-bound bound next)
              sources (union sources (%operation-sources next) :test #'eq)))
      (%noise-of-matrix matrix (quantum-operation-qubits first) (%millionths bound) sources
                        (if (some #'%takes-step-p (cons first more)) 'quantum-process 'noise-map)))))

(defun quantum-circuit-noise-map (quantum-circuit qubits)
  "What the operations of the list QUANTUM-CIRCUIT, gates, processes and noise, do to QUBITS qubits, 3 at most, as one noise map. So a program with its noise can be
compared with another, or be the noise of a step. Signals an OPERATION-ERROR when an operation is malformed, or a gate stands for another one."
  (%check-count qubits)
  (unless (%proper-list-p quantum-circuit)
    (%refuse quantum-circuit "a quantum circuit is a list of operations"))
  (when (> qubits 3)
    (%refuse quantum-circuit "one matrix for ~D qubits would have 16^~:*~D entries, and 3 qubits are the most" qubits))
  (let ((matrix (%unit-matrix (expt 4 qubits)))
        (bound 0)
        (sources '()))
    (dolist (operation quantum-circuit)
      (multiple-value-bind (found places) (%quantum-operation operation qubits)
        (when (and (typep found 'gate) (plusp (gate-error-bound found)))
          (%refuse operation "this gate stands for another one, and noise has to be exact: give an exact angle"))
        (setf matrix (%times-outcomes (loop for (weight . map) in (%placed-maps (quantum-operation-maps found) places qubits)
                                            collect (cons weight (%terms-matrix (linear-map-terms map) qubits)))
                                      matrix)
              bound (%folded-bound bound found)
              sources (union sources (%operation-sources found) :test #'eq))))
    (when (%zero-matrix-p matrix)
      (%refuse quantum-circuit "nothing can happen: no run gets through"))
    (%noise-of-matrix matrix qubits (%millionths bound) sources)))

;;; What noise does to some of its qubits

(defun %merged-outcomes (outcomes)
  "The list OUTCOMES with those put together whose matrices are a number times each other, since they do the same, and
without those that never happen."
  (let ((merged '()))                   ; conses (WEIGHT . MATRIX), the first entry of each matrix that is not 0 being 1
    (loop for (weight . matrix) in outcomes
          unless (or (%zero-p weight) (%zero-matrix-p matrix))
            do (let* ((first (loop for k from 0
                                   for entry = (row-major-aref matrix k)
                                   unless (%zero-p entry) return entry))
                      (weight (exact-product weight (exact-product first (exact-conjugate first))))
                      (matrix (%times (exact-quotient 1 first) matrix))
                      (same (find-if (lambda (pair) (%same-matrix-p matrix (cdr pair))) merged)))
                 (if same
                     (setf (car same) (exact-sum (car same) weight))
                     (push (cons weight matrix) merged))))
    (reverse merged)))

(defun %kept-bits (number places width)
  "The number of LENGTH(PLACES) binary digits that NUMBER, of WIDTH digits, has at PLACES, 0 being the leftmost."
  (loop with kept = 0
        for place in places
        do (setf kept (+ kept kept (ldb (byte 1 (- width 1 place)) number)))
        finally (return kept)))

(defun %noise-on-places (noise places)
  "What NOISE does to its qubits at PLACES, a list in increasing order, when the others are in the even mixture before it, and
nobody looks at them after it."
  (let* ((width (quantum-operation-qubits noise))
         (others (loop for place below width unless (member place places) collect place))
         (size (expt 2 (length places)))
         (rest (expt 2 (length others)))
         ;; The number of a basis state, by its bits at PLACES and at OTHERS.
         (numbers (make-array (list size rest))))
    (dotimes (number (expt 2 width))
      (setf (aref numbers (%kept-bits number places width) (%kept-bits number others width)) number))
    (%noise-of-outcomes
     (%merged-outcomes
      (loop for (weight . matrix) in (%outcomes noise)
            append (loop for before below rest
                         append (loop for after below rest
                                      collect (cons (exact-quotient weight rest)
                                                    (%corner matrix numbers size after before))))))
     (length places)
     ;; The state that this leaves of Bell pairs is a part of the one that NOISE leaves, so it is no farther off.
     :bound (slot-value noise 'bound) :sources (%operation-sources noise))))

(defun %corner (matrix numbers size after before)
  "The SIZE by SIZE part of MATRIX with the rows of AFTER and the columns of BEFORE, by the table NUMBERS."
  (%tabulated size size (lambda (i j) (aref matrix (aref numbers i after) (aref numbers j before)))))
