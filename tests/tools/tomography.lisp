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

(print-fidelities)
(print-lost-runs)
(print-readout)
(print-noise)
(format t "~%")
(uiop:quit 0)
