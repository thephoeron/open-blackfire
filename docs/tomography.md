# Tomography of states and processes

Packages: `blackfire/samples` for states and `blackfire/noise` for processes, in the system `open-blackfire`.

*State tomography* finds the state that a source sends. *Process tomography* finds what a gate, or any other step of a machine, does to every state. Its result is a **process**: the gate together with its noise. Both start from counts, and both come with
a proved bound on how far off they can be.

**What the evidence is.** All samples on this page are simulated, with errors of chance. None came from a machine, where errors drift.

- [Which function to use](#which-function-to-use)
- [Quick start](#quick-start)
- [How near two states are](#how-near-two-states-are)
- [The fidelity from counts](#the-fidelity-from-counts)
- [Two estimates of a state](#two-estimates-of-a-state)
- [Processes as objects](#processes-as-objects)
- [How near a process is to a gate](#how-near-a-process-is-to-a-gate)
- [Processes from samples](#processes-from-samples)
- [What it finds, and how well](#what-it-finds-and-how-well)
- [Why the bounds hold](#why-the-bounds-hold)
- [Experiments](#experiments)
- [Sources](#sources)

## Which function to use

| The question | The function | It takes |
| --- | --- | --- |
| How near is the source to a pure state that I know? | [`sampled-fidelity`](#sampled-fidelity-samples-target-key-chance-empty) | the few settings of `fidelity-axes`, up to 10 qubits |
| The same on many qubits, or I only need to know that it is near | [`confirm-quantum-register`](samples.md#confirm-a-state) | two settings for a GHZ state, a few for a shallow quantum circuit. It says how much can be missing, and never how much is |
| What state is it? | [`sampled-quantum-register`](samples.md#estimate-a-state), with `:estimate :nearest` when it is known to be mixed | all 3ⁿ settings, about 6 qubits, or groups of them |
| How good is an estimate that another program made? | [`state-samples-bound`](#state-samples-bound-samples-state-key-chance) | the same |
| How near is a step to the gate that it should be? | `sampled-fidelity` with the gate | the settings of `fidelity-axes` |
| What does the step do? | [`sampled-quantum-process`](#sampled-quantum-process-samples-key-chance-empty-digits-faithful) | all 9ⁿ settings, for 1 to 3 qubits |
| What noise does it add, for a model of the machine? | [`sampled-noise`](measured-noise.md#noise-from-samples) | the same |

**Ask for the number that you need.** A fidelity from the counts is far nearer than that of a state or process that was found first, as [the table below](#what-it-finds-and-how-well) shows, and it takes fewer settings.

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-tomography
  (:use #:cl #:blackfire/quantum-register #:blackfire/samples #:blackfire/noise)
  (:import-from #:hyperlattices #:density-matrix))

(in-package #:my-tomography)
```

A source should send Bell pairs, and depolarizes one qubit with the chance 1/50. How near does it come?

```lisp
(defun samples-of (qubits quantum-circuit settings number)
  "NUMBER simulated samples along each of the list SETTINGS of the state of QUBITS qubits after QUANTUM-CIRCUIT."
  (make-state-samples
   (loop for axes in settings
         for seed from 1
         collect (make-sample-context axes
                                      (sample-runs (make-quantum-register qubits :seed seed)
                                                   (append quantum-circuit (axes-quantum-circuit axes))
                                                   (loop for q below qubits collect q)
                                                   number)))))

(defparameter *bell* '((:h 0) (:cnot 0 1)))
(defparameter *source* (append *bell* '((:depolarize 0 1/50))))
(defparameter *target* (run-quantum-circuit (make-quantum-register 2) *bell*))

(fidelity-axes *target*)  ; => ((:Z :Z) (:X :X) (:Y :Y))
(sampled-fidelity (samples-of 2 *source* (fidelity-axes *target*) 3000) *target*)  ; => 976833/1000000, 5881/500000
(fidelity (run-quantum-circuit (make-quantum-register 2) *source*) *target*)  ; => 49/50
```

The first value is the fidelity that the counts show. The second is a bound on how far off that is, in both directions, which is wrong 1 time in 1,000 at most. The last line is the true one.

The same for a CNOT that has some noise. Its samples say for each run which state was prepared and what was found, as [noise from samples](measured-noise.md#noise-from-samples) has it:

```lisp
(defun step-samples (qubits operations settings number)
  "Simulated samples of what OPERATIONS do to QUBITS qubits, with NUMBER runs of each prepared state along each of SETTINGS."
  (make-state-samples
   (loop with seed = 0
         for axes in settings
         collect (make-sample-context
                  axes
                  (loop for state below (expt 2 qubits)
                        for bits = (loop for q below qubits collect (ldb (byte 1 (- qubits q 1)) state))
                        append (loop for (found . times)
                                       in (sample-runs (make-quantum-register qubits :seed (incf seed))
                                                       (append (prepared-quantum-circuit (subseq axes 0 qubits) bits)
                                                               operations
                                                               (axes-quantum-circuit (subseq axes qubits)))
                                                       (loop for q below qubits collect q)
                                                       number)
                                     collect (cons (concatenate 'bit-vector bits found) times)))))))

(defparameter *noisy-cnot* '((:cnot 0 1) (:depolarize 0 1/50) (:damp 1 79/1600)))

(length (fidelity-axes '(:cnot 0 1)))  ; => 9
(sampled-fidelity (step-samples 2 *noisy-cnot* (fidelity-axes '(:cnot 0 1)) 5000) '(:cnot 0 1))  ; => 191003/200000, 2927/1000000
(float (fidelity (make-quantum-process *noisy-cnot*) '(:cnot 0 1)))  ; => 0.95565313
```

Nine settings are enough, of the 81 that show the whole process.

## How near two states are

### `fidelity` *object target*

For two quantum registers, one of them in a pure state at least, this is the probability of finding the one in the state of the other. It is exact, and can have √2 in it. Each register may have its own order of the qubits. Two mixed states are refused, since
their fidelity is no such probability.

```lisp
(defparameter *t* (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:t 0))))
(fidelity *t* (run-quantum-circuit (make-quantum-register 1) '((:h 0))))  ; => #<1/2+1/4*sqrt(2)>
(fidelity *t* (run-quantum-circuit (make-quantum-register 1) '((:h 0) (:phase-flip 0 1/10) (:t 0))))  ; => 9/10
```

For [a process and a gate](#how-near-a-process-is-to-a-gate) it says how near the one is to the other.

### `quantum-register-distance` *first second*

The trace distance of two states: the most that the probability of anything can differ. It is rounded up to a millionth, and is 0 only when the states are equal. When one of them is mixed it takes 8 qubits at most.

```lisp
(quantum-register-distance *target* (run-quantum-circuit (make-quantum-register 2) *source*))  ; => 20001/1000000
(quantum-register-distance *t* *t*)  ; => 0
```

For noise and for processes, [`noise-map-distance`](measured-noise.md#noise-map-distance-first-second) does the same.

## The fidelity from counts

### `sampled-fidelity` *samples target* `&key` *chance empty*

The fidelity that *samples* show, and a bound on how far off it is, which is wrong with the *chance* at most, 1/1000 if none is given.

- *target* is a quantum register in a pure state, of 10 qubits at most, or a gate with its qubits such as `(:cnot 0 1)`, or a list of such gates. The samples are then those of a step, with the prepared bits first.
- *empty* is samples of the [empty quantum circuit](measured-noise.md#errors-of-preparing-and-measuring), for a gate alone. The errors of preparing and measuring are then divided out. It takes all settings, and the bound is much larger.

No state is found on the way. Each run adds a number that its axes and its bits fix, and the fidelity is the mean. So the settings that show what counts are enough, and a missing one is an `undetermined-state` error:

```lisp
(sampled-fidelity (samples-of 2 *source* '((:x :x) (:z :z)) 1000) *target*)
;; signals UNDETERMINED-STATE: The quantum register refused #<STATE-SAMPLES of 2 qubits, 2000 along 2 settings>: the settings leave out 1 of the 3 products of Pauli matrices that this fidelity needs: FIDELITY-AXES has settings that show all
```

**Errors of preparing and measuring are in it.** They make the fidelity of a state or a gate look lower than it is, and the bound doesn't know of them. With *empty* what is left of the errors of preparing is small: when the step is close to the gate, they change this fidelity by their square only.

### `fidelity-axes` *target* `&optional` *qubits*

Settings that are enough for `sampled-fidelity`: those that show every product of Pauli matrices whose mean in the target isn't 0. The exact state says which these are, so nothing is guessed.

| Target | Settings | of all |
| --- | ---: | ---: |
| Bell state | 3 | 9 |
| GHZ state on 3 qubits | 5 | 27 |
| (:t 0) | 5 | 9 |
| (:cnot 0 1) | 9 | 81 |

```lisp
(flet ((settings (target) (length (fidelity-axes target))))
  (list (settings *target*)
        (settings (run-quantum-circuit (make-quantum-register 3) '((:h 0) (:cnot 0 1) (:cnot 1 2))))
        (settings '(:t 0))
        (settings '(:cnot 0 1))))
;; => (3 5 5 9)
```

A state without such zeros takes all 3ⁿ. *qubits* is how many qubits a step has, when its gate is on fewer.

## Two estimates of a state

[`sampled-quantum-register`](samples.md#estimate-a-state) has the argument `:estimate`:

- `:smallest-bound`, the default, leaves small parts of the state out where that makes the bound smaller. That is good for states that are nearly pure. It gives the same states as the versions before 0.13.0.
- `:nearest` keeps all parts, but for those of a millionth or less. That is better for states that are known to be mixed, above all with few runs.

```lisp
(defparameter *mixed* '((:h 0) (:cnot 0 1) (:depolarize 0 1/3) (:cnot 1 2) (:damp 1 9/25)))

(let ((samples (samples-of 3 *mixed* (all-axes 3) 200))
      (true (run-quantum-circuit (make-quantum-register 3) *mixed*)))
  (loop for estimate in '(:smallest-bound :nearest)
        collect (float (quantum-register-distance (sampled-quantum-register samples :estimate estimate) true))))
;; => (0.456347 0.161563)
```

**For anything that small parts matter to, take `:nearest`,** such as the purity. In groups that aren't known to be independent every state has to be pure, so `:nearest` needs `:apart` there.

### `state-samples-bound` *samples state* `&key` *chance*

A bound on the trace distance between *state* and the one that *samples* come from. *state* is that of a quantum register or a hyperlattice, and can come from anywhere, such as from the estimate of another program:

```lisp
(defparameter *all* (samples-of 2 *source* (all-axes 2) 3000))

(state-samples-bound *all* *target*)  ; => 58867/500000
(quantum-register-sampling-bound (sampled-quantum-register *all* :estimate :nearest))  ; => 3389/25000, 1/1000
```

It is never above 1, and it takes all settings.

## Processes as objects

![Hasse diagram of four classes: GATE and QUANTUM-PROCESS are under QUANTUM-OPERATION, and NOISE-MAP is under QUANTUM-PROCESS](assets/images/hasse/noise.svg)

### `quantum-process`

The class of what a step of a program does to a few qubits. It is above [`noise-map`](measured-noise.md#noise-map), and the difference is time: **a process takes a step, as a gate does, and noise by itself takes none.** So in a noisy system the qubits that wait meanwhile get their noise:

```lisp
(defparameter *measured-cnot* (make-quantum-process *noisy-cnot*))

(length (quantum-circuit-steps (list '(:h 0) (list *measured-cnot* 0 1)) 2))  ; => 2
(length (quantum-circuit-steps (list '(:h 0) (list (make-noise-map *measured-cnot*) 0 1)) 2))  ; => 1
```

Like noise, a process can't be undone, and has no controls. All functions on noise maps take one too: `compose-noise-maps`, `noise-maps-equal-p`, `noise-map-distance`, `noise-map-matrix` and `noise-map-bound`.

### `make-quantum-process` *process* `&key` *bound chance form*

*process* is one of these:

- a gate with its qubits, such as `(:cnot 0 1)`, or a quantum circuit, with noise in it or not, on up to 3 qubits
- all that [`make-noise-map`](measured-noise.md#make-noise-map-noise-key-bound-chance) takes
- a matrix. Without *form* it is the one that `noise-map-matrix` returns, with `:choi` or `:pauli` that of the next two functions.

*bound* and *chance* are for a process that was measured elsewhere. What is no process is refused, such as a matrix that makes a probability negative.

### `quantum-process-choi-matrix` *process*

Let the process act on one half of each of *n* Bell pairs. The state that this leaves is the Choi matrix over 2ⁿ, and it says all about the process. The qubits before the process come first. Its trace is how often a run gets through from the even mixture.

```lisp
(quantum-process-choi-matrix (make-quantum-process '(:damp 9/25)))  ; => #2A((1/2 0 0 2/5) (0 0 0 0) (0 0 9/50 0) (2/5 0 0 8/25))
```

### `quantum-process-pauli-matrix` *process*

The Pauli transfer matrix: in the row A and the column B the mean of A after the process, for the matrix B before it. A and B go through the products of 1, X, Y and Z, in this order, the first qubit first.

```lisp
(quantum-process-pauli-matrix (make-quantum-process '((:t 0) (:damp 0 9/25))))  ; => #2A((1 0 0 0) (0 #<2/5*sqrt(2)> #<-2/5*sqrt(2)> 0) (0 #<2/5*sqrt(2)> #<2/5*sqrt(2)> 0) (9/25 0 0 16/25))
```

Each of the three matrices follows from any other, exactly:

```lisp
(let ((matrix (quantum-process-pauli-matrix *measured-cnot*)))
  (noise-maps-equal-p *measured-cnot* (make-quantum-process matrix :form :pauli)))  ; => T
```

**Parts of a process.** The lists of outcomes of a process can differ, and the process is still the same. Order processes by what can be taken away: E is below F when F less E is a process too, one that may lose runs. Dephasing, *a phase flip half of the time*, is then above both outcomes of a measurement, and above half of
doing nothing and half of a Z as well:

![Hasse diagram of processes: nothing gets through at the bottom, dephasing at the top, and between them the two outcomes 0 and 1 of a measurement, half of doing nothing, and half of a Z](assets/images/hasse/processes.svg)

The two on the left add up to it, and so do the two on the right. So the samples of a step can't tell which of them happened, and no function here says so.

## How near a process is to a gate

### `fidelity` *process gate*

The fidelity of the states that both leave of Bell pairs. The second value is how often a run gets through from the even mixture, 1 unless the process loses runs. A lost run counts as a failure.

```lisp
(fidelity *measured-cnot* '(:cnot 0 1))  ; => 305809/320000, 1
(fidelity (make-quantum-process '((:t 0) (:damp 0 9/25))) '(:t 0))  ; => 81/100, 1
(fidelity (make-quantum-process '((:t 0) (:damp 0 9/25))) '(:s 0))  ; => #<41/100+1/5*sqrt(2)>, 1
```

### `average-gate-fidelity` *process target*

The mean over all pure states before it of the probability to find the state that *target*, a gate with its qubits or a list of gates, would have left. For the dimension *d* and the values F and P of `fidelity` it is (*d* F + P)/(*d* + 1). Papers give either number, so look which one it is.

```lisp
(average-gate-fidelity *measured-cnot* '(:cnot 0 1))  ; => 385809/400000
```

## Processes from samples

### `sampled-quantum-process` *samples* `&key` *chance empty digits faithful*

The process that is nearest to what *samples* show, for 1 to 3 qubits, along all 9ⁿ settings of `(all-axes (* 2 n))`. Its `noise-map-bound` is a bound on how far off it is, and the second value how much of that is the way from the samples to the process. *chance*, *empty* and *digits* are those of
[`sampled-noise`](measured-noise.md#sampled-noise-samples-key-chance-empty-gate-digits). The result is a process exactly, and runs in a program like any other operation:

```lisp
(defparameter *steps* (step-samples 2 *noisy-cnot* (all-axes 4) 5000))
(defparameter *found* (sampled-quantum-process *steps*))

(noise-map-bound *found*)  ; => 42189/200000, 1/1000
(float (noise-map-distance *found* *measured-cnot*))  ; => 0.025794
(quantum-register-sampling-bound
 (run-quantum-circuit (make-quantum-register 2) (list '(:h 0) (list *found* 0 1))))  ; => 42189/50000, 1/1000
```

**`:faithful` gives a second bound,** and the smaller one counts. It is good near a gate, and the only one that says something for 3 qubits:

```lisp
(noise-map-bound (sampled-quantum-process *steps* :faithful t))  ; => 3789/31250, 1/1000
```

You say with it that preparing and measuring have no errors, or only such as are the same noise for every setting, which then belong to the process. The library can't check that. The first bound needs no such thing: it is about what the samples show, whatever made them. With *empty* there is no second bound.

*Runs that get lost aren't counted yet.* The samples here are those of the runs that got through. When some states lose more than others, the process that is found from these alone is wrong, however many runs there are.

## What it finds, and how well

From simulated samples with fixed seeds, each row one case. F is the true fidelity, and N the runs of each prepared state along each setting:

| Step, N | F | F from counts, off by | Bound | F of the process found, off by | Distance of this process | Bound | With `:faithful` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| H with depolarizing by 1/50, 500 | 0.980 | 0.0015 | 0.024 | 0.010 | 0.031 | 0.25 | 0.21 |
| 5,000 | | 0.0010 | 0.005 | 0.0013 | 0.009 | 0.075 | 0.078 |
| 50,000 | | 0.0004 | 0.0014 | 0.0005 | 0.004 | 0.024 | 0.025 |
| T with the same, 500 | 0.980 | 0.0114 | 0.046 | 0.022 | 0.042 | 0.26 | 0.23 |
| 5,000 | | 0.0019 | 0.012 | 0.0013 | 0.021 | 0.076 | 0.078 |
| 50,000 | | 0.0010 | 0.0036 | 0.0010 | 0.003 | 0.024 | 0.025 |
| The CNOT of this page, 500 | 0.956 | 0.0002 | 0.007 | 0.014 | 0.067 | 0.67 | 0.22 |
| 5,000 | | 0.0010 | 0.0020 | 0.005 | 0.024 | 0.21 | 0.12 |
| 50,000 | | 0.0002 | 0.0006 | 0.0011 | 0.009 | 0.064 | 0.067 |

- **The counts give the fidelity with a much smaller bound** than the process that was found does: by 6 to 100 times here. For a gate on one qubit both are about as near to the truth. For the CNOT the counts are 5 times as near, or more.
- **More runs help with the root.** Half the bound takes four times as many.
- **`:faithful` pays with few runs and two or three qubits.** With many runs it is a little worse, since each of the two bounds gets half of the chance.
- **All bounds are cautious,** so that they hold says little. The tests also look at what they are made of: how far the samples are from the truth, against what chance should make of it. And for counts that are written down, they compare the bounds of a fidelity and of a process with the formulas below, worked out apart from the library. So a bound that is too small by a constant is noticed.

## Why the bounds hold

Let *n* be the number of qubits, and *D* the dimension of the state. For a process that is the state which it leaves of Bell pairs, so *D* = 4ⁿ, and *d* = 2ⁿ. R(A) is the mean of the product A of Pauli matrices in the true state, and U(A) that in the target.

1. **The fidelity is linear in the counts.** For a pure target it is F = Σ R(A) U(A)/*D*, over all A. *Why:* the target's density matrix is Σ U(A) A/*D*, and F is the trace of its product with the true one. ∎ Each product is taken from all settings that show it, with the same weight. So each run adds a number that its axes and bits
   fix, and the estimate is a sum of means of such numbers, one for each setting, and for a process one for each state prepared in it.
2. **The bound from the range.** Let *w* be the difference of the largest and the smallest number of a group, and N its runs. Then the sum is off by more than √(ln(2/δ) Σ *w*²/(2N)) with the chance δ at most. This is Hoeffding's inequality. ∎
3. **The bound from the variance that is seen** is step 7 of [the proofs on samples](samples.md#why-the-bounds-hold), for both directions. It is the smaller one when the state is near the target. Each bound gets half of the chance, and the smaller one counts.
4. **What `:empty` leaves of a fidelity.** The result is B⁻¹ E B, for the errors B of preparing. Let E be the gate U, and B = 1 + *b*. The first order in *b* of tr(U\* B⁻¹ U B), all as Pauli transfer matrices, is tr(*b*) − tr(U\* *b* U) = 0. ∎ So only the square is left. The bound comes from that on the whole table, by Cauchy's inequality.
5. **The nearest process.** A process is a state of Bell pairs whose part *before* it is the even mixture, since every state gets through. Both conditions are convex sets, and Dykstra's rule goes to the nearest point of both by going to each in turn. It stops when what is left is a 1024th of what chance does, and the last step makes the process exact. *No
   bound rests on how near that came,* since each is worked out for the result.
6. **The first bound of a process** is T of [measured noise](measured-noise.md#why-the-bounds-hold), as it stands.
7. **The second bound of a process.** Let L be the state that the samples show, E the true one, and S any Hermitian matrix with the trace 1 and *r* parts that aren't 0. For N runs in each setting, those of all prepared states together, the largest eigenvalue of L − E is at most τ = √(8 ln(*D*/δ)/(3N)), but with the chance δ, when that
   is at most 1. This is from Surawy-Stepney and others. Then the result Y is at most ½‖Y − S‖₁ + *r*(τ + the largest eigenvalue of S − L) from E. *Why:* S − E has the trace 0 and at most *r* positive eigenvalues, each at most the largest eigenvalue of (S − L) + (L − E), and half the trace norm is their sum. The rest is the triangle inequality. ∎ The library takes the best *r*.
   *It needs L to be right on average for a state that is a process.* Errors of preparing and measuring can break that, and then τ isn't proved. So it is there only when you say `:faithful`.
8. **A bound for any state.** A state Y is at most ½‖Y − S‖₁ + *b* from the true one, when S is at most *b* from it. ∎ With S the library's own estimate that is one of three bounds in `state-samples-bound`. The other two are those of [an estimate](samples.md#why-the-bounds-hold), worked out for Y.

**States and processes share their code.** What samples show is one object, and a process adds to it only what is left *before*. Two steps have a method for each, and all else is the same.

## Experiments

- *Which settings matter?* Take the W state, `fidelity-axes` of it, and leave one setting out.
- *A gate that goes too far.* Put a turn by a small angle after a gate. The fidelity falls with the square of the angle, and the distance with the angle itself.
- *Is it worth all settings?* Give `sampled-fidelity` the same number of runs along all settings, and along those of `fidelity-axes`. Which bound is smaller?
- *Lose runs on purpose.* Put a filter into the step, and see which fidelity the samples of the runs that got through show.

## Sources

Read as arXiv texts, in the parts that are named. For one of them the journal's text was compared.

- T. Surawy-Stepney, J. Kahn, R. Kueng and M. Guţă, Projected least-squares quantum process tomography, [arXiv 2107.01060v2](https://arxiv.org/abs/2107.01060v2), sections 2 to 5 and 9: the nearest process, and step 7. [*Quantum* 6, 844 (2022)](https://quantum-journal.org/papers/q-2022-10-20-844/) has the same text as v2. Both have a slip in theorem 3, N in front of
  the exponential where the dimension belongs. The later formulas have it right.
- G. C. Knee, E. Bolduc, J. Leach and E. M. Gauger, Quantum process tomography via completely positive and trace-preserving projection, [arXiv 1803.10062v2](https://arxiv.org/abs/1803.10062v2), appendices B and C: going to each condition in turn. *Phys. Rev. A* 98, 062336 (2018). v2 is later than the journal, and whether they match isn't settled.
- M. A. Nielsen, A simple formula for the average gate fidelity of a quantum dynamical operation, [arXiv quant-ph/0205035v2](https://arxiv.org/abs/quant-ph/0205035v2). *Phys. Lett. A* 303, 249 (2002). Not compared.
- I. Bongioanni and others, Experimental quantum process tomography of non trace-preserving maps, [arXiv 1008.5334v1](https://arxiv.org/abs/1008.5334v1), section II: fidelities of processes that lose runs. *Phys. Rev. A* 82, 042307 (2010). Not compared.
- S. T. Flammia and Y.-K. Liu, Direct fidelity estimation from few Pauli measurements, [arXiv 1104.4695v3](https://arxiv.org/abs/1104.4695v3), the first pages: a fidelity from a part of the products. *Phys. Rev. Lett.* 106, 230501 (2011). Not compared.

The inequalities of Hoeffding, Maurer and Pontil, and McDiarmid are those of [states from samples](samples.md#sources).
