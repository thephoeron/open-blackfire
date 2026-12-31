;;;; tests/tools/quantum-circuits.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Times whole quantum circuits, from a new quantum register to the last state, and the making of
;;;; their linear maps alone, and then noise and measurement. From the repository root:
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/quantum-circuits.lisp
;;;; With HL in the environment, the folder of a version of HYPERLATTICES, it uses that one.
;;;; The quantum circuits need only names of version 0.2.0, and that version has no noise.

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

(defun report (name count quantum-circuit)
  "Print the time of QUANTUM-CIRCUIT and that of making its maps."
  (let ((end (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register count) quantum-circuit))))
    (format t "~24A ~3D gates, cut ~2D: ~8,3F ms, of which the maps ~7,3F ms~%"
            name (length quantum-circuit) (reduce #'max (schmidt-ranks end) :initial-value 1)
            (milliseconds (lambda () (run-quantum-circuit (make-quantum-register count) quantum-circuit)))
            (milliseconds (lambda () (dolist (operation quantum-circuit) (operation-maps operation count)))))))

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

(defun ghz (count)
  "A quantum circuit that takes COUNT qubits to the state |0...0> + |1...1>."
  (cons '(:h 0) (loop for q from 1 below count collect (list :cnot (1- q) q))))

(defun report-mean (count flips)
  "Print how the mean grows on a GHZ state of COUNT qubits, with FLIPS flips one after another."
  (let ((quantum-register (run-quantum-circuit (make-quantum-register count) (ghz count))))
    (dotimes (qubit flips)
      (let ((start (get-internal-real-time)))
        (apply-operation quantum-register (list :bit-flip qubit 1/100))
        (format t "mean after ~D flip~:P on ~D qubits: rank ~3D, ~,1F ms for the last~%"
                (1+ qubit) count
                (hyperlattices:projection-rank (hyperlattices:state-support (quantum-register-hyperlattice quantum-register)))
                (/ (* 1000.0 (- (get-internal-real-time) start)) internal-time-units-per-second))))))

(defun report-runs (count)
  "Print the times of drawn runs on a GHZ state of COUNT qubits, all of them measured."
  (let ((qubits (loop for q below count collect q))
        (seed 0))
    (flet ((time-of (quantum-circuit)
             (milliseconds (lambda ()
                             (measure-qubits
                              (sample-quantum-circuit (make-quantum-register count :seed (incf seed)) quantum-circuit)
                              qubits)))))
      (format t "one run on ~D qubits, all measured: ~,2F ms without noise, ~,2F ms with a flip on each, ~,2F ms with damping on each~%"
              count
              (time-of (ghz count))
              (time-of (append (ghz count) (loop for q in qubits collect (list :bit-flip q 1/100))))
              (time-of (append (ghz count) (loop for q in qubits collect (list :damp q 9/25))))))))

(report-mean 10 8)
(mapc #'report-runs '(10 32 64))
(uiop:quit 0)
