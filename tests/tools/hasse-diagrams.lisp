;;;; tests/tools/hasse-diagrams.lisp

;;;; Copyright (c) 2023--2027, "the Phoeron" Colin J.E. Lupton <thephoeron@protonmail.com>
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Written by Claude (Anthropic).  HEIGHTS, ESCAPE and WRITE-HASSE-SVG are those of
;;;; HYPERLATTICES, from its tests/tools/.
;;;;
;;;; Writes the Hasse diagrams in docs/assets/images/hasse/ as SVG.  The orders and the
;;;; images are computed by the library.  From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/hasse-diagrams.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload "open-blackfire" :silent t)

(defpackage #:open-blackfire/hasse-diagrams
  (:use #:common-lisp #:hyperlattices #:blackfire/quantum-register))
(in-package #:open-blackfire/hasse-diagrams)

(defun heights (lattice)
  "Hash table from each element to the length of a longest chain from the
zero up to it."
  (let ((height (make-hash-table :test 'equal)))
    (flet ((ideal (x) (remove-if-not (lambda (y) (leq lattice y x)) (elements lattice))))
      (dolist (x (sort (elements lattice) #'< :key (lambda (x) (length (ideal x)))) height)
        (setf (gethash x height)
              (loop for y in (ideal x)
                    unless (equal x y) maximize (1+ (gethash y height))))))))

(defun escape (text)
  "TEXT with &, < and > as character references."
  (with-output-to-string (out)
    (loop for char across text
          do (case char
               (#\& (write-string "&amp;" out))
               (#\< (write-string "&lt;" out))
               (#\> (write-string "&gt;" out))
               (t (write-char char out))))))

(defun write-hasse-svg (lattice label title path &key note mark
                                                     (spacing 70) (margin 40))
  "Write the Hasse diagram of LATTICE to PATH. LABEL maps an element to its
text; TITLE is the SVG's title, for screen readers. NOTE, when given, maps an
element to a short text written to the right of its node, such as its
probability. MARK, when given, maps an element to the color that fills its
node, or to NIL for white. SPACING is the least distance between the middles of
two nodes side by side, and MARGIN the space that the notes get at the right."
  (let* ((height (heights lattice))
         (top (loop for h being the hash-values of height maximize h))
         (rows (loop for r from 0 to top
                     collect (remove-if-not (lambda (x) (= r (gethash x height)))
                                            (elements lattice))))
         (width (+ (max 160 (* spacing (reduce #'max rows :key #'length))) (if note margin 0)))
         (depth (+ 60 (* 80 top)))
         (covers (covers lattice))
         (position (make-hash-table :test 'equal)))
    (flet ((place (row)
             (loop with k = (length row)
                   for x in row
                   for i from 0
                   do (setf (gethash x position)
                            (cons (* (- width (if note margin 0)) (/ (+ i 1/2) k))
                                  (- depth 30 (* 80 (gethash x height))))))))
      (place (first rows))
      (dolist (row (rest rows))
        (place (stable-sort (copy-list row) #'<
                            :key (lambda (x)
                                   (let ((below (loop for (a . b) in covers
                                                      when (equal b x)
                                                        collect (car (gethash a position)))))
                                     (/ (reduce #'+ below) (length below))))))))
    (with-open-file (out path :direction :output :if-exists :supersede
                              :external-format :utf-8)
      (format out "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"~D\" height=\"~D\" viewBox=\"0 0 ~D ~D\" role=\"img\">~%"
              width depth width depth)
      (format out "<title>~A</title>~%" (escape title))
      (format out "<rect width=\"100%\" height=\"100%\" fill=\"white\"/>~%")
      (loop for (a . b) in covers
            do (destructuring-bind ((x1 . y1) (x2 . y2)) (list (gethash a position) (gethash b position))
                 (format out "<line x1=\"~,1F\" y1=\"~,1F\" x2=\"~,1F\" y2=\"~,1F\" stroke=\"#333\" stroke-width=\"1.5\"/>~%"
                         x1 y1 x2 y2)))
      (dolist (x (elements lattice))
        (destructuring-bind (cx . cy) (gethash x position)
          (format out "<circle cx=\"~,1F\" cy=\"~,1F\" r=\"15\" fill=\"~A\" stroke=\"#333\" stroke-width=\"1.5\"/>~%"
                  cx cy (or (and mark (funcall mark x)) "white"))
          (format out "<text x=\"~,1F\" y=\"~,1F\" font-family=\"Helvetica, Arial, sans-serif\" font-size=\"13\" text-anchor=\"middle\">~A</text>~%"
                  cx (+ cy 4.5) (escape (funcall label x)))
          (when note
            (format out "<text x=\"~,1F\" y=\"~,1F\" font-family=\"Helvetica, Arial, sans-serif\" font-size=\"12\" fill=\"#555\">~A</text>~%"
                    (+ cx 19) (+ cy 4.5) (escape (funcall note x))))))
      (format out "</svg>~%"))
    path))

(defparameter *names* '("0" "10" "+0" "-0" "00" "P+" "P-" "11" "B0" "E" "1")
  "The events in *EVENTS*, by position. P+ and P- are the Bell events |00> + |11> and
|00> - |11>, B0 says that the second bit is 0, and E that both bits are equal.")

(defparameter *events*
  (let* ((space (quantum-register-hyperlattice (make-quantum-register 2)))
         (index (make-projection-index space)))
    (store-element index (bottom space))
    (dolist (vectors '(((0 0 1 0)) ((1 0 1 0)) ((1 0 -1 0)) ((1 0 0 0))
                       ((1 0 0 1)) ((1 0 0 -1)) ((0 0 0 1))
                       ((1 0 0 0) (0 0 1 0)) ((1 0 0 0) (0 0 0 1))))
      (store-element index (projection-onto space vectors)))
    (store-element index (top space))
    index)
  "An index of events of two qubits, which CNOT permutes.")

(defparameter *cnot* (cdr (first (operation-maps '(:cnot 0 1) 2)))
  "The linear map of CNOT.")

(defun image-name (x)
  "The name of the image under CNOT of the event at X."
  (let ((image (transform *cnot* (stored-element *events* x))))
    (nth (or (stored-position *events* image) (error "~A goes out of the diagram" x))
         *names*)))

(let ((path (merge-pathnames "docs/assets/images/hasse/cnot.svg" (uiop:getcwd))))
  (ensure-directories-exist path)
  (write-hasse-svg *events* (lambda (x) (nth x *names*))
                   "Hasse diagram of events of two qubits, each with its image under CNOT beside it: 00 stays, +0 and the Bell event P+ change places, so do -0 and P-, and 10 and 11, and the event B0 that the second bit is 0 changes places with the event E that both bits are equal"
                   path :note #'image-name)
  (format t "~&wrote ~A~%" path))

(defparameter *classes*
  (make-poset '(identity-gate diagonal-gate permutation-gate monomial-gate gate
                quantum-operation)
              (lambda (a b) (and (subtypep a b) t)))
  "The classes of operations, ordered as CLOS has them.")

(defun example-of (class)
  "The name of a gate of CLASS and of no class under it, or N for noise."
  (if (eq class (class-name (class-of (find-operation :bit-flip 1/2))))
      "N"
      (string (find class '(:id :z :x :y :h)
                    :key (lambda (name) (class-name (class-of (find-gate name))))))))

(let ((path (merge-pathnames "docs/assets/images/hasse/gates.svg" (uiop:getcwd))))
  (write-hasse-svg *classes* #'example-of
                   "Hasse diagram of six classes, each with the name of an operation inside: IDENTITY-GATE with ID is under DIAGONAL-GATE with Z and PERMUTATION-GATE with X, both are under MONOMIAL-GATE with Y, that is under GATE with H, and GATE is under QUANTUM-OPERATION with N, for noise such as a bit flip"
                   path :note #'string-downcase :spacing 150 :margin 60)
  (format t "~&wrote ~A~%" path))

(let ((classes (make-poset '(blackfire/system:virtual-quantum-system quantum-register phi:quantum-system standard-object)
                           (lambda (a b) (and (subtypep a b) t))))
      (path (merge-pathnames "docs/assets/images/hasse/system.svg" (uiop:getcwd))))
  (write-hasse-svg classes (constantly "")
                   "Hasse diagram of four classes: VIRTUAL-QUANTUM-SYSTEM is under QUANTUM-SYSTEM of PROTOCOL-PHI and under QUANTUM-REGISTER, and both are under STANDARD-OBJECT"
                   path :note #'string-downcase :spacing 190 :margin 100)
  (format t "~&wrote ~A~%" path))

(let ((classes (make-poset '(blackfire/noise:noise-map blackfire/noise:quantum-process gate quantum-operation) (lambda (a b) (and (subtypep a b) t))))
      (path (merge-pathnames "docs/assets/images/hasse/noise.svg" (uiop:getcwd))))
  (write-hasse-svg classes (constantly "")
                   "Hasse diagram of four classes: GATE and QUANTUM-PROCESS are under QUANTUM-OPERATION, and NOISE-MAP is under QUANTUM-PROCESS"
                   path :note #'string-downcase :spacing 150 :margin 60)
  (format t "~&wrote ~A~%" path))

;;; The order of processes in docs/tomography.md

(defun choi-matrix (&rest outcomes)
  "The Choi matrix over 2 of the process of one qubit with OUTCOMES, conses (WEIGHT . MATRIX), which may lose runs."
  (if outcomes
      (blackfire/noise:quantum-process-choi-matrix (blackfire/noise:make-quantum-process outcomes))
      (make-array '(4 4) :initial-element 0)))

(defun less-p (first second)
  "True when the Choi matrix SECOND less FIRST is that of a process too, so that it has no negative eigenvalue."
  (let ((difference (make-array (array-dimensions first))))
    (dotimes (k (array-total-size first))
      (setf (row-major-aref difference k) (exact-difference (row-major-aref second k) (row-major-aref first k))))
    (blackfire/quantum-register::%no-negative-eigenvalue-p difference)))

(let* ((one #2A((1 0) (0 1)))
       (z #2A((1 0) (0 -1)))
       (matrices (list (choi-matrix)
                       (choi-matrix '(1 . #2A((1 0) (0 0))))
                       (choi-matrix '(1 . #2A((0 0) (0 1))))
                       (choi-matrix (cons 1/2 one))
                       (choi-matrix (cons 1/2 z))
                       (choi-matrix (cons 1/2 one) (cons 1/2 z))))
       (names '("nothing" "result 0" "result 1" "1/2 nothing done" "1/2 Z" "dephasing"))
       (processes (make-poset '(0 1 2 3 4 5) (lambda (a b) (less-p (nth a matrices) (nth b matrices)))))
       (path (merge-pathnames "docs/assets/images/hasse/processes.svg" (uiop:getcwd))))
  (write-hasse-svg processes (constantly "")
                   "Hasse diagram of six processes of a qubit: at the bottom the one that lets no run through, at the top dephasing, and between them, none above another, the results 0 and 1 of a measurement, doing nothing in half of the runs, and a Z in half of the runs"
                   path :note (lambda (x) (if (zerop x) "no run gets through" (nth x names))) :spacing 130 :margin 90)
  (format t "~&wrote ~A~%" path))

;;; The groups of a readout model in docs/tomography.md

(let* ((groupings '(((0) (1) (2)) ((0 1) (2)) ((0 2) (1)) ((0) (1 2)) ((0 1 2))))
       (order (make-poset groupings (lambda (a b) (every (lambda (group) (some (lambda (other) (subsetp group other)) b)) a))))
       (path (merge-pathnames "docs/assets/images/hasse/readout-groups.svg" (uiop:getcwd))))
  (write-hasse-svg order (constantly "")
                   "Hasse diagram of the five ways to group three qubits that are read: each by itself at the bottom, one pair and one alone in the middle, in three ways, and all three together at the top"
                   path :note (lambda (groups) (format nil "~{~{~D~^ ~}~^ | ~}" groups)) :spacing 130 :margin 70)
  (format t "~&wrote ~A~%" path))

;;; The example states of docs/states.md

(defun event-index (qubits rays planes)
  "An index of events of QUBITS qubits: nothing, the RAYS, each a vector, and the PLANES, each a list of two
vectors, in this order."
  (let* ((space (quantum-register-hyperlattice (make-quantum-register qubits)))
         (index (make-projection-index space)))
    (store-element index (bottom space))
    (dolist (vector rays) (store-element index (projection-onto space (list vector))))
    (dolist (vectors planes) (store-element index (projection-onto space vectors)))
    index))

(defun probability-note (index qubits &rest quantum-circuits)
  "A function that gives the probability of the event at a place of INDEX, on QUBITS qubits, after each of
QUANTUM-CIRCUITS, as text."
  (let ((states (loop for quantum-circuit in quantum-circuits
                      collect (quantum-register-hyperlattice
                               (run-quantum-circuit (make-quantum-register qubits) quantum-circuit)))))
    (lambda (x)
      (format nil "~{~A~^, ~}"
              (loop for state in states
                    collect (probability state (stored-element index x)))))))

(let ((events (event-index 2 '((1 0 0 0) (1 0 0 1) (1 0 0 -1) (0 0 0 1)) '(((1 0 0 0) (0 0 0 1)))))
      (path (merge-pathnames "docs/assets/images/hasse/bell-or-mixture.svg" (uiop:getcwd))))
  (write-hasse-svg events (lambda (x) (nth x '("0" "00" "P+" "P-" "11" "E")))
                   "Hasse diagram of the events from nothing to the plane E of 00 and 11: the rays 00, 11, P+ and P- in between, each with its probability in the Bell state and in the mixture: 1/2 and 1/2 for 00 and for 11, 1 and 1/2 for P+, 0 and 1/2 for P-, and 1 and 1 for the plane"
                   path
                   :note (probability-note events 2 '((:h 0) (:cnot 0 1))
                                           '((:h 0) (:cnot 0 1) (:phase-flip 0 1/2)))
                   :spacing 110 :margin 30)
  (format t "~&wrote ~A~%" path))

(let* ((events (event-index 1 '((1 0) (0 1) (1 1) (1 -1) (1 #C(0 1)) (1 #C(0 -1))) '(((1 0) (0 1)))))
       (note (probability-note events 1 '((:h 0) (:t 0))))
       (path (merge-pathnames "docs/assets/images/hasse/t-state.svg" (uiop:getcwd))))
  (write-hasse-svg events (lambda (x) (nth x '("0" "+z" "-z" "+x" "-x" "+y" "-y" "1")))
                   "Hasse diagram of the events of a qubit along its three axes with their probabilities after H and T: 1/2 and 1/2 along z, 1/2 + 1/4 root 2 and 1/2 - 1/4 root 2 along x and along y"
                   path
                   ;; #<1/2+1/4*sqrt(2)> as 1/2+1/4*sqrt(2)
                   :note (lambda (x) (remove-if (lambda (char) (find char "#<>")) (funcall note x)))
                   :spacing 150 :margin 60)
  (format t "~&wrote ~A~%" path))

;;; The confirmation of docs/samples.md

(let ((events (event-index 2 '((1 0 0 1)) '(((1 0 0 0) (0 0 0 1)) ((1 0 0 1) (0 1 1 0)))))
      (path (merge-pathnames "docs/assets/images/hasse/confirmed-bell.svg" (uiop:getcwd))))
  (store-element events (top (quantum-register-hyperlattice (make-quantum-register 2))))
  (write-hasse-svg events (lambda (x) (nth x '("0" "B" "Z" "X" "1")))
                   "Hasse diagram of the events Z and X above their meet B, the Bell state, and below the certain event, each with its probability after noise of 1/10: 9/10 for B, 14/15 for Z and for X"
                   path
                   :note (probability-note events 2 '((:h 0) (:cnot 0 1) (:depolarize 0 1/10)))
                   :spacing 110 :margin 30)
  (format t "~&wrote ~A~%" path))
(uiop:quit 0)
