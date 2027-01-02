# States from samples

Package: `blackfire/samples`, in the system `open-blackfire`.

A sample is what one measurement of all qubits found. This page is about the way back: from samples, of
a quantum register or of a back end, to a quantum state on such a quantum register. There are two ways,
and each comes with a bound on how far off it can be:

- **[Estimate the state](#estimate-a-state)** when nothing is known about it. It takes samples along all
  3ⁿ settings of the axes x, y and z, so it is for about 6 qubits at most.
- **[Confirm the state](#confirm-a-state)** when a quantum register has the one that the samples should
  come from. For a GHZ or a cluster state two settings are enough, for any number of qubits. With T
  gates or turns it takes the quantum circuit too, and that has to be a shallow one.

To ask how *near* the samples come to a pure state, or what a gate does, see [Tomography of states and
processes](tomography.md), which also says [which function to use when](tomography.md#which-function-to-use).

**How the qubits are entangled makes both cheaper.** Qubits that are entangled in small
[groups](#groups-of-qubits) are estimated group by group, on many more than 6 qubits. When nobody knows the
groups, samples can [suggest them](#find-the-layout-from-samples), and other samples can prove them.

Samples along some of the settings leave a *set* of states, and
[`agrees-p`](#agrees-p-state-samples-chance) says whether a state is in it.

- [Quick start](#quick-start)
- [Contexts](#contexts)
- [What samples leave open](#what-samples-leave-open)
- [Estimate a state](#estimate-a-state)
- [Confirm a state](#confirm-a-state)
- [Groups of qubits](#groups-of-qubits)
- [Find the layout from samples](#find-the-layout-from-samples)
- [Samples of the photonic back end](#samples-of-the-photonic-back-end)
- [Why the bounds hold](#why-the-bounds-hold)
- [Experiments](#experiments)
- [Sources](#sources)

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-samples
  (:use #:cl #:blackfire/quantum-register #:blackfire/samples #:hyperlattices))

(in-package #:my-samples)
```

Take 1,000 samples of a Bell state along each of the nine settings of two qubits:

```lisp
(defun samples-of (qubits quantum-circuit settings number)
  "NUMBER samples along each of the list SETTINGS of the state of QUBITS qubits after QUANTUM-CIRCUIT."
  (make-state-samples
   (loop for axes in settings
         for seed from 1
         for quantum-register = (make-quantum-register qubits :seed seed)
         do (run-quantum-circuit quantum-register quantum-circuit)
            (run-quantum-circuit quantum-register (axes-quantum-circuit axes))
         collect (make-sample-context axes
                                      (sample-qubits quantum-register (loop for q below qubits collect q) number)))))

(defparameter *bell* '((:h 0) (:cnot 0 1)))

(defparameter *samples* (samples-of 2 *bell* (all-axes 2) 1000))
```

and make a quantum register from them. It has an exact state, and goes on like any other:

```lisp
(defparameter *quantum-register* (sampled-quantum-register *samples* :seed 7))

(quantum-register-sampling-bound *quantum-register*)  ; => 17571/100000, 1/1000

(run-quantum-circuit *quantum-register* '((:cnot 0 1) (:h 0)))
(float (probability (quantum-register-hyperlattice *quantum-register*)
                    (projection-onto (make-projection-hyperlattice '(2 2)) '((1 0 0 0)))))  ; => 0.9999123
```

No probability is more than 0.176 off, before and after any quantum circuit, but for a chance of 1/1000
that the samples were that unlucky. The true error of this one is far smaller, since the Bell state
itself gives 1.

## Contexts

A *context* is what was measured and what came out: an axis for each qubit, and counts.

### `sample-context`

The class of contexts.

### `make-sample-context` *axes counts* `&key` *lost*

A context of the list *axes*, `:x`, `:y` or `:z` for each qubit or a list of three numbers for
[any other axis](tomography.md#other-axes-and-other-prepared-states), and *counts*, a list of conses of a bit
vector and a number. This is what [`sample-qubits`](noise.md#sample-qubits-quantum-register-qubits-number),
[`sample-runs`](noise.md#sample-runs-quantum-register-quantum-circuit-qubits-number) and `sample-group-frequencies` of
the photonic back end return, when all qubits are measured in increasing order. Equal bits are put
together.

*lost* is how many more runs were started and found nothing. Without it nobody is told that runs got lost,
and nothing here needs it but a [readout model](tomography.md#errors-of-reading) of detectors that lose
runs. The state is that of the runs that were found. For what a *step* does to prepared states the lost runs count:
[`make-process-context`](tomography.md#make-process-context-before-after-counts-key-lost) makes contexts for that.

```lisp
(defparameter *context*
  (make-sample-context '(:x :y) '((#*00 . 65) (#*01 . 71) (#*10 . 57) (#*11 . 55))))

*context*  ; => #<SAMPLE-CONTEXT of 248 along x y>
```

It signals an [`operation-error`](quantum-register.md#operation-error) when axes and counts don't fit, or when
there is no sample.

### `context-axes` *context*

### `context-counts` *context*

### `context-size` *context*

### `context-lost` *context*

The axes, the counts in increasing order of the bits, the number of samples of a context, and how many of its
runs were lost: a number, or NIL when it wasn't said, and for a context of a step a list of the bits that were prepared, each with its number.

```lisp
(context-axes *context*)    ; => (:X :Y)
(context-counts *context*)  ; => ((#*00 . 65) (#*01 . 71) (#*10 . 57) (#*11 . 55))
(context-size *context*)    ; => 248
(context-lost *context*)    ; => NIL
(context-lost (make-sample-context '(:z) '((#*0 . 90)) :lost 10))  ; => 10
```

### `axes-quantum-circuit` *axes*

The gates to put before a measurement along z, so that it finds what one along *axes* does. Every one is
exact, for other axes than x, y and z too. The photonic back end takes them as well.

```lisp
(axes-quantum-circuit '(:x :y :z))  ; => ((:H 0) (:SDG 1) (:H 1))
```

### `all-axes` *qubits* `&optional` *axes*

The list of all 3ⁿ settings of *qubits* qubits, or of all that take each qubit along one of the list *axes*.

```lisp
(all-axes 1)           ; => ((:X) (:Y) (:Z))
(length (all-axes 6))  ; => 729
(all-axes 2 '(:x (3/5 0 4/5)))  ; => ((:X :X) (:X (3/5 0 4/5)) ((3/5 0 4/5) :X) ((3/5 0 4/5) (3/5 0 4/5)))
```

## What samples leave open

The contexts of one state determine a set of states, those that agree with all of them. Each context
more can only make it smaller. Counts along one axis say nothing about phases: along z alone they give
2ⁿ − 1 of the 4ⁿ − 1 numbers of a state. It takes all 3ⁿ settings to fix every state, and each of them
is needed: for the product P of the Pauli matrices of one setting, the states (1 + P)/2ⁿ and 1/2ⁿ differ
in that setting alone.

### `state-samples`

The class of the contexts of one state.

### `make-state-samples` *contexts*

The samples in a list of contexts. Those along the same axes are added up.

### `add-context` *samples context*

New samples with one more context. The old ones stay as they are.

```lisp
*samples*  ; => #<STATE-SAMPLES of 2 qubits, 9000 along 9 settings>
(add-context *samples* *context*)  ; => #<STATE-SAMPLES of 2 qubits, 9248 along 9 settings>
```

### `unseen-axes` *samples* `&key` *limit*

The settings that have no context, at most *limit* of them, 1000 without it, and how many there are. A
qubit that has other axes than x, y and z needs those that it has, in all combinations, and as many of x, y
and z as it takes to have three in no plane.

```lisp
(defparameter *along-z* (samples-of 2 *bell* '((:z :z)) 1000))

(unseen-axes *along-z* :limit 3)  ; => ((:X :X) (:X :Y) (:X :Z)), 8
```

### `agrees-p` *state samples chance*

True when *state*, a quantum register or a hyperlattice with a state, is among those that *samples*
leave open. The state that the samples come from is, but for the *chance*, a rational between 0
and 1. So a state that does not agree is refuted, and one that does is not proved.

Along z alone a Bell state, the one with the other sign and their mixture are the same. All settings
tell them apart:

```lisp
(loop for more in '(() ((:z 0)) ((:phase-flip 0 1/2)))
      for quantum-register = (run-quantum-circuit (make-quantum-register 2) (append *bell* more))
      collect (list (agrees-p quantum-register *along-z* 1/1000)
                    (agrees-p quantum-register *samples* 1/1000)))
;; => ((T T) (T NIL) (T NIL))
```

The second value is the sum of the squared differences between the means of products of Pauli matrices
that the samples show and those in the state, and the third the most that the sum may be. The state can
have √2 in it. The test looks at all entries of the density matrix, so it takes 12 qubits at most.

## Estimate a state

### `sampled-quantum-register` *samples* `&key` *chance seed groups apart estimate readout*

A new quantum register in the state that *samples* are nearest to. Its bound,
[`quantum-register-sampling-bound`](quantum-register.md#quantum-register-sampling-bound-quantum-register), is wrong with the *chance* at
most, 1/1000 without it. The *seed* is that of
[`make-quantum-register`](quantum-register.md#make-quantum-register-qubits-key-seed-order-encoding). With *groups*, it estimates
[groups of qubits](#groups-of-qubits) one by one. With *estimate* `:nearest` it keeps all parts of the state, and not
only those that make the bound smaller, and with `:likelihood` it takes the state that makes the samples
likeliest: [when to take which](tomography.md#estimates-of-a-state).
*readout* is a [readout model](tomography.md#errors-of-reading), by which errors of reading are taken back. With
groups each group of the model has to be in one of them.

The matrix with exactly the means that were seen is seldom a state, because it has negative eigenvalues.
The quantum register gets the state nearest to it in the squares of the entries, or that without its
smallest parts, when the bound is smaller without them. The eigenvectors are found in whole numbers, so
every Lisp gives the same state from the same counts.

With 1,000 samples along each setting, by `samples-of` above, for GHZ states:

| Qubits | Settings | Samples | Bound | Time |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 3 | 3,000 | 0.134 | under 0.01 s |
| 2 | 9 | 9,000 | 0.176 | under 0.01 s |
| 3 | 27 | 27,000 | 0.184 | under 0.01 s |
| 4 | 81 | 81,000 | 0.204 | 0.02 s |
| 5 | 243 | 243,000 | 0.209 | 0.2 s |
| 6 | 729 | 729,000 | 0.211 | 2.7 s |

The times are those of `sampled-quantum-register` on SBCL 2.6.11 on Linux. The first row is the state + along x.
With each qubit depolarized with the chance 1/20 the bounds for 2 to 5 qubits are 0.24, 0.30, 0.36 and
0.39, since such a state has many parts.

**Half the bound takes four times the samples.** For a nearly pure state each more qubit takes three to
four times the samples, and for one of any kind ten times. For ten qubits that would be millions of
millions. This is no limit of the library: measuring single qubits along x, y and z, at least 9.1 times
as many are needed for each more qubit, whatever is done with the counts ([Acharya and
others](#sources)).

**The bounds are cautious,** as the [quick start](#quick-start) shows. The tests compare them with the
true distance, for drawn quantum circuits with noise and drawn numbers of samples.

**A hyperlattice is no smaller here.** An estimate has long numbers in it, so on 5 qubits it takes more
room than the density matrix in floats does. What it offers is a state that is exactly one, and a
quantum register that goes on with it.

### `undetermined-state`

The error of `sampled-quantum-register` when a setting is missing. It is an `operation-error`:
`operation-error-operation` returns the samples, to be used with `unseen-axes` and `agrees-p`.

```lisp
(sampled-quantum-register *along-z*)
;; signals UNDETERMINED-STATE: The quantum register refused #<STATE-SAMPLES of 2 qubits, 1000 along 1 setting>: 8 of the 9 settings are missing, (:X :X) (:X :Y) (:X :Z) and others, so more than one state is possible
```

## Confirm a state

### `confirm-quantum-register` *quantum-register contexts* `&key` *chance quantum-circuit*

A bound on the trace distance between the state of *quantum-register* and the one that *contexts*, a list of
contexts or a `state-samples`, come from. It is wrong with the *chance* at most, 1/1000 without it. The
second value is a bound on the chance that the state of the quantum register isn't found. The quantum
register stays as it is.

A GHZ state of 64 qubits, from 10,000 samples along x and as many along z, with and without noise:

```lisp
(defun ghz (qubits)
  "The quantum circuit of the GHZ state of QUBITS qubits."
  (cons '(:h 0) (loop for q below (1- qubits) collect (list :cnot q (1+ q)))))

(defun along (qubits &rest axes)
  "The settings with each of AXES on all of QUBITS qubits."
  (loop for axis in axes collect (make-list qubits :initial-element axis)))

(defparameter *ghz* (run-quantum-circuit (make-quantum-register 64) (ghz 64)))

(confirm-quantum-register *ghz* (samples-of 64 (ghz 64) (along 64 :x :z) 10000))  ; => 4873/125000, 19/12500

(defun noisy-samples (qubits quantum-circuit noise settings number)
  "Samples of runs in which each qubit is depolarized with the chance NOISE after QUANTUM-CIRCUIT."
  (loop for axes in settings
        for seed from 1
        collect (make-sample-context
                 axes
                 (sample-runs (make-quantum-register qubits :seed seed)
                              (append quantum-circuit
                                      (loop for q below qubits collect (list :depolarize q noise))
                                      (axes-quantum-circuit axes))
                              (loop for q below qubits collect q)
                              number))))

(values (round (* 100 (confirm-quantum-register *ghz* (noisy-samples 64 (ghz 64) 1/1000
                                                                     (along 64 :x :z) 10000)))))  ; => 30
```

So the state is at most 0.04 off without noise, and about 0.3 with it. The first number is the same for
2 qubits and for 64.

**How it works.** In the state of the quantum register some parities of the bits are certain, such
as an even number of ones along x in a GHZ state. A sample with a wrong one is a *failure*. The
parities are guessed from samples of the quantum register, and each is then proved on its state.
When as many of them as there are qubits are independent, no other state has them all.

For a Bell state, Z is the event that the bits along z are equal, and X that those along x are. The
state B is their meet, the greatest event below both. The numbers are the probabilities in a Bell state,
one qubit of which was depolarized with the chance 1/10:

![Hasse diagram of the events Z and X above their meet B, the Bell state, and below the certain event, each with its probability after noise of 1/10: 9/10 for B, 14/15 for Z and for X](assets/images/hasse/confirmed-bell.svg)

X and Z commute, and so the probability of B is at least the sum of theirs, less 1.

**Where it stops.** When the settings don't show enough, it returns NIL and the reason. That is so for
every mixed state, and without its quantum circuit for most states with T gates or turns, whatever the
settings:

```lisp
(confirm-quantum-register (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0)))
                          (samples-of 1 '((:h 0) (:t 0)) (all-axes 1) 1000))
;; => NIL, "The settings show 0 of the 1 certain products of Pauli matrices that it takes."
```

**A confirmation needs fewer samples than an estimate.** Along x and z alone, the Bell state above is
confirmed to 0.13 with 2,000 of the 9,000 samples that give the estimate a bound of 0.176:

```lisp
(confirm-quantum-register (run-quantum-circuit (make-quantum-register 2) *bell*)
                          (samples-of 2 *bell* (along 2 :x :z) 1000))  ; => 61531/500000, 3029/200000
```

**With a quantum circuit** of gates that takes a new quantum register to the state,
`confirm-quantum-register` can go by what the quantum circuit does to each qubit, and then T gates
and turns by any angle are no harder than others. It takes samples along the settings of
`confirming-axes`.

### `confirming-axes` *quantum-circuit qubits*

Settings for `confirm-quantum-register` with this quantum circuit on so many qubits: a list of lists
of axes.

```lisp
(defun shallow (qubits)
  "A turn, a T gate and H on each of QUBITS qubits, and CZ along a line."
  (append (loop for q below qubits
                append (list (list :ry q '(:half-tangent 1/3)) (list :t q) (list :h q)))
          (loop for q below (1- qubits) collect (list :cz q (1+ q)))))

(confirming-axes (shallow 3) 3)                ; => ((:Z :X :Z) (:Z :Y :Z) (:X :Z :X) (:Y :Z :Y))
(length (confirming-axes (shallow 100) 100))   ; => 4

(defparameter *shallow* (run-quantum-circuit (make-quantum-register 16) (shallow 16)))
(defparameter *few* (samples-of 16 (shallow 16) (confirming-axes (shallow 16) 16) 10000))

(confirm-quantum-register *shallow* *few*)
;; => NIL, "The settings show 0 of the 16 certain products of Pauli matrices that it takes."
(confirm-quantum-register *shallow* *few* :quantum-circuit (shallow 16))  ; => 49313/250000, 38909/1000000
```

So 16 qubits after T gates and turns are at most 0.2 off, from 40,000 samples. With the samples of any
other state the bound is still right. With 1/1000 of noise on each qubit it is 0.26:

```lisp
(confirm-quantum-register *shallow*
                          (noisy-samples 16 (shallow 16) 1/1000 (confirming-axes (shallow 16) 16) 10000)
                          :quantum-circuit (shallow 16))  ; => 12947/50000, 1341/20000
```

It signals an [`operation-error`](quantum-register.md#operation-error) when the quantum circuit
makes another state than that of the quantum register, or has noise or measurements in it.

**It takes more samples than parities do.** Nothing is certain about a single sample here, so the bound
comes from means, and for a given bound the samples grow with the number of qubits. When both ways work,
leave out the quantum circuit.

**It is for shallow quantum circuits.** Each layer of gates can make the matrices larger. After two
layers of T gates and CZ on a line of 8 qubits it takes 13 settings in place of 2. `confirming-axes`
refuses a quantum circuit that needs more than 20,000 products of Pauli matrices.

## Groups of qubits

Many quantum circuits entangle qubits in small groups. A state on two groups that are independent is a
product, and each factor can be found from the samples of its own qubits. Nine settings are then
enough for any number of pairs, since all pairs are measured at the same time.

### `quantum-circuit-groups` *quantum-circuit qubits*

The groups that no operation of *quantum-circuit* joins, on so many qubits.

```lisp
(defun turned-pairs (qubits)
  "A state with T for each two of QUBITS qubits, an even number."
  (loop for q below qubits by 2
        append (list (list :ry q '(:half-tangent 1/2)) (list :cnot q (1+ q)) (list :t (1+ q)))))

(defparameter *pairs* (quantum-circuit-groups (turned-pairs 12) 12))

*pairs*  ; => ((0 1) (2 3) (4 5) (6 7) (8 9) (10 11))
```

The groups of a quantum circuit are what it says. A device can do more than that, such as disturb
the neighbors of the qubits that a gate is on.

### `sampled-quantum-register` *samples* `:groups` *groups* `:apart` *apart*

A quantum register in the product of the states of *groups*, a list of lists in which each qubit is
once. Each group needs all settings of its own qubits. The qubits of the quantum register are in the
[order](quantum-register.md#make-quantum-register-qubits-key-seed-order-encoding) of the groups.

```lisp
(defparameter *nine*
  (samples-of 12 (turned-pairs 12)
              (loop for axes in (all-axes 2) collect (loop repeat 6 append axes))
              10000))

(quantum-register-sampling-bound (sampled-quantum-register *nine* :groups *pairs* :apart t))  ; => 179771/500000, 1/1000
(quantum-register-sampling-bound (sampled-quantum-register *nine* :groups *pairs*))           ; => 599619/1000000, 1/1000
```

- **With** `:apart t` you say that the groups are independent, and the bound rests on that. It is the sum
  of the bounds of the groups.
- **Without it nothing is assumed.** The bound is the root of that sum. It is good when each group is
  nearly in a pure state, because nothing else can be entangled with it then. When the groups cut an
  entangled pair, the bound is 1:

```lisp
(quantum-register-sampling-bound
 (sampled-quantum-register (samples-of 2 *bell* (all-axes 2) 10000) :groups '((0) (1))))  ; => 1, 1/1000
```

A GHZ state has no groups, and so no estimate of this kind, on more than about 6 qubits. The product is
kept to 1,024 vectors, so of many mixed groups only the largest parts are kept, and the bound says what
that costs. For 12 mixed qubits it is 1, even when they are independent.

### `part-samples` *samples qubits*

The samples of the qubits in the list *qubits*, in that order, with all others left out.

```lisp
(part-samples *nine* '(3 2))  ; => #<STATE-SAMPLES of 2 qubits, 90000 along 9 settings>
```

## Find the layout from samples

When the quantum circuit is unknown, samples show which qubits depend on each other. **What the two functions
here return is a guess.** They can miss a link that is weak, or one that settings don't show. Four qubits
can also depend on each other when no three of them do, and then they look independent. No bound of this
page rests on a guess: a wrong one makes the bound of `sampled-quantum-register` large, as long as `:apart` is
left out.

### `sampled-groups` *samples* `&key` *chance*

The groups of qubits that seem to be independent. Two qubits are joined when the means of products of two
or three bits differ more from what smaller products explain than chance would, with about the *chance*,
1/1000 without it, that any are joined that are independent.

Take a hidden line of four qubits, 0, 3, 1 and 5, and a pair, 2 and 4, and few samples along each of many
mixed settings:

```lisp
(defparameter *hidden*
  '((:h 0) (:h 3) (:h 1) (:h 5) (:cz 0 3) (:cz 3 1) (:cz 1 5)
    (:h 2) (:cnot 2 4) (:t 4)))

(defun mixed-axes (qubits number)
  "NUMBER settings of QUBITS qubits that look drawn, the same ones each time."
  (loop with x = 1
        repeat number
        collect (loop repeat qubits
                      do (setf x (mod (* 48271 x) 2147483647))
                      collect (nth (mod (floor x 1000) 3) '(:x :y :z)))))

(defparameter *guess* (samples-of 6 *hidden* (mixed-axes 6 300) 50))

(sampled-groups *guess*)  ; => ((0 1 3 5) (2 4))
```

**Prove them with other samples.** Those that suggested the groups were not drawn for these groups, and
the bound wouldn't hold for them. 81 settings show all of both groups, where all six qubits would take 729:

```lisp
(defparameter *others*
  (samples-of 6 *hidden* (loop for (a b c d) in (all-axes 4) collect (list a b a c b d)) 1000))

(quantum-register-sampling-bound
 (sampled-quantum-register *others* :groups '((0 1 3 5) (2 4))))  ; => 518467/1000000, 1/1000
```

This holds whatever made the samples.

### `sampled-order` *samples*

An order of the qubits, in which those that depend on each other are near. It is for the `:order` of
[`make-quantum-register`](quantum-register.md#make-quantum-register-qubits-key-seed-order-encoding), where a good order makes the
hyperlattice smaller. When the quantum circuit is known,
[`suggest-order`](quantum-register.md#suggest-order-quantum-circuit-qubits) is the better source.

```lisp
(sampled-order *guess*)  ; => (0 3 1 5 4 2)

(loop for order in (list '(0 1 2 3 4 5) (sampled-order *guess*))
      collect (schmidt-ranks (quantum-register-hyperlattice
                              (run-quantum-circuit (make-quantum-register 6 :order order) *hidden*))))
;; => ((2 4 8 4 2) (2 2 2 1 2))
```

It is an *embedding*: the dependences are the weights of a graph, and the qubits get places on a line, by
the second eigenvector of the Laplacian of the graph, so that heavy links are short. Then single qubits
are moved as long as that makes the links shorter. Pairs alone don't do, since in a cluster state nearly
all pairs look independent. So any three qubits should be measured along all 27 choices of their axes. A
few hundred mixed settings have nearly all of these.

## Samples of the photonic back end

The photonic back end runs one CZ or CNOT, and is right in one run of nine then. Its samples are
contexts as they are, so what it makes can go on where it can't. Neither package loads the other.

```lisp
(ql:quickload "open-blackfire/back-ends/photonic")
```

```lisp
(defparameter *source* (blackfire/back-ends/photonic:make-photonic-sample-source 2))

(defun photonic-context (quantum-circuit axes runs)
  "What RUNS runs of QUANTUM-CIRCUIT on the photonic back end find along AXES."
  (make-sample-context
   axes
   (blackfire/back-ends/photonic:sample-group-frequencies
    (blackfire/back-ends/photonic:take-sample-group *source* (append quantum-circuit (axes-quantum-circuit axes)) runs))))

(defparameter *pair*
  (sampled-quantum-register (make-state-samples (loop for axes in (all-axes 2)
                                                      collect (photonic-context *bell* axes 9000)))))

(< 1/10 (quantum-register-sampling-bound *pair*) 3/10)  ; => T
(run-quantum-circuit *pair* '((:t 0) (:cz 0 1) (:cnot 1 0)))
```

## Why the bounds hold

Let *n* be the number of qubits, *d* = 2ⁿ, R the true density matrix and S the one that was chosen, with
*r* parts. L is the matrix with the means that were seen, each setting with the same weight, and |M| the
root of the sum of the squared entries of M. The estimate has two bounds, each with half of the chance
δ, and the smaller one counts.

**The first is good for any state.**

1. For a product P of Pauli matrices that *k* settings show, with *Nᵢ* samples each, let *s*(P) = (Σ
   1/*Nᵢ*)/*k*², and *s* the sum of these over all P but 1. Then |L − R| ≤ E = √(*s*/*d*) · (1 + √(2
   ln(1/δ))), but with the chance δ. *Why:* the mean of |L − R|² is at most *s*/*d*. Another result of
   one sample moves |L − R| by *c* at most, where the *c*² of all samples add up to 4*s*/*d*, and
   McDiarmid's inequality gives the rest. ∎ The set of `agrees-p` uses the same step, for the products
   that are seen.
2. |S − R|² ≤ E² − |L − S|² + 2η, where η is the largest eigenvalue of L − S, less tr((L − S) S). *Why:*
   write L − R as (L − S) − (R − S) and expand. No state gives L − S a mean above its largest
   eigenvalue. ∎
3. The trace distance is at most √(*r*(*d* − *r*)/*d*) · |S − R|, or √*d*/2 times it when *r* is above
   *d*/2. *Why:* S − R has the trace 0 and at most *r* positive eigenvalues. Its positive part adds up
   to the distance, and so does its negative part. The rest is Cauchy's inequality. ∎

**The second is better for states of few parts.**

4. The largest eigenvalue of L − R is at most τ = √(8 ln(*d*/δ)/(3*N*)), but with the chance δ, when
   that is at most 1 and *N* is the least number of samples along a setting. This is from Guţă, Kahn,
   Kueng and Tropp.
5. The distance is at most *r* times (τ + the largest eigenvalue of S − L). *Why:* it is the sum of at
   most *r* positive eigenvalues of S − R = (S − L) + (L − R). ∎

None of this needs S to be the nearest state, or the eigenvectors to be right. The eigenvalues in 2 and
5 are bounded for the vectors that were found, however far off those are. Every root, logarithm and
binomial tail is a rational that is rounded up.

**The confirmation.** The events "no failure along this setting" commute, and their meet is the state
|*t*⟩ of the quantum register. So the state is missed with a chance *m* that is at most the sum of the chances
of a failure, each bounded by the exact binomial tail. For a pure state |*t*⟩ the trace distance from R
is at most √(1 − ⟨*t*|R|*t*⟩) = √*m*. ∎

**The confirmation by a quantum circuit.** Let U be the quantum circuit, and A(*q*) = U Z(*q*) U*
for each qubit *q*.

6. The state is missed with a chance *m* that is at most the sum of (1 − ⟨A(*q*)⟩)/2 over all qubits.
   *Why:* the A(*q*) commute, since the Z(*q*) do, and U|0…0⟩ is the only state in which all are 1. The
   chance that a certain one isn't 1 is (1 − ⟨A(*q*)⟩)/2. ∎ This is from Hangleiter and others.
7. The sum of the A(*q*) is a sum of products of Pauli matrices, and each product is taken from all
   settings that show it. That gives each sample a value *x*, and an estimate that is the sum over the
   settings of the mean of *x*. Let *V* be the sum of the variances of these means, each found from the
   *N* samples of its setting, and *B* the most that one sample can move the estimate by. With λ = ln(2/δ)
   the true sum is less than the estimate by at most √(2λ*V*) + λ*B*(1/3 + 2√(*N*/(*N* − 1))), for the
   smallest *N*, but with the chance δ. *Why:* Bennett's inequality gives √(2λ*W*) + λ*B*/3 for the true
   variance *W*, with the chance δ/2. *V*/*B*² is a sum over the settings of self-bounding functions, each
   times 1 at most, and so it is one, and theorem 7 of Maurer and Pontil gives √*W* ≤ √*V* + *B*√(2λ*N*/(*N*
   − 1)), with the other δ/2. ∎ Their theorem 4 is the case of one setting.

**Groups.** Let *Tᵢ* be the bound for the state *Sᵢ* of group *i*, each with its share of the chance.

8. When the groups are independent, the product is at most Σ *Tᵢ* off. *Why:* replace one factor after
   another. ∎
9. When every *Sᵢ* is pure, the product is at most √(Σ *Tᵢ*) off, whatever the groups have to do with each
   other. *Why:* group *i* is found outside *Sᵢ* with the chance *Tᵢ* at most. These events commute, and
   their meet is the product, as in the confirmation. ∎ So without `:apart` every *Sᵢ* is chosen pure.

**Afterwards.** Gates, noise and measurements never make a trace distance larger, so the bound stays as
it is while a quantum circuit runs. After a result that had the probability *p*, the state that belongs
to it can be off by twice the bound over *p*.

**Noise from samples.** Samples of a state that noise left can also show the noise itself. [Measured noise](measured-noise.md#noise-from-samples) has that, with a bound of the same kind, and [Tomography](tomography.md#processes-from-samples) has the whole of what a gate does.

## Experiments

- Take fewer samples along one setting than along the others. The second bound goes by the smallest
  number, and the first by all.
- Give `agrees-p` the samples along x and z of a Bell state, and drawn states of two qubits. How near do
  those that agree get to it? The two settings fix it only because it lies at the edge of the set of all
  states.
- Estimate the state of 3|00⟩ + |11⟩, which `confirm-quantum-register` refuses, and see how many samples a bound
  of 1/10 takes.
- Give `sampled-groups` the samples of the GHZ state on 4 qubits, and then those of the even mixture of all
  bits with an even number of ones, which `(:h q)` and `(:phase-flip q 1/2)` on three qubits and three
  CNOT to the fourth make. Which one looks like four single qubits, and why?
- Let the noise be the same on all runs, such as a small turn `(:rz 0 (:half-tangent 1/20))`, and
  confirm the state without it. The bound still holds, since the samples need not come from a noise that
  is known.

## Sources

These were read as arXiv texts, and not compared with a published version.

- N. Yu, [arXiv 2009.04610](https://arxiv.org/abs/2009.04610): step 1, and that about 10ⁿ samples are
  enough.
- J. Acharya, A. Dharmavarapu, Y. Liu and N. Yu, [arXiv 2502.18170](https://arxiv.org/abs/2502.18170):
  that 9.118ⁿ are needed, when single qubits are measured along x, y and z.
- M. Guţă, J. Kahn, R. Kueng and J. A. Tropp, [arXiv 1809.11162](https://arxiv.org/abs/1809.11162): the
  nearest state, and step 4.
- G. Tóth and O. Gühne, *Phys. Rev. Lett.* 94 (2005) 060501, [arXiv
  quant-ph/0405165](https://arxiv.org/abs/quant-ph/0405165): two settings for GHZ and cluster states.
- S. Pallister, N. Linden and A. Montanaro, *Phys. Rev. Lett.* 120 (2018) 170502, [arXiv
  1709.03353](https://arxiv.org/abs/1709.03353): confirming a known state by measurements of single
  qubits.
- J. Haah and others, *IEEE Trans. Inf. Theory* 63 (2017) 5628, [arXiv
  1508.01797](https://arxiv.org/abs/1508.01797), equation 1: the distance from a pure state.
- D. Hangleiter, M. Kliesch, M. Schwarz and J. Eisert, *Quantum Sci. Technol.* 2 (2017) 015004, [arXiv
  1602.00703](https://arxiv.org/abs/1602.00703), version 4, which corrects two equations: step 6, for the
  output of a quantum circuit.
- A. Maurer and M. Pontil, [arXiv 0907.3740](https://arxiv.org/abs/0907.3740): step 7, theorems 3, 7 and
  10.
- J. Cotler and F. Wilczek, *Phys. Rev. Lett.* 124 (2020) 100401, [arXiv
  1908.02754](https://arxiv.org/abs/1908.02754): the states of all small groups of qubits from few
  settings. Only the abstract was read.
- C. McDiarmid, "On the method of bounded differences" (1989), as Yu cites it. Not read.
