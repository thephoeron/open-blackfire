;;;; tests/tools/cz-cascades.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The brute-force check behind the photonic back end's limit of one CZ or
;;;; CNOT per run.  For drawn runs with 1, 2 and 3 entangling gates, it
;;;; compiles each run without that limit, computes the exact accepted
;;;; distribution with cl-photonic, and compares it with the ideal state
;;;; vector.  From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/cz-cascades.lisp [SEED] [RUNS]

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(ql:quickload "open-blackfire/back-ends/photonic/test" :silent t)
(in-package #:open-blackfire-photonic-test)

(defun cascade-distance (n ops)
  (let* ((u (blackfire/back-ends/photonic::%compile-run n ops))
         (modes (array-dimension u 0))
         (raw (cl-photonic/photons:output-distribution
               u (cl-photonic/photons:make-fock-state modes (loop for q below n collect (* 2 q)))))
         (table '()) (success 0))
    (dolist (e raw)
      (let ((bits (decode-pattern (car e) n)))
        (when bits (incf success (cdr e)) (push (cons bits (cdr e)) table))))
    (values (distance-to-ideal n ops (mapcar (lambda (e) (cons (car e) (/ (cdr e) success))) table))
            success)))

(let* ((args (uiop:command-line-arguments))
       (seed (if args (parse-integer (first args)) 20261219))
       (runs (if (rest args) (parse-integer (second args)) 200))
       (prng (make-prng seed)))
  (format t "~&seed ~D, ~D runs per row, 2 or 3 qubits, up to 6 other operations~%" seed runs)
  (dolist (k '(1 2 3))
    (let ((exact 0) (worst 0) (example nil))
      (dotimes (i runs)
        (destructuring-bind (n ops)
            (loop for r = (draw (runs :max-qubits 3 :max-length 6 :entangling (list k)) prng)
                  when (> (first r) 1) return r)
          (let ((d (cascade-distance n ops)))
            (if (<= d 1d-9) (incf exact) (when (> d worst) (setf worst d example (list n ops)))))))
      (format t "~D entangling gate~:P: ~D of ~D runs within 1e-9 of ideal; worst distance ~,4F~@[ on ~A~]~%"
              k exact runs worst (and example (let ((*print-pretty* nil)) (prin1-to-string example)))))))
(uiop:quit 0)
