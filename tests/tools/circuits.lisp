;;;; tests/tools/circuits.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Times whole circuits, from a new register to the last state, and the making of their
;;;; linear maps alone. From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/circuits.lisp
;;;; With HL in the environment, the folder of a version of HYPERLATTICES, it uses that one.
;;;; It needs only names of version 0.2.0, so it can time that version too.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(when (uiop:getenv "HL")
  (push (uiop:ensure-directory-pathname (uiop:getenv "HL")) asdf:*central-registry*))
(ql:quickload "open-blackfire/test" :silent t)
(in-package #:open-blackfire-test)

(defun milliseconds (function)
  "The least mean time of a call of FUNCTION, in 5 rounds of at least a fifth of a second."
  (loop repeat 5
        minimize (let ((start (get-internal-real-time)) (calls 0))
                   (loop do (funcall function) (incf calls)
                         until (> (- (get-internal-real-time) start)
                                  (/ internal-time-units-per-second 5)))
                   (/ (* 1000.0 (- (get-internal-real-time) start))
                      internal-time-units-per-second calls))))

(defun report (name count circuit)
  "Print the time of CIRCUIT and that of making its maps."
  (let ((end (register-hyperlattice (run-circuit (make-register count) circuit))))
    (format t "~24A ~3D gates, cut ~2D: ~8,3F ms, of which the maps ~7,3F ms~%"
            name (length circuit) (reduce #'max (schmidt-ranks end) :initial-value 1)
            (milliseconds (lambda () (run-circuit (make-register count) circuit)))
            (milliseconds (lambda () (dolist (operation circuit) (operation-maps operation count)))))))

(format t "OPEN-BLACKFIRE ~A on HYPERLATTICES ~A~%"
        (asdf:component-version (asdf:find-system "open-blackfire"))
        (asdf:component-version (asdf:find-system "hyperlattices")))
(report "Bell" 2 '((:h 0) (:cnot 0 1)))
(report "one turn, 1 qubit" 1 '((:rx 0 (:half-tangent 1/3))))
(report "GHZ, 64 qubits" 64
        (cons '(:h 0) (loop for q from 1 below 64 collect (list :cnot (1- q) q))))
(report "line cluster, 64 qubits" 64
        (append (loop for q below 64 collect (list :h q))
                (loop for q below 63 collect (list :cz q (1+ q)))))
(report "hidden bits, 64 qubits" 64
        (let ((all (loop for q below 63 collect (list :h q))))
          (append all '((:x 63) (:h 63))
                  (loop for q below 63 unless (zerop (mod (* q q) 3)) collect (list :cnot q 63))
                  all)))
(report "turns, 64 qubits" 64
        (loop for q below 64 collect (list :ry q (list :half-tangent (/ 1 (+ 2 (mod q 5)))))))
(report "drawn, 6 qubits" 6
        (let ((prng (make-prng 5)))
          (loop repeat 30 collect (first (draw-operation 6 prng '(:h :cnot :cz :s :ry :rz :swap :toffoli))))))
(report "drawn, 10 qubits" 10
        (let ((prng (make-prng 2)))
          (loop repeat 30 collect (first (draw-operation 10 prng '(:h :cnot :cz :s :x :y :swap :toffoli))))))
(uiop:quit 0)
