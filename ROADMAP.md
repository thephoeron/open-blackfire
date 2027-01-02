# OPEN-BLACKFIRE Roadmap

What comes next, in order. The first seven milestones build the hyperlattice
virtual quantum system, with quantum gates and worked examples of quantum
states, on the projection hyperlattices of [HYPERLATTICES][]. Nothing here
is a promise of a release date.

1. [A quantum register and its exact gates](#1-a-quantum-register-and-its-exact-gates)
2. [Gates as objects](#2-gates-as-objects)
3. [Operations with several outcomes](#3-operations-with-several-outcomes)
4. [T, controlled Hadamard and turns by any angle](#4-t-controlled-hadamard-and-turns-by-any-angle)
5. [Examples of quantum states](#5-examples-of-quantum-states)
6. [States from samples](#6-states-from-samples)
7. [PROTOCOL-PHI on the virtual quantum system](#7-protocol-phi-on-the-virtual-quantum-system),
   and after it [state and process tomography](#state-and-process-tomography) and [kinds of measurement](#kinds-of-measurement), which have no numbers of their own
8. [A language for quantum circuits](#8-a-language-for-quantum-circuits)
9. [The back ends](#9-the-back-ends)
10. [Full review of the code](#10-full-review-of-the-code)

**Status.** Milestones 1 to 3 are built, in versions 0.2.0, 0.3.0 and 0.4.0, on the linear
maps of HYPERLATTICES: see [The quantum register and its gates](docs/quantum-register.md) and [Measurement
and noise](docs/noise.md). Milestone 4 is built too: T and controlled Hadamard in version 0.8.0, and
turns by any angle in 0.9.0. Milestone 5 is built in version 0.9.1: see [Examples of quantum
states](docs/states.md). Milestone 6 is built in version 0.10.0: see [States from samples](docs/samples.md). Milestone 7
is built in version 0.11.0: see [The virtual quantum system](docs/system.md). Its second part is built in version 0.12.0: see [Measured
noise](docs/measured-noise.md). [State and process tomography](#state-and-process-tomography) comes before milestone 8, and its first three parts are built, in versions 0.13.0, 0.14.0 and 0.15.0: see [Tomography of states and processes](docs/tomography.md). [Kinds of measurement](#kinds-of-measurement) come after it. Milestones 8 and 9 need plans of their own.

**Speed.** Since 0.5.0 [benchmarks/comparison.md](benchmarks/comparison.md) has the times of
the quantum register beside published times of other simulators, and those of each later version are
added to it. Since 0.7.0 [docs/benchmarks.md](docs/benchmarks.md) has charts of them.

**Evidence.** Letters such as (A) are sections of
[tests/tools/gates/output.txt](tests/tools/gates/output.txt), which the five scripts in
`tests/tools/gates/` print. They use exact arithmetic and take under a minute
together. "Drawn" means random with a recorded seed: a check on drawn cases
corroborates a claim and does not prove it. The output is that of HYPERLATTICES 2.0.0.
With 2.1.0 it is the same, but for times and the line of (V) on `bottom` and `top`, which
2.1.0 mends. With either where ASDF can find it:

```
sbcl --non-interactive --no-userinit --load tests/tools/gates/actions.lisp
```

and the same for `numbers`, `cost`, `states` and `hierarchy`.

[HYPERLATTICES]: https://github.com/thephoeron/hyperlattices/

## What each library holds

| HYPERLATTICES: algebra on spaces | OPEN-BLACKFIRE: quantum computing |
| --- | --- |
| Events, order, meet, span, complement, hyperjoin | Quantum registers, qubits by number, quantum circuits |
| States, D, conditioning, composites, reduced states | Gates by name, measurement, noise |
| Encodings of vectors | T, angles and error bounds |
| Linear maps, and the image of a vector, an event or a state under one (since 2.1.0) | Examples of states |

**A quantum register's hyperlattice is now a type of the hierarchy.** In 2.0.0 a
`projection-quantum-hyperlattice` is a `strong-hyperlattice`, an
`orthomodular-hyperlattice` and a `decoherence-quantum-hyperlattice`. What speaks of
given events answers: order, meet, hyperjoin, s, D and the conditional D. What goes
through every event signals `not-enumerable` (V). So OPEN-BLACKFIRE calls these
functions as they are, and needs no type of hyperlattice of its own.

**Linear maps were added to HYPERLATTICES, in 2.1.0.** Only an encoding sees how it
keeps its vectors, so only it can apply a matrix to one qubit cheaply. With the
functions that 2.0.0 exports it was possible, but not usable. One gate in the
middle of 12 qubits, in milliseconds (L):

| Largest cut of the state | H, inside the encoding | H, exported functions | CNOT, inside | CNOT, exported |
| ---: | ---: | ---: | ---: | ---: |
| 2 | 0.1 | 0.8 | 0.1 | 1.4 |
| 4 | 2 | 148 | 1 | 230 |
| 8 | 195 | 7,780 | 182 | not run |

| Added, in the package `hyperlattices/linear-map` or the generic interface | What it is |
| --- | --- |
| `linear-map`, a class, and `make-linear-map` *factors* *terms* | a linear map of a tensor product of spaces to itself, as a sum of products of one matrix for each factor it touches |
| `linear-map-terms` | the terms |
| `unitary-factor` *map* | the *c* > 0 with U\*U = *c*, or NIL |
| `transform-basis` *map* *basis* | the images of the vectors of a basis, in its encoding: a method on `tensor-train` |
| `transform` *map* *object* | the image of an event, for a map that has a `unitary-factor`; or a structure with the state K R K\*/tr(K R K\*), and that trace as a second value |

The two functions follow a pair that is there: `tensor-basis` for bases and
`tensor-product` for events and structures. One method on `projection-structure`,
the class that 2.0.0 put above both kinds of projection type, serves the hyperlattice
and the lattice of the span (Y).

- *A map is an object*, not a bare list of matrices, so that *c* is computed once
  and an event can refuse a map that is no gate. *c* is found from the terms without
  the whole matrix, which agrees with the whole matrix on 200 drawn operators, and
  takes 1 ms for X with 63 controls (X).
- *`homomorphism-p` does not tell a gate.* It goes through every event, so it signals
  `not-enumerable` for a quantum register. It also asks less: it looks at join and meet and
  not at the complement. [[1, 1], [0, 1]] keeps the meet and the hyperjoin, since it is
  linear and invertible, and is no gate, since it does not keep |0⟩ and |1⟩ orthogonal
  (W). The test is `unitary-factor`.

All of this is linear algebra and knows no gate. Everything with a gate's name is
here. HYPERLATTICES does not depend on OPEN-BLACKFIRE.

## What is built first

Each step is one pull request, and starts when the one before it is merged, since the
tests here load HYPERLATTICES. Steps 1 to 10 are done.

1. **HYPERLATTICES, linear maps**: the table above, with tests and documentation. It
   only adds names, so it is a minor release, 2.1.0. It also mends a small fault of
   2.0.0: `bottom` and `top` of a projection type leave out their second value, so
   `complements` says that the structure is not bounded, where `bounded-p` says that it
   is (V).
2. **OPEN-BLACKFIRE, milestone 1**, on HYPERLATTICES 2.1.0. The system asks for that
   version by name, and CI checks HYPERLATTICES out as it does cl-photonic, since the
   Quicklisp dist of 2026-11-29 still has HYPERLATTICES of October 2023.
3. **HYPERLATTICES 2.2.0**: `transform` looks only at the factors where a map acts, and
   `place-linear-map` puts a map on chosen factors, with its `unitary-factor`.
4. **OPEN-BLACKFIRE, milestone 2**, on HYPERLATTICES 2.2.0.
5. **OPEN-BLACKFIRE, milestone 3**, on HYPERLATTICES 2.2.0, and then the speedup, on 2.3.0.
6. **HYPERLATTICES 2.4.0**: numbers, maps and states with the root of 2.
7. **OPEN-BLACKFIRE, T and controlled Hadamard**, the first part of milestone 4, on HYPERLATTICES
   2.4.0.
8. **OPEN-BLACKFIRE, turns by any angle**, the rest of milestone 4. HYPERLATTICES stays as it is.
9. **OPEN-BLACKFIRE, examples of quantum states**, milestone 5. It adds no names, so it is a patch
   release.
10. **OPEN-BLACKFIRE, states from samples**, milestone 6, on HYPERLATTICES 2.4.0 as it is.
11. **OPEN-BLACKFIRE, PROTOCOL-PHI**, milestone 7, on PROTOCOL-PHI 2.0.0 as it is.
12. **OPEN-BLACKFIRE, state and process tomography**, in four releases, each on HYPERLATTICES 2.4.0 as it is.
13. **PROTOCOL-PHI 2.1.0 and OPEN-BLACKFIRE, kinds of measurement**, one pull request in each repository, PROTOCOL-PHI first. This version of OPEN-BLACKFIRE asks for PROTOCOL-PHI 2.1.0, and the versions before it need 2.0.0.
14. The rest, in order.

## How a gate acts

**A gate is one map on the projections of the whole quantum register,** *x* ↦ U*x*, and
takes a density matrix R to U R U\*. It keeps order, meet, span, complement and
hyperjoin, and *s* and D of the moved state at moved events are the old values.
For a unitary U this is immediate: U is a linear bijection that keeps inner
products. It was checked on drawn events, states and gates of 1 to 4 qubits,
Toffoli and the root of SWAP among them, and against whole matrices (A).

**No other description of a gate is right on its own.** Each of these was tried:

| Description of the gate | Is it right? | Witness |
| --- | --- | --- |
| One map on the projections of the quantum register | yes | (A) |
| One map on the states of the qubits, taken one by one | no | \|00⟩ + \|11⟩, \|00⟩ − \|11⟩ and half of each have the same parts, and after CNOT different ones (B) |
| The images of the basis states, extended by the hyperjoin | holds the right answer, and wrong ones | CNOT\|+0⟩ is in \|00⟩ ∨ \|11⟩, with \|00⟩ − \|11⟩, which gives \|00⟩ + \|11⟩ the probability 0 instead of 1 (C) |
| The table of probabilities \|Uᵢⱼ\|², with one product | no | H H, H Z H and H S H have equal tables at each step and end with 1, 0 and 1/2 for \|0⟩ (D) |
| That table, with a set of products | holds the right answer, and wrong ones | the right table is in the set on 200 drawn pairs (D) |

**So sets are the right values where something is unknown or left open.**

- *Phases unknown.* From counts along z alone a gate is known at best up to a phase
  on each basis state, before it and after it. Such classes of matrices are double
  cosets of the diagonal unitaries, and the product of two of them is a set.
  That product makes the double cosets of any group a hypergroup, so it is
  associative: S. Nakamura and M. L. Reyes, "Categories of hypermagmas,
  hypergroups, and related hyperstructures", *J. Algebra* (2025), DOI
  [10.1016/j.jalgebra.2025.03.056](https://doi.org/10.1016/j.jalgebra.2025.03.056),
  read as [arXiv 2304.09273v3](https://arxiv.org/abs/2304.09273v3), Example 2.15,
  not compared with the published version. For one qubit the class and the table
  say the same. For more, the table may say less.
- *Several outcomes.* Measurement, noise and gates that sometimes fail take one
  state to a set of states (E). See milestone 3.

**Once every phase is known, the set has one member.** An event's probability in
every state fixes the event, and a state's probability for every event fixes the
state. So a set of states that all give the right probabilities holds U*x*
alone, and anything larger holds a wrong answer.

**One qubit alone does not show which maps are gates.** Its six events along
three axes have 48 maps that keep order and complement, and gates give 24 of
them. The others reverse the axes, as complex conjugation does (F). Theorem 2 of
HYPERLATTICES 1.6.0 excludes them by composites. A gate is therefore built from
a matrix, never from a table of where events go.

## Which gates are exact

*This section is about complex rationals alone, as HYPERLATTICES had them up to version 2.3.0.
With the root of 2, T, its inverse and controlled Hadamard are exact too, and so is a turn whose
tan(A/2) is *p* + *q*√2 ([milestone 4](#4-t-controlled-hadamard-and-turns-by-any-angle)).*

HYPERLATTICES computes with rationals and complex rationals. An event does not
show a factor, so a gate is exact as soon as *some multiple* of its matrix has
such entries. Hadamard is [[1, 1], [1, −1]], with no root of 2. The condition is
U\*U = *c* for a rational *c* > 0. That is more than the unitary matrices over
the complex rationals: [[1+i, 1], [−1, 1−i]] has *c* = 3, and since 3 is no sum
of two rational squares, no multiple of it is unitary with such entries (G).

| Gates of PROTOCOL-PHI 2.0.0 | Exact |
| --- | --- |
| `id`, `pauli-x`, `qnot`, `pauli-y`, `pauli-z`, `hadamard`, `square-root-of-not`, `pi/4`, `sdg` | yes |
| `cnot`, `controlled-pauli-x`, `-y` and `-z`, `swap`, `sqrt-swap`, `toffoli`, `fredkin` | yes |
| `nand`, as a Toffoli gate and X on its target | yes |
| `rotation`, `r[x]`, `r[y]`, `r[z]`, `u[1]`, `controlled-phase`, `ising`, for an angle A | exactly when tan(A/2) is rational or A is a half turn |
| `u`, `u[2]`, `u[3]`, `d-theta`, `b[3]` | when that holds for each angle |
| `pi/8` (T), `t-dagger`, `controlled-hadamard` | no; with one more qubit, yes (milestone 4) |
| `u-theta`, `u2` | when that holds for each angle; the definitions are those of QGAME |
| `u[0]` | yes; the definition is that of the header of OpenQASM 2.0 |

**Universal computation is in the exact part.** The quantum circuits over X, CNOT,
Toffoli, S and e^(iπ/4)H, with one spare qubit, are exactly the unitary matrices
with entries in ℤ[1/2, i], and the set is reported as universal: M. Amy, A. N.
Glaudell and N. J. Ross, "Number-Theoretic Characterizations of Some Restricted
Clifford+T Circuits", *Quantum* 4, 252 (2020), DOI
[10.22331/q-2020-04-06-252](https://doi.org/10.22331/q-2020-04-06-252), read as
[arXiv 1908.06076](https://arxiv.org/abs/1908.06076), not compared with the
published version. Every other unitary is approached as closely as wanted.

## What it costs

A state is kept as a tensor train, whose size is set by its largest *cut*. For
*n* qubits a cut can reach 2^(*n*/2).

- *Structure helps.* On 64 qubits the GHZ state, a line cluster state and the
  Bernstein-Vazirani quantum circuit never pass a cut of 2, and each run takes about
  0.01 s (N).
- *Without it, nothing is saved.* Drawn quantum circuits of 70 gates on 10 qubits reach
  cuts of 12 to 32, where 32 is the most possible, take up to 2.3 s, and need
  up to 25,356 octets for a state of 1,024 numbers (M).
- *The order of the qubits matters.* Six Bell pairs need a cut of 2 with partners
  side by side, and 64 with partners half the quantum register apart: 218 octets against
  43,706 (N).

So the virtual quantum system agrees with quantum mechanics and does not make it
fast. No exact encoding is small for every state.

### Choosing the order

*Built, in version 0.6.0: [`suggest-order`](docs/quantum-register.md#the-order-of-the-qubits) looks for an
order before any gate is done.*

It compares orders by a bound on their cuts. Let a linear map be a sum of *t* products of
matrices, one on each qubit.

- *Such a map takes a vector whose cut is r to one whose cut is at most t r.* The vector is a sum
  of *r* products, of a part to the left of the cut and a part to the right. A product of matrices
  takes each of these to a product again, so *t* of them give at most *t r*. ∎ A map with all its
  qubits on one side leaves the cut as it is, or makes it smaller, since it works on one of the
  parts.
- *One after another on the same k qubits, however many, multiply a cut by at most 4^⌊k/2⌋.*
  Their product is one matrix on those qubits. With *j* of them left of the cut, it is a sum of at
  most 4^*j* products, one for each matrix with a single 1 on those, and also of 4^(*k*−*j*). The
  smaller of *j* and *k*−*j* is at most ⌊*k*/2⌋. ∎ What acts on one qubit in between belongs to the
  product and changes nothing here.
- So the product of these numbers over all the gates across a cut bounds it, as do 2^*m* and
  2^(*n*−*m*), for *m* of the *n* qubits to its left.

The bound is for a pure state. A test takes 200 drawn quantum circuits in drawn orders, and no cut
is above it. The search starts from each qubit in turn, goes on with the one that leaves the least
across the cut, and then moves qubits in the ten best orders while that makes the sum of the bounds
smaller. It finds good orders, not always the best.

## 1. A quantum register and its exact gates

*Built, in version 0.2.0. The system `open-blackfire` depends on `hyperlattices`, and the
package is `blackfire/quantum-register`. [Its documentation](docs/quantum-register.md) has the gates by
name. An exact angle is given by its half-tangent, where the photonic back end takes
radians, so one quantum circuit runs on both when it has no angles, or, since 0.9.0, when
`*angle-tolerance*` says how near its angles have to be.*

- A **`quantum-register`** of *n* qubits, made by `make-quantum-register`: it holds a
  `projection-quantum-hyperlattice` on *n* factors of dimension 2, whose state starts
  as |0…0⟩. `quantum-register-qubits` and `quantum-register-hyperlattice` read it. It holds the
  hyperlattice and does not inherit from it: a gate gives a new hyperlattice, with the
  new state in its encoding, and leaves the old one as it was (V), while the quantum register
  stays the same object.
- The **exact gates** of the table above. Each is a sum of products of 2 × 2
  matrices, a `linear-map`. Two terms are enough for any number of controls:
  1 + P ⊗ (U − 1), for the event P that all controls are 1. `operation-maps`, on an
  operation such as `(:cnot 0 1)` and the number of qubits, returns the list of its
  linear maps with their weights (milestone 3), which for a gate has one member.
- **Quantum circuits** as the lists of operations that the photonic back end already
  takes, such as `((:h 0) (:cnot 0 1))`, so one quantum circuit runs on both.
  `apply-operation` does one of them on a quantum register, and `run-quantum-circuit` a list. With
  at most one CZ or CNOT the accepted samples of the back end must agree with the
  quantum register, which is a test of both.
- Events, states, D and the hyperjoin of the quantum register are those of
  HYPERLATTICES. Nothing is wrapped.

*Tests:* against whole matrices up to 4 qubits, as in (A) and (M); U and then
U\* gives the start back; the photonic back end; quantum circuits of 64 qubits.

## 2. Gates as objects

*Built, in version 0.3.0, on HYPERLATTICES 2.2.0. [Its
documentation](docs/quantum-register.md#gates-as-objects) has every name with examples.*

In 0.2.0 each operation made the matrices of its gate, and their linear map on the whole
quantum register, every time it was applied. Here a gate is an object, made from its matrix once,
and checked once.

| Name | What it is |
| --- | --- |
| `gate`, a class, with `gate-qubits` and `gate-map` | a gate on qubits 0, 1 … of its own, with its phase, as a `linear-map` |
| `make-gate` *matrix* | the gate with a multiple of *matrix*, checked, in the most specific class below |
| `find-gate` *name* `&rest` *angles* | the gate of that name: a generic function with a method for each name |
| `gate-angle-count` *name* | the number of angles that a name takes: a generic function that says 0 unless a method says more |
| `gate-adjoint` *gate*, `controlled-gate` *gate* `&optional` *controls* | gates made from a gate |

**The classes say how a gate acts.** Each holds the gates of which some *positive*
multiple has the matrix described:

| Class | Matrix | Gates |
| --- | --- | --- |
| `gate` | any | H, √X, RX, RY, U3, √SWAP, ISING, BARENCO, DEUTSCH |
| `monomial-gate` | one entry in each row | Y |
| `diagonal-gate` | nothing off the diagonal | Z, S, SDG, PHASE, RZ, CZ |
| `permutation-gate` | one 1 in each row | X, SWAP, CNOT, TOFFOLI, FREDKIN, NAND |
| `identity-gate` | 1 | ID |

`diagonal-gate` and `permutation-gate` are under `monomial-gate`, which is under `gate`, and
`identity-gate` is under both. A gate with angles gets the class of its matrix, so RX by a
half turn is monomial.

- *Each class is closed under products, adjoints and controls.* A product of matrices with
  one entry in each row and column has that form again, and so for diagonal matrices and for
  permutations. The adjoint has the mirrored places, and a permutation has its inverse for
  its adjoint. A control puts a 1 on the diagonal for each basis state in which it is 0, and the
  gate itself where it is 1. ∎ With a control the size of the matrix shows, which is why the
  multiple has to be positive: −X is monomial and no permutation.
- *What it says about events.* A `monomial-gate` takes basis states to basis states, up to a
  phase. A `permutation-gate` also takes the state |+…+⟩ to itself, and a `diagonal-gate`
  leaves the probability of every basis state as it was.
- *One method adds a gate.* `find-gate` specializes on the name with `eql`, so a method in
  any package gives a gate that works in quantum circuits, under controls and on any quantum
  register. A gate with angles needs a method on `gate-angle-count` too, since in `(:rx 0 0)` only
  the name says which 0 is a qubit. An operation can also begin with a gate itself.

**Speed is no reason for the classes.** No method of `transform` asks for one: it sees by
itself which factors a map touches, and whether its matrix is diagonal. What a gate made once
saves is making it again and checking it. Whole quantum circuits in milliseconds, by
`tests/tools/quantum-circuits.lisp` in SBCL 2.6.11 on Linux, where two runs differ by up to half:

| Quantum circuit | Gates | 0.2.0 on HYPERLATTICES 2.1.0 | 0.2.0 on 2.2.0 | 0.3.0 on 2.2.0 |
| --- | ---: | ---: | ---: | ---: |
| Bell pair | 2 | 0.02 | 0.07 | 0.01 |
| One turn of one qubit | 1 | 0.01 | 0.03 | 0.02 |
| GHZ, 64 qubits | 64 | 23 | 14 | 0.7 |
| Line cluster, 64 qubits | 127 | 32 | 16 | 1.2 |
| Hidden bits, 64 qubits | 170 | 30 | 12 | 3.9 |
| A turn of each of 64 qubits | 64 | 13 | 1.4 | 1.3 |
| Drawn, 6 qubits | 30 | 3.2 | 2.9 | 0.6 |
| Drawn, 10 qubits | 30 | 0.9 | 3.8 | 0.2 |

A turn is made anew each time, which takes longer than applying it. A gate that is kept
saves that.

`operation-maps` keeps its meaning, and so does every name of 0.2.0.

*Tests:* every gate against its textbook matrix for every angle, by 167 exact comparisons;
the classes of drawn matrices, and of products, adjoints and controls, against the
definitions written out; a gate added by a method. 1,500 drawn quantum circuits, with 7,580
operations, end in the same states in 0.2.0 and here, and each operation has the same matrix
up to a positive factor.

## 3. Operations with several outcomes

*Built, in version 0.4.0. [Its documentation](docs/noise.md) has every name.*

An **operation** is a list of pairs of a rational *w* > 0 and a matrix K, with
Σ*w*K\*K ≤ 1. It takes a state to the set of the states K*x*, each with the weight
*w*‖K*x*‖²/‖*x*‖². The number stands apart from the matrix because a chance such as
1/10 has no rational root; for a gate it is 1/*c*, so 1/2 for Hadamard (Y). One
operation after another is the set of all products, so composition is associative.

In the library this list is what `operation-maps` returns, and `operation-outcomes`
gives the outcomes with their weights. As an object it is a `quantum-operation`, the class
above `gate`, made by `make-quantum-operation`. A method on `find-operation` gives one a name. `transform` serves gates and outcomes alike: for
K = |1⟩⟨1| it gives the `conditional-state`, with the probability as its second value,
and for a gate that value is *c* (Y).

| Case | Number of outcomes | Sum of the weights |
| --- | --- | --- |
| A gate | 1 | 1 |
| Measuring one qubit | up to 2 | 1 |
| A CZ that succeeds one time in nine, such as the back end's | 1 | 1/9 |
| A bit flip with chance 16/25 | 2 | 1 |

Gates are the operations with one outcome of weight 1. The mean of several
outcomes is no single event: for the flip it has purity 337/625 (E). When nobody
reads the outcome, the mean is a mixed state of the quantum register.

So there are three ways to go on. `operation-outcomes` returns the set, `run-quantum-circuit` goes on
with the mean, and `sample-quantum-circuit` with one outcome that is drawn. The mean can double in
rank with every noisy operation: 8 flips on a GHZ state of 10 qubits take it to 256, and the
eighth takes 0.07 s, where a whole run that is drawn takes a third of a millisecond.

[`sample-runs`](#many-noisy-runs) draws many runs at once.

- **Measurement** of chosen qubits, `measure-qubits`, along z, or along any axis by a
  gate first. It returns the outcome and leaves the quantum register in the state that belongs
  to it, which is the `conditional-state` of HYPERLATTICES (E). The outcome is drawn
  exactly: a probability is a fraction, and a random integer below its
  denominator decides. The generator is ISAAC-32 of CL-ISAAC, 2.0.0 or later, and a test
  with bits written down shows that one seed gives one run on every Lisp that CI covers.
- **Noise**, as operations with several outcomes: flips, dephasing, depolarizing
  and loss, with any rational chance. A chance *p* of depolarizing is the chance that an
  error happens. A run with a lost qubit does not count, as in the photonic back end, and
  `quantum-register-success-probability` is the chance of a run that does. Amplitude damping with the rate *g* has √(1 − *g*)
  among the numbers of the mean itself, so it is exact only when that is rational.

*Not claimed:* different lists of matrices can give the same mean, so two
operations are compared by what they do to states, not by their lists. With a control such
lists differ, Z and −Z half of the time for one, so noise takes no control.

*Tests:* each noise against what it does to a density matrix, by whole matrices and partial
traces; the set of outcomes against its maps; the state after a measurement; teleportation;
which lists of outcomes are possible, by determinants; samples against the mean by binomial
tails.

### Many noisy runs

*Built, in version 0.6.0:
[`sample-runs`](docs/noise.md#sample-runs-quantum-register-quantum-circuit-qubits-number) counts what many runs find.*

Runs in one state are a group, and one run stands for all of them until they part. A group at an
operation with the outcomes *K*₁, *K*₂ … of weights *w*₁, *w*₂ … has to be split with the
probabilities *p*ᵢ = *w*ᵢ |*K*ᵢ*v*|² in its state *v*. Numbers of runs drawn one outcome after
another, each binomial with what is left, are those of independent runs, by the definition of the
multinomial distribution. To find the *p*ᵢ takes the state *v*, and so all gates before the
operation. That is avoided in two ways.

- *When each K is a multiple of a unitary matrix, its p is the same in every state.* For *K* K* = *c*,
  *p* = *w c*. Flips and depolarizing are of this kind.
- *Otherwise a bound comes first.* The largest sum of absolute values in a row of *K*, times the
  largest in a column, is at least |*K*|² (Schur's test, for numbers with the absolute value of a
  complex number replaced by the sum of those of its parts, which is not smaller). So *b*ᵢ, *w*ᵢ
  times that, is at least *p*ᵢ. One outcome is called the usual one. When the *b*ᵢ of the others
  add up to 1 at most, and all *p*ᵢ to exactly 1, each run draws one of the others with the
  probabilities *b*ᵢ, or none. If it drew *i*, it has that outcome with the probability
  *p*ᵢ/*b*ᵢ. In every other case it has the usual one. *Then each outcome has its probability:* the
  others have *b*ᵢ · *p*ᵢ/*b*ᵢ = *p*ᵢ, and the usual one has what is left, 1 − Σ*p*ᵢ. ∎

Only the runs that drew an *i* need the state. With damping of 0.2 % these are 1 in 500. The usual
outcome of a group waits, and goes into one call with the gates around it. It can't take the state
to 0: that would need its *p* to be 0, so the others to have *p*ᵢ = *b*ᵢ with Σ*b*ᵢ = 1, and then
every run would have left. ∎ Any other operation is done as it stands: the state goes through each
outcome.

*Tests:* the counts of 1,000 runs of drawn quantum circuits, with operations of all these kinds,
against density matrices that are multiplied out apart from the library, by binomial tails, and the
number of runs that get to the end against their trace.

## 4. T, controlled Hadamard and turns by any angle

*T, its inverse and controlled Hadamard are built, in version 0.8.0:
[the root of 2](docs/quantum-register.md#the-root-of-2). HYPERLATTICES 2.4.0 has the added qubit inside its
states with √2, and its functions return the true numbers. The proofs are in
[its roadmap](https://github.com/thephoeron/hyperlattices/blob/main/ROADMAP.md). Turns by any angle
are built in version 0.9.0: [angles](docs/quantum-register.md#angles) and
[how far off a run can be](docs/quantum-register.md#how-far-off-a-run-can-be).*

**T exactly, with one more qubit.** Let ω = e^(iπ/4) and L = [[0, 1], [i, 0]], a
unitary with L² = i. Replace each matrix M₀ + M₁ω by M₀ ⊗ 1 + M₁ ⊗ L. The result
has complex rational entries, and products go to products. T becomes
|0⟩⟨0| ⊗ 1 + |1⟩⟨1| ⊗ L, and 1/√2 = ω(1 − i)/2 gives controlled Hadamard. This
is a published construction: M. Amy, M. Crawford, A. N. Glaudell, M. L. Macasieb,
S. S. Mendelson and N. J. Ross, "Catalytic Embeddings of Quantum Circuits",
[arXiv 2305.07720v1](https://arxiv.org/abs/2305.07720v1), Example 9. arXiv has
one version and names no journal.

*Reading a probability.* With the added qubit at |0⟩ at first, a true probability
is *r* + *s*√2 with rational *r* and *s*. For an event *x* of the quantum register, *r*
is the probability of *x* ⊗ 1, and *s* is that of *x* ⊗ |+⟩ plus that of
*x* ⊗ |+i⟩ minus *r*. This was derived for this roadmap, and agrees with exact
arithmetic in ℚ(ω) on 36 drawn quantum circuits of 30 gates on 2 to 4 qubits (I).

**Three ways to have T:**

| | Error | Size | A probability is |
| --- | --- | --- | --- |
| One more qubit, starting at \|0⟩ | none | one qubit; a cut at most doubles, since each number becomes two | *r* + *s*√2 |
| One more qubit, starting near an eigenvector of L | the same for any number of T gates | the same | rational |
| A turn near T, each time | grows with the number of T gates | cuts that should vanish don't | rational |

With a turn that differs from T by 0.0004, drawn quantum circuits of 64 T gates on three
qubits were off by up to 0.003 with a turn each time, and by at most 0.0000001
with the added qubit (K). A quantum circuit of 32 T gates on 8 qubits that ends where it
began kept a cut of 16 with turns, and came back exactly with the added qubit
(J).

**Turns by any angle.** The turns with rational tan(A/2) come as near to any
angle as wanted: 12/29 is T to 0.0004, and 2378/5741 to 0.00000001 (H). Each more digit costs about 3.3
bits, which is log₂ 10, for both numbers of the fraction together. An angle in radians, or a multiple
of π, is replaced by the simplest such turn within a tolerance. An angle given by tan(A/2) stays exact,
and so does a multiple of π/4.

- *A turn back is the opposite turn.* The turn for −A is that for A with its sign changed, so one
  after the other changes nothing. In a trial where they differed slightly, a Fourier transform on 64
  qubits and its inverse ran for more than 40 s and not 2, since the cuts that should vanish stayed.
- *With a control the length shows,* so there it is the simplest turn whose cos(A/2) is rational too.
- *The turn is found in whole numbers.* π is worked out by F. Bellard's series of 1997, and the cosine and
  the sine by their own series, each with a proved bound on its error. So every Lisp finds the same turn.
- *Errors add up at most, for all that a run finds.* A turn that is off by δ changes a probability by
  sin(δ/2) at most, with controls too, and the quantum register adds this up. A state *after* a result with
  the probability *P* can be off by twice the sum over *P*, and that is a lot when *P* is small. The
  proofs are on the page of the quantum register.

*Tests:* π, the cosine and the sine against another series, and against COMPUTABLE-REALS on Lisps where
that runs; each turn against a search of all denominators; each gate against its true matrix, and
quantum circuits with noise against true ones, within their bounds.

## 5. Examples of quantum states

*Built, in version 0.9.1: [Examples of quantum states](docs/states.md), with tests of what the page claims.*

A page with runnable examples, pure and mixed, that show which representation suits which kind of state.
None suits all of them. Each example is made by a quantum circuit of milestones 1 to 4, and those where
a quantum hyperlattice does worse stand beside the others.

| Example | What it shows | What suits the state |
| --- | --- | --- |
| \|+i⟩, \|−i⟩ and an even mixture | D(0, +) is (1 − i)/4, (1 + i)/4 and 1/4, where the counts along z and x are equal (P) | D |
| Any qubit | D, a discrete Wigner function, the Bloch vector and the density matrix hold the same (P) | the Bloch vector, the shortest |
| \|+i⟩, (2\|0⟩ + \|1⟩)/√5 and T\|+⟩ | For the first D is complex and the Wigner function has no negative value. For the second both have a value of −1/10, and the Wigner function of the third goes down to 1/4 − √2/4. So they don't mark the same states as non-classical (P) | D and a Wigner function |
| Half \|0⟩ and half \|1⟩, or half \|+⟩ and half \|−⟩ | one state: no representation here keeps how it was made (P) | any |
| Bloch vector (1, 0, 1)/√2, and a turn by π/3 | exact since milestone 4 has √2, and not exact, with an error that the quantum register knows | the hyperlattice, or floats |
| Sure of both \|0⟩ and \|+⟩ | refused, as quantum mechanics does; a finite `quantum-lattice` accepts it (P) | any quantum form |
| Bell state, and the mixture with its counts along z | D(00, Φ⁺) is 1/2 and 1/4, and the least sure event has rank 1 and 2 (Q) | the hyperlattice, or a density matrix |
| \|00⟩ + \|11⟩ and \|00⟩ − \|11⟩ | both are in \|00⟩ ∨ \|11⟩: the join says that a state is a superposition, not which (Q) | a vector, or D |
| The test of Clauser, Horne, Shimony and Holt | a Bell state gives 2√2, exactly, where what is settled beforehand gives 2 at most. With the noise 3/10 it gives 1.92 and is entangled all the same | exact numbers with √2 |
| Two qubits of a W state | the least sure event is a plane with one product vector, so the pair is entangled, by its events alone (S) | the hyperlattice |
| Two qubits of a GHZ state | a mixture of \|00⟩ and \|11⟩ (S) | any |
| Werner states | entangled above 1/3, by the transposed matrix. The least sure event is everything, so order and join say nothing (R) | a density matrix |
| The 18 rays of Cabello, Estebaranz and García-Alcaine | all 18, with their 9 bases, fit in one projection hyperlattice, and no yes-or-no assignment fits them (T) | the hyperlattice |
| GHZ, W and line cluster states of 64 qubits | 2,147 octets each, where a vector has 2⁶⁴ numbers (U) | a tensor train, or a decision diagram |
| Cluster states | a stabilizer tableau is smaller: 300 bits against 10,939 octets for 3 by 4 qubits. W states and CCZ have no tableau (U) | a tableau on a grid, a train on a line |
| A sum of two products on 10 qubits | cuts of 2, and 396 octets. A decision diagram has 1,023 nodes, as many as there can be | a tensor train |
| Bell pairs with partners half apart, on 10 qubits | a cut of 32, and 10,935 octets, where a decision diagram has 93 nodes. In a better order it is 183 octets | a decision diagram |
| 8 qubits after 8 layers of turns | 346,289 octets as a train and 36,390 flat, where 256 amplitudes in double floats take 4,096 | a vector of floats |
| A bit flip with the chance 1/10 on each qubit of a GHZ state | a mean of the rank 2ⁿ⁻¹, so 512 on 10 qubits. Runs that are drawn stay small | single runs |

This milestone was first planned in the ROADMAP of HYPERLATTICES 1.6.0. Sources:
E. F. Galvão, *Phys. Rev. A* 71 (2005) 042302,
[arXiv quant-ph/0405070v2](https://arxiv.org/abs/quant-ph/0405070v2) (discrete
Wigner functions and stabilizer states); S. Bravyi and A. Kitaev, *Phys. Rev. A*
71 (2005) 022316,
[arXiv quant-ph/0403025v2](https://arxiv.org/abs/quant-ph/0403025v2) (mixtures of
a qubit's stabilizer states); A. Cabello, J. M. Estebaranz and G. García-Alcaine,
*Phys. Lett. A* 212 (1996) 183,
[arXiv quant-ph/9706009v1](https://arxiv.org/abs/quant-ph/9706009v1); L. Vinkhuijzen, T. Coopmans
and A. Laarman, *Proc. AAAI* 40 (2026) 19406,
[arXiv 2401.01322v1](https://arxiv.org/abs/2401.01322v1) (trains and decision diagrams). The arXiv
version of the first calls itself the published one. Whether the others match the published papers
has not been determined.

## 6. States from samples

*Built, in version 0.10.0: [States from samples](docs/samples.md), with the proofs of its bounds.*

A state built from groups of samples, such as those of the photonic back end, in
place of a quantum circuit. Counts along one axis give no phase (D), so it needs samples
along several axes, or a set of states in place of one. There is a third way: a state that is known beforehand can
be confirmed by far fewer samples.

- **All 3ⁿ settings of x, y and z fix a state, and each of them is needed.** The quantum register gets the nearest
  state, with a bound on the trace distance from the true one. The bound can be wrong, with a chance that the caller
  chooses, and stays apart from the bound on inexact gates.
- **That is for about 6 qubits at most, when nothing is known about the state.** Each more takes three to ten times
  the samples. It is a limit of measuring single qubits along x, y and z, so no encoding changes it.
- **Some settings leave a set of states.** `sampled-quantum-register` then signals an error that names what is missing, and
  `agrees-p` says whether a state is in the set.
- **A GHZ or cluster state of any size is confirmed by two settings,** by parities that are certain in it. States with T
  gates or turns seldom have enough of these. `confirm-quantum-register` then goes by the quantum circuit, as long as
  that is shallow.
- **Groups of qubits that are entangled only among themselves are estimated one by one.** When they are known to be
  independent the bounds add up. Without knowing it there is still a bound, for groups that are nearly pure.
- **Which qubits those are, samples can suggest.** `sampled-groups` and `sampled-order` place the qubits by how much they
  depend on each other. Their results are guesses, and other samples can prove the groups.

**For later: states from neighbors.** In a state such as that of a short quantum circuit on a line, where all
neighbors are entangled but only with those nearby, samples of a few neighbors at a time could give the state of any
number of qubits (Cramer and others, [arXiv 1101.4366](https://arxiv.org/abs/1101.4366); Landau and Liu, [arXiv
2410.23618](https://arxiv.org/abs/2410.23618)). It isn't built, because there is no proved bound yet for what it would
return here. It can't work for every state: the parts of a GHZ state are the same as those of a mixture.

## 7. PROTOCOL-PHI on the virtual quantum system

*Built in version 0.11.0.* The package `blackfire/system` has the class `virtual-quantum-system`, which is a quantum
register and a `phi:quantum-system` at once. PROTOCOL-PHI 2.0.0 has 71 generic functions, and 70 of them
have a method for it: the 36 gates and the 26 other names, `measure`, `non-demolition-measurement`, and the functors
`adjoint`, `controlled`, `double-controlled`, `controlled-adjoint`, `hermitian` and `doubled`. See [The virtual
quantum system](docs/system.md).

- **A functor takes any function of a system,** not only a gate. The function is called once to write its operations down, and the
  functor changes those. So `(adjoint #'program)` undoes a whole program.
- **`u-theta`, `u2` and `u[0]`** have the definitions of sources with the same names and arguments, QGAME and the header of OpenQASM 2.0,
  since PROTOCOL-PHI doesn't define them.
- **`hermitian` and `doubled`** are readings of names that PROTOCOL-PHI doesn't define either, each with its source in the literature.

*Left:* a change to
PROTOCOL-PHI's documentation, to say what is read into it here, is for its own repository.

### Second part: measured noise

*Built, in version 0.12.0. [Its documentation](docs/measured-noise.md) has every name.* The functor `quantum-chaotic` takes a function and returns one that applies the noise model of the
system to it. The noise is measured: it comes from samples of a machine, or from a name.

- **On its own qubits, or on the whole system.** Without a signature the functor returns a noisy operator, with noise on the qubits of each
  gate. With one, such as `virtual-quantum-system`, all qubits have noise after each step, those that wait included. A step is a set of gates
  that share no qubit. The documentation has a note on when the two differ, with exact examples.
- **Noise in one matrix.** Outcomes with the weights *w* and matrices K make Σ *w* K ⊗ K̄ (C. J. Wood, J. D. Biamonte and
  D. G. Cory, [arXiv 1111.6950v3](https://arxiv.org/abs/1111.6950v3), equation 4.5). Two lists of outcomes are the same noise
  exactly when they have the same matrix, and elimination gives outcomes back without a root.
- **Noise of a system in parts,** on one to three qubits each, since the matrix has 16ⁿ entries. Samples of all qubits give the parts on one and
  two. A check says when the samples show noise that the parts don't have.
- **From samples.** Prepared states take the place of Bell pairs. The estimate keeps its small parts, and is repaired to be exactly
  noise. The proved bound T covers the repair, and holds when no noise fits the samples. A program of *s* steps is off by about *s* times the
  sum of *d* T over the parts at most, for the dimension *d* of each. The noise of a whole system that is found from samples has no proved bound, and its parts say so.
- **Errors of preparing and reading** are divided out by samples of an empty quantum circuit. What is left of them can't be told from noise.
- **Another machine** can have the noise of this one when the program, its layout and its steps move along.
- **Not in it:** noise with memory, for which there is only a test.

*Left:* a proved bound for noise that qubits share, and samples of a machine. All the evidence so far comes from simulated samples.

## State and process tomography

*Under way, in four releases. The first three are built, in versions 0.13.0, 0.14.0 and 0.15.0, and [their documentation](docs/tomography.md) has every name.* It comes before the quantum circuit language. It has no number, so that the other milestones keep theirs. It needs milestone 7, and neither milestone 8 nor 9.

State tomography finds the state that a source sends, and process tomography what a gate or a step of a machine does to every state. Much of both is there: [`sampled-quantum-register`](docs/samples.md#sampled-quantum-register-samples-key-chance-seed-groups-apart-estimate-readout) returns a state
with a proved bound, and [`sampled-noise`](docs/measured-noise.md#sampled-noise-samples-key-chance-empty-gate-digits-readout)
returns the whole process of a gate when `:gate` is left out. All that is said here about samples comes from simulated ones.

1. **One estimate for both, processes as objects, and fidelity.** A process is found as the state that it leaves of Bell pairs, so one piece of code serves states and processes. They differ in what has to be kept: the trace of a state, and for a process the even mixture before it.
   A class `quantum-process` between `quantum-operation` and `noise-map`, since a measured gate takes a step in a program and noise doesn't. Its Choi matrix and its
   Pauli transfer matrix, exact. The fidelity to a pure state or to a gate, exact when both are given, and straight from the counts for samples, which is far nearer than by way of the estimate and takes few settings. An estimate of a process that is the nearest one, in place of one that is scaled and
   filled up, and one of a state that keeps its small parts. A bound for any estimate, which for a process near a gate is small on 3 qubits too. With it come [tests of the statistics of quantum mechanics](docs/quantum-statistics.md): six questions about the counts of whole programs.
2. **Lost runs, and errors of reading.** For a process, lost runs are counted, and how often each state gets through stays as it was found. The CZ of the photonic back end is the first example. Counts are corrected for errors of reading, which for a state is the only way to take them out, and a loss that depends on the result is one of them.
   For a process the empty quantum circuit can do it as well, and both are never done to the same samples. Every corrected mean, state, process and fidelity has a proved bound, which counts that the errors of reading were found from samples too. A check says when detectors that were taken to be apart aren't.
3. **Maximum likelihood, and other axes.** The bounds hold for any result, so they hold for the most likely state or process as well. That one is found for states of up to 4 qubits and processes on 1 or 2, in whole numbers, by Newton's method, until nothing can be much likelier, which is proved for what is returned. On average it came nearer to the truth than the nearest one in all trials, clearly so near a pure state or a gate, and by little for mixed ones. An axis can be any three rationals whose squares add up to 1: for such an axis *v* other than −z, which takes X, Z plus X, Y and Z along *v* is a
   multiple of a gate that takes *v* to z, as Hadamard does for x. So every axis has an exact gate. Each qubit can have axes of its own, and prepared states of its own, four of them at least.
4. **Parts of many qubits.** From runs with drawn axes, and drawn states for a process, come the means of small products on any number of qubits, all at once with one bound.

**Gate set tomography** estimates gates, preparing and measuring together. It is a later milestone of its own: what it adds are long sequences of gates, which need another kind of
estimate, and a freedom in the result that no samples remove.

*Open:* a smaller bound for the likeliest state or process; a proof of the second bound of a process when preparing and measuring have errors, or when runs are lost; a smaller bound for many detectors that are corrected at once; and samples of a machine.

Sources: M. Guţă, J. Kahn, R. Kueng and J. A. Tropp, [arXiv 1809.11162](https://arxiv.org/abs/1809.11162), for states, as in [States from samples](docs/samples.md#sources); T. Surawy-Stepney, J. Kahn, R. Kueng and M. Guţă, "Projected Least-Squares Quantum Process Tomography", [*Quantum* 6, 844 (2022)](https://quantum-journal.org/papers/q-2022-10-20-844/), the same text as [arXiv 2107.01060v2](https://arxiv.org/abs/2107.01060v2);
J. Řeháček, Z. Hradil, E. Knill and A. I. Lvovsky, *Phys. Rev. A* 75, 042108 (2007), read as [arXiv quant-ph/0611244v2](https://arxiv.org/abs/quant-ph/0611244v2); A. Anis and A. I. Lvovsky, "Maximum-likelihood coherent-state quantum process tomography", *New J. Phys.* 14, 105021 (2012), read as [arXiv 1204.5936v2](https://arxiv.org/abs/1204.5936v2);
I. Bongioanni and others, *Phys. Rev. A* 82, 042307 (2010), read as [arXiv 1008.5334v1](https://arxiv.org/abs/1008.5334v1); F. B. Maciejewski, Z. Zimborás and M. Oszmaniec, [*Quantum* 4, 257 (2020)](https://quantum-journal.org/papers/q-2020-04-24-257/), the same text as [arXiv 1907.08518v2](https://arxiv.org/abs/1907.08518v2); E. Nielsen and others, "Gate Set Tomography", [*Quantum* 5, 557
(2021)](https://quantum-journal.org/papers/q-2021-10-05-557/), the same text as [arXiv 2009.07301v2](https://arxiv.org/abs/2009.07301v2). The others weren't compared with the published version.

## Kinds of measurement

*Planned, for after the last release of tomography.* It has no number either, and it comes before the quantum circuit language, whose `measure` can then take any kind. It needs milestone 7 and PROTOCOL-PHI 2.1.0.

Today `measure` and `non-demolition-measurement` measure along z. The literature has many more kinds, and no closed list of them. What they share, for finitely many results, is the quantum instrument: for each result a few matrices, which together keep the trace. So there is
one general kind, and a place where anyone adds their own.

- **`measure` takes a quantum register, as now, or a measurement,** an object whose class is the kind and which holds its quantum register. That is the class `quantum-measurement` of PROTOCOL-PHI.
- **The function says what is left.** `non-demolition-measurement` promises that the same measurement again finds the same, and refuses a kind that can't. Two are new: `destructive-measurement` uses the qubits up, which then refuse every operation until a new one is put in their place, and
  `measure-and-prepare` puts new qubits in their place and hands them to a function that prepares them for the result. One measurement can keep several of these promises or none, so they are no classes.
- **Three kinds are built in:** any instrument, given by its matrices or its effects, the Bell measurement, and products of Pauli matrices on any number of qubits. A new kind is a class and one method. Unsharp, adaptive and unambiguous measurements, and one of a process, are worked examples of that.
- **Every generic function on a quantum system lets later keywords through.** So methods written for PROTOCOL-PHI 2.0.0 need `&key` at the end of their lambda lists. The methods here have it, and refuse an option that they don't know.

*Not in it:* measurements with infinitely many results, such as a continuous one and those of light fields; the SIC of a qubit, whose directions need the root of 3; and quantum combs.

Sources: M. Ozawa, [arXiv 2110.03219v2](https://arxiv.org/abs/2110.03219v2), for instruments; J.-P. Pellonpää, *J. Phys. A* 46, 025302 (2013), read as [arXiv 1202.5905v1](https://arxiv.org/abs/1202.5905v1), for measuring and preparing; C. S. Unnikrishnan, *Current Science* 109, 2052 (2015), read as
[arXiv 1811.09613v1](https://arxiv.org/abs/1811.09613v1), for non-demolition measurements. None was compared with the published version.

## 8. A language for quantum circuits

A small language for quantum circuits, in the style of QGAME and BLACK-STONE. A program names no
quantum system and no quantum register: both are assumed, and are given when it is run. Each gate is
an instruction, and instructions stand in the order in which they are applied:

```lisp
((hadamard 0)
 (cnot 0 1)
 (t-gate 1))
```

- **A program is a list.** It is read as data and checked whole before anything is run, as
  `run-quantum-circuit` checks a quantum circuit now. An instruction that the language does not have is
  refused, and never called as a function. No macro is needed to write one.
- **On PROTOCOL-PHI**, `(cnot 0 1)` stands for `(cnot system 0 1)`. So one program runs on any
  `phi:quantum-system` with methods for its instructions, which are those of PROTOCOL-PHI's generic
  interface, with its functors.
- **On hyperlattices**, all gates between two operations with several outcomes go into one
  operation on the state. `run-quantum-circuit` does this since 0.6.0, by one call of `transform-in-turn`.
  Inside that call gates are joined where the joined map has no more terms than each of them. They
  are not multiplied out into one matrix, which would have 4^*n* entries for *n* qubits.
- **Measurement ends such a run of gates.** QGAME's `measure` has a branch for each outcome, up to
  an `end`. Its gate compression too leaves out `measure`, `oracle`, `limited-oracle`, `end` and
  `halt`.

The lists that `run-quantum-circuit` takes now, such as `((:h 0) (:cnot 0 1))`, stay as they are.

*Open:* the syntax itself, which may not stay that of QGAME and is reviewed before this milestone
starts; whether branches, `halt` and oracles are in the first version; how a program names an
angle and its tolerance, since PROTOCOL-PHI takes radians alone; and whether a program
can hold another one.

Sources: L. Spector's QGAME, in [its Common Lisp version](https://github.com/thephoeron/qgame), and
[BLACK-STONE](https://github.com/thephoeron/black-stone). Needs its own plan.

## 9. The back ends

The photonic back end becomes a full gate-model back end, and an adapter to a
proposed stand-alone library for IBM's quantum cloud joins it. Each needs its own
plan.

## 10. Full review of the code

The last milestone reviews all of the library, its tests and its documentation,
to find what the milestones missed.

## Later: linear algebra from EigenLisp

OPEN-BLACKFIRE has matrix code of its own, for gates, noise and the eigenvectors of states from samples, and so does HYPERLATTICES. The standard
libraries of EigenLisp are to have linear algebra in portable Common Lisp, for exact rationals too. Once
they exist, our own code moves to them, as far as they cover it. Whether they will have numbers
*p* + *q*√2 is not settled, and what needs those stays here until they do. The code for π, the cosine and
the sine can move as well, if they have it with bounds on the errors. There is no date for this.

## About this roadmap

Written by Claude (Anthropic), with the evidence in `tests/tools/gates/`,
orchestrated by "the Phoeron" Colin J.E. Lupton, who maintains the library.
