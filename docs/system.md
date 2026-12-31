# The virtual quantum system

Package: `blackfire/system`, in the system `open-blackfire`.

A **virtual quantum system** is a [quantum register](quantum-register.md) that a program for
[PROTOCOL-PHI](https://github.com/thephoeron/protocol-phi/) runs on. PROTOCOL-PHI is a generic interface to quantum
systems: the names of gates, measurements and functors, as generic functions that take the system first. Here each of
them has a method, so a program that uses only those names runs on a state in a hyperlattice, and on any
other system with such methods.

The system *is* a quantum register. So all that works on a quantum register works on it as well:
quantum circuits with
[noise](noise.md), many runs, [samples](samples.md), and the [bound on how far off a run can be](quantum-register.md#how-far-off-a-run-can-be).

- [Quick start](#quick-start)
- [Systems](#systems)
- [The gates](#the-gates)
- [Angles in radians](#angles-in-radians)
- [Measurement](#measurement)
- [The functors](#the-functors)
- [A program as a quantum circuit](#a-program-as-a-quantum-circuit)
- [A system of your own](#a-system-of-your-own)
- [What it costs](#what-it-costs)
- [Experiments](#experiments)
- [Sources](#sources)

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-programs
  (:use #:cl #:protocol-phi #:blackfire/system))

(in-package #:my-programs)
```

Two qubits in a Bell state, and what a measurement finds:

```lisp
(defparameter *system* (make-virtual-quantum-system 2 :seed 42))
(h *system* 0)
(cnot *system* 0 1)
(measure *system* '(0 1))  ; => #*11, 1/2
(measure *system* 0)       ; => 1, 1
```

The rest of this page uses names of the quantum register too. PROTOCOL-PHI and `blackfire/quantum-register` both export
a `quantum-operation`, for two different things, so a package that uses both has to say which one it
means. This one takes the quantum register's:

```lisp
(defpackage #:my-experiments
  (:use #:cl #:protocol-phi #:blackfire/system #:blackfire/quantum-register)
  (:shadowing-import-from #:blackfire/quantum-register #:quantum-operation)
  (:import-from #:hyperlattices #:density-matrix #:equal-states-p))

(in-package #:my-experiments)
```

## Systems

![Hasse diagram of four classes: VIRTUAL-QUANTUM-SYSTEM is under QUANTUM-SYSTEM of PROTOCOL-PHI and under QUANTUM-REGISTER, and both are under STANDARD-OBJECT](assets/images/hasse/system.svg)

### `virtual-quantum-system`

The class of these systems, under `quantum-system` of PROTOCOL-PHI and under [`quantum-register`](quantum-register.md#quantum-register). Its
metaclass is that of PROTOCOL-PHI, `blackfire-class`.

### `make-virtual-quantum-system` *start* `&key` *seed order encoding angle-tolerance noise*

A new system. *start* is a number of qubits, which are then all in the state |0⟩, or a quantum
register, whose state and bounds the system takes. The quantum register stays as it is. *seed*,
*order* and *encoding* are those of
[`make-quantum-register`](quantum-register.md#make-quantum-register-qubits-key-seed-order-encoding), and only a number of qubits takes the last two.
*angle-tolerance* is for [angles in radians](#angles-in-radians), and *noise* is a [`noise-model`](measured-noise.md#noise-model) for
[`quantum-chaotic`](#quantum-chaotic). The gates of the system stay exact with it.

```lisp
(defparameter *noisy*
  (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1) (:depolarize 0 1/10))))
(defparameter *system* (make-virtual-quantum-system *noisy* :seed 1))
(x *system* 1)
(density-matrix (quantum-register-hyperlattice *system*))
;; => #2A((1/30 0 0 0) (0 7/15 13/30 0) (0 13/30 7/15 0) (0 0 0 1/30))
```

### `system-angle-tolerance` *system*

The tolerance of an angle that brings none, in radians, or `NIL`.

### `system-noise` *system*

The noise model of a system. [Measured noise](measured-noise.md#system-noise-system) says how a class of your own gets one.

## The gates

PROTOCOL-PHI has 36 gates and 26 other names. Each gate returns the system. This is what each of them does, in the
operations of [the quantum register](quantum-register.md#the-gates):

| PROTOCOL-PHI 2.0.0 | Operation |
| --- | --- |
| `id`, `pauli-x`, `qnot`, `pauli-y`, `pauli-z`, `hadamard` | `:id`, `:x`, `:x`, `:y`, `:z`, `:h` |
| `square-root-of-not`, `pi/4`, `sdg`, `pi/8`, `t-dagger` | `:sqrt-x`, `:s`, `:sdg`, `:t`, `:tdg` |
| `rotation`, `u[1]` | `:phase` |
| `r[x]`, `r[y]`, `r[z]` | `:rx`, `:ry`, `:rz` |
| `u`, `u[3]` with θ, φ and λ | `:u` |
| `u[2]` with φ and λ | the same, with a quarter turn for θ |
| `u-theta`, `u2` | `:u-theta`, `:u2` |
| `u[0]` | `:id` |
| `cnot`, `controlled-pauli-x`, `controlled-pauli-z` | `:cnot`, `:cnot`, `:cz` |
| `controlled-pauli-y`, `controlled-hadamard` | `(:controlled (a) (:y b))`, `:ch` |
| `controlled-phase` | `(:controlled (a) (:phase b A))` |
| `swap`, `sqrt-swap`, `ising`, `b[3]` | `:swap`, `:sqrt-swap`, `:ising`, `:barenco` |
| `toffoli`, `fredkin`, `nand`, `d-theta` | `:toffoli`, `:fredkin`, `:nand`, `:deutsch` |

The other names, such as `x`, `h` and `cx`, need nothing here. PROTOCOL-PHI passes them on.

The matrices are those of [PROTOCOL-PHI's documentation](https://github.com/thephoeron/protocol-phi/blob/main/docs/README.md),
phase included. It leaves a few things open, and this is how they are read here:

- **`u-theta` and `u2`** are the gates of the same names, with the same arguments, in L. Spector's
  [QGAME](https://github.com/thephoeron/qgame/blob/master/qgame.lisp).
- **`u[0]`** is the idle gate `u0` in the header of OpenQASM 2.0,
  [qelib1.inc](https://github.com/Qiskit/qiskit/blob/main/qiskit/qasm/libs/qelib1.inc). Its angle is a length of time there, and is ignored.
- **`nand`** leaves its result in the third qubit, as QGAME's does.
- **`u`** is `:u`, the product of three turns, and not `:u3`, which has another phase. An event doesn't show it, but a control does.
- **`square-root-of-not`** is √X, as PROTOCOL-PHI documents it. The `srn` of QGAME is another gate, a quarter turn about Y.

## Angles in radians

An angle can be a real number of radians. It then stands for the simplest exact turn within the tolerance of the system, and
[`quantum-register-error-bound`](quantum-register.md#quantum-register-error-bound-quantum-register) says how far off a run can be. Without a tolerance
such an angle is refused, and never rounded:

```lisp
(r[x] (make-virtual-quantum-system 1) 0 0.3d0)
;; signals INEXACT-OPERATION: The quantum register refused (:RX 0 0.3d0): no turn by 0.3d0 radians is exact: give a tolerance, as in (:radians 1/2 1/1000000), or an angle that is exact: (:half-tangent T), for the angle A with tan(A/2) = T, a multiple of (:pi 1/4), or :half-turn
(defparameter *system* (make-virtual-quantum-system 1 :angle-tolerance 1/1000000000))
(r[x] *system* 0 0.3d0)
(float (quantum-register-error-bound *system*) 1d0)  ; => 3.810420191180386d-10
```

When the system has no tolerance of its own, that of [`*angle-tolerance*`](quantum-register.md#angle-tolerance) holds. Any other
[form of an angle](quantum-register.md#angles) that the quantum register takes will do as well, such as `(:pi 1/4)`, but then the program runs on
this kind of system only.

**A float near π/4 is not π/4.** `(rotation *system* 0 (/ pi 4))` is a turn within the tolerance, and `(pi/8 *system* 0)` is
exact. Many gates with such floats also make long fractions. So write `pi/8`, `pi/4` and `(:pi 1/4)` where you mean
them.

## Measurement

`(measure system qubits)` measures the qubits in the list along z. It returns their bits, as a bit vector, and the probability
that these had, as [`measure-qubits`](noise.md#measure-qubits-quantum-register-qubits) does. For a single number it returns
that qubit's bit, 0 or 1. The qubits keep the state that was found. `non-demolition-measurement` does the same: it has to
leave the qubits as it reports them, and here `measure` does so too. PROTOCOL-PHI names this argument
`quantum-register`. It is a list of qubits or one of them, and no instance of the class with that name.

Teleportation, where the gates at the end depend on the bits:

```lisp
(defun teleport (system)
  "Bring the state of qubit 0 to qubit 2."
  (h system 1)
  (cnot system 1 2)
  (cnot system 0 1)
  (h system 0)
  (when (= 1 (measure system 1)) (x system 2))
  (when (= 1 (measure system 0)) (z system 2))
  system)

(defparameter *system* (make-virtual-quantum-system 3 :seed 7))
(r[y] *system* 0 '(:half-tangent 1/2))
(teleport *system*)
(r[y] *system* 2 '(:half-tangent -1/2))
(measure *system* 2)  ; => 0, 1
```

**PROTOCOL-PHI calls `measure` a Bell measurement,** and leaves open what it returns. A Bell measurement is
`cnot`, `hadamard` and `measure`, which tells the four Bell states apart every time. If `measure` were that, nothing in
PROTOCOL-PHI would measure one qubit.

## The functors

A functor takes a function and returns one. The function can be a gate, or a whole program of your own that takes a system
first:

| Functor | What the new function takes after the system | What it does |
| --- | --- | --- |
| [`adjoint`](#adjoint) | what the function takes | undoes it |
| [`controlled`](#controls) | the controls, and then what the function takes | does it when all controls are 1 |
| [`double-controlled`](#controls) | the same, with two controls | the same as `controlled` with 2 |
| [`controlled-adjoint`](#controls) | the same as `controlled` | undoes it when all controls are 1 |
| [`hermitian`](#hermitian) | one more qubit, and then what the function takes | a Hermitian gate made from it |
| [`doubled`](#doubled) | pairs of qubits, and then what the function takes | does it, and its complex conjugate on the partners |
| [`quantum-chaotic`](#quantum-chaotic) | what the function takes | does it, with the noise of the system |

The first six go together in any order, and all keep the phase:

```lisp
(defparameter *system* (make-virtual-quantum-system 4))
(function-quantum-circuit *system* (controlled (adjoint #'swap)) '(0 1) 2 3)
;; => ((:CONTROLLED (0 1) (:ADJOINT (:SWAP 2 3))))
(function-quantum-circuit *system* (adjoint (controlled #'swap)) '(0 1) 2 3)
;; => ((:ADJOINT (:CONTROLLED (0 1) (:SWAP 2 3))))
```

**How it works.** The new function calls the old one with the system, which then only [writes down](#a-program-as-a-quantum-circuit)
the operations that it is asked for. The functor changes each of them, and the system does them in one call of
`run-quantum-circuit`. They are all checked first, so an error leaves the state as it was.

*Why it is enough to change them one by one.* For the matrices A and B of two operations, (AB)\* = B\*A\*, and the complex conjugate
of AB is that of A times that of B. For the event P that all controls are 1, on qubits that A and B leave alone,
(1 − P + PA)(1 − P + PB) = 1 − P + PAB, since PP = P and P(1 − P) = 0. ∎

**What a function under a functor can't do:**

- *Measure, or look at the state.* Nothing has been done yet when its operations are written down, so the system refuses.
- *Have noise in it.* What noise did can't be undone, and noise doesn't say what it does with a control. So `quantum-chaotic` goes
  around the others and never inside them.

```lisp
(funcall (adjoint (lambda (system) (h system 0) (measure system 0))) *system*)
;; signals OPERATION-ERROR: The quantum register refused QUANTUM-REGISTER-HYPERLATTICE: a function whose operations are written down, as a functor does, can't measure or look at the state, since nothing has been done to it yet
```

It is called once each time to write its operations down. If it does other things, such as printing, they happen then.

A method of yours on a functor for one gate, such as `(defmethod adjoint ((gate (eql #'pi/8)) &rest args) …)`, is more specific than
those here and comes first.

### Adjoint

`(adjoint function)` undoes *function*. The adjoint of that is *function* itself.

```lisp
(defun fourier (system qubits)
  "The quantum Fourier transform on the list QUBITS."
  (loop for (qubit . later) on qubits
        do (h system qubit)
           (loop for other in later
                 for part = 1/2 then (/ part 2)
                 do (cphase system other qubit (list :pi part 1/1000000))))
  (loop for left in qubits
        for right in (reverse qubits)
        repeat (floor (length qubits) 2)
        do (swap system left right))
  system)

(defparameter *system* (make-virtual-quantum-system 5))
(x *system* 3)
(defparameter *before* (quantum-register-hyperlattice *system*))
(fourier *system* '(0 1 2 3 4))
(equal-states-p *before* (quantum-register-hyperlattice *system*))  ; => NIL
(funcall (adjoint #'fourier) *system* '(0 1 2 3 4))
(equal-states-p *before* (quantum-register-hyperlattice *system*))  ; => T
(eq #'pi/8 (adjoint (adjoint #'pi/8)))  ; => T
```

It undoes a turn exactly, also when the turn stands for another angle.

### Controls

`(controlled function)` puts the controls before the arguments of *function*. They can come in two ways:

- *As a list* of any length, as in Q#. With no control in the list it does *function* itself.
- *One by one.* That is one control, or as many as `(controlled function number)` says.

These three do the same:

```lisp
(function-quantum-circuit *system* (controlled #'y) '(0 1) 2)    ; => ((:CONTROLLED (0 1) (:Y 2)))
(function-quantum-circuit *system* (controlled #'y 2) 0 1 2)     ; => ((:CONTROLLED (0 1) (:Y 2)))
(function-quantum-circuit *system* (double-controlled #'y) 0 1 2)  ; => ((:CONTROLLED (0 1) (:Y 2)))
```

A control by itself is a number, so a list in its place can only be all of them, even when *function* takes a list first:

```lisp
(length (function-quantum-circuit *system* (controlled #'fourier) 4 '(0 1 2 3)))     ; => 12
(length (function-quantum-circuit *system* (controlled #'fourier) '(4) '(0 1 2 3)))  ; => 12
```

| Q# | Here |
| --- | --- |
| `Adjoint U(q)` | `(funcall (adjoint #'u) system q)` |
| `Controlled U(cs, q)` | `(funcall (controlled #'u) system cs q)` |
| `Controlled Adjoint U(cs, q)` | `(funcall (controlled-adjoint #'u) system cs q)` |

In Q# a program has to say that it has an adjoint, and the compiler checks it. Here that shows when the function is
called.

### Hermitian

A Hermitian matrix is its own adjoint, and most gates are not Hermitian. With one more qubit every gate U makes one that is:

> C = [[0, U], [U\*, 0]]

`(hermitian function)` does C. The qubit comes first and is the leftmost bit. So C takes \|1⟩\|v⟩ to \|0⟩U\|v⟩, and \|0⟩\|v⟩ to \|1⟩U\*\|v⟩:

```lisp
(function-quantum-circuit *system* (hermitian #'pi/8) 0 1)
;; => ((:CONTROLLED (0) (:T 1)) (:X 0) (:CONTROLLED (0) (:ADJOINT (:T 1))))
```

Done twice it is nothing, for any *function*, and it is its own adjoint:

```lisp
(defparameter *hermitian* (hermitian #'fourier))
(eq *hermitian* (adjoint *hermitian*))  ; => T
(defparameter *before* (quantum-register-hyperlattice *system*))
(funcall *hermitian* *system* 4 '(0 1 2 3))
(equal-states-p *before* (quantum-register-hyperlattice *system*))  ; => NIL
(funcall *hermitian* *system* 4 '(0 1 2 3))
(equal-states-p *before* (quantum-register-hyperlattice *system*))  ; => T
```

*Why.* C\* has U\*\* = U and U\* in the same places as C, so C\* = C. And CC is UU\* and U\*U on the diagonal, which is 1. ∎

**Where it comes from.** PROTOCOL-PHI says only that it returns the Hermitian variant of a function, so this is a reading.
The matrix is equation 1 of Harrow, Hassidim and Lloyd's paper on systems of linear equations, where it lets their
algorithm take a matrix that is not Hermitian. The review *Quantum machine learning* by Biamonte and others says of
the same step that the space can always be expanded so.

**Next to Q#.** The function `BlockEncodingToReflection` in Q#'s library is C between two Hadamard gates on the added qubit. That is Hermitian
too, with (U + U\*)/2 where this qubit is 0 before and after. To have it, put `h` on both sides.

### Doubled

`(doubled function)` does U on its qubits, and the complex conjugate of U on as many others. A list of pairs `(qubit partner)` says
which qubit is whose partner, and comes before the arguments of *function*:

```lisp
(function-quantum-circuit *system* (doubled #'cnot) '((0 2) (1 3)) 0 1)
;; => ((:CNOT 0 1) (:CONJUGATE (:CNOT 2 3)))
```

Every qubit that *function* uses needs a partner. A pair that it doesn't use does no harm, so one list serves a whole program.

**The conjugate is not the adjoint.** It has each number of the matrix conjugated and left in its place, so
it doesn't undo U unless the matrix is symmetric. The turn about Y has only real numbers, and is its own conjugate.

**What it is good for: two copies hold a density matrix.** If *function* brings |0…0⟩ to a state with the density matrix R, then
`doubled` brings the qubits and their partners to a state whose amplitude at the bits *i* of the qubits and *j* of the partners is
R(*i*, *j*). So what is a matrix of one is a vector of the other, and these bits have the probability |R(*i*, *j*)|². A
common phase of U drops out. T between two Hadamard gates shows it:

```lisp
(flet ((program (system) (h system 0) (t-gate system 0) (h system 0)))
  (let ((alone (make-virtual-quantum-system 1))
        (both (make-virtual-quantum-system 2)))
    (program alone)
    (funcall (doubled #'program) both '((0 1)))
    (values (density-matrix (quantum-register-hyperlattice alone))
            (loop for k below 4
                  collect (aref (density-matrix (quantum-register-hyperlattice both)) k k)))))
;; => #2A((#<1/2+1/4*sqrt(2)> #<#C(0 1/4)*sqrt(2)>) (#<#C(0 -1/4)*sqrt(2)> #<1/2-1/4*sqrt(2)>)), (#<3/8+1/4*sqrt(2)> 1/8 1/8 #<3/8-1/4*sqrt(2)>)
```

*Why.* U\|0⟩ = Σ u(*i*)\|*i*⟩, and its conjugate gives Σ u(*j*)\*\|*j*⟩ on the partners. Together the amplitude at (*i*, *j*) is u(*i*)u(*j*)\* = R(*i*, *j*). ∎

**Where it comes from.** PROTOCOL-PHI says only that it returns the doubled variant of a function, so this is a reading too.
Coecke and Kissinger double each wire of a diagram, and a doubled box is the box together with its conjugate. The
list of pairs is a choice made here. They have no such list, as a diagram shows which wires belong together.

### Quantum-chaotic

`(quantum-chaotic #'f)` does *f* with the noise of the system. The noise is that of the system which the new function is called with. It adds
measured noise, or noise by name, and makes no claim that the system is chaotic.

```lisp
(defparameter *lossy* (make-virtual-quantum-system 2 :noise (blackfire/noise:make-noise-model :each '(:damp 9/25))))
```

There are two ways to call it, and they aren't the same:

- `(quantum-chaotic #'h)` is a *noisy operator*. Only the qubits of each gate have noise, after it.
- `(quantum-chaotic #'h 'virtual-quantum-system)` names the class whose method is meant, and is an *operator on a noisy system*. All qubits have noise after each step, those that wait included.

```lisp
(length (function-quantum-circuit *lossy* (quantum-chaotic #'h) 0))  ; => 2
(length (function-quantum-circuit *lossy* (quantum-chaotic #'h 'virtual-quantum-system) 0))  ; => 3
```

[Measured noise](measured-noise.md) says [when the two agree and when they differ](measured-noise.md#operators-on-their-own-qubits-and-on-the-whole-system), and
how to make a model, by hand or from samples.

## A program as a quantum circuit

### `function-quantum-circuit` *system function* `&rest` *arguments*

The operations that *function* would do to *system*, as a list that [`run-quantum-circuit`](quantum-register.md#run-quantum-circuit-quantum-register-quantum-circuit) takes.
The state stays as it was.

```lisp
(defun pairs (system)
  "Six Bell pairs, each between qubit K and qubit K + 6."
  (dotimes (k 6 system)
    (h system k)
    (cnot system k (+ k 6))))

(defparameter *system* (make-virtual-quantum-system 12))
(defparameter *pairs* (function-quantum-circuit *system* #'pairs))
(subseq *pairs* 0 4)  ; => ((:H 0) (:CNOT 0 6) (:H 1) (:CNOT 1 7))
```

So a program can use all that takes a quantum circuit.
[`suggest-order`](quantum-register.md#suggest-order-quantum-circuit-qubits) finds an order of the
qubits that keeps its state small, and [`sample-runs`](noise.md) can put noise after each gate:

```lisp
(suggest-order *pairs* 12)  ; => (0 6 1 7 2 8 3 9 4 10 5 11)
(sample-runs (make-virtual-quantum-system 12 :seed 1)
             (loop for operation in *pairs*
                   collect operation
                   when (eq :cnot (first operation))
                     collect (list :depolarize (third operation) 1/10))
             '(0 6) 1000)
;; => ((#*00 . 457) (#*01 . 28) (#*10 . 40) (#*11 . 475))
```

It is also [faster](#what-it-costs) than one call after another. When angles in radians are in the
quantum circuit, another quantum register needs the same tolerance for it, by `*angle-tolerance*`.

## A system of your own

**A subclass** can change one gate and keep the rest. Give it the metaclass of PROTOCOL-PHI, and make instances with
`make-instance` and `:start`. This one has CNOTs with noise:

```lisp
(defclass noisy-system (virtual-quantum-system)
  ((rate :initarg :rate :reader noisy-system-rate
         :documentation "The chance of an error after a CNOT."))
  (:metaclass blackfire-class)
  (:documentation "A virtual quantum system whose CNOTs have noise."))

(defmethod cnot :after ((system noisy-system) control target)
  "Depolarize both qubits."
  (apply-operation system (list :depolarize control target (noisy-system-rate system))))

(defparameter *noisy* (make-instance 'noisy-system :start 2 :rate 1/10))
(h *noisy* 0)
(cnot *noisy* 0 1)
(density-matrix (quantum-register-hyperlattice *noisy*))
;; => #2A((71/150 0 0 67/150) (0 2/75 0 0) (0 0 2/75 0) (67/150 0 0 71/150))
```

**A system of another kind,** such as a device, has the functors with two methods: on `function-quantum-circuit`, and on `run-quantum-circuit` for the
operations that it returns. Those are the operations of the quantum register, with
[`:controlled`](quantum-register.md#controls), [`:adjoint` and `:conjugate`](quantum-register.md#undoing-and-conjugating-an-operation) among them.

## What it costs

Each call of a gate is a `run-quantum-circuit` of its own, which does its work at once. When the same operations go to it
together, it can [join them](quantum-register.md#run-quantum-circuit-quantum-register-quantum-circuit). Milliseconds, the least of several runs, in SBCL 2.7.0 on a
virtual machine with 4 processors, 2026-12-31:

| Program | Operations | One call at a time | `run-quantum-circuit` of its `function-quantum-circuit` |
| --- | ---: | ---: | ---: |
| GHZ, 1,000 qubits | 1,000 | 34 | 2.8 |
| Fourier transform, 32 qubits | 451 | 43 | 34 |
| 10 layers of H and double-controlled Z, 12 qubits | 154 | 146 | 119 |
| the same, in a [flat state](quantum-register.md#a-flat-state-for-deep-quantum-circuits) | 154 | 21 | 4.9 |

A function with a functor always takes the fast way. `hermitian` does *function* twice, with a control, and `doubled` does it on
twice as many qubits. Between a function and its conjugate nothing is entangled. So with the partners after all other qubits
no [cut](quantum-register.md#the-order-of-the-qubits) is larger than it was, and with each partner right after its qubit a cut can be the square of what it was.

## Experiments

- Take the program `pairs` with a control on each side, `(controlled (controlled #'pairs))`. Which order does `suggest-order` find for it?
- `(adjoint (doubled f))` and `(doubled (adjoint f))` have the operations in another order. Do they ever differ in what they do?
- Double a program on two qubits, on systems with the order `(0 1 2 3)` and `(0 2 1 3)`. In which are the cuts smaller?
- Give a system noise, and compare `(quantum-chaotic (adjoint f))` after `(quantum-chaotic f)` with `f` left out. How far is it from doing nothing?
- Put `h` before and after `(hermitian #'t-gate)` on the added qubit, on the state |0⟩|+⟩. How likely is that qubit 0 again?

## Sources

- A. W. Harrow, A. Hassidim and S. Lloyd, Quantum algorithm for linear systems of equations, *Phys. Rev. Lett.* 103, 150502 (2009), DOI
  [10.1103/PhysRevLett.103.150502](https://doi.org/10.1103/PhysRevLett.103.150502), read as
  [arXiv 0811.3171v3](https://arxiv.org/abs/0811.3171v3), not compared with the published version.
- J. Biamonte, P. Wittek, N. Pancotti, P. Rebentrost, N. Wiebe and S. Lloyd, Quantum machine learning, *Nature* 549, 195 (2017), DOI
  [10.1038/nature23474](https://doi.org/10.1038/nature23474), read as
  [arXiv 1611.09347v2](https://arxiv.org/abs/1611.09347v2), not compared with the published version.
- B. Coecke and A. Kissinger, Categorical quantum mechanics I: causal quantum processes,
  [arXiv 1510.05468v3](https://arxiv.org/abs/1510.05468v3) (2016). arXiv names no journal.
- Q#: [the functors](https://github.com/microsoft/qsharp-language/blob/3210a3ee3e051618fc0d2c6ca92be176c01744da/Specifications/Language/3_Expressions/FunctorApplication.md)
  in its specification, and
  [`BlockEncodingToReflection`](https://github.com/microsoft/QuantumLibraries/blob/daa7e59a1fa5800f2ef83d4c2cc0e7bf27824ffb/Standard/src/Simulation/BlockEncoding.qs)
  in its library, both as of March 2022.
