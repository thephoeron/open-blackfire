;;;; src/system/gates.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The 36 gates of PROTOCOL-PHI and its two measurements on a virtual quantum system. Each gate does an
;;;; operation of the register, or three, and returns the system. Its other names need nothing here: the methods
;;;; of PROTOCOL-PHI pass them on.

(in-package #:blackfire/system)

;;; One qubit

(defmethod phi:id ((system virtual-quantum-system) qubit)
  "The operation :ID, which changes nothing."
  (apply-operation system (list :id qubit)))

(defmethod phi:pauli-x ((system virtual-quantum-system) qubit)
  "The operation :X."
  (apply-operation system (list :x qubit)))

(defmethod phi:qnot ((system virtual-quantum-system) qubit)
  "The operation :X."
  (apply-operation system (list :x qubit)))

(defmethod phi:pauli-y ((system virtual-quantum-system) qubit)
  "The operation :Y."
  (apply-operation system (list :y qubit)))

(defmethod phi:pauli-z ((system virtual-quantum-system) qubit)
  "The operation :Z."
  (apply-operation system (list :z qubit)))

(defmethod phi:hadamard ((system virtual-quantum-system) qubit)
  "The operation :H."
  (apply-operation system (list :h qubit)))

(defmethod phi:square-root-of-not ((system virtual-quantum-system) qubit)
  "The operation :SQRT-X."
  (apply-operation system (list :sqrt-x qubit)))

(defmethod phi:pi/4 ((system virtual-quantum-system) qubit)
  "The operation :S."
  (apply-operation system (list :s qubit)))

(defmethod phi:sdg ((system virtual-quantum-system) qubit)
  "The operation :SDG."
  (apply-operation system (list :sdg qubit)))

(defmethod phi:pi/8 ((system virtual-quantum-system) qubit)
  "The operation :T."
  (apply-operation system (list :t qubit)))

(defmethod phi:t-dagger ((system virtual-quantum-system) qubit)
  "The operation :TDG."
  (apply-operation system (list :tdg qubit)))

(defmethod phi:rotation ((system virtual-quantum-system) qubit phi)
  "The operation :PHASE."
  (apply-operation system (list :phase qubit phi)))

(defmethod phi:u-theta ((system virtual-quantum-system) qubit theta)
  "The operation :U-THETA, the gate of that name in QGAME."
  (apply-operation system (list :u-theta qubit theta)))

(defmethod phi:u2 ((system virtual-quantum-system) qubit phi theta psi alpha)
  "The operation :U2, the gate of that name in QGAME."
  (apply-operation system (list :u2 qubit phi theta psi alpha)))

(defmethod phi:u[0] ((system virtual-quantum-system) qubit gamma)
  "The operation :ID. GAMMA is ignored: it is the length of an idle gate in the header of OpenQASM 2.0."
  (declare (ignore gamma))
  (apply-operation system (list :id qubit)))

(defmethod phi:u[1] ((system virtual-quantum-system) qubit lamda)
  "The operation :PHASE."
  (apply-operation system (list :phase qubit lamda)))

(defmethod phi:u[2] ((system virtual-quantum-system) qubit phi lamda)
  "What PHI:U does with a quarter turn for THETA."
  (run-circuit system (%three-turns qubit '(:pi 1/2) phi lamda)))

(defmethod phi:u[3] ((system virtual-quantum-system) qubit theta phi lamda)
  "What PHI:U does."
  (run-circuit system (%three-turns qubit theta phi lamda)))

(defmethod phi:u ((system virtual-quantum-system) qubit theta phi lamda)
  "Three turns: :RZ by LAMDA, :RY by THETA and :RZ by PHI."
  (run-circuit system (%three-turns qubit theta phi lamda)))

(defun %three-turns (qubit theta phi lamda)
  "The operations of PHI:U. The operation :U3 has another phase, which shows when the gate gets a control."
  (list (list :rz qubit lamda) (list :ry qubit theta) (list :rz qubit phi)))

(defmethod phi:r[x] ((system virtual-quantum-system) qubit theta)
  "The operation :RX."
  (apply-operation system (list :rx qubit theta)))

(defmethod phi:r[y] ((system virtual-quantum-system) qubit theta)
  "The operation :RY."
  (apply-operation system (list :ry qubit theta)))

(defmethod phi:r[z] ((system virtual-quantum-system) qubit phi)
  "The operation :RZ."
  (apply-operation system (list :rz qubit phi)))

;;; Two qubits

(defmethod phi:cnot ((system virtual-quantum-system) control target)
  "The operation :CNOT."
  (apply-operation system (list :cnot control target)))

(defmethod phi:controlled-pauli-x ((system virtual-quantum-system) control target)
  "The operation :CNOT."
  (apply-operation system (list :cnot control target)))

(defmethod phi:controlled-pauli-y ((system virtual-quantum-system) control target)
  "The operation :Y with a control."
  (apply-operation system (list :controlled (list control) (list :y target))))

(defmethod phi:controlled-pauli-z ((system virtual-quantum-system) control target)
  "The operation :CZ."
  (apply-operation system (list :cz control target)))

(defmethod phi:controlled-hadamard ((system virtual-quantum-system) control target)
  "The operation :CH."
  (apply-operation system (list :ch control target)))

(defmethod phi:controlled-phase ((system virtual-quantum-system) qubit[0] qubit[1] alpha)
  "The operation :PHASE with a control."
  (apply-operation system (list :controlled (list qubit[0]) (list :phase qubit[1] alpha))))

(defmethod phi:swap ((system virtual-quantum-system) qubit[0] qubit[1])
  "The operation :SWAP."
  (apply-operation system (list :swap qubit[0] qubit[1])))

(defmethod phi:sqrt-swap ((system virtual-quantum-system) qubit[0] qubit[1])
  "The operation :SQRT-SWAP."
  (apply-operation system (list :sqrt-swap qubit[0] qubit[1])))

(defmethod phi:ising ((system virtual-quantum-system) qubit[0] qubit[1] phi)
  "The operation :ISING."
  (apply-operation system (list :ising qubit[0] qubit[1] phi)))

(defmethod phi:b[3] ((system virtual-quantum-system) qubit[0] qubit[1] phi alpha theta)
  "The operation :BARENCO."
  (apply-operation system (list :barenco qubit[0] qubit[1] phi alpha theta)))

;;; Three qubits

(defmethod phi:toffoli ((system virtual-quantum-system) qubit[0] qubit[1] qubit[2])
  "The operation :TOFFOLI."
  (apply-operation system (list :toffoli qubit[0] qubit[1] qubit[2])))

(defmethod phi:fredkin ((system virtual-quantum-system) qubit[0] qubit[1] qubit[2])
  "The operation :FREDKIN."
  (apply-operation system (list :fredkin qubit[0] qubit[1] qubit[2])))

(defmethod phi:nand ((system virtual-quantum-system) qubit[0] qubit[1] qubit[2])
  "The operation :NAND, whose third qubit holds the result."
  (apply-operation system (list :nand qubit[0] qubit[1] qubit[2])))

(defmethod phi:d-theta ((system virtual-quantum-system) qubit[0] qubit[1] qubit[2] theta)
  "The operation :DEUTSCH."
  (apply-operation system (list :deutsch qubit[0] qubit[1] qubit[2] theta)))

;;; Measurement

(defmethod phi:measure ((system virtual-quantum-system) (quantum-register list))
  "Measure the qubits in the list QUANTUM-REGISTER along z. Return their bits, as a bit vector, and the
probability that these had, as MEASURE-QUBITS does. The qubits keep the state that was found."
  (measure-qubits system quantum-register))

(defmethod phi:measure ((system virtual-quantum-system) (quantum-register integer))
  "Measure one qubit along z. Return its bit, 0 or 1, and the probability that it had."
  (multiple-value-bind (bits probability) (measure-qubits system (list quantum-register))
    (values (sbit bits 0) probability)))

(defmethod phi:non-demolition-measurement ((system virtual-quantum-system) quantum-register)
  "What PHI:MEASURE does, since that leaves the qubits in the state it found."
  (phi:measure system quantum-register))
