;;;; benchmarks/quantum-circuits.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The quantum circuits. A quantum circuit is a list of operations, as RUN-QUANTUM-CIRCUIT takes
;;;; it. Those with a published result are the same as the published ones, gate for gate.

(in-package #:blackfire/benchmarks)

(defun make-draw (seed)
  "A function of N that returns integers from 0 below N, the same ones from the same SEED,
an integer from 0 below 2^32, on every Lisp. They come from ISAAC-32 of CL-ISAAC."
  (let ((context (isaac:make-isaac-ctx)))
    (setf (aref (isaac:isaac-ctx-randrsl context) 0) seed)
    (isaac:scramble context)
    (lambda (n) (floor (* n (isaac:rand32 context)) 4294967296))))

(defun ghz (count)
  "The quantum circuit for |0...0> + |1...1> on COUNT qubits with every CNOT from qubit 0, the order
of FeynmanDD's files benchmark/exp/GHZ/COUNT.qasm: COUNT gates."
  (cons '(:h 0) (loop for qubit from 1 below count collect (list :cnot 0 qubit))))

(defun ghz-chain (count)
  "The quantum circuit for the same state as GHZ with each CNOT from the qubit before."
  (cons '(:h 0) (loop for qubit from 1 below count collect (list :cnot (1- qubit) qubit))))

(defun bernstein-vazirani (count)
  "The quantum circuit of Bernstein and Vazirani on COUNT qubits, the last of them the target, for
the hidden string of 1s: 3 COUNT - 1 gates, as in FeynmanDD's files
benchmark/exp/BV/bvCOUNT.qasm and SliQSim's file examples/bv100.qasm."
  (let ((hadamards (loop for qubit below (1- count) collect (list :h qubit)))
        (target (1- count)))
    (append hadamards
            (list (list :x target) (list :h target))
            (loop for qubit below target collect (list :cnot qubit target))
            hadamards)))

(defun linear-network-quantum-circuit (record)
  "The quantum circuit of RECORD, one of those in linear-networks.sexp: H on every qubit, then Z, CZ
or CCZ on the qubits of each term, then H on every qubit again."
  (let ((hadamards (loop for qubit below (getf record :qubits) collect (list :h qubit))))
    (append hadamards
            (loop for (first second third) in (getf record :terms)
                  collect (cond (third `(:controlled (,first ,second) (:z ,third)))
                                (second (list :cz first second))
                                (t (list :z first))))
            hadamards)))

(defun linear-networks (count)
  "The published quantum circuits of linear networks on COUNT qubits, ten for 20, 30 and 40 qubits
and none for any other number."
  (loop for record in (read-records (benchmarks-file "linear-networks.sexp"))
        when (eql count (getf record :qubits))
          collect (linear-network-quantum-circuit record)))

(defparameter *turn-tolerance* 1/10000000000
  "How far off, in radians, the turns of FOURIER may be.")

(defun fourier (count draw)
  "The quantum Fourier transform of COUNT qubits from a basis state drawn by DRAW, without the swaps at
its end: first X on the qubits that start as 1, and then COUNT (COUNT + 1) / 2 gates. From qubit J a
qubit I before it gets the phase pi / 2^(J - I)."
  (append (loop for qubit below count
                when (= 1 (funcall draw 2)) collect (list :x qubit))
          (loop for target below count
                collect (list :h target)
                append (loop for control from (1+ target) below count
                             collect `(:controlled
                                       (,control)
                                       (:phase ,target (:pi ,(/ (expt 2 (- control target)))
                                                            ,*turn-tolerance*)))))))

(defun fouriers (count)
  "Three quantum circuits of FOURIER on COUNT qubits, from three basis states."
  (loop for seed from 1 to 3 collect (fourier count (make-draw (+ (* 1000 count) seed)))))

;;; Google's random quantum circuits. Their files are not in this repository: README.md says how to
;;; get them.

(defun google-folder ()
  "The folder of the quantum circuits, which the environment variable BLACKFIRE_GRCS names, or NIL."
  (first (uiop:getenv-pathnames "BLACKFIRE_GRCS" :ensure-directory t)))

(defparameter *google-lattices*
  '((16 4 4) (20 4 5) (25 5 5) (30 5 6) (36 6 6) (42 6 7) (49 7 7) (56 7 8) (64 8 8) (72 8 9)
    (81 9 9) (90 9 10))
  "The numbers of qubits that the papers have times for, each with the rows and the columns of its
lattice.")

(defparameter *google-gates*
  '(("h" :h) ("t" :t) ("cz" :cz) ("x_1_2" :sqrt-x) ("y_1_2" :ry (:half-tangent 1)))
  "The gates of the files, each with ours and its angle. Theirs are a quarter turn about x and about
y. :SQRT-X is the first of them times a phase, which no probability shows.")

(defun google-operation (words)
  "The operation of WORDS, a gate and its qubits as a line of a file has them after the cycle."
  (destructuring-bind (gate . qubits) words
    (destructuring-bind (name . angles)
        (or (rest (assoc gate *google-gates* :test #'string=))
            (error "There is no gate ~S in the quantum circuits cz_v2." gate))
      (cons name (append (mapcar #'parse-integer qubits) angles)))))

(defun read-google-quantum-circuit (stream cycles)
  "The quantum circuit on STREAM as a list of operations, up to and with the cycle CYCLES, and as a
second value its number of qubits. The first line has that number, and each other line a cycle, a
gate and its qubits. Lines may end in CR LF, and empty ones are passed over."
  (flet ((next-words ()
           (loop for line = (read-line stream nil)
                 while line
                 thereis (remove "" (uiop:split-string line :separator '(#\Space #\Tab #\Return))
                                 :test #'string=))))
    (let ((count (parse-integer (first (next-words)))))
      (values (loop for (cycle . words) = (next-words)
                    while cycle
                    when (<= (parse-integer cycle) cycles)
                      collect (google-operation words))
              count))))

(defun google-quantum-circuits (count cycles &optional (folder (google-folder)))
  "The first ten quantum circuits of cz_v2 on COUNT qubits with 10 cycles, up to and with the cycle
CYCLES, from the files in FOLDER."
  (destructuring-bind (rows columns) (rest (assoc count *google-lattices*))
    (loop for number below 10
          for name = (format nil "~Dx~D/inst_~:*~:*~Dx~D_10_~D.txt" rows columns number)
          collect (with-open-file (stream (merge-pathnames name folder))
                    (multiple-value-bind (quantum-circuit qubits) (read-google-quantum-circuit stream cycles)
                      (unless (= count qubits)
                        (error "~A is on ~D qubits, not on ~D." name qubits count))
                      quantum-circuit)))))

(defun with-noise (quantum-circuit)
  "QUANTUM-CIRCUIT, a list of gates by name, with the noise of the paper that published.sexp calls
:STOCHASTIC on each qubit of each gate, after it: depolarizing, then amplitude damping, then
a phase flip. The paper puts I, X, Y or Z on a depolarized qubit, one time in four each, and
:DEPOLARIZE counts only the last three. So its 1/1000 is 3/4000 here. Damping by its 1/500 is
not exact, and 1999/1000000 is the nearest rate that is, with a root of 999/1000."
  (let ((noise (list (find-operation :depolarize 3/4000)
                     (find-operation :damp 1999/1000000)
                     (find-operation :phase-flip 1/1000))))
    (loop for gate in quantum-circuit
          collect gate
          append (loop for qubit in (rest gate)
                       append (loop for operation in noise
                                    collect (list operation qubit))))))

(defun pair (count draw)
  "Two different qubits of COUNT, drawn by DRAW."
  (let ((first (funcall draw count)))
    (list first (mod (+ first 1 (funcall draw (1- count))) count))))

(defun clifford-gate (count draw)
  "H or S, a quarter of the time each, or CNOT on two drawn qubits of COUNT."
  (case (funcall draw 4)
    (0 (list :h (funcall draw count)))
    (1 (list :s (funcall draw count)))
    (t (cons :cnot (pair count draw)))))

(defun turn-gate (count draw)
  "H a quarter of the time, a turn about a drawn axis by the angle whose half has the tangent
1/2 as often, or CZ on two drawn qubits of COUNT."
  (case (funcall draw 4)
    (0 (list :h (funcall draw count)))
    (1 (list (elt '(:rx :ry :rz) (funcall draw 3)) (funcall draw count) '(:half-tangent 1/2)))
    (t (cons :cz (pair count draw)))))

(defun drawn-quantum-circuits (gate count length)
  "Three quantum circuits of LENGTH gates on COUNT qubits, each gate drawn by the function GATE."
  (loop for seed from 1 to 3
        collect (let ((draw (make-draw (+ (* 1000 count) seed))))
                  (loop repeat length collect (funcall gate count draw)))))
