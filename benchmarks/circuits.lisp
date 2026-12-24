;;;; benchmarks/circuits.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The circuits. A circuit is a list of operations, as RUN-CIRCUIT takes it. Those with a
;;;; published result are the same as the published ones, gate for gate.

(in-package #:blackfire/benchmarks)

(defun make-draw (seed)
  "A function of N that returns integers from 0 below N, the same ones from the same SEED,
an integer from 0 below 2^32, on every Lisp. They come from ISAAC-32 of CL-ISAAC."
  (let ((context (isaac:make-isaac-ctx)))
    (setf (aref (isaac:isaac-ctx-randrsl context) 0) seed)
    (isaac:scramble context)
    (lambda (n) (floor (* n (isaac:rand32 context)) 4294967296))))

(defun ghz (count)
  "The circuit for |0...0> + |1...1> on COUNT qubits with every CNOT from qubit 0, the order
of FeynmanDD's files benchmark/exp/GHZ/COUNT.qasm: COUNT gates."
  (cons '(:h 0) (loop for qubit from 1 below count collect (list :cnot 0 qubit))))

(defun ghz-chain (count)
  "The circuit for the same state as GHZ with each CNOT from the qubit before."
  (cons '(:h 0) (loop for qubit from 1 below count collect (list :cnot (1- qubit) qubit))))

(defun bernstein-vazirani (count)
  "The circuit of Bernstein and Vazirani on COUNT qubits, the last of them the target, for
the hidden string of 1s: 3 COUNT - 1 gates, as in FeynmanDD's files
benchmark/exp/BV/bvCOUNT.qasm and SliQSim's file examples/bv100.qasm."
  (let ((hadamards (loop for qubit below (1- count) collect (list :h qubit)))
        (target (1- count)))
    (append hadamards
            (list (list :x target) (list :h target))
            (loop for qubit below target collect (list :cnot qubit target))
            hadamards)))

(defun linear-network-circuit (record)
  "The circuit of RECORD, one of those in linear-networks.sexp: H on every qubit, then Z, CZ or CCZ
on the qubits of each term, then H on every qubit again."
  (let ((hadamards (loop for qubit below (getf record :qubits) collect (list :h qubit))))
    (append hadamards
            (loop for (first second third) in (getf record :terms)
                  collect (cond (third `(:controlled (,first ,second) (:z ,third)))
                                (second (list :cz first second))
                                (t (list :z first))))
            hadamards)))

(defun linear-networks (count)
  "The published circuits of linear networks on COUNT qubits, ten for 20, 30 and 40 qubits and none
for any other number."
  (loop for record in (read-records (benchmarks-file "linear-networks.sexp"))
        when (eql count (getf record :qubits))
          collect (linear-network-circuit record)))

(defun with-noise (circuit)
  "CIRCUIT, a list of gates by name, with the noise of the paper that published.sexp calls
:STOCHASTIC on each qubit of each gate, after it: depolarizing, then amplitude damping, then
a phase flip. The paper puts I, X, Y or Z on a depolarized qubit, one time in four each, and
:DEPOLARIZE counts only the last three. So its 1/1000 is 3/4000 here. Damping by its 1/500 is
not exact, and 1999/1000000 is the nearest rate that is, with a root of 999/1000."
  (let ((noise (list (find-operation :depolarize 3/4000)
                     (find-operation :damp 1999/1000000)
                     (find-operation :phase-flip 1/1000))))
    (loop for gate in circuit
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

(defun drawn-circuits (gate count length)
  "Three circuits of LENGTH gates on COUNT qubits, each gate drawn by the function GATE."
  (loop for seed from 1 to 3
        collect (let ((draw (make-draw (+ (* 1000 count) seed))))
                  (loop repeat length collect (funcall gate count draw)))))
