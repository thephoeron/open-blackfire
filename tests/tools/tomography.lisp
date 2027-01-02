;;;; tests/tools/tomography.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Prints the tables of docs/tomography.md and docs/measured-noise.md that compare what is found from simulated samples with what is true. The seeds are fixed, so the numbers are the same each time. From
;;;; the repository root, on SBCL:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/tomography.lisp

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(handler-bind ((warning #'muffle-warning))
  (funcall (find-symbol "QUICKLOAD" "QL") "open-blackfire/test" :silent t))

(in-package #:open-blackfire-test)

(setf *print-pretty* nil)

(defun as-float (number)
  "The exact NUMBER as a double-float."
  (float (exact-float number) 1d0))

(defun print-fidelities ()
  "Print how far fidelities from counts, and processes, are from the truth for three gates with noise."
  (format t "~2%docs/tomography.md~%~%| Step | N | F | F from counts, off by | Bound | F of the process, off by | Distance | Bound | With :FAITHFUL |~%| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |~%")
  (loop for (count . operations) in '((1 (:h 0) (:depolarize 0 1/50))
                                      (1 (:t 0) (:depolarize 0 1/50))
                                      (2 (:cnot 0 1) (:depolarize 0 1/50) (:damp 1 79/1600)))
        for gate = (first operations)
        for true = (make-quantum-process (quantum-circuit-noise-map operations count))
        for right = (as-float (fidelity true gate))
        do (dolist (runs '(500 5000 50000))
             (let* ((samples (drawn-noise-samples count operations runs 20270312))
                    (found (sampled-quantum-process samples)))
               (multiple-value-bind (fidelity bound) (sampled-fidelity samples gate)
                 (format t "| ~(~S~) | ~:D | ~,3F | ~,4F | ~,4F | ~,4F | ~,4F | ~,3F | ~,3F |~%"
                         gate runs right (abs (- (as-float fidelity) right)) (as-float bound)
                         (abs (- (as-float (fidelity found gate)) right)) (as-float (noise-map-distance found true))
                         (as-float (noise-map-bound found))
                         (as-float (noise-map-bound (sampled-quantum-process samples :faithful t)))))))))

(defun print-noise ()
  "Print how far noise from samples is from the truth."
  (format t "~2%docs/measured-noise.md~%~%| Noise | Runs | True distance | Bound | of it the way |~%| --- | ---: | ---: | ---: | ---: |~%")
  (loop for (gate noise . numbers) in '((nil ((:damp 0 19/100) (:bit-flip 0 1/50) (:phase-flip 0 1/20)) 5000 50000 500000)
                                        (nil ((:depolarize 0 1/1000)) 50000 500000)
                                        ((:cnot 0 1) ((:depolarize 0 1/50) (:depolarize 1 1/50) (:damp 0 79/1600) (:damp 1 79/1600)) 2500 25000))
        for count = (if gate 2 1)
        do (dolist (runs numbers)
             (multiple-value-bind (found way)
                 (sampled-noise (drawn-noise-samples count (if gate (cons gate noise) noise) runs 20270311) :gate gate)
               (format t "| ~(~S~) | ~:D | ~,4F | ~,4F | ~,4F |~%" noise runs
                       (as-float (noise-map-distance found (quantum-circuit-noise-map noise count)))
                       (as-float (noise-map-bound found)) (as-float way))))))

(defun print-lost-runs ()
  "Print how far processes that lose runs are from the truth, with the lost runs counted and without."
  (format t "~2%docs/tomography.md, lost runs~%~%| Step | N | Gets through | Found, off by | Bound | No probability is off by more than | Bound | Without the count |~%| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |~%")
  (loop for (name count operations gate) in (list (list "filter" 1 (list (list *filter* 0)) '(:id 0))
                                                  (list "CZ, 1 of 9" 2 '((:cz 0 1) (:lose 0 8/9)) '(:cz 0 1)))
        for true = (process-of operations count)
        for through = (as-float (nth-value 1 (fidelity true gate)))
        do (dolist (runs '(500 5000 50000))
             (let* ((samples (drawn-process-samples count operations runs 20270314))
                    (found (sampled-quantum-process samples))
                    (alone (sampled-quantum-process (make-state-samples (loop for context in (blackfire/samples::%samples-contexts samples)
                                                                              collect (make-sample-context (context-axes context) (context-counts context)))))))
               (multiple-value-bind (fidelity bound own-through through-bound) (sampled-fidelity samples gate)
                 (declare (ignore fidelity bound))
                 (format t "| ~A | ~:D | ~,4F | ~,4F | ~,4F | ~,4F | ~,3F | ~,3F |~%"
                         name runs through (abs (- (as-float own-through) through)) (as-float through-bound)
                         (worst-event (choi-floats true) (choi-floats found)) (as-float (noise-map-bound found))
                         (worst-event (choi-floats true) (choi-floats alone))))))))

(defun drawn-state-samples (count quantum-circuit number seed after lost-p)
  "NUMBER runs along each setting of COUNT qubits after QUANTUM-CIRCUIT, drawn from SEED, with AFTER before the bits are read, and the lost ones if LOST-P is true."
  (make-state-samples
   (loop for axes in (all-axes count)
         collect (let ((found (sample-runs (make-quantum-register count :seed (incf seed)) (append quantum-circuit (axes-quantum-circuit axes) after) (all-qubits count) number)))
                   (make-sample-context axes found :lost (and lost-p (- number (reduce #'+ found :key #'cdr))))))))

(defun print-readout ()
  "Print how far states and a process are from the truth behind detectors with errors, as they were read and corrected."
  (format t "~2%docs/tomography.md, errors of reading~%~%| What | N | As it was read | Corrected | Bound |~%| --- | ---: | ---: | ---: | ---: |~%")
  (let ((z '((:z :z :z :z)))
        (bell '((:h 0) (:cnot 0 1))))
    (loop for (name after lost-p) in (list (list "Bell state, 0 read as 1 in 2%, 1 as 0 in 6%" (on-each 2 (detector 1/50 6/100)) nil)
                                           (list "Bell state, 1 lost in 20%" (on-each 2 (detector 0 0 0 1/5)) t))
          for true = (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) bell)))
          do (dolist (runs '(500 5000 50000))
               (let* ((samples (drawn-state-samples 2 bell runs 20270315 after lost-p))
                      (readout (sampled-readout (if lost-p
                                                    (drawn-process-samples 2 '() runs 20270316 :settings z :after after)
                                                    (drawn-noise-samples 2 '() runs 20270316 :settings z :after after))))
                      (found (sampled-quantum-register samples :readout readout)))
                 (format t "| ~A | ~:D | ~,4F | ~,4F | ~,3F |~%" name runs
                         (trace-distance true (as-floats (state-of (sampled-quantum-register samples))))
                         (trace-distance true (as-floats (state-of found)))
                         (as-float (quantum-register-sampling-bound found))))))
    (let* ((operations '((:h 0) (:depolarize 0 1/50)))
           (after (on-each 1 (detector 1/50 6/100)))
           (true (choi-floats (process-of operations 1))))
      (dolist (runs '(500 5000 50000))
        (let* ((samples (drawn-noise-samples 1 operations runs 20270317 :after after))
               (empty (drawn-noise-samples 1 '() runs 20270318 :after after)))
          (flet ((distance (process) (trace-distance true (choi-floats process))))
            (loop for (name . options) in (list (list "H, with a readout model" :readout (sampled-readout empty)) (list "H, with an empty quantum circuit" :empty empty))
                  for found = (apply #'sampled-quantum-process samples options)
                  do (format t "| ~A | ~:D | ~,4F | ~,4F | ~,3F |~%" name runs (distance (sampled-quantum-process samples)) (distance found) (as-float (noise-map-bound found))))))))))

(defun mean-of (numbers)
  "The mean of the list NUMBERS."
  (/ (reduce #'+ numbers) (length numbers)))

(defun print-likelihood ()
  "Print how far the nearest and the likeliest states and processes are from the truth, as means over ten samples with other seeds."
  (format t "~2%docs/tomography.md, the likelihood~%~%| What | N | Nearest, off by | Bound | Likeliest, off by | Bound |~%| --- | ---: | ---: | ---: | ---: | ---: |~%")
  (flet ((print-row (name number true floats estimate)
           (let ((rows (loop for seed from 1 to 10
                             collect (loop for kind in '(:nearest :likelihood)
                                           append (multiple-value-bind (found bound) (funcall estimate kind (* 1000000 seed))
                                                    (list (worst-event true (funcall floats found)) (as-float bound)))))))
             (format t "| ~A | ~:D | ~{~,4F | ~,3F~^ | ~} |~%" name number (loop for k below 4 collect (mean-of (mapcar (lambda (row) (nth k row)) rows)))))))
    (loop for (name count quantum-circuit . numbers) in '(("Bell state" 2 ((:h 0) (:cnot 0 1)) 500 5000)
                                                          ("Bell state, one qubit depolarized by 1/50" 2 ((:h 0) (:cnot 0 1) (:depolarize 0 1/50)) 500 5000 500000)
                                                          ("The mixed state of 3 qubits above" 3 ((:h 0) (:cnot 0 1) (:depolarize 0 1/3) (:cnot 1 2) (:damp 1 9/25)) 200))
          do (dolist (number numbers)
               (let ((number number)
                     (count count)
                     (quantum-circuit quantum-circuit))
                 (print-row name number (as-floats (state-of (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
                            (lambda (found) (as-floats (state-of found)))
                            (lambda (kind seed)
                              (let ((found (sampled-quantum-register (drawn-state-samples count quantum-circuit number (+ 20270320 seed) '() nil) :estimate kind)))
                                (values found (quantum-register-sampling-bound found))))))))
    (loop for (name count operations . numbers) in (list '("H, depolarizing by 1/50" 1 ((:h 0) (:depolarize 0 1/50)) 500 5000 500000)
                                                         (list "Filter, lost runs counted" 1 (list (list *filter* 0)) 500 5000)
                                                         '("The CNOT of this page" 2 ((:cnot 0 1) (:depolarize 0 1/50) (:damp 1 79/1600)) 500 5000))
          do (dolist (number numbers)
               (let ((number number)
                     (count count)
                     (operations operations))
                 (print-row name number (choi-floats (process-of operations count)) #'choi-floats
                            (lambda (kind seed)
                              (let ((found (sampled-quantum-process (if (eq *filter* (first (first operations)))
                                                                        (drawn-process-samples count operations number (+ 20270321 seed))
                                                                        (drawn-noise-samples count operations number (+ 20270321 seed)))
                                                                    :estimate kind)))
                                (values found (noise-map-bound found))))))))))

(defun print-many-runs ()
  "Print how far the nearest and the likeliest states and processes are from the truth for many runs, as means over 40 with other turns and noise each."
  (format t "~2%docs/tomography.md, the likelihood with many runs~%~%| What | N | Nearest, off by | Likeliest, off by | Times nearer in |~%| --- | ---: | ---: | ---: | ---: |~%")
  (loop for (name states axes) in (list (list "Processes, x, y and z" *six-states* '(:x :y :z))
                                        (list "Processes, four states, other axes" *four-states* *some-axes*)
                                        (list "States of 2 qubits, x, y and z" '() '(:x :y :z))
                                        (list "States of 2 qubits, other axes" '() *some-axes*))
        do (loop for number in '(1000 100000 10000000 1000000000)
                 for prng = (make-prng (+ 2027010212 number))
                 do (let ((rows (loop repeat 40
                                      collect (let* ((quantum-circuit (append (if states '() '((:h 0) (:cnot 0 1)))
                                                                              (list (list :ry 0 (list :half-tangent (/ (draw (integers -9 9) prng) 10))) '(:t 0)
                                                                                    (list :phase-flip 0 (/ (draw (integers 0 4) prng) 50)))))
                                                     (samples (shaken-samples (if states
                                                                                  (grid-samples (list states) (list axes) quantum-circuit number)
                                                                                  (grid-samples '() (list axes axes) quantum-circuit number))
                                                                              prng))
                                                     (true (if states
                                                               (choi-floats (process-of quantum-circuit 1))
                                                               (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) quantum-circuit))))))
                                                (loop for estimate in '(:nearest :likelihood)
                                                      collect (worst-event true (if states
                                                                                    (choi-floats (sampled-quantum-process samples :estimate estimate))
                                                                                    (as-floats (state-of (sampled-quantum-register samples :estimate estimate))))))))))
                      (format t "| ~A | ~:D | ~,6F | ~,6F | ~D of 40 |~%" name number (mean-of (mapcar #'first rows)) (mean-of (mapcar #'second rows))
                              (count-if (lambda (row) (< (second row) (first row))) rows))))))

(defun renamed-axes (samples names)
  "SAMPLES with each axis that is the first of a pair of NAMES called by the other."
  (make-state-samples (loop for context in (blackfire/samples::%samples-contexts samples)
                            collect (make-sample-context (loop for axis in (context-axes context) collect (or (cdr (assoc axis names :test #'equal)) axis)) (context-counts context)))))

(defun print-axes ()
  "Print how far a state and a process are from the truth when the axes are off, taken for x, y and z and as they are, and with fewer states and more axes, with about the same number of runs in all."
  (format t "~2%docs/tomography.md, other axes~%~%| What | Runs in all | Settings | Taken for x, y and z | As they are | Bound |~%| --- | ---: | ---: | ---: | ---: | ---: |~%")
  (let* ((off (list (list 80/1601 0 1599/1601) (list 0 1599/1601 80/1601) (list 1599/1601 80/1601 0))) ; each by a turn of about 1/20
         (names (list (cons (first off) :z) (cons (second off) :y) (cons (third off) :x)))
         (bell '((:h 0) (:cnot 0 1)))
         (operations '((:h 0) (:depolarize 0 1/50)))
         (six (loop for axis in off append (list (cons axis 0) (cons axis 1))))
         (true (as-floats (state-of (run-quantum-circuit (make-quantum-register 2) bell))))
         (true-process (choi-floats (process-of operations 1))))
    (dolist (runs '(18000 180000 1800000))
      (let ((samples (grid-samples '() (list off off) bell (/ runs 9) :seed 20270322)))
        (format t "| Bell state, axes off by 1/20 | ~:D | 9 | ~,4F | ~,4F | ~,3F |~%" runs
                (trace-distance true (as-floats (state-of (sampled-quantum-register (renamed-axes samples names) :estimate :nearest))))
                (trace-distance true (as-floats (state-of (sampled-quantum-register samples :estimate :nearest))))
                (as-float (quantum-register-sampling-bound (sampled-quantum-register samples :estimate :nearest))))))
    (dolist (runs '(18000 180000 1800000))
      (let ((samples (grid-samples (list six) (list off) operations (/ runs 18) :seed 20270323)))
        (format t "| H, axes off by 1/20 | ~:D | 9 | ~,4F | ~,4F | ~,3F |~%" runs
                (trace-distance true-process (choi-floats (sampled-quantum-process (renamed-axes samples names))))
                (trace-distance true-process (choi-floats (sampled-quantum-process samples)))
                (as-float (noise-map-bound (sampled-quantum-process samples))))))
    (format t "~2%docs/tomography.md, other states~%~%| States before | Combinations | Nearest, off by | Bound | Likeliest, off by |~%| --- | ---: | ---: | ---: | ---: |~%")
    (loop for (name states) in (list (list "all six" *six-states*) (list "0, 1, + and the one along y" *four-states*)
                                     ;; They are all equally far from each other, nearly.
                                     (list "four corners of a cube" (list (cons (rational-axis 11/30 11/30) 0) (cons (rational-axis -11/30 -11/30) 0) (cons (rational-axis -11/30 11/30) 1) (cons (rational-axis 11/30 -11/30) 1))))
          for combinations = (* 3 (length states))
          do (let ((rows (loop for seed from 1 to 20
                               for samples = (grid-samples (list states) (list '(:x :y :z)) operations (/ 18000 combinations) :seed (+ 20270324 (* 1000 seed)))
                               for nearest = (sampled-quantum-process samples)
                               collect (list (trace-distance true-process (choi-floats nearest)) (as-float (noise-map-bound nearest))
                                             (trace-distance true-process (choi-floats (sampled-quantum-process samples :estimate :likelihood)))))))
               (format t "| ~A | ~D | ~{~,4F | ~,3F | ~,4F~} |~%" name combinations (loop for k below 3 collect (mean-of (mapcar (lambda (row) (nth k row)) rows))))))))

(print-fidelities)
(print-likelihood)
(print-many-runs)
(print-axes)
(print-lost-runs)
(print-readout)
(print-noise)
(format t "~%")
(uiop:quit 0)
