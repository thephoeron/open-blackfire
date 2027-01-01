# The quantum register and its gates

Package: `blackfire/quantum-register`, in the system `open-blackfire`.

A **quantum register** is a number of qubits in a joint state. It holds a
[projection hyperlattice](https://github.com/thephoeron/hyperlattices/blob/main/docs/projection-hyperlattice.md)
of [HYPERLATTICES](https://github.com/thephoeron/hyperlattices), and quantum gates move
its state. A gate is a matrix of complex rationals and their multiples of √2, and all that follows
from it is exact. A gate that has no such matrix is refused, never rounded, unless you say how near
is near enough. Then the quantum register says how far off its probabilities can be.

- [Quick start](#quick-start)
- [Quantum registers](#quantum-registers)
- [Operations](#operations)
- [The gates](#the-gates)
- [The root of 2](#the-root-of-2)
- [Angles](#angles)
- [How far off a run can be](#how-far-off-a-run-can-be)
- [Controls](#controls)
- [Undoing and conjugating an operation](#undoing-and-conjugating-an-operation)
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

(defpackage #:my-quantum-circuits
  (:use #:cl #:blackfire/quantum-register #:hyperlattices))

(in-package #:my-quantum-circuits)
```

A new quantum register has every qubit in the state |0⟩. A Hadamard gate and a CNOT make a Bell
pair:

```lisp
(defparameter *bell* (make-quantum-register 2))

(run-quantum-circuit *bell* '((:h 0) (:cnot 0 1)))
(density-matrix (quantum-register-hyperlattice *bell*))
;; => #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
```

Events, probabilities, decoherence and the hyperjoin are those of HYPERLATTICES:

```lisp
(defparameter *space* (quantum-register-hyperlattice *bell*))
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

## Quantum registers

### `quantum-register`

The class of quantum registers. A quantum register holds a hyperlattice and is none itself: a gate
gives a new hyperlattice with the new state, and leaves the old one as it was, while the quantum
register stays the same object. A quantum register prints its number of qubits.

### `make-quantum-register` *qubits* `&key` *seed order encoding*

A quantum register of *qubits* qubits, all in the state |0⟩. The qubits are numbered from 0, and
qubit 0 is the leftmost in |01…⟩ and in a vector. The [*seed*](noise.md#seeds) decides what is
drawn in measurements and in runs with noise. The [*order*](#the-order-of-the-qubits), a list of
all the qubits, says which of them is in the first factor of the hyperlattice, which in the
second, and so on. Without it, that is the order of their numbers. The
[*encoding*](#a-flat-state-for-deep-quantum-circuits) says how the state is kept.

### `quantum-register-qubits` *quantum-register*

The number of qubits.

### `quantum-register-hyperlattice` *quantum-register*

The quantum hyperlattice that holds the events and the present state: a
`projection-quantum-hyperlattice`, or [after a gate such as T](#the-root-of-2) a
`root-two-quantum-hyperlattice`. No later operation changes it, so it can be kept to compare
with:

```lisp
(defparameter *one* (make-quantum-register 1))
(defparameter *before* (quantum-register-hyperlattice *one*))
(quantum-register-qubits *one*)            ; => 1
(progn (apply-operation *one* '(:x 0)) (density-matrix (quantum-register-hyperlattice *one*)))
;; => #2A((0 0) (0 1))
(density-matrix *before*)          ; => #2A((1 0) (0 0))
```

### `apply-operation` *quantum-register operation*

Changes the state of *quantum-register* by one operation and returns *quantum-register*.

### `run-quantum-circuit` *quantum-register quantum-circuit*

Changes the state of *quantum-register* by each operation of the list *quantum-circuit*, from the first to
the last, and returns *quantum-register*. All the operations are checked before the first is
applied, so an error leaves the quantum register as it was.

One call with a whole quantum circuit gives the same state as one call for each operation, in less
time. The gates go to HYPERLATTICES together, which joins those that share a qubit into one
map where that map is no larger. Only an operation with several outcomes stands between them,
and in `sample-quantum-circuit` not even that, when its probabilities are the same in every state.

These two and the readers are generic functions, with methods on `quantum-register`.

## The order of the qubits

The state of a quantum register is small when qubits that share gates are near each other in it.
[What it costs](#what-it-costs) says why. Six Bell pairs have the largest cut
that 12 qubits can have when their partners are six apart, and one of the smallest when the
partners are neighbours:

```lisp
(defparameter *pairs*
  (loop for k below 6 collect (list :h k) collect (list :cnot k (+ k 6))))

(defun largest-cut (quantum-register)
  "The largest cut of the state of QUANTUM-REGISTER."
  (reduce #'max (schmidt-ranks (quantum-register-hyperlattice quantum-register))))

(largest-cut (run-quantum-circuit (make-quantum-register 12) *pairs*))  ; => 64
(suggest-order *pairs* 12)  ; => (0 6 1 7 2 8 3 9 4 10 5 11)
(defparameter *ordered*
  (run-quantum-circuit (make-quantum-register 12 :order (suggest-order *pairs* 12)) *pairs*))
(largest-cut *ordered*)  ; => 2
```

Everything that takes or returns the number of a qubit goes on as before: operations, measured
bits, samples. Only the hyperlattice has its factors in the new order, so events and
`reduced-state` need the place of a qubit there:

```lisp
(density-matrix (reduced-state (quantum-register-hyperlattice *ordered*)
                               (list (position 0 (quantum-register-order *ordered*))
                                     (position 6 (quantum-register-order *ordered*)))))
;; => #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
```

The order changes no probability. A seed draws the same outcomes in `sample-quantum-circuit`, but
`measure-qubits` and `sample-qubits` draw the bits in the order of the factors, so there it can
find others.

### `quantum-register-order` *quantum-register*

The list of the qubits in the order of the factors.

### `suggest-order` *quantum-circuit qubits*

An order for a quantum circuit on that many qubits. It does none of the operations. From their
linear maps it works out a bound for each cut in a given order, and looks for an order in which the
sum of the bounds is small. The usual order comes back unless another has a bound at least four
times smaller.

A smaller bound is no promise of a smaller state. Often the state stays far below its bound,
which knows nothing of gates that undo each other. In random quantum circuits of H, S, Pauli gates,
CNOT, CZ, Toffoli and Fredkin, with two gates for each qubit after a first row of Hadamards, it took
six of eight to a small fraction of a second, and two on 80 qubits stayed too large (seconds in SBCL
2.6.11 on Linux, one run each):

| Qubits | Quantum circuit | Usual order | Suggested order | Finding it |
| --- | --- | --- | --- | --- |
| 40 | 1 | 3.9 | 0.04 | 0.01 |
| 40 | 2 | 0.04 | 0.001 | 0.01 |
| 40 | 3 | over 5 | 0.006 | 0.05 |
| 80 | 1 | over 5 | over 5 | 0.07 |
| 80 | 2 | over 5 | 0.18 | 0.05 |
| 80 | 3 | over 5 | 0.02 | 0.08 |
| 80 | 4 | over 5 | over 5 | 0.06 |
| 80 | 5 | over 5 | 0.16 | 0.06 |

A quantum circuit whose gates join neighbours in a line keeps the usual order.

## A flat state for deep quantum circuits

A state is kept as a [tensor train](https://github.com/thephoeron/hyperlattices/blob/main/docs/tensor-train.md)
unless `make-quantum-register` is told otherwise. That suits quantum circuits of any depth whose qubits stay
nearly independent, and shallow ones on many qubits. A deep quantum circuit in which every qubit comes to
depend on every other makes it as large as the whole space, and much slower than a list of all amplitudes
is. The encoding `flat-basis` of HYPERLATTICES is such a list, still exact:

```lisp
(defun layers (count depth)
  "DEPTH layers of :H on each of COUNT qubits, and :Z on every third with two controls next to it."
  (loop for layer below depth
        append (loop for q below count collect (list :h q))
        append (loop for q from (mod layer 3) below (- count 2) by 3
                     collect `(:controlled (,q ,(1+ q)) (:z ,(+ q 2))))))

(defparameter *flat*
  (run-quantum-circuit (make-quantum-register 9 :encoding 'flat-basis) (layers 9 5)))
(defparameter *train* (run-quantum-circuit (make-quantum-register 9) (layers 9 5)))
(equalp (density-matrix (reduced-state (quantum-register-hyperlattice *flat*) '(0 4)))
        (density-matrix (reduced-state (quantum-register-hyperlattice *train*) '(0 4))))  ; => T
```

Here are the times of `layers`, from a new quantum register to its last state (milliseconds, SBCL
2.6.11 on Linux):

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
state takes 16 · 2ⁿ octets for *n* qubits, however deep the quantum circuit is: 16 MB for 20 qubits,
and 0.5 GB for 25, with as much again while gates are applied. Noise that is not drawn takes that many
for each dimension of the mixture. An [order of the qubits](#the-order-of-the-qubits) makes no
difference to it.

## Operations

An operation is a list of a name, the qubits, and the angles if the gate has any:
`(:h 0)`, `(:cnot 0 1)`, `(:rz 2 (:half-tangent 1/3))`. A quantum circuit is a list of
operations. In place of a name an operation can have [a gate itself](#gates-as-objects). The [photonic back end](../README.md#the-photonic-back-end) takes the same
lists, for one-qubit gates, SWAP and at most one CZ or CNOT, so such a quantum circuit runs on
both when it has no angles. The back end takes an angle in radians, and the quantum register
takes one [by its half-tangent](#angles).

### `gate-names`

The names of the gates below, as a fresh list. A gate that [a method adds](#adding-a-gate) is
not in it. [Noise](noise.md#noise-by-name) has names of its own, and goes into quantum circuits as
gates do.

```lisp
(gate-names)
;; => (:ID :X :Y :Z :H :S :SDG :T :TDG :SQRT-X :PHASE :RX :RY :RZ :U :U3 :U-THETA :U2 :SWAP :SQRT-SWAP :ISING :CNOT :CZ :CH :BARENCO :TOFFOLI :FREDKIN :NAND :DEUTSCH)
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
| `(:u q θ φ λ)` | `:rz` by λ, then `:ry` by θ, then `:rz` by φ, as one gate |
| `(:u3 q θ φ λ)` | [[cos(θ/2), −e^(iλ) sin(θ/2)], [e^(iφ) sin(θ/2), e^(i(φ+λ)) cos(θ/2)]] |
| `(:u-theta q θ)` | [[cos θ, sin θ], [−sin θ, cos θ]], which is `(:ry q −2θ)` |
| `(:u2 q φ θ ψ α)` | e^(iα) D(φ) [[cos θ, −sin θ], [sin θ, cos θ]] D(ψ), with D(A) = [[e^(−iA), 0], [0, e^(iA)]] |

The last two are the gates `u-theta` and `u2` of L. Spector's
[QGAME](https://github.com/thephoeron/qgame/blob/master/qgame.lisp).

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
(defparameter *nand* (run-quantum-circuit (make-quantum-register 3) '((:x 0) (:nand 0 1 2))))
(probability (quantum-register-hyperlattice *nand*)
             (projection-onto (quantum-register-hyperlattice *nand*)
                              (product-vector (quantum-register-hyperlattice *nand*)
                                              '((0 1) (1 0) (0 1)))))  ; => 1
```

**Is that enough?** Yes, up to any precision. Quantum circuits of H, S, T and CNOT, with one spare
qubit, are exactly the unitary matrices with entries in ℤ[1/√2, i] (B. Giles and P. Selinger, *Phys.
Rev. A* 87, 032332 (2013), DOI
[10.1103/PhysRevA.87.032332](https://doi.org/10.1103/PhysRevA.87.032332), from the abstract of
[arXiv 1212.0506v3](https://arxiv.org/abs/1212.0506v3), not compared with the published version).
Even without √2 the set is reported as universal: the quantum circuits over X, CNOT, Toffoli, S and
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
(defparameter *t* (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0) (:h 0))))
(defparameter *zero* (projection-onto (quantum-register-hyperlattice *t*) '((1 0))))
(probability (quantum-register-hyperlattice *t*) *zero*)  ; => #<1/2+1/4*sqrt(2)>
(exact-float (probability (quantum-register-hyperlattice *t*) *zero*))  ; => 0.8535533905932737d0
```

The hyperlattice of such a quantum register is a
[`root-two-quantum-hyperlattice`](https://github.com/thephoeron/hyperlattices/blob/main/docs/projection-hyperlattice.md#states-with-the-root-of-2).
Its events are the ones that there were before, and the generic functions of HYPERLATTICES have
methods for it: `probability`, `decoherence`, `density-matrix`, `purity`, `reduced-state` and the
others return what is true, with √2 where it is needed. A probability without √2 is a rational,
as always. Once √2 has been in a state, the hyperlattice keeps that class, also when every number in
it is a rational again. `equal-states-p` compares the states whatever their classes are:

```lisp
(class-name (class-of (quantum-register-hyperlattice *t*)))  ; => ROOT-TWO-QUANTUM-HYPERLATTICE
(run-quantum-circuit *t* '((:h 0) (:tdg 0) (:h 0)))
(density-matrix (quantum-register-hyperlattice *t*))  ; => #2A((1 0) (0 0))
(equal-states-p (quantum-register-hyperlattice *t*) (quantum-register-hyperlattice (make-quantum-register 1)))  ; => T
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
(defparameter *four* (run-quantum-circuit (make-quantum-register 1) (loop repeat 4 collect (list *root-of-sqrt-x* 0))))
(density-matrix (quantum-register-hyperlattice *four*))  ; => #2A((0 0) (0 1))
```

**What it costs.** Each number in the state becomes two, and a cut at most doubles, however many
T gates there are. A quantum circuit without √2 costs what it did.

## Angles

An angle A is one of these:

| Argument | Angle |
| --- | --- |
| `0` and `:half-turn` | 0 and π |
| `(:half-tangent T)` | the A with tan(A/2) = T, between −π and π. T is a rational, or a [number with √2](#the-root-of-2) |
| `(:pi R)`, for a rational R | *R*π, when 4*R* is a whole number |
| `(:pi R TOLERANCE)` | *R*π |
| `(:radians A TOLERANCE)`, for a real number A | A radians |
| a real number A | A radians, within [`*angle-tolerance*`](#angle-tolerance) |

The first three are exact. A turn by A is exact when tan(A/2) is *p* + *q*√2 for rationals *p* and
*q*, or A is a half turn. So T = 1 is a quarter turn, T = −1 a quarter turn back, and T = 1/2 has the
cosine 3/5 and the sine 4/5:

```lisp
(defparameter *turned* (run-quantum-circuit (make-quantum-register 1) '((:ry 0 (:half-tangent 1/2)))))
(density-matrix (quantum-register-hyperlattice *turned*))  ; => #2A((4/5 2/5) (2/5 1/5))
```

**Any other angle needs a tolerance,** a positive number of radians. It stands for the *simplest*
exact turn within that: the one whose tan(A/2) is the fraction with the least denominator.

```lisp
(defparameter *third* (run-quantum-circuit (make-quantum-register 1) '((:ry 0 (:pi 1/3 1/1000000)))))
(density-matrix (quantum-register-hyperlattice *third*))
;; => #2A((978121/1304162 564719/1304162) (564719/1304162 326041/1304162))
(exact-float (aref (density-matrix (quantum-register-hyperlattice *third*)) 1 1))  ; => 0.25000038338795333d0
```

Without one it is refused:

```lisp
(apply-operation *turned* '(:rx 0 1/2))
;; signals INEXACT-OPERATION: The quantum register refused (:RX 0 1/2): no turn by 1/2 radians is exact: give a tolerance, as in (:radians 1/2 1/1000000), or an angle that is exact: (:half-tangent T), for the angle A with tan(A/2) = T, a multiple of (:pi 1/4), or :half-turn
```

*Why no other angle is exact.* For a nonzero algebraic A, which every rational and every float is,
tan(A/2) is transcendental, by the theorem of Lindemann and Weierstrass. If a turn by *R*π is exact,
then e^(i*R*π) is a root of 1 in the field ℚ(e^(iπ/4)), which has no others than the eighth ones.

**A turn back undoes a turn, exactly.** What stands for −A is the opposite of what stands for A, when
both have one tolerance:

```lisp
(run-quantum-circuit *third* '((:ry 0 (:pi -1/3 1/1000000))))
(density-matrix (quantum-register-hyperlattice *third*))  ; => #2A((1 0) (0 0))
```

**How small should the tolerance be?** The fraction has about 3.3 binary digits more, in both its
numbers together, for each decimal digit less of tolerance. So a small tolerance costs little for one
turn. The numbers of the state grow with every turn, though, and there a larger one is faster.

**The same turn on every Lisp.** The library works out π, the cosine and the sine in whole numbers,
with bounds on their errors, and takes no float function for it. π comes from
[F. Bellard's series of 1997](https://bellard.org/pi/pi_bin/pi_bin.html). A float as an angle is the
rational that it is.

### `nearest-turn` *angle tolerance*

The simplest exact angle within *tolerance* of *angle*, as `0`, `:half-turn` or `(:half-tangent T)`. A
plain number is in radians, and an angle that is exact stays as it is. The second value is the most
that the change does to any probability: see [below](#how-far-off-a-run-can-be).

```lisp
(nearest-turn 1 1/1000)          ; => (:HALF-TANGENT 35/64), 3877433389/8796093022208
(nearest-turn '(:pi 1/3) 1/1000)  ; => (:HALF-TANGENT 15/26), 352342315/1099511627776
(nearest-turn '(:pi 1/4) 1/1000)  ; => (:HALF-TANGENT #<-1+1*sqrt(2)>), 0
```

It takes whole turns off. [Only a control](#controls) can show that, and an operation keeps their sign.

### `*angle-tolerance*`

The tolerance of an angle that brings none. It is NIL at first, and then such an angle is refused
unless it is exact. Bind it to run a quantum circuit whose angles are plain radians, as the
[photonic back end](https://github.com/thephoeron/open-blackfire#photonic-back-end) takes them:

```lisp
(let ((*angle-tolerance* 1/1000000))
  (run-quantum-circuit (make-quantum-register 2) '((:rx 0 0.3d0) (:rz 1 1/2) (:cz 0 1))))
```

A number near an exact angle is not taken for it: 0.785398 is not π/4. Write `(:pi 1/4)`.

## How far off a run can be

### `gate-error-bound` *gate*

The most that any probability changes because *gate* stands for the gate that was asked for: in any
state, for any event, and with any controls. It is 0 for a gate that is exact.

```lisp
(gate-error-bound (find-gate :rx '(:pi 1/3 1/1000000)))  ; => 249216915/562949953421312
(gate-error-bound (find-gate :x))                        ; => 0
```

For a gate with one angle it is sin(δ/2), rounded up, where δ is what lies between the two angles. The
bounds of several angles add up, and the angles θ and φ of `:barenco` and θ of `:deutsch` count twice,
since what turns there is twice the angle.

*Proof.* Let U be the gate that was asked for and U W the one that is done. Up to a factor that no event
shows, W has the eigenvalues e^(±iδ/2), and with controls also a 1, or the like in between. So ⟨ψ|W|ψ⟩
is in the triangle or on the line with these corners, which is cos(δ/2) or more away from 0. Two pure states with
the inner product *a* give an event probabilities that differ by √(1 − |*a*|²) at most, here
sin(δ/2). A mixed state is a mean of pure ones. ∎

### `quantum-register-error-bound` *quantum-register*

The sum of the bounds of all gates so far. Nothing that a run can find has a probability that is off by
more.

```lisp
(float (quantum-register-error-bound *third*) 1d0)  ; => 8.853963429089617d-7
```

That was one turn there and one back. The bound can't know that they undo each other.
[`sample-runs`](noise.md#sample-runs-quantum-register-quantum-circuit-qubits-number) and `operation-outcomes` leave the
quantum register as it was, and its bound too. The bound for what they return is the one that
`run-quantum-circuit` leaves after the same quantum circuit.

*Why the sum is enough.* The largest difference in the probability of any event is a distance between
two states. Gates, noise and measurements never make it larger, and each gate that is not exact adds
its own bound at most. ∎ Lost runs count too: `quantum-register-success-probability`, and the probability of a result
in a run that is not lost, are off by no more than the bound.

**After a rare result a state can be farther off.** The bound is about all that a run finds: that a
measurement gives 1 *and* a later one gives 1. The probability of the second *once the first has
happened* is a quotient. When the first has the probability *P*, that is off by 2*B*/*P* at most, for
the bound *B*. [An experiment](#experiments) shows a case. So give a small tolerance to quantum
circuits that go on after something rare, or that count only runs with a rare result.

### `quantum-register-sampling-bound` *quantum-register*

How far off the state can be that a quantum register began with, because it was
[found from samples](samples.md#sampled-quantum-register-samples-key-chance-seed-groups-apart-estimate-readout), and as the second value the chance that this
is wrong. Both are 0 for a quantum register that `make-quantum-register` made. Gates, measurements and noise that is given leave them
as they are, for the same reason. Noise that was itself [found from samples](measured-noise.md#noise-map-bound-noise-map) makes them larger each time it is done.

```lisp
(quantum-register-sampling-bound *third*)  ; => 0, 0
```

It stands apart from `quantum-register-error-bound`, which is never wrong. What a run finds is off by the sum of the two at most, but
for that chance. When runs get lost, or are chosen by a result, this is for probabilities among all runs that were started. Among a share P of
them a probability is off by twice the bound over P at most.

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
  (density-matrix (quantum-register-hyperlattice
                   (run-quantum-circuit (make-quantum-register 2) (list* '(:h 0) '(:h 1) operations)))))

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
(probability (quantum-register-hyperlattice *bell*) *phi+*)  ; => 81/100
(apply-operation *bell* '(:controlled (0) (:rx 1 (:half-tangent 1/2))))
;; signals INEXACT-OPERATION: The quantum register refused (:CONTROLLED (0) (:RX 1 (:HALF-TANGENT 1/2))): with a control the gate needs a root that is not exact
```

So a quarter turn, with T = 1, takes a control. `:phase`, `:barenco` and `:deutsch` take one for
any T, since their entries are complex rationals as they stand.

**An angle with a tolerance always takes a control.** It then stands for the simplest turn whose
length is rational too, which is C : S = 1 − *u*² : 2*u* for the simplest fraction *u* near tan(A/4):

```lisp
(linear-map-terms (cdr (first (operation-maps '(:rx 0 (:pi 1/3 1/1000)) 1))))
;; => (((0 . #2A((26 #C(0 -15)) (#C(0 -15) 26)))))
(second (linear-map-terms
         (cdr (first (operation-maps '(:controlled (0) (:rx 1 (:pi 1/3 1/100))) 2)))))
;; => ((0 . #2A((0 0) (0 1))) (1 . #2A((-32/241 #C(0 -120/241)) (#C(0 -120/241) -32/241))))
```

The second is P ⊗ (U − 1), so C and S are 209/241 and 120/241 there, and 209² + 120² = 241².
A gate that `find-gate` makes on its own doesn't know that a control will come. So
[`controlled-gate`](#controlled-gate-gate-optional-controls) can refuse one with such an angle, where the
operation `:controlled` takes it.

**And a whole turn is not nothing.** A turn by 2π about X, Y or Z is −1, which a control shows as a
Z on itself. `(:controlled (0) (:rx 1 (:pi 7/3 1/1000)))` is the one by π/3 with that Z.

## Undoing and conjugating an operation

`(:adjoint operation)` undoes *operation*, its phase included. `(:conjugate operation)` is the gate whose matrix has the
complex conjugate of each entry, in the same place. It is another gate unless the matrix is symmetric:

```lisp
(defun matrix-of (operation)
  "The matrix of OPERATION, a gate on one qubit, or a positive multiple of it, as a term of its map."
  (linear-map-terms (cdr (first (operation-maps operation 1)))))

(matrix-of '(:y 0))               ; => (((0 . #2A((0 #C(0 -1)) (#C(0 1) 0)))))
(matrix-of '(:adjoint (:y 0)))    ; => (((0 . #2A((0 #C(0 -1)) (#C(0 1) 0)))))
(matrix-of '(:conjugate (:y 0)))  ; => (((0 . #2A((0 #C(0 1)) (#C(0 -1) 0)))))
```

The operation inside can have controls or be one of these itself, and they can stand inside controls. All of that gives the
same: the controls inside or outside, and in any order. Noise can't be undone, and is refused.

```lisp
(run-quantum-circuit (make-quantum-register 1) '((:adjoint (:reset 0 1/2))))
;; signals OPERATION-ERROR: The quantum register refused (:ADJOINT (:RESET 0 1/2)): only a gate has an adjoint or a conjugate: what noise did to a state can't be undone
```

The gate inside is chosen when the quantum register knows of all controls around it. That matters
for a turn with a tolerance, which [can be another one](#controls) with a control, and is still
undone exactly.

## Gates as objects

An operation finds its gate by the name, and puts it on the qubits. The gate itself is an
object. It is made from its matrix, on qubits 0, 1 … of its own, and is checked once.

![Hasse diagram of six classes, each with the name of an operation inside: IDENTITY-GATE with ID is under DIAGONAL-GATE with Z and PERMUTATION-GATE with X, both are under MONOMIAL-GATE with Y, that is under GATE with H, and GATE is under QUANTUM-OPERATION with N, for noise such as a bit flip](assets/images/hasse/gates.svg)

The class above them, [`quantum-operation`](noise.md#quantum-operations-as-objects), is that of
noise. A gate is the quantum operation with one outcome, which is certain.

### `gate`

The class of all gates, and of those that have none of the forms below: `:h`, `:sqrt-x`,
`:rx`, `:ry`, `:u`, `:u3`, `:u-theta`, `:u2`, `:sqrt-swap`, `:ising`, `:ch`, `:barenco` and `:deutsch`, for most angles.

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

### `make-gate` *matrix* `&key` *error-bound*

The gate with *matrix* or any positive multiple of it, in the most specific class. A row's
number has qubit 0 as its leftmost bit. The entries are rationals, complex rationals and
[numbers with √2](#the-root-of-2), and a matrix that is no multiple of a unitary matrix is
refused. If you have rounded the matrix yourself, *error-bound* is for the most that this changes any
probability. It is 0 unless it is given.

```lisp
(defparameter *mixer* (make-gate #2A((3 #C(0 4)) (#C(0 4) 3))))
(class-name (class-of *mixer*))    ; => GATE
(class-name (class-of (make-gate #2A((0 1 0 0) (0 0 1 0) (0 0 0 1) (1 0 0 0)))))
;; => PERMUTATION-GATE
(make-gate #2A((1 1) (0 1)))
;; signals OPERATION-ERROR: The quantum register refused #2A((1 1) (0 1)): it is no multiple of a unitary matrix
```

An operation can begin with a gate:

```lisp
(defparameter *mixed* (run-quantum-circuit (make-quantum-register 1) (list (list *mixer* 0))))
(density-matrix (quantum-register-hyperlattice *mixed*))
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
made when it is asked for, so a quantum circuit that uses it often is faster with the gate itself. A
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

The gate that undoes *gate*, its phase included. It has the class and the
[error bound](#gate-error-bound-gate) of *gate*.

### `gate-conjugate` *gate*

The gate whose matrix has the complex conjugate of each entry of that of *gate*. It has the class and the error bound of
*gate* too.

### `controlled-gate` *gate* `&optional` *controls*

*gate* with *controls* controls, 1 by default, on the qubits before its own. It has the class
and the error bound of *gate*, and [needs a root](#controls) as `:controlled` does.

```lisp
(defparameter *back* (gate-adjoint *mixer*))
(run-quantum-circuit *mixed* (list (list *back* 0)))
(density-matrix (quantum-register-hyperlattice *mixed*))  ; => #2A((1 0) (0 0))
(gate-map (controlled-gate *mixer* 5))  ; => #<LINEAR-MAP on 2^6, 2 terms>
```

**Why the class stays.** The adjoint of a matrix has its entries in the mirrored places, and
the adjoint of a permutation is its inverse. With controls the matrix has the block of the
gate, scaled to be unitary, and 1 on the rest of the diagonal. So each form stays, and comes
only from a gate that has it. A conjugate has its entries where they were. Products stay in a class for the same reason, and can also fall
into one under it: Y after Y is 1.

### Adding a gate

One method on `find-gate` adds a gate, in any package. It works in quantum circuits, under controls
and on any qubits:

```lisp
(defmethod find-gate ((name (eql :mixer)) &rest angles)
  "The gate *MIXER*."
  (declare (ignore angles))
  *mixer*)

(defparameter *three* (run-quantum-circuit (make-quantum-register 3) '((:x 2) (:controlled (2) (:mixer 0)))))
(density-matrix (reduced-state (quantum-register-hyperlattice *three*) '(0)))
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

(defparameter *sum* (run-quantum-circuit (make-quantum-register 2) '((:x 1) (:add 0 1 2))))
(density-matrix (quantum-register-hyperlattice *sum*))
;; => #2A((0 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 1))
```

## What a gate does to events

A gate moves events as well as states, by the same map. Order, meet, hyperjoin and
complement stay as they were, and an event has the probability after the gate that the
event it came from had before.

![Hasse diagram of events of two qubits, each with its image under CNOT beside it: 00 stays, +0 and the Bell event P+ change places, so do -0 and P-, and 10 and 11, and the event B0 that the second bit is 0 changes places with the event E that both bits are equal](assets/images/hasse/cnot.svg)

The diagram has the image of each event under CNOT beside it. The four events under B0,
"the second bit is 0", go to the four under E, "both bits are equal", and |00⟩ is under
both and stays. The events |+0⟩ and |−0⟩ are of one qubit each, and their images P+ and P−
are the Bell events. So a gate on the quantum register does not come down to one map for each
qubit, and that is why the quantum register keeps one hyperlattice for all of them.

## Linear maps

### `operation-maps` *operation qubits*

The [linear maps](https://github.com/thephoeron/hyperlattices/blob/main/docs/linear-map.md)
of *operation* on a quantum register of *qubits* qubits, as a fresh list of conses of a weight *w*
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
(defparameter *pair* (quantum-register-hyperlattice (make-quantum-register 2)))
(equal-elements-p *pair*
                  (transform *cnot* (projection-onto *pair* '((1 0 1 0))))  ; |+0>
                  (projection-onto *pair* '((1 0 0 1))))  ; => T
```

## What is refused

### `operation-error`

An operation, a quantum circuit or a number of qubits that a quantum register can't use: an unknown
name, a wrong number of arguments, a qubit that there is not or that is named twice, an argument
that is no angle, a matrix that is no gate.

### `operation-error-operation` *condition*

What was refused.

### `operation-error-reason` *condition*

Why, as a string.

### `inexact-operation`

An `operation-error` for a gate that exists and that no exact matrix gives: a turn by an angle in
radians without a tolerance, a float in a matrix, a control on a gate with another root than √2.

```lisp
(handler-case (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:rz 0 1/2)))
  (inexact-operation (condition) (operation-error-operation condition)))  ; => (:RZ 0 1/2)
(run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 2)))
;; signals OPERATION-ERROR: The quantum register refused (:CNOT 0 2): 2 is no qubit: the qubits are the integers from 0 below 2
```

## The names of PROTOCOL-PHI

[PROTOCOL-PHI](https://github.com/thephoeron/protocol-phi/) names gates, measurements and functors as generic functions.
A [virtual quantum system](system.md) is a quantum register that has methods for them, and its page
has [the table of the gates](system.md#the-gates).

One of its names, `quantum-operation`, is also one of this package, for another thing. The [quick
start](system.md#quick-start) of that page shows the line that settles it.

## What it costs

A state is kept as a
[tensor train](https://github.com/thephoeron/hyperlattices/blob/main/docs/tensor-train.md),
and its size is set by its largest cut. States with structure stay small on any number of
qubits, and states without it double with every two qubits. Here are 64 qubits in the state
(|0…0⟩ + |1…1⟩)/√2:

```lisp
(defun ghz (count)
  "A quantum register of COUNT qubits in the state |0...0> + |1...1>."
  (run-quantum-circuit (make-quantum-register count)
                       (cons '(:h 0) (loop for q from 1 below count collect (list :cnot (1- q) q)))))

(defparameter *ghz* (quantum-register-hyperlattice (ghz 64)))
(reduce #'max (schmidt-ranks *ghz*))  ; => 2
(density-matrix (reduced-state *ghz* '(5 40)))
;; => #2A((1/2 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 1/2))
```

The quantum register agrees with quantum mechanics and does not make it fast. The
[roadmap](../ROADMAP.md#what-it-costs) has measurements, and
[`tests/tools/quantum-circuits.lisp`](../tests/tools/quantum-circuits.lisp) times whole quantum circuits.

## Experiments

Things to try at the REPL, with no particular goal.

**Find hidden bits.** The quantum circuit of Bernstein and Vazirani finds a list of bits with one
use of the CNOTs that hide it:

```lisp
(defun find-bits (bits)
  "The bits of the basis state in which the quantum circuit that hides BITS ends."
  (let* ((count (length bits))
         (all (loop for q below count collect (list :h q)))
         (space (quantum-register-hyperlattice
                 (run-quantum-circuit (make-quantum-register (1+ count))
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
         (quantum-register-hyperlattice
          (run-quantum-circuit (make-quantum-register 1)
                               (loop repeat times collect '(:ry 0 (:half-tangent 1/2))))))
        1 1))

(loop for times from 0 to 5 collect (turned times))
;; => (0 1/5 16/25 121/125 576/625 1681/3125)
```

How many turns bring the probability of 1 to within 1/1000 of being certain?

**Look at a rare result.** Two small turns, and then qubit 0 is 1 about three times in two million runs.
This is what the quantum register then says of qubit 1, and of its own error:

```lisp
(defun rare (tolerance)
  "The probability that qubit 0 is 1, that qubit 1 is then 1 too, and the bound for the run."
  (let* ((quantum-register (run-quantum-circuit (make-quantum-register 2)
                                                `((:ising 0 1 (:radians 22/10000 ,tolerance))
                                                  (:rx 0 (:radians 11/10000 ,tolerance)))))
         (state (density-matrix (quantum-register-hyperlattice quantum-register)))
         (first (+ (aref state 2 2) (aref state 3 3))))
    (loop for number in (list first (/ (aref state 3 3) first) (quantum-register-error-bound quantum-register))
          collect (float number))))

(rare 1/1000)        ; => (3.6610547e-6 0.6992495 9.993161e-4)
(rare 1/1000000)     ; => (1.5131334e-6 0.7998239 4.6724418e-7)
(rare 1/1000000000)  ; => (1.5124978e-6 0.8 4.991247e-10)
```

With the first tolerance the odds of qubit 1 are off by 0.1, a hundred times the bound. Yet no run is
likely to show it. What does 2*B*/*P* say for each of the three?

**Order the qubits badly.** `(ghz 64)` has no cut above 2. Six Bell pairs do too, with
partners side by side. Put the partners half the quantum register apart and look again:

```lisp
(defun largest-cut-of-pairs (distance)
  "The largest cut of six Bell pairs with partners DISTANCE apart, 1 or 6."
  (reduce #'max
          (schmidt-ranks
           (quantum-register-hyperlattice
            (run-quantum-circuit (make-quantum-register 12)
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
