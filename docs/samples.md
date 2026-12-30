# States from samples

Package: `blackfire/samples`, in the system `open-blackfire`.

A sample is what one measurement of all qubits found. This page is about the way back: from samples, of
a register or of a back end, to a quantum state on a register. There are two ways, and each comes with a
bound on how far off it can be:

- **[Estimate the state](#estimate-a-state)** when nothing is known about it. It takes samples along all
  3ⁿ settings of the axes x, y and z, so it is for about 6 qubits at most.
- **[Confirm the state](#confirm-a-state)** when a register has the one that the samples should come
  from. For a GHZ or a cluster state two settings are enough, for any number of qubits. Most states with
  T gates or turns have no such confirmation.

Samples along some of the settings leave a *set* of states, and
[`agrees-p`](#agrees-p-state-samples-chance) says whether a state is in it.

- [Quick start](#quick-start)
- [Contexts](#contexts)
- [What samples leave open](#what-samples-leave-open)
- [Estimate a state](#estimate-a-state)
- [Confirm a state](#confirm-a-state)
- [Samples of the photonic back end](#samples-of-the-photonic-back-end)
- [Why the bounds hold](#why-the-bounds-hold)
- [Experiments](#experiments)
- [Sources](#sources)

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-samples
  (:use #:cl #:blackfire/register #:blackfire/samples #:hyperlattices))

(in-package #:my-samples)
```

Take 1,000 samples of a Bell state along each of the nine settings of two qubits:

```lisp
(defun samples-of (qubits circuit settings number)
  "NUMBER samples along each of the list SETTINGS of the state of QUBITS qubits after CIRCUIT."
  (make-state-samples
   (loop for axes in settings
         for seed from 1
         for register = (make-register qubits :seed seed)
         do (run-circuit register circuit)
            (run-circuit register (axes-circuit axes))
         collect (make-sample-context axes
                                      (sample-qubits register (loop for q below qubits collect q) number)))))

(defparameter *bell* '((:h 0) (:cnot 0 1)))

(defparameter *samples* (samples-of 2 *bell* (all-axes 2) 1000))
```

and make a register from them. It has an exact state, and goes on like any other:

```lisp
(defparameter *register* (sampled-register *samples* :seed 7))

(register-sampling-bound *register*)  ; => 17571/100000, 1/1000

(run-circuit *register* '((:cnot 0 1) (:h 0)))
(float (probability (register-hyperlattice *register*)
                    (projection-onto (make-projection-hyperlattice '(2 2)) '((1 0 0 0)))))  ; => 0.9999123
```

No probability is more than 0.176 off, before and after any circuit, but for a chance of 1/1000 that the
samples were that unlucky. The true error of this one is far smaller, since the Bell state itself gives
1.

## Contexts

A *context* is what was measured and what came out: an axis for each qubit, and counts.

### `sample-context`

The class of contexts.

### `make-sample-context` *axes counts*

A context of the list *axes*, `:x`, `:y` or `:z` for each qubit, and *counts*, a list of conses of a bit
vector and a number. This is what [`sample-qubits`](noise.md#sample-qubits-register-qubits-number),
[`sample-runs`](noise.md#sample-runs-register-circuit-qubits-number) and `sample-group-frequencies` of
the photonic back end return, when all qubits are measured in increasing order. Equal bits are put
together.

```lisp
(defparameter *context*
  (make-sample-context '(:x :y) '((#*00 . 65) (#*01 . 71) (#*10 . 57) (#*11 . 55))))

*context*  ; => #<SAMPLE-CONTEXT of 248 along x y>
```

It signals an [`operation-error`](register.md#operation-error) when axes and counts don't fit, or when
there is no sample.

### `context-axes` *context*

### `context-counts` *context*

### `context-size` *context*

The axes, the counts in increasing order of the bits, and the number of samples of a context.

```lisp
(context-axes *context*)    ; => (:X :Y)
(context-counts *context*)  ; => ((#*00 . 65) (#*01 . 71) (#*10 . 57) (#*11 . 55))
(context-size *context*)    ; => 248
```

### `axes-circuit` *axes*

The gates to put before a measurement along z, so that it finds what one along *axes* does. The photonic
back end takes them too.

```lisp
(axes-circuit '(:x :y :z))  ; => ((:H 0) (:SDG 1) (:H 1))
```

### `all-axes` *qubits*

The list of all 3ⁿ settings of *qubits* qubits.

```lisp
(all-axes 1)           ; => ((:X) (:Y) (:Z))
(length (all-axes 6))  ; => 729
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

The settings that have no context, at most *limit* of them, 1000 without it, and how many there are.

```lisp
(defparameter *along-z* (samples-of 2 *bell* '((:z :z)) 1000))

(unseen-axes *along-z* :limit 3)  ; => ((:X :X) (:X :Y) (:X :Z)), 8
```

### `agrees-p` *state samples chance*

True when *state*, a register or a hyperlattice with a state, is among those that *samples* leave open.
The state that the samples come from is, but for the *chance*, a rational between 0 and 1. So a state
that does not agree is refuted, and one that does is not proved.

Along z alone a Bell state, the one with the other sign and their mixture are the same. All settings
tell them apart:

```lisp
(loop for more in '(() ((:z 0)) ((:phase-flip 0 1/2)))
      for register = (run-circuit (make-register 2) (append *bell* more))
      collect (list (agrees-p register *along-z* 1/1000)
                    (agrees-p register *samples* 1/1000)))
;; => ((T T) (T NIL) (T NIL))
```

The second value is the sum of the squared differences between the means of products of Pauli matrices
that the samples show and those in the state, and the third the most that the sum may be. The state can
have √2 in it. The test looks at all entries of the density matrix, so it is for few qubits.

## Estimate a state

### `sampled-register` *samples* `&key` *chance seed*

A new register in the state that *samples* are nearest to. Its bound,
[`register-sampling-bound`](register.md#register-sampling-bound-register), is wrong with the *chance* at
most, 1/1000 without it. The *seed* is that of
[`make-register`](register.md#make-register-qubits-key-seed-order-encoding).

The matrix with exactly the means that were seen is seldom a state, because it has negative eigenvalues.
The register gets the state nearest to it in the squares of the entries, or that without its smallest
parts, when the bound is smaller without them. The eigenvectors are found in whole numbers, so every
Lisp gives the same state from the same counts.

With 1,000 samples along each setting, by `samples-of` above, for GHZ states:

| Qubits | Settings | Samples | Bound | Time |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 3 | 3,000 | 0.134 | under 0.01 s |
| 2 | 9 | 9,000 | 0.176 | under 0.01 s |
| 3 | 27 | 27,000 | 0.184 | under 0.01 s |
| 4 | 81 | 81,000 | 0.204 | 0.02 s |
| 5 | 243 | 243,000 | 0.209 | 0.2 s |
| 6 | 729 | 729,000 | 0.211 | 2.7 s |

The times are those of `sampled-register` on SBCL 2.6.11 on Linux. The first row is the state + along x.
With each qubit depolarized with the chance 1/20 the bounds for 2 to 5 qubits are 0.24, 0.30, 0.36 and
0.39, since such a state has many parts.

**Half the bound takes four times the samples.** For a nearly pure state each more qubit takes three to
four times the samples, and for one of any kind ten times. For ten qubits that would be millions of
millions. This is no limit of the library: measuring single qubits along x, y and z, at least 9.1 times
as many are needed for each more qubit, whatever is done with the counts ([Acharya and
others](#sources)).

**The bounds are cautious,** as the [quick start](#quick-start) shows. The tests compare them with the
true distance, for drawn circuits with noise and drawn numbers of samples.

**A hyperlattice is no smaller here.** An estimate has long numbers in it, so on 5 qubits it takes more
room than the density matrix in floats does. What it offers is a state that is exactly one, and a
register that goes on with it.

### `undetermined-state`

The error of `sampled-register` when a setting is missing. It is an `operation-error`:
`operation-error-operation` returns the samples, to be used with `unseen-axes` and `agrees-p`.

```lisp
(sampled-register *along-z*)
;; signals UNDETERMINED-STATE: The register refused #<STATE-SAMPLES of 2 qubits, 1000 along 1 setting>: they leave a set of states, since 8 of the 9 settings are missing: (:X :X) (:X :Y) (:X :Z) and others
```

## Confirm a state

### `confirm-register` *register contexts* `&key` *chance*

A bound on the trace distance between the state of *register* and the one that *contexts*, a list of
contexts or a `state-samples`, come from. It is wrong with the *chance* at most, 1/1000 without it. The
second value is a bound on the chance that the state of the register isn't found. The register stays as
it is.

A GHZ state of 64 qubits, from 10,000 samples along x and as many along z, with and without noise:

```lisp
(defun ghz (qubits)
  "The circuit of the GHZ state of QUBITS qubits."
  (cons '(:h 0) (loop for q below (1- qubits) collect (list :cnot q (1+ q)))))

(defun along (qubits &rest axes)
  "The settings with each of AXES on all of QUBITS qubits."
  (loop for axis in axes collect (make-list qubits :initial-element axis)))

(defparameter *ghz* (run-circuit (make-register 64) (ghz 64)))

(confirm-register *ghz* (samples-of 64 (ghz 64) (along 64 :x :z) 10000))  ; => 4873/125000, 19/12500

(defun noisy-samples (qubits circuit noise settings number)
  "Samples of runs in which each qubit is depolarized with the chance NOISE after CIRCUIT."
  (loop for axes in settings
        for seed from 1
        collect (make-sample-context
                 axes
                 (sample-runs (make-register qubits :seed seed)
                              (append circuit
                                      (loop for q below qubits collect (list :depolarize q noise))
                                      (axes-circuit axes))
                              (loop for q below qubits collect q)
                              number))))

(values (round (* 100 (confirm-register *ghz* (noisy-samples 64 (ghz 64) 1/1000
                                                             (along 64 :x :z) 10000)))))  ; => 30
```

So the state is at most 0.04 off without noise, and about 0.3 with it. The first number is the same for
2 qubits and for 64.

**How it works.** In the state of the register some parities of the bits are certain, such as an even
number of ones along x in a GHZ state. A sample with a wrong one is a *failure*. The parities are
guessed from samples of the register, and each is then proved on its state. When as many of them as
there are qubits are independent, no other state has them all.

For a Bell state, Z is the event that the bits along z are equal, and X that those along x are. The
state B is their meet, the greatest event below both. The numbers are the probabilities in a Bell state,
one qubit of which was depolarized with the chance 1/10:

![Hasse diagram of the events Z and X above their meet B, the Bell state, and below the certain event, each with its probability after noise of 1/10: 9/10 for B, 14/15 for Z and for X](assets/images/hasse/confirmed-bell.svg)

X and Z commute, and so the probability of B is at least the sum of theirs, less 1.

**Where it stops.** When the settings don't show enough, it returns NIL and the reason. That is so for
most states with T gates or turns, whatever the settings, and for every mixed state:

```lisp
(confirm-register (run-circuit (make-register 1) '((:h 0) (:t 0)))
                  (samples-of 1 '((:h 0) (:t 0)) (all-axes 1) 1000))
;; => NIL, "The settings show 0 independent products of Pauli matrices that are certain in the state, and it takes 1."
```

**A confirmation needs fewer samples than an estimate.** Along x and z alone, the Bell state above is
confirmed to 0.13 with 2,000 of the 9,000 samples that give the estimate a bound of 0.176:

```lisp
(confirm-register (run-circuit (make-register 2) *bell*)
                  (samples-of 2 *bell* (along 2 :x :z) 1000))  ; => 61531/500000, 3029/200000
```

## Samples of the photonic back end

The photonic back end runs one CZ or CNOT, and is right in one run of nine then. Its samples are
contexts as they are, so what it makes can go on where it can't. Neither package loads the other.

```lisp
(ql:quickload "open-blackfire/back-ends/photonic")

(defparameter *source* (blackfire/back-ends/photonic:make-photonic-sample-source 2))

(defun photonic-context (circuit axes runs)
  "What RUNS runs of CIRCUIT on the photonic back end find along AXES."
  (make-sample-context
   axes
   (blackfire/back-ends/photonic:sample-group-frequencies
    (blackfire/back-ends/photonic:take-sample-group *source* (append circuit (axes-circuit axes)) runs))))

(defparameter *pair*
  (sampled-register (make-state-samples (loop for axes in (all-axes 2)
                                              collect (photonic-context *bell* axes 9000)))))

(< 1/10 (register-sampling-bound *pair*) 3/10)  ; => T
(run-circuit *pair* '((:t 0) (:cz 0 1) (:cnot 1 0)))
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
|*t*⟩ of the register. So the state is missed with a chance *m* that is at most the sum of the chances
of a failure, each bounded by the exact binomial tail. For a pure state |*t*⟩ the trace distance from R
is at most √(1 − ⟨*t*|R|*t*⟩) = √*m*. ∎

**Afterwards.** Gates, noise and measurements never make a trace distance larger, so the bound stays as
it is while a circuit runs. After a result that had the probability *p*, the state that belongs to it
can be off by twice the bound over *p*.

## Experiments

- Take fewer samples along one setting than along the others. The second bound goes by the smallest
  number, and the first by all.
- Give `agrees-p` the samples along x and z of a Bell state, and drawn states of two qubits. How near do
  those that agree get to it? The two settings fix it only because it lies at the edge of the set of all
  states.
- Estimate the state of 3|00⟩ + |11⟩, which `confirm-register` refuses, and see how many samples a bound
  of 1/10 takes.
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
- C. McDiarmid, "On the method of bounded differences" (1989), as Yu cites it. Not read.
