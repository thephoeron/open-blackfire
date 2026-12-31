;;;; cost.lisp -- what a gate costs, and what hyperlattices has to offer for it

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(load (merge-pathnames "start.lisp" *load-truename*))

(in-package #:open-blackfire-gates-evidence)

(defun seconds (function)
  "The run time of FUNCTION in seconds, and its value."
  (let* ((start (get-internal-run-time)) (value (funcall function)))
    (values (/ (- (get-internal-run-time) start) 1.0 internal-time-units-per-second) value)))

(defun zeros (n)
  "|0...0> of N qubits."
  (product-train (make-list n :initial-element '(1 0))))

(defun run-gates (gates train)
  "The train after GATES, and the largest cut on the way."
  (let ((largest (largest-cut train)))
    (dolist (gate gates (values train largest))
      (setf train (transform-basis gate train)
            largest (max largest (largest-cut train))))))

(section "L. A gate through the exported functions of 2.0.0, and with a view of the cores")

(report "both ways give the same ray, on 40 drawn vectors of 4 qubits: ~A"
        (every-sample-p 40
          (lambda ()
            (let ((v (encode-basis 'tensor-train '(2 2 2 2) (list (random-vector 16))))
                  (gate (if (zerop (random 2 *random*))
                            (one-qubit *h* (random 4 *random*))
                            (let ((c (random 4 *random*))) (cnot c (mod (+ c 1 (random 3 *random*)) 4))))))
              (basis-equal-p (canonical-form (transform-basis gate v)) (exported-transform gate v))))))

(report "one gate in the middle of 12 qubits, in milliseconds, by the largest cut of the state")
(report "   cut    H cores  H exported    CNOT cores  CNOT exported")
(dolist (k '(1 2 4 8))
  ;; k random product states added together have cuts of size k
  (let* ((n 12)
         (v (canonical-form
             (combine-basis (matrix 1 k (constantly 1))
                            (reduce #'append-bases
                                    (loop repeat k
                                          collect (product-train
                                                   (loop repeat n collect (random-vector 2))))))))
         (h (one-qubit *h* 5)) (c (cnot 5 6)))
    (flet ((ms (f) (* 1000 (seconds f))))
      (report "  ~4D ~10,2F ~11,2F ~13,2F ~14,2F" (largest-cut v)
              (ms (lambda () (canonical-form (transform-basis h v)))) (ms (lambda () (exported-transform h v)))
              (ms (lambda () (transform-basis c v)))
              (if (> k 4) -1 (ms (lambda () (exported-transform c v))))))))
(report "   (-1: not run, to keep this script short)")

(section "M. Drawn quantum circuits without structure: the cut doubles for each two qubits")

(defun drawn-gates (n count)
  "COUNT gates on N qubits: H, S, CNOT and Toffoli."
  (flet ((qubits (m) (loop with chosen = '() until (= m (length chosen))
                           do (pushnew (random n *random*) chosen) finally (return chosen))))
    (loop repeat count
          collect (ecase (random 4 *random*)
                    (0 (one-qubit *h* (first (qubits 1)))) (1 (one-qubit *s* (first (qubits 1))))
                    (2 (apply #'cnot (qubits 2))) (3 (apply #'toffoli (qubits 3)))))))

(defun dense-run (gates n)
  "The list of 2^N numbers after GATES on |0...0>, computed without trains."
  (let* ((size (expt 2 n)) (v (make-array size :initial-element 0)))
    (setf (svref v 0) 1)
    (dolist (gate gates (coerce v 'list))
      (let ((sum (make-array size :initial-element 0)))
        (dolist (term gate)
          (let ((w v))
            (loop for (q . m) in term
                  for mask = (ash 1 (- n 1 q))
                  do (let ((u w))
                       (setf w (make-array size))
                       (dotimes (k size)
                         (let ((zero (logandc2 k mask)) (row (if (logtest k mask) 1 0)))
                           (setf (svref w k) (+ (* (aref m row 0) (svref u zero))
                                                (* (aref m row 1) (svref u (logior zero mask)))))))))
            (map-into sum #'+ sum w)))
        (setf v sum)))))

(report "five quantum circuits each; the least and the greatest value")
(report "qubits  gates  largest cut, possible        octets  2^n numbers        seconds  as without trains")
(dolist (n '(4 6 8 10))
  (let ((rows (loop repeat 5
                    collect (let ((gates (append (loop for q below n collect (one-qubit *h* q))
                                                 (drawn-gates n (* 6 n)))))
                              (multiple-value-bind (time result)
                                  (seconds (lambda () (multiple-value-list (run-gates gates (zeros n)))))
                                (list (second result) (octets (first result)) time
                                      (basis-equal-p (canonical-form (first result))
                                                     (canonical-form
                                                      (encode-basis 'tensor-train (make-list n :initial-element 2)
                                                                    (list (dense-run gates n)))))))))))
    (flet ((least (key) (reduce #'min rows :key key)) (greatest (key) (reduce #'max rows :key key)))
      (report "~4D ~7D ~7D-~2D ~9D ~8D-~6D ~11D ~8,2F-~5,2F  ~A" n (* 7 n) (least #'first) (greatest #'first)
              (expt 2 (floor n 2)) (least #'second) (greatest #'second) (expt 2 n)
              (least #'third) (greatest #'third) (every #'fourth rows)))))

(section "N. Quantum circuits with structure, on many qubits")

(flet ((show (name n gates &optional check)
         (multiple-value-bind (time result) (seconds (lambda () (multiple-value-list (run-gates gates (zeros n)))))
           (report "~38A ~3D qubits ~4D gates: largest cut ~D, ~D octets at the end, ~,2F s~@[, ~A~]"
                   name n (length gates)
                   (second result) (octets (first result)) time (and check (funcall check (first result)))))))
  (dolist (n '(16 64))
    (show "GHZ, a chain of CNOT" n
          (cons (one-qubit *h* 0) (loop for q below (1- n) collect (cnot q (1+ q))))
          (lambda (v) (let ((space (make-projection-hyperlattice (make-list n :initial-element 2))))
                        (if (in-join-p space (projection-onto space v)
                                       (projection-onto space (list (zeros n)))
                                       (projection-onto space (list (product-train
                                                                     (make-list n :initial-element '(0 1))))))
                            "in |0..0> v |1..1>" "WRONG"))))
    (show "Cluster state on a line" n
          (append (loop for q below n collect (one-qubit *h* q))
                  (loop for q below (1- n) collect (controlled-gate *z* (list q) (1+ q)))))
    (let ((secret (loop for q below (1- n) collect (random 2 *random*))))
      (show "Bernstein-Vazirani, the last a helper" n
            (append (list (one-qubit *x* (1- n))) (loop for q below n collect (one-qubit *h* q))
                    (loop for b in secret for q from 0 when (= 1 b) collect (cnot q (1- n)))
                    (loop for q below (1- n) collect (one-qubit *h* q)))
            (lambda (v) (if (basis-equal-p
                             (canonical-form v)
                             (canonical-form
                              (product-train (append (mapcar (lambda (b) (if (= 1 b) '(0 1) '(1 0)))
                                                             secret)
                                                     '((1 -1))))))
                            "finds the secret" "WRONG")))))
  (dolist (n '(8 12))
    (show "Bell pairs, partners side by side" n
          (loop for q below n by 2 collect (one-qubit *h* q) collect (cnot q (1+ q))))
    (show "Bell pairs, partners half apart" n
          (loop for q below (/ n 2) collect (one-qubit *h* q) collect (cnot q (+ q (/ n 2)))))))

(section "O. Measuring one qubit of many")

(let* ((n 64) (v (run-gates (cons (one-qubit *h* 0) (loop for q below (1- n) collect (cnot q (1+ q)))) (zeros n))))
  (flet ((square (v) (aref (inner-products v v) 0 0)))
    (multiple-value-bind (time p) (seconds (lambda () (/ (square (transform-basis (one-qubit *p1* 40) v)) (square v))))
      (report "GHZ of 64 qubits: qubit 40 is 1 with probability ~A, ~,1F ms" p (* 1000 time)))
    (let ((after (canonical-form (transform-basis (one-qubit *p1* 40) v))))
      (report "after that, qubit 3 is 1 with probability ~A"
              (/ (square (transform-basis (one-qubit *p1* 3) after)) (square after))))))
