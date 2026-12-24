;;;; src/noise.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Operations that are no gates, because they have several outcomes or succeed only
;;;; now and then. An outcome is a weight and a matrix K, and its probability in the state R
;;;; is W tr(K R K*). The weight stands apart from the matrix because a chance such as 1/10
;;;; has no rational root. The probabilities of all outcomes add up to 1 at most in every
;;;; state, which holds when 1 - (sum of W K* K) has no negative eigenvalue.

(in-package #:blackfire/register)

(defgeneric find-operation (name &rest parameters)
  (:documentation "The QUANTUM-OPERATION NAME, for PARAMETERS if it takes any: noise, or a gate,
as FIND-GATE gives it. A quantum operation is a name of itself. A method with an EQL
specializer on NAME adds an operation, and one that takes parameters also needs a method on
OPERATION-PARAMETER-COUNT. Signals an OPERATION-ERROR for an unknown name or a wrong
parameter, and INEXACT-OPERATION for one that is not exact."))

(defgeneric operation-parameter-count (name)
  (:documentation "The number of parameters, such as chances and angles, that the operation NAME
takes. An operation needs it to tell its parameters from its qubits.")
  (:method (name)
    "As many as GATE-ANGLE-COUNT says."
    (gate-angle-count name)))

(defgeneric %find-operation-on (name qubits parameters)
  (:documentation "FIND-OPERATION of NAME and the list PARAMETERS, for an operation that names
QUBITS qubits.")
  (:method (name qubits parameters)
    "The number of qubits does not matter."
    (declare (ignore qubits))
    (apply #'find-operation name parameters)))

;;; Making operations

(defun %weighted-squares (pairs)
  "The sum of W K* K over PAIRS, a list of conses (W . K) of a number and a matrix."
  (let ((size (array-dimension (cdr (first pairs)) 0)))
    (%tabulated size size
                (lambda (i j)
                  (%sum
                   (loop for (weight . matrix) in pairs
                         collect (exact-product
                                  weight
                                  (%sum (loop for k below size
                                              collect (exact-product
                                                       (exact-conjugate (aref matrix k i))
                                                       (aref matrix k j)))))))))))

(defun %unit-matrix (size)
  "The matrix 1 of SIZE rows."
  (%tabulated size size (lambda (i j) (if (= i j) 1 0))))

(defun %no-negative-eigenvalue-p (matrix)
  "True if MATRIX, which is its own adjoint, has no negative eigenvalue. Eliminate one row after
another: each has to begin with a positive number, or to be 0."
  (let ((size (array-dimension matrix 0))
        (rest (%times 1 matrix)))
    (dotimes (k size t)
      (let* ((pivot (aref rest k k))
             (sign (exact-sign pivot)))
        (cond ((plusp sign)
               (loop for i from (1+ k) below size
                     for number = (exact-quotient (aref rest i k) pivot)
                     do (loop for j from k below size
                              do (setf (aref rest i j)
                                       (exact-difference (aref rest i j)
                                                         (exact-product number (aref rest k j)))))))
              ((minusp sign) (return nil))
              ((loop for j from k below size thereis (not (%zero-p (aref rest k j))))
               (return nil)))))))

(defun %operation-of (qubits pairs)
  "The operation on QUBITS qubits with PAIRS, a list of conses (W . K) of a real number and a
matrix, or the gate when there is one outcome that is certain. A pair that never happens is
left out."
  (let* ((possible (remove-if (lambda (pair)
                                (or (%zero-p (car pair)) (%zero-matrix-p (cdr pair))))
                              pairs))
         (maps (loop for (weight . matrix) in possible
                     collect (cons weight
                                   (make-linear-map (make-list qubits :initial-element 2)
                                                    (%product-terms matrix 0))))))
    (destructuring-bind ((weight . map) &rest others) maps
      (if (and (null others)
               (unitary-factor map)
               (%one-p (exact-product weight (unitary-factor map))))
          (make-gate (cdr (first possible)))
          (make-instance 'quantum-operation :qubits qubits :maps maps)))))

(defun make-quantum-operation (outcomes)
  "The operation with OUTCOMES, a list of conses (WEIGHT . MATRIX). A WEIGHT is an exact
number that is not negative, and each MATRIX is as MAKE-GATE takes it, all of one size. The outcome
takes the state R to a multiple of K R K*, for its MATRIX K, with the probability
WEIGHT tr(K R K*). Returns a gate when there is one outcome and it is certain. Signals an
OPERATION-ERROR when the probabilities could add up to more than 1, or are all 0."
  (unless (and (%proper-list-p outcomes) outcomes (every #'consp outcomes))
    (%refuse outcomes "the outcomes are a list of conses (WEIGHT . MATRIX)"))
  (let ((qubits (loop for (nil . matrix) in outcomes collect (%check-matrix matrix))))
    (loop for (weight) in outcomes
          do (cond ((and (realp weight) (not (rationalp weight)) (not (minusp weight)))
                    (%refuse-inexact outcomes "the weight ~S is not exact: give a rational" weight))
                   ((not (and (typep weight '(or rational root-two-number))
                              (%real-p weight)
                              (not (minusp (exact-sign weight)))))
                    (%refuse outcomes "~S is no weight: a weight is a real number, 0 or more"
                             weight))))
    (unless (every (lambda (number) (= number (first qubits))) qubits)
      (%refuse outcomes "its matrices have different sizes"))
    (let ((squares (%weighted-squares outcomes)))
      (when (%zero-matrix-p squares)
        (%refuse outcomes "nothing can happen: every outcome has probability 0"))
      (unless (%no-negative-eigenvalue-p
               (%combined 1 (%unit-matrix (array-dimension squares 0)) -1 squares))
        (%refuse outcomes "the probabilities of its outcomes add up to more than 1 in some state")))
    (%operation-of (first qubits) outcomes)))

;;; By name

(defmethod find-operation (name &rest parameters)
  "The gate NAME."
  (apply #'find-gate name parameters))

(defmethod find-operation ((name quantum-operation) &rest parameters)
  "NAME itself."
  (when parameters
    (%refuse (cons name parameters) "an operation that is an object takes no parameters"))
  name)

(defun %chance (name parameters)
  "The one member of PARAMETERS, a rational from 0 to 1. Signals an OPERATION-ERROR about the
noise NAME if it is none."
  (let ((operation (cons name parameters)))
    (unless (= 1 (length parameters))
      (%refuse operation "~S takes 1 chance, and it was given ~D parameters"
               name (length parameters)))
    (destructuring-bind (chance) parameters
      (unless (and (realp chance) (<= 0 chance 1))
        (%refuse operation "~S is no chance: a chance is a rational from 0 to 1" chance))
      (unless (rationalp chance)
        (%refuse-inexact operation "the chance ~S is not exact: give a rational, such as 1/10"
                         chance))
      chance)))

(defparameter *paulis*
  (list #2A((1 0) (0 1)) #2A((0 1) (1 0)) #2A((0 #C(0 -1)) (#C(0 1) 0)) #2A((1 0) (0 -1)))
  "The matrices 1, X, Y and Z.")

(defun %one-of (matrix chance)
  "The operation on one qubit that is MATRIX with CHANCE, and else changes nothing."
  (%operation-of 1 (list (cons (- 1 chance) (first *paulis*)) (cons chance matrix))))

(defmethod operation-parameter-count ((name (eql :bit-flip)))
  "A chance."
  1)

(defmethod find-operation ((name (eql :bit-flip)) &rest parameters)
  "X, with a chance."
  (%one-of (second *paulis*) (%chance name parameters)))

(defmethod operation-parameter-count ((name (eql :phase-flip)))
  "A chance."
  1)

(defmethod find-operation ((name (eql :phase-flip)) &rest parameters)
  "Z, with a chance."
  (%one-of (fourth *paulis*) (%chance name parameters)))

(defmethod operation-parameter-count ((name (eql :bit-phase-flip)))
  "A chance."
  1)

(defmethod find-operation ((name (eql :bit-phase-flip)) &rest parameters)
  "Y, with a chance."
  (%one-of (third *paulis*) (%chance name parameters)))

(defmethod operation-parameter-count ((name (eql :depolarize)))
  "A chance."
  1)

(defun %kronecker (a b)
  "The matrix A (x) B, for 2 by 2 matrices."
  (%tabulated 4 4 (lambda (i j)
                    (* (aref a (floor i 2) (floor j 2)) (aref b (mod i 2) (mod j 2))))))

(defun %depolarizing (qubits chance)
  "The operation on 1 or 2 QUBITS that is one of the products of 1, X, Y and Z other than 1,
each as likely, with CHANCE in all, and else changes nothing."
  (let ((products (ecase qubits
                    (1 *paulis*)
                    (2 (loop for a in *paulis*
                             append (loop for b in *paulis* collect (%kronecker a b)))))))
    (%operation-of qubits
                   (acons (- 1 chance) (first products)
                          (loop with share = (/ chance (1- (length products)))
                                for product in (rest products)
                                collect (cons share product))))))

(defmethod find-operation ((name (eql :depolarize)) &rest parameters)
  "X, Y or Z, with a chance in all. A second parameter 2 is for two qubits."
  (let ((qubits (if (= 2 (length parameters)) (second parameters) 1)))
    (unless (member qubits '(1 2))
      (%refuse (cons name parameters) "~S acts on 1 or 2 qubits" name))
    (%depolarizing qubits (%chance name (if (= 2 (length parameters))
                                            (list (first parameters))
                                            parameters)))))

(defmethod %find-operation-on ((name (eql :depolarize)) qubits parameters)
  "One qubit or two."
  (find-operation name (first parameters) qubits))

(defmethod operation-parameter-count ((name (eql :reset)))
  "A chance."
  1)

(defmethod find-operation ((name (eql :reset)) &rest parameters)
  "|0> in place of the qubit, with a chance: |0><0| and |0><1|."
  (let ((chance (%chance name parameters)))
    (%operation-of 1 (list (cons (- 1 chance) (first *paulis*))
                           (cons chance #2A((1 0) (0 0)))
                           (cons chance #2A((0 1) (0 0)))))))

(defmethod operation-parameter-count ((name (eql :damp)))
  "A rate."
  1)

(defmethod find-operation ((name (eql :damp)) &rest parameters)
  "Amplitude damping: |1> falls to |0> with a chance, the rate."
  (let* ((rate (%chance name parameters))
         (root (%exact-root (- 1 rate))))
    (unless root
      (%refuse-inexact (cons name parameters)
                       "1 less the rate has to be the square of a rational or half of one, as for 9/25, 3/4 or 1/2"))
    (%operation-of 1 (list (cons 1 (%matrix '(1 0) (list 0 root)))
                           (cons rate #2A((0 1) (0 0)))))))

(defmethod operation-parameter-count ((name (eql :lose)))
  "A chance."
  1)

(defmethod find-operation ((name (eql :lose)) &rest parameters)
  "No change, but only 1 less a chance of the time. The other runs do not count."
  (let ((chance (%chance name parameters)))
    (when (= 1 chance)
      (%refuse (cons name parameters) "a qubit that is always lost leaves no run"))
    (%operation-of 1 (list (cons (- 1 chance) (first *paulis*))))))
