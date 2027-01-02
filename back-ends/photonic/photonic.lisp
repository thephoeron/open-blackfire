;;;; back-ends/photonic/photonic.lisp

;;;; Copyright (c) 2026--2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Dual-rail qubits on a linear-optical device, as a source of samples.
;;;;
;;;; Qubit Q lives in modes 2Q (|0>) and 2Q+1 (|1>), with one photon between
;;;; them.  A run is a list of operations, compiled to one unitary on the
;;;; device's modes, applied to the input |0...0>:
;;;;
;;;; - Single-qubit gates act on their qubit's two modes as the gate's 2x2
;;;;   matrix, exactly and every time.
;;;; - SWAP exchanges two qubits' modes, exactly and every time.
;;;; - CZ is the postselected gate of Ralph, Langford, Bell and White,
;;;;   Phys. Rev. A 65, 062324 (2002): the two |1> rails meet on a beam
;;;;   splitter of reflectivity 1/3, and each |0> rail is attenuated to 1/3
;;;;   into a vacuum ancilla mode, so the gate acts as CZ when each qubit
;;;;   keeps its photon, which happens with probability 1/9.  Each CZ adds
;;;;   two ancilla modes.  CNOT is H on the target, CZ, H on the target.
;;;;
;;;; A sample is accepted when every qubit's modes hold exactly one photon
;;;; between them and every other mode is empty; its basis state is then the
;;;; bit vector of which rail each photon is in.  Rejected samples keep their
;;;; raw pattern too, bunched photons included, so nothing is thrown away.

(in-package #:blackfire/back-ends/photonic)

;;; ------------------------------------------------------------------
;;; Conditions

(define-condition photonic-operation-error (error)
  ((operation :initarg :operation :reader photonic-operation-error-operation
              :documentation "The operation, or other argument, that was refused.")
   (reason :initarg :reason :reader photonic-operation-error-reason
           :documentation "Why, as a string."))
  (:report (lambda (c stream)
             (format stream "Photonic back end refused ~S: ~A"
                     (photonic-operation-error-operation c)
                     (photonic-operation-error-reason c))))
  (:documentation "Signalled for an operation, a run or a source the
photonic back end can't use."))

(defun refuse (operation control &rest arguments)
  (error 'photonic-operation-error :operation operation
                                   :reason (apply #'format nil control arguments)))

;;; ------------------------------------------------------------------
;;; Single-qubit gate matrices: rows are output bits, columns input bits.

(defun cis* (angle)
  (cis (coerce angle 'double-float)))

(defun gate-matrix (name parameters)
  "The 2x2 matrix of the single-qubit gate NAME with PARAMETERS, as a list
of rows of complex numbers."
  (let ((r (/ (sqrt 2d0))))
    (flet ((angle (i) (coerce (nth i parameters) 'double-float)))
      (ecase name
        (:id '((1 0) (0 1)))
        (:x '((0 1) (1 0)))
        (:y '((0 #C(0 -1)) (#C(0 1) 0)))
        (:z '((1 0) (0 -1)))
        (:h `((,r ,r) (,r ,(- r))))
        (:s '((1 0) (0 #C(0 1))))
        (:sdg '((1 0) (0 #C(0 -1))))
        (:t `((1 0) (0 ,(cis* (/ pi 4)))))
        (:tdg `((1 0) (0 ,(cis* (- (/ pi 4))))))
        (:rx (let ((c (cos (/ (angle 0) 2))) (s (sin (/ (angle 0) 2))))
               `((,c ,(complex 0 (- s))) (,(complex 0 (- s)) ,c))))
        (:ry (let ((c (cos (/ (angle 0) 2))) (s (sin (/ (angle 0) 2))))
               `((,c ,(- s)) (,s ,c))))
        (:rz `((,(cis* (- (/ (angle 0) 2))) 0) (0 ,(cis* (/ (angle 0) 2)))))
        (:u3 (let ((c (cos (/ (angle 0) 2))) (s (sin (/ (angle 0) 2)))
                   (phi (angle 1)) (lam (angle 2)))
               `((,c ,(* -1 (cis* lam) s))
                 (,(* (cis* phi) s) ,(* (cis* (+ phi lam)) c)))))))))

(defun gate-rows (gate)
  "The 2x2 matrix of GATE, a gate of one qubit as MAKE-GATE returns it, as GATE-MATRIX has it, in double-floats."
  (let* ((matrix (%terms-matrix (linear-map-terms (gate-map gate)) 1))
         (rows (loop for i below 2
                     collect (loop for j below 2
                                   collect (let ((entry (aref matrix i j)))
                                             (+ (coerce (exact-rational-part entry) '(complex double-float))
                                                (* (sqrt 2d0) (coerce (exact-root-part entry) '(complex double-float))))))))
         ;; Both columns have the same length, since the matrix is a multiple of a unitary one.
         (length (sqrt (loop for (entry) in rows sum (expt (abs entry) 2)))))
    (loop for row in rows collect (loop for entry in row collect (/ entry length)))))

(defparameter +operations+
  '((:id 1 0) (:x 1 0) (:y 1 0) (:z 1 0) (:h 1 0) (:s 1 0) (:sdg 1 0)
    (:t 1 0) (:tdg 1 0) (:rx 1 1) (:ry 1 1) (:rz 1 1) (:u3 1 3)
    (:swap 2 0) (:cz 2 0) (:cnot 2 0))
  "Each operation's name, number of qubits and number of real parameters.")

(defun operation-names ()
  "The names of the operations a run may hold, as a fresh list."
  (mapcar #'first +operations+))

(defun check-operation (operation qubits)
  "Signal PHOTONIC-OPERATION-ERROR unless OPERATION is a well-formed
operation on QUBITS qubits: (NAME QUBIT... PARAMETER...), or (GATE QUBIT) with a gate of one qubit itself."
  (unless (and (consp operation) (handler-case (list-length operation) (type-error () nil)))
    (refuse operation "an operation is a proper list (NAME QUBIT... PARAMETER...)"))
  (let ((entry (if (and (typep (first operation) 'gate) (= 1 (gate-qubits (first operation))))
                   (list (first operation) 1 0)
                   (assoc (first operation) +operations+))))
    (unless entry
      (refuse operation "unknown operation; known ones are ~{~S~^ ~} and gates of one qubit from MAKE-GATE" (operation-names)))
    (destructuring-bind (name arity parameters) entry
      (unless (= (length (rest operation)) (+ arity parameters))
        (refuse operation "~S takes ~D qubit~:P and ~D parameter~:P" name arity parameters))
      (let ((targets (subseq operation 1 (1+ arity)))
            (values (subseq operation (1+ arity))))
        (dolist (q targets)
          (unless (typep q `(integer 0 (,qubits)))
            (refuse operation "qubit ~S is not an integer from 0 below ~D" q qubits)))
        (unless (= (length targets) (length (remove-duplicates targets)))
          (refuse operation "a two-qubit operation needs two different qubits"))
        (dolist (v values)
          (unless (realp v)
            (refuse operation "parameter ~S is not a real number" v)))))))

(defun entangling-p (operation)
  (member (first operation) '(:cz :cnot)))

(defun check-run (operations qubits)
  "Signal PHOTONIC-OPERATION-ERROR unless OPERATIONS is a run on QUBITS
qubits: a proper list of well-formed operations, with at most one CZ or
CNOT.  Postselected CZ gates don't cascade: with the selection made once,
at the end, a later gate can turn an earlier gate's failure into a pattern
that passes, so a run with two of them gives wrong answers (the test
CZ-CASCADES-GO-WRONG shows one)."
  (unless (typep qubits '(integer 1))
    (refuse qubits "the number of qubits must be a positive integer"))
  (unless (handler-case (list-length operations) (type-error () nil))
    (refuse operations "a run is a proper list of operations"))
  (dolist (operation operations)
    (check-operation operation qubits))
  (when (> (count-if #'entangling-p operations) 1)
    (refuse operations "a run may hold at most one CZ or CNOT: postselected CZ gates don't cascade")))

;;; ------------------------------------------------------------------
;;; Compiling a run to one unitary

(defun count-ancillas (operations)
  (* 2 (count-if #'entangling-p operations)))

(defun embed (modes pairs)
  "The MODES x MODES unitary that acts on each (MODE-LIST . 2X2-ROWS) of
PAIRS and as the identity elsewhere.  The mode lists must not overlap."
  (let ((m (identity-matrix modes)))
    (dolist (pair pairs m)
      (destructuring-bind ((a b) . rows) pair
        (setf (aref m a a) (coerce (first (first rows)) '(complex double-float))
              (aref m a b) (coerce (second (first rows)) '(complex double-float))
              (aref m b a) (coerce (first (second rows)) '(complex double-float))
              (aref m b b) (coerce (second (second rows)) '(complex double-float)))))))

(defun single (modes qubit rows)
  (embed modes (list (cons (list (* 2 qubit) (1+ (* 2 qubit))) rows))))

(defun cz-step (modes control target ancilla)
  "The unitary of the postselected CZ on CONTROL and TARGET, with ancilla
modes ANCILLA and ANCILLA+1."
  (let* ((third (/ 1d0 3))
         (s (sqrt third))
         (r (sqrt (- 1 third)))
         (c0 (* 2 control)) (c1 (1+ c0))
         (t0 (* 2 target)) (t1 (1+ t0)))
    (matrix* (single modes control '((1 0) (0 -1)))
             (embed modes (list (cons (list c0 ancilla) `((,s ,r) (,r ,(- s))))
                                (cons (list t0 (1+ ancilla)) `((,s ,r) (,r ,(- s))))
                                (cons (list c1 t1) `((,(- s) ,r) (,r ,s))))))))

(defun swap-step (modes a b)
  (let ((m (make-complex-matrix modes modes)))
    (dotimes (i modes m)
      (let ((j (cond ((= (floor i 2) a) (+ (* 2 b) (mod i 2)))
                     ((= (floor i 2) b) (+ (* 2 a) (mod i 2)))
                     (t i))))
        (setf (aref m j i) #C(1d0 0d0))))))

(defun operations-unitary (qubits operations &key (modes nil modes-p))
  "Compile OPERATIONS, a run on QUBITS dual-rail qubits, to one unitary.
Returns the unitary, the number of modes it acts on (2 QUBITS, then two
ancilla modes for its CZ or CNOT, then any extra modes up to MODES), and
the number of ancilla modes.  Signals PHOTONIC-OPERATION-ERROR for a
malformed run, or a MODES too small for it."
  (check-run operations qubits)
  (if modes-p
      (%compile-run qubits operations :modes modes)
      (%compile-run qubits operations)))

(defun %compile-run (qubits operations &key (modes nil modes-p))
  "OPERATIONS-UNITARY without the check of the run."
  (let* ((ancillas (count-ancillas operations))
         (needed (+ (* 2 qubits) ancillas))
         (modes (if modes-p modes needed)))
    (unless (and (integerp modes) (>= modes needed))
      (refuse modes "the run needs ~D modes" needed))
    (let ((u (identity-matrix modes))
          (next-ancilla (* 2 qubits)))
      (dolist (op operations (values u modes ancillas))
        (let ((steps
                (case (first op)
                  (:swap (list (swap-step modes (second op) (third op))))
                  (:cz (prog1 (list (cz-step modes (second op) (third op) next-ancilla))
                         (incf next-ancilla 2)))
                  (:cnot (prog1 (list (single modes (third op) (gate-matrix :h '()))
                                      (cz-step modes (second op) (third op) next-ancilla)
                                      (single modes (third op) (gate-matrix :h '())))
                           (incf next-ancilla 2)))
                  (t (list (single modes (second op)
                                   (if (typep (first op) 'gate) (gate-rows (first op)) (gate-matrix (first op) (cddr op)))))))))
          (dolist (step steps)
            (setf u (matrix* step u))))))))

;;; ------------------------------------------------------------------
;;; Decoding patterns

(defun decode-pattern (pattern qubits)
  "The basis state of QUBITS dual-rail qubits that PATTERN, a list of
photon counts or clicks per mode, reports: a fresh bit vector with qubit 0
first, or NIL when the pattern isn't a valid outcome, that is unless each
qubit's two modes hold one photon between them and every later mode is
empty."
  (unless (and (handler-case (list-length pattern) (type-error () nil))
               (every (lambda (n) (typep n '(integer 0))) pattern)
               (>= (length pattern) (* 2 qubits)))
    (refuse pattern "a pattern is a list of at least ~D non-negative integers" (* 2 qubits)))
  (let ((bits (make-array qubits :element-type 'bit)))
    (loop for q below qubits
          for zero = (nth (* 2 q) pattern)
          for one = (nth (1+ (* 2 q)) pattern)
          do (unless (= 1 (+ zero one)) (return-from decode-pattern nil))
             (setf (aref bits q) one))
    (if (every #'zerop (nthcdr (* 2 qubits) pattern)) bits nil)))

;;; ------------------------------------------------------------------
;;; Sources

(defclass photonic-sample-source ()
  ((qubits :initarg :qubits :reader sample-source-qubits
           :documentation "The number of dual-rail qubits.")
   (device :initarg :device :initform nil :reader sample-source-device
           :documentation "The cl-photonic device runs go to, or NIL for a lossless
simulated device sized to each run.")
   (detection :initarg :detection :initform :number-resolving :reader sample-source-detection
              :documentation "The detector model of the simulated devices made when DEVICE is NIL."))
  (:documentation "Dual-rail qubits on a cl-photonic device, as a source of
basis-state samples.  See MAKE-PHOTONIC-SAMPLE-SOURCE."))

(defun make-photonic-sample-source (qubits &key device (detection :number-resolving))
  "A source of samples of QUBITS dual-rail qubits, a positive integer.
DEVICE is any cl-photonic device, simulated or live; by default each run
gets a lossless simulated device with just the modes it needs and
detectors of the type DETECTION (:NUMBER-RESOLVING or :THRESHOLD)."
  (unless (typep qubits '(integer 1 32))
    (refuse qubits "the number of qubits must be an integer from 1 to 32"))
  (unless (or (null device) (typep device 'device))
    (refuse device "the device must be a cl-photonic device or NIL"))
  (unless (member detection '(:number-resolving :threshold))
    (refuse detection "the detection must be :NUMBER-RESOLVING or :THRESHOLD"))
  (make-instance 'photonic-sample-source :qubits qubits :device device :detection detection))

(defun prepare (source operations)
  "Compile OPERATIONS for SOURCE, program its device and inject |0...0>.
Returns the device, the programming distance and the number of modes."
  (let* ((qubits (sample-source-qubits source))
         (device (sample-source-device source)))
    (multiple-value-bind (u modes)
        (if device
            (operations-unitary qubits operations :modes (device-modes device))
            (operations-unitary qubits operations))
      (let ((device (or device
                        (make-simulated-device (make-processor (max modes 2))
                                               :detection (sample-source-detection source)))))
        (multiple-value-bind (drives distance) (program-device device u)
          (declare (ignore drives))
          (inject device (make-fock-state modes (loop for q below qubits collect (* 2 q))))
          (values device distance modes))))))

;;; ------------------------------------------------------------------
;;; Samples and sample groups

(defstruct (sample (:constructor %make-sample (pattern basis-state record)) (:copier nil))
  "One run: the pattern the detectors reported, the basis state it decodes
to (NIL when it isn't a valid dual-rail outcome) and the device's sample record."
  (pattern '() :type list :read-only t)
  (basis-state nil :read-only t)
  (record nil :read-only t))

(defstruct (sample-group (:constructor %make-sample-group) (:copier nil))
  "RUNS runs of one list of operations on one device."
  (operations '() :type list :read-only t)
  (runs 0 :type (integer 0) :read-only t)
  (samples '() :type list :read-only t)
  (accepted 0 :type (integer 0) :read-only t)
  (frequencies '() :type list :read-only t)
  (programming-distance 0d0 :read-only t)
  (device-name "" :type string :read-only t)
  (detection :number-resolving :read-only t))

(defun sample-group-acceptance-rate (group)
  "The fraction of GROUP's runs whose pattern was a valid dual-rail outcome,
an exact rational (0 for a group of no runs)."
  (let ((runs (sample-group-runs group)))
    (if (zerop runs) 0 (/ (sample-group-accepted group) runs))))

(defun bits< (a b)
  (loop for x across a for y across b
        unless (= x y) return (< x y)))

(defun tally (states)
  "The accepted basis states STATES as ((STATE . COUNT) ...), in increasing
binary order with qubit 0 most significant."
  (let ((table '()))
    (dolist (s states)
      (let ((entry (assoc s table :test #'equal)))
        (if entry (incf (cdr entry)) (push (cons s 1) table))))
    (sort table #'bits< :key #'car)))

(defun take-sample-group (source operations runs &key (random-state *random-state*) uniform)
  "Run OPERATIONS RUNS times on SOURCE's device, starting each run from
|0...0>, and return the runs as a SAMPLE-GROUP: every sample, how many were
accepted, the accepted basis states' counts, the device's programming
distance, its name and detector model.  RANDOM-STATE and UNIFORM are passed
to the device's DETECT: UNIFORM, a function of no arguments returning
numbers in [0, 1), fixes every draw, so the same UNIFORM sequence gives the
same group again on any Lisp."
  (unless (typep source 'photonic-sample-source)
    (refuse source "not a photonic sample source"))
  (unless (typep runs '(integer 0))
    (refuse runs "the number of runs must be a non-negative integer"))
  (multiple-value-bind (device distance) (prepare source operations)
    (let* ((qubits (sample-source-qubits source))
           (records (cond ((zerop runs) '())
                            (uniform (detect device runs :random-state random-state :uniform uniform))
                            (t (detect device runs :random-state random-state))))
           (samples (mapcar (lambda (r)
                              (let ((p (sample-record-pattern r)))
                                (%make-sample p (decode-pattern p qubits) r)))
                            records))
           (states (remove nil (mapcar #'sample-basis-state samples))))
      (%make-sample-group :operations (copy-tree operations) :runs runs :samples samples
                          :accepted (length states) :frequencies (tally states)
                          :programming-distance distance
                          :device-name (device-name device)
                          :detection (device-detection device)))))

(defun process-context-of-group (before after bits group)
  "The PROCESS-CONTEXT of GROUP, whose qubits were prepared along the axes of the list BEFORE with the list BITS, by PREPARED-QUANTUM-CIRCUIT, and
measured along those of the list AFTER: what was found, and how many runs weren't accepted, as lost ones. It has one prepared
state, and MAKE-STATE-SAMPLES puts those of all the others to it. Signals a PHOTONIC-OPERATION-ERROR when GROUP is no sample group, and an
OPERATION-ERROR when the axes, the bits and its qubits don't fit each other."
  (unless (sample-group-p group)
    (refuse group "not a sample group"))
  (unless (typep bits '(or list bit-vector))
    (refuse bits "the bits that were prepared are a list of 0 and 1"))
  (let ((prepared (coerce bits 'simple-bit-vector)))
    (make-process-context before after
                          (loop for (state . count) in (sample-group-frequencies group)
                                collect (cons (concatenate 'simple-bit-vector prepared state) count))
                          :lost (list (cons prepared (- (sample-group-runs group) (sample-group-accepted group)))))))

(defun exact-basis-distribution (source operations)
  "The exact distribution of the basis states that OPERATIONS on SOURCE
yield, given that the run is accepted: a fresh list of (STATE . PROBABILITY)
for every basis state the device can report, zeros included, in increasing
binary order, and as a second value the probability that a
run is accepted.  Needs a device that can compute its exact distribution,
such as a simulated one; a live device signals cl-photonic's
UNSUPPORTED-OPERATION."
  (unless (typep source 'photonic-sample-source)
    (refuse source "not a photonic sample source"))
  (let* ((qubits (sample-source-qubits source))
         (distribution (exact-distribution (prepare source operations)))
         (table '())
         (success 0d0))
    (dolist (entry distribution)
      (let ((state (decode-pattern (car entry) qubits)))
        ;; A valid pattern holds one photon per qubit and nothing else, so
        ;; each basis state comes from exactly one pattern.
        (when state
          (incf success (cdr entry))
          (push (cons state (cdr entry)) table))))
    (values (if (plusp success)
                (sort (mapcar (lambda (e) (cons (car e) (/ (cdr e) success))) table)
                      #'bits< :key #'car)
                '())
            success)))
