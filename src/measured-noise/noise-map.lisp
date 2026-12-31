;;;; src/measured-noise/noise-map.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Noise as an operation. A NOISE-MAP is a QUANTUM-OPERATION, so it runs in every quantum circuit as the noise by name
;;;; does. It is never a gate, even when only one thing can happen, as for a turn that goes too far: noise takes no time of its
;;;; own, and nothing undoes it.

(in-package #:blackfire/noise)

(defclass noise-map (quantum-operation)
  ()
  (:documentation "Noise on some qubits: what it can do to them, as a list of outcomes. It is an operation, so an
instance is a name of itself in a quantum circuit, as in (NOISE 0 1). Make instances with MAKE-NOISE-MAP."))

(defgeneric make-noise-map (noise &key &allow-other-keys)
  (:documentation "The NOISE-MAP of NOISE: a name with its parameters, such as (:DAMP 19/100), or (:DEPOLARIZE 1/50 2) for
two qubits, a QUANTUM-OPERATION, or a list of outcomes as MAKE-QUANTUM-OPERATION takes it. A noise map is returned
as it is. A gate is noise too, such as a turn that a machine adds. Signals an OPERATION-ERROR when NOISE is none of these, or
is not exact."))

(defmethod make-noise-map (noise &key)
  "Refuse NOISE."
  (%refuse noise "noise is a list of a name and its parameters, a quantum operation, or a list of outcomes"))

(defmethod make-noise-map ((noise noise-map) &key)
  "NOISE itself."
  noise)

(defmethod make-noise-map ((noise quantum-operation) &key)
  "The same outcomes."
  (make-instance 'noise-map :qubits (quantum-operation-qubits noise) :maps (quantum-operation-maps noise)))

(defmethod make-noise-map ((noise gate) &key)
  "The one outcome, unless NOISE stands for another gate."
  (unless (zerop (gate-error-bound noise))
    (%refuse noise "noise has to be exact, and this gate stands for another one: give an exact angle"))
  (call-next-method))

(defmethod make-noise-map ((noise list) &key)
  "A name with its parameters, or outcomes."
  (unless (and noise (%proper-list-p noise))
    (%refuse noise "noise is a list of a name and its parameters, or a list of outcomes"))
  (make-noise-map (if (consp (first noise))
                      (make-quantum-operation noise)
                      (apply #'find-operation noise))))

(defun %outcomes (noise)
  "The outcomes of the quantum operation NOISE, as a list of conses (WEIGHT . MATRIX)."
  (loop with qubits = (quantum-operation-qubits noise)
        for (weight . map) in (quantum-operation-maps noise)
        collect (cons weight (%terms-matrix (linear-map-terms map) qubits))))

(defun %noise-of-outcomes (outcomes qubits)
  "The noise map on QUBITS qubits with OUTCOMES, conses (WEIGHT . MATRIX), which are known to be noise."
  (make-noise-map (%operation-of qubits outcomes)))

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
     (length places))))

(defun %corner (matrix numbers size after before)
  "The SIZE by SIZE part of MATRIX with the rows of AFTER and the columns of BEFORE, by the table NUMBERS."
  (%tabulated size size (lambda (i j) (aref matrix (aref numbers i after) (aref numbers j before)))))
