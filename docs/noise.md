# Measurement and noise

Package: `blackfire/quantum-register`, in the system `open-blackfire`.

A gate takes a state to one state. A measurement and noise take it to a *set* of states, each
with a probability, and only one of them happens. This page is about such operations: the set
of their outcomes, the mean over it, and one outcome that is drawn. It goes on from [The
quantum register and its gates](quantum-register.md), and is as exact: a chance is a rational, and
what is drawn has exactly the chance that it says. So noise and measurement add nothing to the
[`quantum-register-error-bound`](quantum-register.md#quantum-register-error-bound-quantum-register) of a quantum circuit whose turns are not
exact. A state after a rare result can be farther off than that, and the same place says how far.

- [Quick start](#quick-start)
- [Measuring](#measuring)
- [Noise by name](#noise-by-name)
- [All outcomes, their mean, or one](#all-outcomes-their-mean-or-one)
- [Runs that do not count](#runs-that-do-not-count)
- [Quantum operations as objects](#quantum-operations-as-objects)
- [Seeds](#seeds)
- [What is refused](#what-is-refused)
- [What it costs](#what-it-costs)
- [Experiments](#experiments)

Noise that comes from samples of a machine, and the noise of a whole system, are on a page of their own: [Measured noise](measured-noise.md).

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-noise
  (:use #:cl #:blackfire/quantum-register #:hyperlattices))

(in-package #:my-noise)
```

Each bit of a Bell pair is 0 or 1 with the probability 1/2, and both are the same:

```lisp
(defparameter *bell* (run-quantum-circuit (make-quantum-register 2 :seed 42) '((:h 0) (:cnot 0 1))))

(measure-qubits *bell* '(0 1))     ; => #*11, 1/2
(measure-qubits *bell* '(0 1))     ; => #*11, 1
```

The first qubit flips one time in ten before the CNOT copies it. `run-quantum-circuit` gives the mean
of what can happen, and `sample-quantum-circuit` makes one run:

```lisp
(defparameter *noisy* '((:bit-flip 0 1/10) (:cnot 0 1)))

(density-matrix (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 2) *noisy*)))
;; => #2A((9/10 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 1/10))
(density-matrix (quantum-register-hyperlattice (sample-quantum-circuit (make-quantum-register 2 :seed 3) *noisy*)))
;; => #2A((1 0 0 0) (0 0 0 0) (0 0 0 0) (0 0 0 0))
```

## Measuring

### `measure-qubits` *quantum-register qubits*

Measures the qubits in the list *qubits* along z. It returns their bits, as a bit vector in
the order of the list, and the probability that these bits had. The quantum register is then in the
state that belongs to them, which is the `conditional-state` of HYPERLATTICES. The same
measurement again finds the same bits, with the probability 1.

To measure along another axis, turn it onto z first: `(:h q)` for x, and `(:sdg q)` and then
`(:h q)` for y.

The quantum register goes on after a measurement, so a gate can depend on the bits, in ordinary
Lisp. This is teleportation. The state of qubit 0 goes to qubit 2, through a Bell pair and two
bits:

```lisp
(defun teleport (quantum-register)
  "Take the state of qubit 0 to qubit 2, which starts at |0> as qubit 1 does. Return the bits."
  (run-quantum-circuit quantum-register '((:h 1) (:cnot 1 2) (:cnot 0 1) (:h 0)))
  (let ((bits (measure-qubits quantum-register '(0 1))))
    (when (= 1 (sbit bits 1)) (apply-operation quantum-register '(:x 2)))
    (when (= 1 (sbit bits 0)) (apply-operation quantum-register '(:z 2)))
    bits))

(defparameter *sent* (run-quantum-circuit (make-quantum-register 3 :seed 1) '((:ry 0 (:half-tangent 1/2)) (:s 0))))
(density-matrix (reduced-state (quantum-register-hyperlattice *sent*) '(0)))
;; => #2A((4/5 #C(0 -2/5)) (#C(0 2/5) 1/5))
(teleport *sent*)                  ; => #*10
(density-matrix (reduced-state (quantum-register-hyperlattice *sent*) '(2)))
;; => #2A((4/5 #C(0 -2/5)) (#C(0 2/5) 1/5))
```

### `sample-qubits` *quantum-register qubits number*

What *number* measurements of the list *qubits* find, each of them in the present state. It
returns a list of conses of the bits that came out, as a bit vector in the order of *qubits*,
and how many times they did. The quantum register keeps its state, so the quantum circuit runs once,
however many samples there are:

```lisp
(defparameter *cat* (run-quantum-circuit (make-quantum-register 100 :seed 1)
                                         (cons '(:h 0) (loop for q from 1 below 100 collect (list :cnot 0 q)))))

(sample-qubits *cat* '(0 50 99) 1000)     ; => ((#*000 . 498) (#*111 . 502))
```

The same again gives other samples, since the quantum register goes on drawing.

Measurements that find the same bits so far share the work on the next one, so 1,000 samples of
all 10,000 qubits of such a state take 0.06 s. When the state is a mean, the samples are
those of runs with the noise in them.

A quantum circuit holds no measurements. When nobody reads the bit, measuring a qubit is
`(:phase-flip q 1/2)`.

## Noise by name

Noise is an operation in a quantum circuit, like a gate, with a chance after its qubits. A chance is
a rational from 0 to 1.

| Operation | What happens, with the chance p |
| --- | --- |
| `(:bit-flip q p)` | X: \|0⟩ and \|1⟩ change places |
| `(:phase-flip q p)` | Z. This is dephasing: the entries between \|0⟩ and \|1⟩ shrink by 1 − 2p |
| `(:bit-phase-flip q p)` | Y |
| `(:depolarize q p)` | X, Y or Z, each with p/3 |
| `(:depolarize a b p)` | one of the 15 products of 1, X, Y and Z on two qubits other than 1 ⊗ 1, each with p/15 |
| `(:reset q p)` | the qubit is put to \|0⟩ |
| `(:damp q p)` | \|1⟩ falls to \|0⟩, and \|0⟩ stays: amplitude damping with the rate p |
| `(:lose q p)` | the qubit is lost, and [the run does not count](#runs-that-do-not-count) |

```lisp
(defun after (&rest operations)
  "The density matrix of a qubit in the state |+> after OPERATIONS."
  (density-matrix (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 1) (cons '(:h 0) operations)))))

(after)                            ; => #2A((1/2 1/2) (1/2 1/2))
(after '(:phase-flip 0 1/10))      ; => #2A((1/2 2/5) (2/5 1/2))
(after '(:depolarize 0 1/10))      ; => #2A((1/2 13/30) (13/30 1/2))
(after '(:reset 0 1/10))           ; => #2A((11/20 9/20) (9/20 9/20))
(after '(:damp 0 9/25))            ; => #2A((17/25 2/5) (2/5 8/25))
```

**What the chance of `:depolarize` counts.** Here it is the chance that an error happens, as in
[Stim](https://pypi.org/project/stim/1.2) and
[Cirq](https://balopat-cirq-rtd.readthedocs.io/en/stable/generated/cirq.depolarize.html).
[Qiskit Aer](https://qiskit.github.io/qiskit-aer/stubs/qiskit_aer.noise.depolarizing_error.html)
gives the chance λ that the qubits are replaced by fully mixed ones, which is 4p/3 for one
qubit and 16p/15 for two. So the chance 3/4 leaves nothing of a qubit:

```lisp
(after '(:depolarize 0 3/4))       ; => #2A((1/2 0) (0 1/2))
```

**Damping needs a root.** The entries between |0⟩ and |1⟩ shrink by √(1 − p), so the rate is
exact only when that root is rational, or √2 times a rational. The rates 9/25, 5/9 and 3/4 are,
with the roots 4/5, 2/3 and 1/2, and so are 1/2 and 7/9, with √2/2 and √2/3. Any other is refused.

```lisp
(density-matrix (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:damp 0 1/2)))))
;; => #2A((3/4 #<1/4*sqrt(2)>) (#<1/4*sqrt(2)> 1/4))
```

### `noise-names`

The names in the table, as a fresh list. Noise that [a method adds](#adding-noise) is not in
it.

```lisp
(noise-names)
;; => (:BIT-FLIP :PHASE-FLIP :BIT-PHASE-FLIP :DEPOLARIZE :RESET :DAMP :LOSE)
```

## All outcomes, their mean, or one

### `operation-outcomes` *quantum-register operation*

What *operation* can do to *quantum-register*, as a fresh list of conses of a probability and a
hyperlattice with the state after it, one for each outcome that can happen. The quantum register
stays as it was. This is the operation as a hyperoperation: it takes a state to a set of states.

```lisp
(defun outcomes (quantum-register operation)
  "The probability and the density matrix of each outcome."
  (loop for (probability . hyperlattice) in (operation-outcomes quantum-register operation)
        collect (list probability (density-matrix hyperlattice))))

(defparameter *plus* (run-quantum-circuit (make-quantum-register 1) '((:h 0))))

(outcomes *plus* '(:z 0))          ; => ((1 #2A((1/2 -1/2) (-1/2 1/2))))
(outcomes *plus* '(:damp 0 9/25))
;; => ((41/50 #2A((25/41 20/41) (20/41 16/41))) (9/50 #2A((1 0) (0 0))))
```

Two outcomes can hold the same state, and they stay two, as here with X on the state after H:

```lisp
(outcomes *plus* '(:bit-flip 0 1/4))
;; => ((3/4 #2A((1/2 1/2) (1/2 1/2))) (1/4 #2A((1/2 1/2) (1/2 1/2))))
```

### The mean

`run-quantum-circuit` and `apply-operation` go on with the mean of the outcomes. That is the state for
someone who does not know which one happened. It is no outcome itself, and is mixed when the
outcomes differ:

```lisp
(defparameter *flipped* (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 1) '((:bit-flip 0 16/25)))))
(density-matrix *flipped*)         ; => #2A((9/25 0) (0 16/25))
(purity *flipped*)                 ; => 337/625
```

[`operation-maps`](quantum-register.md#operation-maps-operation-qubits) has the numbers behind it: the
state R goes to the sum of *w* K R K\* over the list.

### `sample-quantum-circuit` *quantum-register quantum-circuit*

Changes the state of *quantum-register* by each operation of the list *quantum-circuit*, as `run-quantum-circuit` does,
but goes on with one outcome where an operation has several, and returns *quantum-register*. A pure
state stays pure under every noise in the table. The bits that many runs measure come as often
as the mean says:

```lisp
(defun count-ones (runs)
  "How many of RUNS runs measure 1 after a flip with chance 1/10."
  (loop for seed below runs
        for quantum-register = (sample-quantum-circuit (make-quantum-register 1 :seed seed) '((:bit-flip 0 1/10)))
        sum (sbit (measure-qubits quantum-register '(0)) 0)))

(count-ones 1000)                  ; => 95
```

**Which one to use.** The mean gives every probability exactly, and [its size can double with
each noisy operation](#what-it-costs). One run stays small, and many runs give the
probabilities to within what chance allows.

### `sample-runs` *quantum-register quantum-circuit qubits number*

What *number* runs find, when each of them starts from the present state of *quantum-register*, goes
through the list *quantum-circuit* with outcomes of its own, and measures the list *qubits* at the end. It
returns a list of conses of the bits that came out, as a bit vector in the order of *qubits*, and
how many runs found them. *quantum-register* keeps its state:

```lisp
(sample-runs (make-quantum-register 2 :seed 1) '((:h 0) (:cnot 0 1) (:bit-flip 1 1/10)) '(0 1) 1000)
;; => ((#*00 . 438) (#*01 . 56) (#*10 . 51) (#*11 . 455))
```

Runs in the same state go on together, and part when they have different outcomes. Most often the
state isn't needed to find out how many part, so 30,000 runs of a GHZ quantum circuit on 64 qubits
with three kinds of noise on each qubit of each gate [take 3.5 s](#what-it-costs).

A run that ends early, as with `:lose`, finds nothing, so the counts can add up to less than
*number*:

```lisp
(sample-runs (make-quantum-register 2 :seed 1)
             '((:h 0) (:lose 0 1/10) (:cnot 0 1) (:lose 1 1/10)) '(0 1) 1000)
;; => ((#*00 . 417) (#*11 . 391))
```

Of these 1,000 runs 808 got to the end, and [`quantum-register-success-probability`](#quantum-register-success-probability-quantum-register)
gives 81/100. In this it differs from `sample-quantum-circuit`, whose one run always gets there.

## Runs that do not count

The probabilities of the outcomes can add up to less than 1. The rest are runs in which the
operation failed, and one knows that it did: a photon was lost, or a gate did not succeed.
Such a run does not count. The state is that of the runs that do, and the quantum register keeps the
probability of getting there.

### `quantum-register-success-probability` *quantum-register*

The probability that a run gets as far as *quantum-register* has: the product, over the operations, of
the sum of their probabilities. It is 1 for gates and for all noise but `:lose`.

```lisp
(defparameter *lossy* (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:lose 0 1/10) (:cnot 0 1) (:lose 1 1/10))))
(quantum-register-success-probability *lossy*)  ; => 81/100
(purity (quantum-register-hyperlattice *lossy*))  ; => 1
```

The [photonic back end](../README.md#the-photonic-back-end) treats a lost photon like this:
a pattern without it decodes to no basis state. To let the run go on with |0⟩ in the place of
the qubit, use `:reset`.

## Quantum operations as objects

An operation is made once, from a list of weights and matrices, on qubits 0, 1 … of its own,
and is an object. Nielsen and Chuang call it a *quantum operation* in *Quantum Computation and
Quantum Information*, chapter 8, and its matrices operation elements.

![Hasse diagram of six classes: the five classes of gates, from IDENTITY-GATE with ID up to GATE with H, and QUANTUM-OPERATION with N, for noise such as a bit flip, above them all](assets/images/hasse/gates.svg)

### `quantum-operation`

The class of all of them. A [`gate`](quantum-register.md#gate) is a quantum operation: the one with a
single outcome that is certain. A [`noise-map`](measured-noise.md#noise-map) is one that is always noise, and can be compared with others, composed with them, and
found from samples.

### `make-quantum-operation` *outcomes*

The operation with *outcomes*, a list of conses of a weight *w* and a matrix K. A weight is a
rational of 0 or more, or such a number with [√2](quantum-register.md#the-root-of-2), and the matrices are as for [`make-gate`](quantum-register.md#make-gate-matrix-key-error-bound),
all of one size. The outcome takes the state R to *w* K R K\*, scaled, with the trace of that
as its probability. The weight stands apart from the matrix because a chance such as 1/10 has
no exact root.

Measuring a qubit has the two projections, and an operation can begin with the object:

```lisp
(defparameter *measurement*
  (make-quantum-operation '((1 . #2A((1 0) (0 0))) (1 . #2A((0 0) (0 1))))))
(outcomes *plus* (list *measurement* 0))
;; => ((1/2 #2A((1 0) (0 0))) (1/2 #2A((0 0) (0 1))))
```

The CZ of the photonic back end succeeds one time in nine:

```lisp
(defparameter *photonic-cz*
  (make-quantum-operation '((1/9 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 -1))))))
(quantum-register-success-probability
 (run-quantum-circuit (make-quantum-register 2) (list '(:h 0) '(:h 1) (list *photonic-cz* 0 1))))  ; => 1/9
```

The probabilities must not add up to more than 1 in any state. That holds exactly when
1 − Σ *w* K\*K has no negative eigenvalue, and it is checked exactly:

```lisp
(make-quantum-operation '((9/10 . #2A((1 0) (0 1))) (1/5 . #2A((0 1) (1 0)))))
;; signals OPERATION-ERROR: The quantum register refused ((9/10 . #2A((1 0) (0 1))) (1/5 . #2A((0 1) (1 0)))): the probabilities of its outcomes add up to more than 1 in some state
```

When there is one outcome and it is certain, the result is a gate, in its class. An outcome
with the weight 0 is left out:

```lisp
(class-name (class-of (make-quantum-operation '((1/2 . #2A((1 1) (1 -1)))))))  ; => GATE
(class-name (class-of (find-operation :bit-flip 1)))  ; => PERMUTATION-GATE
```

### `quantum-operation-qubits` *operation*

The number of qubits that *operation* acts on. For a gate it is `gate-qubits`.

### `quantum-operation-maps` *operation*

Its outcomes, as a list of conses of a weight and a
[linear map](https://github.com/thephoeron/hyperlattices/blob/main/docs/linear-map.md) on that
many qubits. [`operation-maps`](quantum-register.md#operation-maps-operation-qubits) gives them on the
qubits of a quantum register.

### `find-operation` *name* `&rest` *parameters*

The operation of that name: a generic function, with a method for each noise. For any other
name it asks [`find-gate`](quantum-register.md#find-gate-name-rest-angles). An operation is a name of
itself. `:depolarize` takes a second parameter 2 for two qubits.

```lisp
(length (quantum-operation-maps (find-operation :bit-flip 1/10)))  ; => 2
(length (quantum-operation-maps (find-operation :depolarize 1/10 2)))  ; => 16
(eq (find-operation :x) (find-gate :x))  ; => T
```

Noise is made when it is asked for, so a quantum circuit that uses one often is faster with the
object.

### `operation-parameter-count` *name*

The number of parameters that a name takes, such as chances and angles: a generic function that
says what `gate-angle-count` does, unless a method says otherwise.

### Adding noise

One method on `find-operation` adds noise, and one on `operation-parameter-count` says how many
numbers come after its qubits. This one flips a bit and a phase with chances of their own:

```lisp
(defmethod operation-parameter-count ((name (eql :biased)))
  "Two chances."
  2)

(defmethod find-operation ((name (eql :biased)) &rest parameters)
  "X with the first of PARAMETERS as its chance, and Z with the second."
  (destructuring-bind (x z) parameters
    (make-quantum-operation (list (cons (- 1 x z) #2A((1 0) (0 1)))
                                  (cons x #2A((0 1) (1 0)))
                                  (cons z #2A((1 0) (0 -1)))))))

(after '(:biased 0 1/100 1/10))    ; => #2A((1/2 2/5) (2/5 1/2))
```

### No controls on noise

`:controlled` takes a gate only. What noise does to a state does not say what it does with a
control. Z half of the time and −Z half of the time are the same noise, since no state shows
the sign. Under a control the sign shows, and they differ. The control is in |+⟩ and the
target in |0⟩:

```lisp
(defun half-controlled (matrix)
  "The purity after a controlled MATRIX, half of the time."
  (let ((whole (make-array '(4 4) :initial-element 0))
        (one (make-array '(4 4) :initial-element 0)))
    (dotimes (k 4)
      (setf (aref whole k k) (if (< k 2) 1 (aref matrix (- k 2) (- k 2)))
            (aref one k k) 1))
    (purity (quantum-register-hyperlattice
             (run-quantum-circuit (make-quantum-register 2)
                                  (list '(:h 0)
                                        (list (make-quantum-operation
                                               (list (cons 1/2 one) (cons 1/2 whole)))
                                              0 1)))))))

(half-controlled #2A((1 0) (0 -1)))  ; => 1
(half-controlled #2A((-1 0) (0 1)))  ; => 1/2
```

## Seeds

What `measure-qubits` and `sample-quantum-circuit` draw comes from ISAAC-32, by Bob Jenkins, in
[CL-ISAAC](https://github.com/thephoeron/cl-isaac). Each quantum register has a generator of its own.
The probabilities of the outcomes are fractions, and a random integer below their common
denominator decides, so no float and no rounding is involved. When one has √2 in it, there is no
common denominator. Then a number from 0 to 1 is drawn, 32 binary digits at a time, until they show
which outcome it falls to. That takes 32 digits nearly always, and is as exact.

`make-quantum-register` takes the seed as `:seed`, an integer from 0 and below 2⁸¹⁹². The same seed and
the same operations give the same run, on every Lisp. Without `:seed` a quantum register takes a new
one when it first needs it.

### `quantum-register-seed` *quantum-register*

The seed of *quantum-register*. Keep it to repeat a run:

```lisp
(defun bits-of (quantum-register)
  "The bits of 8 qubits that are 0 and 1 at once."
  (run-quantum-circuit quantum-register (loop for q below 8 collect (list :h q)))
  (values (measure-qubits quantum-register '(0 1 2 3 4 5 6 7))))

(bits-of (make-quantum-register 8 :seed 42))  ; => #*10011000
(let ((quantum-register (make-quantum-register 8)))
  (equal (bits-of quantum-register) (bits-of (make-quantum-register 8 :seed (quantum-register-seed quantum-register)))))  ; => T
```

A seed is no secret here. ISAAC was made for cryptography, but this library makes no claim of
that kind.

## What is refused

The same as for gates, with an [`operation-error`](quantum-register.md#operation-error): an unknown
name, a wrong number of qubits or parameters, a chance below 0 or above 1. A float, or a rate
of damping without an exact root, is an [`inexact-operation`](quantum-register.md#inexact-operation).
A quantum circuit that asks for something that can't happen is refused when it gets there, and leaves
the quantum register in the state from before the quantum circuit. What `sample-quantum-circuit` had
drawn by then stays drawn, so a later run differs:

```lisp
(run-quantum-circuit (make-quantum-register 1) '((:bit-flip 0 0.1)))
;; signals INEXACT-OPERATION: The quantum register refused (:BIT-FLIP 0 0.1): the chance 0.1 is not exact: give a rational, such as 1/10
(run-quantum-circuit (make-quantum-register 1) '((:damp 0 1/10)))
;; signals INEXACT-OPERATION: The quantum register refused (:DAMP 0 1/10): 1 less the rate has to be the square of a rational or half of one, as for 9/25, 3/4 or 1/2
(defparameter *is-1* (make-quantum-operation '((1 . #2A((0 0) (0 1))))))
(operation-outcomes (make-quantum-register 1) (list *is-1* 0))  ; => NIL
```

## What it costs

**The mean can double with every noisy operation.** Here a GHZ state of 10 qubits has a flip
with chance 1/100 on one qubit after another, with SBCL 2.6.11 on one machine
([`tests/tools/quantum-circuits.lisp`](../tests/tools/quantum-circuits.lisp)):

| Flips so far | Rank of the mean | Time of the last flip |
| ---: | ---: | ---: |
| 5 | 32 | under 4 ms |
| 6 | 64 | 4 ms |
| 7 | 128 | 16 ms |
| 8 | 256 | 72 ms |

**One run stays small**, since its state stays pure. These are the times of one run from a new
quantum register to the last bit, for the GHZ quantum circuit with all qubits measured at the end:

| Qubits | No noise | A possible flip on each | Damping on each |
| ---: | ---: | ---: | ---: |
| 10 | 0.1 ms | 0.3 ms | 0.6 ms |
| 32 | 0.3 ms | 1.0 ms | 2.6 ms |
| 64 | 0.5 ms | 1.6 ms | 5.7 ms |

The probabilities of a flip do not depend on the state, so the outcome is drawn first, and the
flip goes to the state together with the gates around it. Damping has to try both outcomes.

**Many runs share their work** in `sample-runs`. This is the GHZ quantum circuit with depolarizing
by 3/4000, damping by 1999/1000000 and a phase flip by 1/1000 on each qubit of each gate, all qubits
measured, and the last column is the time for 30,000 runs by `sample-quantum-circuit` and
`measure-qubits`, from that of 100:

| Qubits | 100 runs | 1,000 runs | 30,000 runs | 30,000 runs, one by one |
| ---: | ---: | ---: | ---: | ---: |
| 21 | 8 ms | 40 ms | 0.3 s | 146 s |
| 64 | 44 ms | 0.4 s | 3.5 s | 1,100 s |
| 100 | 0.13 s | 1.2 s | 11 s | 2,600 s |

Each run that has an error of its own needs a state of its own from there on. So the gain goes away
as errors become frequent. [Why this gives the right
counts](../ROADMAP.md#many-noisy-runs) is in the roadmap.

## Experiments

Things to try at the REPL, with no particular goal.

**Correct a flip.** Three qubits hold one, as |000⟩ and |111⟩, and two more ask whether
neighbors agree. The answers say which qubit to flip back, and nothing about the state:

```lisp
(defun corrected (seed chance)
  "One run: hide a state in three qubits, flip each with CHANCE, ask, and mend. True if the
state came back."
  (let* ((state '((:ry 0 (:half-tangent 1/3)) (:cnot 0 1) (:cnot 0 2)))
         (quantum-register (run-quantum-circuit (make-quantum-register 5 :seed seed) state))
         (before (reduced-state (quantum-register-hyperlattice quantum-register) '(0 1 2))))
    (sample-quantum-circuit quantum-register (loop for q below 3 collect (list :bit-flip q chance)))
    (run-quantum-circuit quantum-register '((:cnot 0 3) (:cnot 1 3) (:cnot 1 4) (:cnot 2 4)))
    (let* ((answers (measure-qubits quantum-register '(3 4)))
           (wrong (cond ((equal answers #*10) 0) ((equal answers #*11) 1) ((equal answers #*01) 2))))
      (when wrong (apply-operation quantum-register (list :x wrong))))
    (equal-states-p before (reduced-state (quantum-register-hyperlattice quantum-register) '(0 1 2)))))

(loop for seed below 1000 count (corrected seed 1/10))  ; => 974
```

One qubit alone comes through 900 times in 1000, on average. Two flips or three fool the
answers, which happens with the probability 7/250. At what chance does it stop helping?

**Ask the majority.** A bit is kept as many copies, and each flips with the chance 1/10. How
often do more than half of them flip, in 100,000 runs?

```lisp
(defun wrong-majorities (copies)
  "How many of 100000 runs find more than half of COPIES qubits flipped."
  (let ((qubits (loop for q below copies collect q)))
    (loop for (bits . count)
            in (sample-runs (make-quantum-register copies :seed 1)
                            (loop for q in qubits collect (list :bit-flip q 1/10))
                            qubits
                            100000)
          when (> (count 1 bits) (floor copies 2)) sum count)))

(mapcar #'wrong-majorities '(1 3 5 7 9 11))  ; => (9992 2745 802 274 101 20)
```

Every two copies more take it down to about a third. What does it do at the chance 2/5?

**Watch a qubit, and hold it.** A qubit turns a little at a time. When nobody looks, 32 such
turns take it to |1⟩ with a probability of about 0.7. With a look after each turn it hardly
leaves |0⟩, which is known as the quantum Zeno effect:

```lisp
(defun chance-to-stay (turns)
  "The probability of 0 at every one of TURNS looks, each after a turn with the tangent 1/TURNS."
  (let ((quantum-register (make-quantum-register 1))
        (is-0 (make-quantum-operation '((1 . #2A((1 0) (0 0)))))))
    (loop repeat turns
          do (run-quantum-circuit quantum-register (list (list :ry 0 (list :half-tangent (/ turns))) (list is-0 0))))
    (float (quantum-register-success-probability quantum-register))))

(mapcar #'chance-to-stay '(1 2 4 8 16 32))
;; => (0.5 0.64 0.7846649 0.88335025 0.93952745 0.969248)
```

Each look is an outcome that has to happen, and `quantum-register-success-probability` multiplies them
up. What does the last number go to?

**Lose the phase, keep the bits.** A GHZ state has coherence between |0…0⟩ and |1…1⟩ alone.
How fast does one `(:phase-flip q 1/10)` on each qubit take it away, and does the number of
qubits matter?

```lisp
(defun coherence (count)
  "Twice the entry between |0...0> and |1...1> of a GHZ state on COUNT qubits after a phase flip
with chance 1/10 on each."
  (let ((quantum-register (run-quantum-circuit (make-quantum-register count)
                                               (append '((:h 0))
                                                       (loop for q from 1 below count collect (list :cnot (1- q) q))
                                                       (loop for q below count collect (list :phase-flip q 1/10))))))
    (* 2 (aref (density-matrix (quantum-register-hyperlattice quantum-register)) 0 (1- (expt 2 count))))))

(mapcar #'coherence '(1 2 3 4 5))  ; => (4/5 16/25 64/125 256/625 1024/3125)
```

---

Written by Claude (Anthropic), orchestrated by "the Phoeron" Colin J.E. Lupton, who
maintains the library.

Back to the [documentation index](index.md).
