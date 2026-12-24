# The register and its gates

Package: `blackfire/register`, in the system `open-blackfire`.

A **register** is a number of qubits in a joint state. It holds a
[projection hyperlattice](https://github.com/thephoeron/hyperlattices/blob/main/docs/projection-hyperlattice.md)
of [HYPERLATTICES](https://github.com/thephoeron/hyperlattices), and quantum gates move
its state. Everything is exact: a gate is a matrix of complex rationals and their multiples of
√2, and a gate that has none is refused, never rounded.

- [Quick start](#quick-start)
- [Registers](#registers)
- [Operations](#operations)
- [The gates](#the-gates)
- [The root of 2](#the-root-of-2)
- [Angles](#angles)
- [Controls](#controls)
- [Gates as objects](#gates-as-objects)
- [What a gate does to events](#what-a-gate-does-to-events)
- [Linear maps](#linear-maps)
- [What is refused](#what-is-refused)
- [The names of PROTOCOL-PHI](#the-names-of-protocol-phi)
- [What it costs](#what-it-costs)
- [Experiments](#experiments)

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-circuits
  (:use #:cl #:blackfire/register #:hyperlattices))

(in-package #:my-circuits)
```

A new register has every qubit in the state |0⟩. A Hadamard gate and a CNOT make a Bell
pair:

```lisp
(defparameter *bell* (make-register 2))

(run-circuit *bell* '((:h 0) (:cnot 0 1)))
(density-matrix (register-hyperlattice *bell*))
;; => #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
```

Events, probabilities, decoherence and the hyperjoin are those of HYPERLATTICES:

```lisp
(defparameter *space* (register-hyperlattice *bell*))
(defparameter *e00* (projection-onto *space* '((1 0 0 0))))
(defparameter *e11* (projection-onto *space* '((0 0 0 1))))
(defparameter *phi+* (projection-onto *space* '((1 0 0 1))))

(probability *space* *e00*)        ; => 1/2
(probability *space* *phi+*)       ; => 1
(decoherence *space* *e00* *phi+*)  ; => 1/2
(in-join-p *space* *phi+* *e00* *e11*)  ; => T
```

The last line says that the Bell event is in the hyperjoin of 00 and 11: it is a
superposition of the two.

## Registers

### `register`

The class of registers. It holds a hyperlattice and is none itself: a gate gives a new hyperlattice
with the new state, and leaves the old one as it was, while the register stays the same
object. A register prints its number of qubits.

### `make-register` *qubits* `&key` *seed order encoding*

A register of *qubits* qubits, all in the state |0⟩. The qubits are numbered from 0, and
qubit 0 is the leftmost in |01…⟩ and in a vector. The [*seed*](noise.md#seeds) decides what is
drawn in measurements and in runs with noise. The [*order*](#the-order-of-the-qubits), a list of
all the qubits, says which of them is in the first factor of the hyperlattice, which in the
second, and so on. Without it, that is the order of their numbers. The
[*encoding*](#a-flat-state-for-deep-circuits) says how the state is kept.

### `register-qubits` *register*

The number of qubits.

### `register-hyperlattice` *register*

The quantum hyperlattice that holds the events and the present state: a
`projection-quantum-hyperlattice`, or [after a gate such as T](#the-root-of-2) a
`root-two-quantum-hyperlattice`. No later operation changes it, so it can be kept to compare
with:

```lisp
(defparameter *one* (make-register 1))
(defparameter *before* (register-hyperlattice *one*))
(register-qubits *one*)            ; => 1
(progn (apply-operation *one* '(:x 0)) (density-matrix (register-hyperlattice *one*)))
;; => #2A((0 0) (0 1))
(density-matrix *before*)          ; => #2A((1 0) (0 0))
```

### `apply-operation` *register operation*

Changes the state of *register* by one operation and returns *register*.

### `run-circuit` *register circuit*

Changes the state of *register* by each operation of the list *circuit*, from the first to
the last, and returns *register*. All the operations are checked before the first is
applied, so an error leaves the register as it was.

One call with a whole circuit gives the same state as one call for each operation, in less
time. The gates go to HYPERLATTICES together, which joins those that share a qubit into one
map where that map is no larger. Only an operation with several outcomes stands between them,
and in `sample-circuit` not even that, when its probabilities are the same in every state.

These two and the readers are generic functions, with methods on `register`.

## The order of the qubits

The state of a register is small when qubits that share gates are near each other in it.
[What it costs](#what-it-costs) says why. Six Bell pairs have the largest cut
that 12 qubits can have when their partners are six apart, and one of the smallest when the
partners are neighbours:

```lisp
(defparameter *pairs*
  (loop for k below 6 collect (list :h k) collect (list :cnot k (+ k 6))))

(defun largest-cut (register)
  "The largest cut of the state of REGISTER."
  (reduce #'max (schmidt-ranks (register-hyperlattice register))))

(largest-cut (run-circuit (make-register 12) *pairs*))  ; => 64
(suggest-order *pairs* 12)  ; => (0 6 1 7 2 8 3 9 4 10 5 11)
(defparameter *ordered*
  (run-circuit (make-register 12 :order (suggest-order *pairs* 12)) *pairs*))
(largest-cut *ordered*)  ; => 2
```

Everything that takes or returns the number of a qubit goes on as before: operations, measured
bits, samples. Only the hyperlattice has its factors in the new order, so events and
`reduced-state` need the place of a qubit there:

```lisp
(density-matrix (reduced-state (register-hyperlattice *ordered*)
                               (list (position 0 (register-order *ordered*))
                                     (position 6 (register-order *ordered*)))))
;; => #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
```

The order changes no probability. A seed draws the same outcomes in `sample-circuit`, but
`measure-qubits` and `sample-qubits` draw the bits in the order of the factors, so there it can
find others.

### `register-order` *register*

The list of the qubits in the order of the factors.

### `suggest-order` *circuit qubits*

An order for a circuit on that many qubits. It does none of the operations. From their linear maps
it works out a bound for each cut in a given order, and looks for an order in which the sum of the
bounds is small. The usual order comes back unless another has a bound at least four times
smaller.

A smaller bound is no promise of a smaller state. Often the state stays far below its bound,
which knows nothing of gates that undo each other. In random circuits of H, S, Pauli gates, CNOT,
CZ, Toffoli and Fredkin, with two gates for each qubit after a first row of Hadamards, it took six
of eight to a small fraction of a second, and two on 80 qubits stayed too large (seconds in SBCL
2.6.11 on Linux, one run each):

| Qubits | Circuit | Usual order | Suggested order | Finding it |
| --- | --- | --- | --- | --- |
| 40 | 1 | 3.9 | 0.04 | 0.01 |
| 40 | 2 | 0.04 | 0.001 | 0.01 |
| 40 | 3 | over 5 | 0.006 | 0.05 |
| 80 | 1 | over 5 | over 5 | 0.07 |
| 80 | 2 | over 5 | 0.18 | 0.05 |
| 80 | 3 | over 5 | 0.02 | 0.08 |
| 80 | 4 | over 5 | over 5 | 0.06 |
| 80 | 5 | over 5 | 0.16 | 0.06 |

A circuit whose gates join neighbours in a line keeps the usual order.

## A flat state for deep circuits

A state is kept as a [tensor train](https://github.com/thephoeron/hyperlattices/blob/main/docs/tensor-train.md)
unless `make-register` is told otherwise. That suits circuits of any depth whose qubits stay nearly
independent, and shallow ones on many qubits. A deep circuit in which every qubit comes to depend on
every other makes it as large as the whole space, and much slower than a list of all amplitudes
is. The encoding `flat-basis` of HYPERLATTICES is such a list, still exact:

```lisp
(defun layers (count depth)
  "DEPTH layers of :H on each of COUNT qubits, and :Z on every third with two controls next to it."
  (loop for layer below depth
        append (loop for q below count collect (list :h q))
        append (loop for q from (mod layer 3) below (- count 2) by 3
                     collect `(:controlled (,q ,(1+ q)) (:z ,(+ q 2))))))

(defparameter *flat*
  (run-circuit (make-register 9 :encoding 'flat-basis) (layers 9 5)))
(defparameter *train* (run-circuit (make-register 9) (layers 9 5)))
(equalp (density-matrix (reduced-state (register-hyperlattice *flat*) '(0 4)))
        (density-matrix (reduced-state (register-hyperlattice *train*) '(0 4))))  ; => T
```

Here are the times of `layers`, from a new register to its last state (milliseconds, SBCL 2.6.11 on
Linux):

| Qubits | Layers | Tensor train | Flat |
| ---: | ---: | ---: | ---: |
| 12 | 5 | 3 | 5 |
| 12 | 10 | 190 | 9 |
| 12 | 20 | over 10,000 | 10 |
| 16 | 5 | 2 | 36 |
| 16 | 10 | 680 | 73 |
| 16 | 20 | over 10,000 | 130 |
| 20 | 5 | 4 | 900 |
| 20 | 10 | 2,000 | 1,700 |
| 20 | 20 | over 10,000 | 5,800 |

Every function works as before, with the same results, and a seed draws the same outcomes and bits. The
state takes 16 · 2ⁿ octets for *n* qubits, however deep the circuit is: 16 MB for 20 qubits, and
0.5 GB for 25, with as much again while gates are applied. Noise that is not drawn takes that many
for each dimension of the mixture. An [order of the qubits](#the-order-of-the-qubits) makes no
difference to it.

## Operations

An operation is a list of a name, the qubits, and the angles if the gate has any:
`(:h 0)`, `(:cnot 0 1)`, `(:rz 2 (:half-tangent 1/3))`. A circuit is a list of
operations. In place of a name an operation can have [a gate itself](#gates-as-objects). The [photonic back end](../README.md#the-photonic-back-end) takes the same
lists, for one-qubit gates, SWAP and at most one CZ or CNOT, so such a circuit runs on
both when it has no angles. The back end takes an angle in radians, and the register
takes one [by its half-tangent](#angles).

### `gate-names`

The names of the gates below, as a fresh list. A gate that [a method adds](#adding-a-gate) is
not in it. [Noise](noise.md#noise-by-name) has names of its own, and goes into circuits as gates
do.

```lisp
(gate-names)
;; => (:ID :X :Y :Z :H :S :SDG :T :TDG :SQRT-X :PHASE :RX :RY :RZ :U3 :SWAP :SQRT-SWAP :ISING :CNOT :CZ :CH :BARENCO :TOFFOLI :FREDKIN :NAND :DEUTSCH)
```

## The gates

Matrices are written row by row, with the qubits in the order of the operation. An event
does not show a common factor of a gate's matrix, so a gate is exact as soon as *some
multiple* of its matrix has entries *p* + *q*√2, for complex rationals *p* and *q*. Most gates here
have a multiple with *q* = 0 everywhere: Hadamard is [[1, 1], [1, −1]] with no root of 2.
[T needs it](#the-root-of-2).

On one qubit:

| Operation | Matrix |
| --- | --- |
| `(:id q)` | 1 |
| `(:x q)`, `(:y q)`, `(:z q)` | the Pauli matrices [[0, 1], [1, 0]], [[0, −i], [i, 0]] and [[1, 0], [0, −1]] |
| `(:h q)` | [[1, 1], [1, −1]]/√2 |
| `(:s q)`, `(:sdg q)` | [[1, 0], [0, i]] and its inverse [[1, 0], [0, −i]] |
| `(:t q)`, `(:tdg q)` | [[1, 0], [0, e^(iπ/4)]] and its inverse [[1, 0], [0, e^(−iπ/4)]] |
| `(:sqrt-x q)` | [[1+i, 1−i], [1−i, 1+i]]/2, which twice is X |
| `(:phase q A)` | [[1, 0], [0, e^(iA)]] |
| `(:rx q A)` | [[cos(A/2), −i sin(A/2)], [−i sin(A/2), cos(A/2)]] |
| `(:ry q A)` | [[cos(A/2), −sin(A/2)], [sin(A/2), cos(A/2)]] |
| `(:rz q A)` | [[e^(−iA/2), 0], [0, e^(iA/2)]] |
| `(:u3 q θ φ λ)` | [[cos(θ/2), −e^(iλ) sin(θ/2)], [e^(iφ) sin(θ/2), e^(i(φ+λ)) cos(θ/2)]] |

On two:

| Operation | Matrix |
| --- | --- |
| `(:swap a b)` | \|01⟩ and \|10⟩ change places |
| `(:sqrt-swap a b)` | [[1+i, 1−i], [1−i, 1+i]]/2 on \|01⟩ and \|10⟩, which twice is SWAP |
| `(:ising a b A)` | cos(A/2) − i sin(A/2) X⊗X |
| `(:cnot control target)` | X on the target when the control is 1 |
| `(:cz control target)` | Z on the target when the control is 1 |
| `(:ch control target)` | H on the target when the control is 1 |
| `(:barenco control target φ α θ)` | e^(iα) [[cos θ, −i e^(−iφ) sin θ], [−i e^(iφ) sin θ, cos θ]] on the target when the control is 1 |

On three:

| Operation | Matrix |
| --- | --- |
| `(:toffoli a b target)` | X on the target when *a* and *b* are 1 |
| `(:fredkin control a b)` | SWAP on *a* and *b* when the control is 1 |
| `(:nand a b target)` | Toffoli, and then X on the target: \|a, b, 0⟩ goes to \|a, b, NAND(a, b)⟩ |
| `(:deutsch a b target θ)` | [[i cos θ, sin θ], [sin θ, i cos θ]] on the target when *a* and *b* are 1 |

```lisp
(defparameter *nand* (run-circuit (make-register 3) '((:x 0) (:nand 0 1 2))))
(probability (register-hyperlattice *nand*)
             (projection-onto (register-hyperlattice *nand*)
                              (product-vector (register-hyperlattice *nand*)
                                              '((0 1) (1 0) (0 1)))))  ; => 1
```

**Is that enough?** Yes, up to any precision. Circuits of H, S, T and CNOT, with one spare qubit,
are exactly the unitary matrices with entries in ℤ[1/√2, i] (B. Giles and P. Selinger, *Phys.
Rev. A* 87, 032332 (2013), DOI
[10.1103/PhysRevA.87.032332](https://doi.org/10.1103/PhysRevA.87.032332), from the abstract of
[arXiv 1212.0506v3](https://arxiv.org/abs/1212.0506v3), not compared with the published version).
Even without √2 the set is reported as universal: the circuits over X, CNOT, Toffoli, S and
e^(iπ/4)H, with one spare qubit, are the unitary matrices with entries in ℤ[1/2, i] (M. Amy, A. N.
Glaudell and N. J. Ross, *Quantum* 4, 252 (2020), DOI
[10.22331/q-2020-04-06-252](https://doi.org/10.22331/q-2020-04-06-252), read as
[arXiv 1908.06076](https://arxiv.org/abs/1908.06076), not compared with the published version).

## The root of 2

T puts e^(iπ/4) = (1 + i)/√2 on |1⟩, so no multiple of its matrix has only complex rational
entries. The state after it holds √2 too, and so do the probabilities. They stay exact, as
[numbers *p* + *q*√2](https://github.com/thephoeron/hyperlattices/blob/main/docs/root-two.md)
of HYPERLATTICES:

```lisp
(defparameter *t* (run-circuit (make-register 1) '((:h 0) (:t 0) (:h 0))))
(defparameter *zero* (projection-onto (register-hyperlattice *t*) '((1 0))))
(probability (register-hyperlattice *t*) *zero*)  ; => #<1/2+1/4*sqrt(2)>
(exact-float (probability (register-hyperlattice *t*) *zero*))  ; => 0.8535533905932737d0
```

The hyperlattice of such a register is a
[`root-two-quantum-hyperlattice`](https://github.com/thephoeron/hyperlattices/blob/main/docs/projection-hyperlattice.md#states-with-the-root-of-2).
Its events are the ones that there were before, and the generic functions of HYPERLATTICES have
methods for it: `probability`, `decoherence`, `density-matrix`, `purity`, `reduced-state` and the
others return what is true, with √2 where it is needed. A probability without √2 is a rational,
as always. Once √2 has been in a state, the hyperlattice keeps that class, also when every number in
it is a rational again. `equal-states-p` compares the states whatever their classes are:

```lisp
(class-name (class-of (register-hyperlattice *t*)))  ; => ROOT-TWO-QUANTUM-HYPERLATTICE
(run-circuit *t* '((:h 0) (:tdg 0) (:h 0)))
(density-matrix (register-hyperlattice *t*))  ; => #2A((1 0) (0 0))
(equal-states-p (register-hyperlattice *t*) (register-hyperlattice (make-register 1)))  ; => T
```

Common Lisp's `+`, `=` and `<` don't take these numbers. `exact-sum`, `exact-equal-p`,
`exact-less-p` and the other functions `exact-` do, and take rationals as well.

A gate of your own can have them in its matrix. This gate, done twice, is `:sqrt-x`. Its number *w*
is e^(iπ/4):

```lisp
(defparameter *w* (make-root-two-number 0 #C(1/2 1/2)))
(defparameter *root-of-sqrt-x*
  (let ((a (exact-quotient (exact-sum 1 *w*) 2))
        (b (exact-quotient (exact-difference 1 *w*) 2)))
    (make-gate (make-array '(2 2) :initial-contents (list (list a b) (list b a))))))
(defparameter *four* (run-circuit (make-register 1) (loop repeat 4 collect (list *root-of-sqrt-x* 0))))
(density-matrix (register-hyperlattice *four*))  ; => #2A((0 0) (0 1))
```

**What it costs.** Each number in the state becomes two, and a cut at most doubles, however many
T gates there are. A circuit without √2 costs what it did.

## Angles

An angle A is one of these:

| Argument | Angle |
| --- | --- |
| `(:half-tangent T)`, for a rational T | the A with tan(A/2) = T, between −π and π |
| `:half-turn` | π |
| `0` | 0 |

A turn by A is exact when tan(A/2) is rational, or A is a half turn. So T = 1 is a quarter
turn, T = −1 a quarter turn back, and T = 1/2 has the cosine 3/5 and the sine 4/5:

```lisp
(defparameter *turned* (run-circuit (make-register 1) '((:ry 0 (:half-tangent 1/2)))))
(density-matrix (register-hyperlattice *turned*))  ; => #2A((4/5 2/5) (2/5 1/5))
```

An angle in radians is refused, even one near a half turn. For a nonzero algebraic A,
which every rational and every float is, tan(A/2) is transcendental, by the theorem of
Lindemann and Weierstrass:

```lisp
(apply-operation *turned* '(:rx 0 1/2))
;; signals INEXACT-OPERATION: The register refused (:RX 0 1/2): no turn by 1/2 radians is exact: give (:half-tangent T), for the angle A with tan(A/2) = T, a rational, or :half-turn
```

A turn by 45 degrees about Z is `:t`, up to a phase. Turns by any angle, to an error that is known, are the rest of milestone 4 of the
[roadmap](../ROADMAP.md).

## Controls

`(:controlled (c …) operation)` does *operation* when every qubit in the list is 1. The
operation inside can have controls itself. For any number of controls the gate is
1 + P ⊗ (U − 1), for the event P that all controls are 1, so for a gate U on one qubit it
has two terms:

```lisp
(cdr (first (operation-maps '(:controlled (0 1 2 3 4 5 6) (:y 7)) 8)))
;; => #<LINEAR-MAP on 2^8, 2 terms>
```

**A control shows what an event does not.** Alone, `(:rz q :half-turn)` and `(:z q)` do
the same to every state, since their matrices differ by the factor −i. With a control the
factor counts, and the first is then an S on the control as well, backwards:

```lisp
(defun after (&rest operations)
  "The density matrix of two qubits, each in the state |+>, after OPERATIONS."
  (density-matrix (register-hyperlattice
                   (run-circuit (make-register 2) (list* '(:h 0) '(:h 1) operations)))))

(equalp (after '(:rz 1 :half-turn)) (after '(:z 1)))  ; => T
(equalp (after '(:controlled (0) (:rz 1 :half-turn))) (after '(:cz 0 1)))  ; => NIL
(equalp (after '(:controlled (0) (:rz 1 :half-turn))) (after '(:cz 0 1) '(:sdg 0)))  ; => T
```

So the matrices above are the gates with their phases, and a control uses them.

**And it needs a root.** Call a number exact if it is *p* + *q*√2, for complex rationals *p* and
*q*. Sums, products and quotients of exact numbers are exact. Let M be a multiple of the gate U with
exact entries, and M\*M = *c*. Then the controlled gate is exact exactly when √*c* is:

- If it is, then U = M/√*c*, for the positive multiples kept here, has exact entries, and so has
  the controlled gate.
- If some multiple λ(1 ⊕ U) has exact entries, then λ is one of them, and so U = M/√*c* has
  exact entries, and √*c* is exact as well.

For Hadamard *c* is 2, so `:ch` is exact, with √2 in it. For `:rx`, `:ry` and `:rz` with
T = p/q the condition is that p² + q² is a square or twice a square:

```lisp
(apply-operation *bell* '(:controlled (0) (:rx 1 (:half-tangent 3/4))))
(probability (register-hyperlattice *bell*) *phi+*)  ; => 81/100
(apply-operation *bell* '(:controlled (0) (:rx 1 (:half-tangent 1/2))))
;; signals INEXACT-OPERATION: The register refused (:CONTROLLED (0) (:RX 1 (:HALF-TANGENT 1/2))): with a control the gate needs a root that is not exact
```

So a quarter turn, with T = 1, takes a control. `:phase`, `:barenco` and `:deutsch` take one for
any T, since their entries are complex rationals as they stand.

## Gates as objects

An operation finds its gate by the name, and puts it on the qubits. The gate itself is an
object. It is made from its matrix, on qubits 0, 1 … of its own, and is checked once.

![Hasse diagram of six classes, each with the name of an operation inside: IDENTITY-GATE with ID is under DIAGONAL-GATE with Z and PERMUTATION-GATE with X, both are under MONOMIAL-GATE with Y, that is under GATE with H, and GATE is under QUANTUM-OPERATION with N, for noise such as a bit flip](assets/images/hasse/gates.svg)

The class above them, [`quantum-operation`](noise.md#quantum-operations-as-objects), is that of
noise. A gate is the quantum operation with one outcome, which is certain.

### `gate`

The class of all gates, and of those that have none of the forms below: `:h`, `:sqrt-x`,
`:rx`, `:ry`, `:u3`, `:sqrt-swap`, `:ising`, `:ch`, `:barenco` and `:deutsch`, for most angles.

### `monomial-gate`

A `gate` whose matrix has one entry in each row that is not 0: `:y`. It takes basis states
to basis states, up to a phase.

### `diagonal-gate`

A `monomial-gate` whose matrix is 0 off the diagonal: `:z`, `:s`, `:sdg`, `:t`, `:tdg`, `:phase`, `:rz`
and `:cz`. It leaves the probability of every basis state as it was.

### `permutation-gate`

A `monomial-gate` with a *positive* multiple that has a single 1 in each row: `:x`, `:swap`,
`:cnot`, `:toffoli`, `:fredkin` and `:nand`. It takes basis states to basis states without a
phase, and |+…+⟩ to itself.

### `identity-gate`

A gate that is both, and so a positive multiple of 1: `:id`.

The multiple is positive because a control makes a phase show: −1 is a `diagonal-gate` and no
`identity-gate`. The classes say how a gate acts. They don't make it faster, since
`transform` sees the form of a matrix by itself.

### `make-gate` *matrix*

The gate with *matrix* or any positive multiple of it, in the most specific class. A row's
number has qubit 0 as its leftmost bit. The entries are rationals, complex rationals and
[numbers with √2](#the-root-of-2), and a matrix that is no multiple of a unitary matrix is
refused.

```lisp
(defparameter *mixer* (make-gate #2A((3 #C(0 4)) (#C(0 4) 3))))
(class-name (class-of *mixer*))    ; => GATE
(class-name (class-of (make-gate #2A((0 1 0 0) (0 0 1 0) (0 0 0 1) (1 0 0 0)))))
;; => PERMUTATION-GATE
(make-gate #2A((1 1) (0 1)))
;; signals OPERATION-ERROR: The register refused #2A((1 1) (0 1)): it is no multiple of a unitary matrix
```

An operation can begin with a gate:

```lisp
(defparameter *mixed* (run-circuit (make-register 1) (list (list *mixer* 0))))
(density-matrix (register-hyperlattice *mixed*))
;; => #2A((9/25 #C(0 -12/25)) (#C(0 12/25) 16/25))
```

### `gate-qubits` *gate*

The number of qubits that *gate* acts on.

### `gate-map` *gate*

Its [linear map](#linear-maps) on that many qubits.

```lisp
(gate-qubits (find-gate :toffoli))  ; => 3
(gate-map (find-gate :toffoli))    ; => #<LINEAR-MAP on 2^3, 2 terms>
```

### `find-gate` *name* `&rest` *angles*

The gate of that name: a generic function, with a method for each name. A gate without angles
is made when the library is loaded, and is the same object at every call. One with angles is
made when it is asked for, so a circuit that uses it often is faster with the gate itself. A
gate is a name of itself.

```lisp
(eq (find-gate :x) (find-gate :x))  ; => T
(class-name (class-of (find-gate :rx '(:half-tangent 1/3))))  ; => GATE
(class-name (class-of (find-gate :rx :half-turn)))  ; => MONOMIAL-GATE
```

### `gate-angle-count` *name*

The number of angles that a name takes: a generic function that says 0 unless a method says
more. In `(:rx 0 0)`, only the name says which 0 is a qubit.

### `gate-adjoint` *gate*

The gate that undoes *gate*, its phase included. It has the class of *gate*.

### `controlled-gate` *gate* `&optional` *controls*

*gate* with *controls* controls, 1 by default, on the qubits before its own. It has the class
of *gate*, and [needs a root](#controls) as `:controlled` does.

```lisp
(defparameter *back* (gate-adjoint *mixer*))
(run-circuit *mixed* (list (list *back* 0)))
(density-matrix (register-hyperlattice *mixed*))  ; => #2A((1 0) (0 0))
(gate-map (controlled-gate *mixer* 5))  ; => #<LINEAR-MAP on 2^6, 2 terms>
```

**Why the class stays.** The adjoint of a matrix has its entries in the mirrored places, and
the adjoint of a permutation is its inverse. With controls the matrix has the block of the
gate, scaled to be unitary, and 1 on the rest of the diagonal. So each form stays, and comes
only from a gate that has it. Products stay in a class for the same reason, and can also fall
into one under it: Y after Y is 1.

### Adding a gate

One method on `find-gate` adds a gate, in any package. It works in circuits, under controls and
on any qubits:

```lisp
(defmethod find-gate ((name (eql :mixer)) &rest angles)
  "The gate *MIXER*."
  (declare (ignore angles))
  *mixer*)

(defparameter *three* (run-circuit (make-register 3) '((:x 2) (:controlled (2) (:mixer 0)))))
(density-matrix (reduced-state (register-hyperlattice *three*) '(0)))
;; => #2A((9/25 #C(0 -12/25)) (#C(0 12/25) 16/25))
```

A gate with angles needs a method on `gate-angle-count` as well. What it takes need not be an
angle. This one adds a number to two qubits, modulo 4:

```lisp
(defmethod gate-angle-count ((name (eql :add)))
  "One number."
  1)

(defmethod find-gate ((name (eql :add)) &rest angles)
  "Add the integer in ANGLES to the number that two qubits hold, modulo 4."
  (let ((matrix (make-array '(4 4) :initial-element 0)))
    (dotimes (j 4 (make-gate matrix))
      (setf (aref matrix (mod (+ j (first angles)) 4) j) 1))))

(defparameter *sum* (run-circuit (make-register 2) '((:x 1) (:add 0 1 2))))
(density-matrix (register-hyperlattice *sum*))
;; => #2A((0 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 1))
```

## What a gate does to events

A gate moves events as well as states, by the same map. Order, meet, hyperjoin and
complement stay as they were, and an event has the probability after the gate that the
event it came from had before.

![Hasse diagram of events of two qubits, each with its image under CNOT beside it: |00> stays, |+0> and the Bell event P+ change places, so do |-0> and P-, and |10> and |11>, and the event B0 that the second bit is 0 changes places with the event E that both bits are equal](assets/images/hasse/cnot.svg)

The diagram has the image of each event under CNOT beside it. The four events under B0,
"the second bit is 0", go to the four under E, "both bits are equal", and |00⟩ is under
both and stays. The events |+0⟩ and |−0⟩ are of one qubit each, and their images P+ and P−
are the Bell events. So a gate on the register does not come down to one map for each
qubit, and that is why the register keeps one hyperlattice for all of them.

## Linear maps

### `operation-maps` *operation qubits*

The [linear maps](https://github.com/thephoeron/hyperlattices/blob/main/docs/linear-map.md)
of *operation* on a register of *qubits* qubits, as a fresh list of conses of a weight *w*
and a map K. The state R goes to the sum of *w* K R K\* over the list. A gate has one map,
with the weight 1/*c* for its `unitary-factor` *c*. [Noise](noise.md) has one for each of its
outcomes. A map with √2 in it is a `root-two-map`, and a weight can have √2 as well.

```lisp
(operation-maps '(:h 1) 2)         ; => ((1/2 . #<LINEAR-MAP on 2^2, 1 term>))
(defparameter *cnot* (cdr (first (operation-maps '(:cnot 0 1) 2))))
(unitary-factor *cnot*)            ; => 1
```

`transform` applies such a map to an event:

```lisp
(defparameter *pair* (register-hyperlattice (make-register 2)))
(equal-elements-p *pair*
                  (transform *cnot* (projection-onto *pair* '((1 0 1 0))))  ; |+0>
                  (projection-onto *pair* '((1 0 0 1))))  ; => T
```

## What is refused

### `operation-error`

An operation, a circuit or a number of qubits that a register can't use: an unknown name,
a wrong number of arguments, a qubit that there is not or that is named twice, an argument
that is no angle, a matrix that is no gate.

### `operation-error-operation` *condition*

What was refused.

### `operation-error-reason` *condition*

Why, as a string.

### `inexact-operation`

An `operation-error` for a gate that exists and that no exact matrix gives: a turn by an angle in
radians, a float in a matrix, a control on a gate with another root than √2.

```lisp
(handler-case (run-circuit (make-register 2) '((:h 0) (:rz 0 1/2)))
  (inexact-operation (condition) (operation-error-operation condition)))  ; => (:RZ 0 1/2)
(run-circuit (make-register 2) '((:h 0) (:cnot 0 2)))
;; signals OPERATION-ERROR: The register refused (:CNOT 0 2): 2 is no qubit: the qubits are the integers from 0 below 2
```

## The names of PROTOCOL-PHI

[PROTOCOL-PHI](https://github.com/thephoeron/protocol-phi/) names its gates as generic
functions. Its documentation gives their matrices, and these are the operations with those
matrices. The methods themselves are milestone 7 of the roadmap.

| PROTOCOL-PHI 2.0.0 | Operation |
| --- | --- |
| `id`, `pauli-x`, `qnot`, `pauli-y`, `pauli-z`, `hadamard` | `:id`, `:x`, `:x`, `:y`, `:z`, `:h` |
| `square-root-of-not`, `pi/4`, `sdg` | `:sqrt-x`, `:s`, `:sdg` |
| `pi/8`, `t-dagger` | `:t`, `:tdg` |
| `rotation`, `u[1]` | `:phase` |
| `r[x]`, `r[y]`, `r[z]` | `:rx`, `:ry`, `:rz` |
| `u`, `u[3]` | `:u3` |
| `u[2]` with φ and λ | `:u3` with `(:half-tangent 1)`, φ and λ |
| `swap`, `sqrt-swap`, `ising` | `:swap`, `:sqrt-swap`, `:ising` |
| `cnot`, `controlled-pauli-x`, `controlled-pauli-z` | `:cnot`, `:cnot`, `:cz` |
| `controlled-hadamard` | `:ch` |
| `controlled-pauli-y` | `(:controlled (a) (:y b))` |
| `controlled-phase` | `(:controlled (a) (:phase b A))` |
| `b[3]`, `d-theta` | `:barenco`, `:deutsch` |
| `toffoli`, `fredkin`, `nand` | `:toffoli`, `:fredkin`, `:nand` |
| `u-theta`, `u2`, `u[0]` | none: PROTOCOL-PHI does not define them |

PROTOCOL-PHI does not say which qubit of `nand` holds the result, and here it is the third.
OpenQASM defines `u[1]`, `u[2]` and `u[3]` with another phase, which only a control would
show.

## What it costs

A state is kept as a
[tensor train](https://github.com/thephoeron/hyperlattices/blob/main/docs/tensor-train.md),
and its size is set by its largest cut. States with structure stay small on any number of
qubits, and states without it double with every two qubits. Here are 64 qubits in the state
(|0…0⟩ + |1…1⟩)/√2:

```lisp
(defun ghz (count)
  "A register of COUNT qubits in the state |0...0> + |1...1>."
  (run-circuit (make-register count)
               (cons '(:h 0) (loop for q from 1 below count collect (list :cnot (1- q) q)))))

(defparameter *ghz* (register-hyperlattice (ghz 64)))
(reduce #'max (schmidt-ranks *ghz*))  ; => 2
(density-matrix (reduced-state *ghz* '(5 40)))
;; => #2A((1/2 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 1/2))
```

The register agrees with quantum mechanics and does not make it fast. The
[roadmap](../ROADMAP.md#what-it-costs) has measurements, and
[`tests/tools/circuits.lisp`](../tests/tools/circuits.lisp) times whole circuits.

## Experiments

Things to try at the REPL, with no particular goal.

**Find hidden bits.** The circuit of Bernstein and Vazirani finds a list of bits with one
use of the CNOTs that hide it:

```lisp
(defun find-bits (bits)
  "The bits of the basis state in which the circuit that hides BITS ends."
  (let* ((count (length bits))
         (all (loop for q below count collect (list :h q)))
         (space (register-hyperlattice
                 (run-circuit (make-register (1+ count))
                              (append all (list (list :x count) (list :h count))
                                      (loop for bit in bits
                                            for q from 0
                                            when (= bit 1) collect (list :cnot q count))
                                      all)))))
    (loop for q below count
          collect (aref (density-matrix (reduced-state space (list q))) 1 1))))

(find-bits '(1 0 1 1 0 0 1 0 1 1 1 0))  ; => (1 0 1 1 0 0 1 0 1 1 1 0)
```

Every probability is 0 or 1, exactly. What happens without the last row of Hadamards?

**Turn a little, many times.** An angle with a rational half-tangent, apart from 0, a
quarter turn and a half turn, is no rational part of a full turn (a theorem of Niven), so
the turns never come back to the start, and the numbers grow:

```lisp
(defun turned (times)
  "The probability of 1 after TIMES turns with the half-tangent 1/2."
  (aref (density-matrix
         (register-hyperlattice
          (run-circuit (make-register 1)
                       (loop repeat times collect '(:ry 0 (:half-tangent 1/2))))))
        1 1))

(loop for times from 0 to 5 collect (turned times))
;; => (0 1/5 16/25 121/125 576/625 1681/3125)
```

How many turns bring the qubit within 1/1000 of |1⟩?

**Order the qubits badly.** `(ghz 64)` has no cut above 2. Six Bell pairs do too, with
partners side by side. Put the partners half the register apart and look again:

```lisp
(defun largest-cut-of-pairs (distance)
  "The largest cut of six Bell pairs with partners DISTANCE apart, 1 or 6."
  (reduce #'max
          (schmidt-ranks
           (register-hyperlattice
            (run-circuit (make-register 12)
                         (loop for k below 6
                               for a = (if (= distance 1) (* 2 k) k)
                               collect (list :h a)
                               collect (list :cnot a (+ a distance))))))))

(list (largest-cut-of-pairs 1) (largest-cut-of-pairs 6))  ; => (2 64)
```

Which `:swap` gates bring it down again? [`suggest-order`](#the-order-of-the-qubits) needs none.

---

Written by Claude (Anthropic), orchestrated by "the Phoeron" Colin J.E. Lupton, who
maintains the library.

Back to the [documentation index](index.md).
