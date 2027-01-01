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

(print-fidelities)
(print-noise)
(format t "~%")
(uiop:quit 0)
