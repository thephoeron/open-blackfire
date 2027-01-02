# Tomography of states and processes

Packages: `blackfire/samples` for states and `blackfire/noise` for processes, in the system `open-blackfire`.

*State tomography* finds the state that a source sends. *Process tomography* finds what a gate, or any other step of a machine, does to every state. Its result is a **process**: the gate together with its noise. Both start from counts, and both come with
a proved bound on how far off they can be.

**What the evidence is.** All samples on this page are simulated, with errors of chance. None came from a machine, where errors drift.

- [Which function to use](#which-function-to-use)
- [Quick start](#quick-start)
- [How near two states are](#how-near-two-states-are)
- [The fidelity from counts](#the-fidelity-from-counts)
- [Estimates of a state](#estimates-of-a-state)
- [Processes as objects](#processes-as-objects)
- [How near a process is to a gate](#how-near-a-process-is-to-a-gate)
- [Processes from samples](#processes-from-samples)
- [What it finds, and how well](#what-it-finds-and-how-well)
- [The likeliest state and the likeliest process](#the-likeliest-state-and-the-likeliest-process)
- [Other axes, and other prepared states](#other-axes-and-other-prepared-states)
- [Runs that get lost](#runs-that-get-lost)
- [Errors of reading](#errors-of-reading)
- [Why the bounds hold](#why-the-bounds-hold)
- [Experiments](#experiments)
- [Sources](#sources)

## Which function to use

| The question | The function | It takes |
| --- | --- | --- |
| How near is the source to a pure state that I know? | [`sampled-fidelity`](#sampled-fidelity-samples-target-key-chance-empty-readout) | the few settings of `fidelity-axes`, up to 10 qubits |
| The same on many qubits, or I only need to know that it is near | [`confirm-quantum-register`](samples.md#confirm-a-state) | two settings for a GHZ state, a few for a shallow quantum circuit. It says how much can be missing, and never how much is |
| What state is it? | [`sampled-quantum-register`](samples.md#estimate-a-state), with `:estimate :nearest` when it is known to be mixed | all 3ⁿ settings, about 6 qubits, or groups of them |
| The same, and the state is nearly pure or the step is near a gate | the same with [`:estimate :likelihood`](#the-likeliest-state-and-the-likeliest-process), for processes too | the same, for states of up to 4 qubits and processes on 1 or 2 |
| How good is an estimate that another program made? | [`state-samples-bound`](#state-samples-bound-samples-state-key-chance) | the same |
| How near is a step to the gate that it should be? | `sampled-fidelity` with the gate | the settings of `fidelity-axes` |
| What does the step do? | [`sampled-quantum-process`](#sampled-quantum-process-samples-key-chance-empty-digits-faithful-readout-estimate) | all 9ⁿ settings, for 1 to 3 qubits |
| The same when the axes of the machine aren't quite x, y and z, or it prepares other states | the same functions, with [the true axes](#other-axes-and-other-prepared-states) in the contexts | all combinations of three axes or more, and of four states or more, for each qubit |
| The same when runs get lost | the same functions, with the lost runs counted | contexts from [`make-process-context`](#make-process-context-before-after-counts-key-lost) |
| The same behind detectors with errors | the same functions with [`:readout`](#errors-of-reading) | readings of each qubit, or group, as well |
| What noise does it add, for a model of the machine? | [`sampled-noise`](measured-noise.md#noise-from-samples) | the same |

**Options.** `sampled-quantum-register`, `sampled-fidelity`, `sampled-quantum-process`, `sampled-noise`, `sampled-readout`, `corrected-mean` and `readout-model-excess` refuse an option that they don't know with an `operation-error`, so a slip of the keyboard is noticed. `:allow-other-keys t` in the call says to ignore what isn't known, as everywhere in Common Lisp ([CLHS 3.4.1.4.1](https://www.lispworks.com/documentation/HyperSpec/Body/03_dada.htm)). These generic
functions themselves let all keys through, so that a later option breaks no method of yours.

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

### `sampled-fidelity` *samples target* `&key` *chance empty readout*

The fidelity that *samples* show, and a bound on how far off it is, which is wrong with the *chance* at most, 1/1000 if none is given.

- *target* is a quantum register in a pure state, of 10 qubits at most, or a gate with its qubits such as `(:cnot 0 1)`, or a list of such gates. The samples are then those of a step, with the prepared bits first.
- *empty* is samples of the [empty quantum circuit](measured-noise.md#errors-of-preparing-and-measuring), for a gate alone. The errors of preparing and measuring are then divided out. It takes all settings, and the bound is much larger.
- *readout* is a [readout model](#errors-of-reading) of the qubits that are measured. Errors of reading are then taken back. It takes the same settings as without.

For samples of a step that [count the lost runs](#runs-that-get-lost) a third and a fourth value say how often a run gets through, and how far off that is at most.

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

## Estimates of a state

[`sampled-quantum-register`](samples.md#estimate-a-state) has the argument `:estimate`:

- `:smallest-bound`, the default, leaves small parts of the state out where that makes the bound smaller. That is good for states that are nearly pure. It gives the same states as the versions before 0.13.0.
- `:nearest` keeps all parts, but for those of a millionth or less. That is better for states that are known to be mixed, above all with few runs.
- `:likelihood` takes the state that makes the samples likeliest. It came nearer to the truth on average than `:nearest` in all trials, most of all for states that are nearly pure, and it is the slowest: see [its own section](#the-likeliest-state-and-the-likeliest-process).

```lisp
(defparameter *mixed* '((:h 0) (:cnot 0 1) (:depolarize 0 1/3) (:cnot 1 2) (:damp 1 9/25)))

(let ((samples (samples-of 3 *mixed* (all-axes 3) 200))
      (true (run-quantum-circuit (make-quantum-register 3) *mixed*)))
  (loop for estimate in '(:smallest-bound :nearest :likelihood)
        collect (float (quantum-register-distance (sampled-quantum-register samples :estimate estimate) true))))
;; => (0.456347 0.161563 0.112015)
```

**For anything that small parts matter to, take `:nearest` or `:likelihood`,** such as the purity. In groups that aren't known to be independent every state has to be pure, so both need `:apart` there.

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

### `sampled-quantum-process` *samples* `&key` *chance empty digits faithful readout estimate*

The process that is nearest to what *samples* show, for 1 to 3 qubits, along all 9ⁿ settings of `(all-axes (* 2 n))`, or along [other axes](#other-axes-and-other-prepared-states). With *estimate* `:likelihood` in place of `:nearest` it is the one that makes them
[likeliest](#the-likeliest-state-and-the-likeliest-process). Its `noise-map-bound` is a bound on how far off it is, and the second value how much of that is the way from the samples to the process. *chance*, *empty*, *digits* and *readout* are those of
[`sampled-noise`](measured-noise.md#sampled-noise-samples-key-chance-empty-gate-digits-readout). The result is a process exactly, and runs in a program like any other operation:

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

You say with it that preparing and measuring have no errors, or only such as are the same noise for every setting, which then belong to the process. The library can't check that. The first bound needs no such thing: it is about what the samples show, whatever made them. With *empty* or *readout* there is no second bound, so that is an error, and when the lost runs are counted the first one is used alone.

*When runs get lost,* [count them](#runs-that-get-lost). When some states lose more than others, the process that is found from the other runs alone is wrong, however many there are.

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

## The likeliest state and the likeliest process

Every state gives the counts of some samples a probability, and one of them gives the largest. That state is the *likeliest* one, and `:estimate :likelihood` finds it. For a process it is the same.

**When it comes nearer.** The nearest state treats all means alike. But a mean near 1 is known far better than one near 0: when 999 of 1,000 runs agree, chance has little room. The likelihood knows that, and the number of runs of each setting as well. So it gains most near a pure state or a gate, and mostly less for a mixed one. That is so on average: for some samples the nearest one comes closer.

```lisp
(loop for estimate in '(:nearest :likelihood)
      for found = (sampled-quantum-process *steps* :estimate estimate)
      collect (list (float (noise-map-distance found *measured-cnot*)) (float (noise-map-bound found))))
;; => ((0.025794 0.210945) (0.012056 0.218182))
```

From simulated samples, each row the mean of ten with other seeds, and N the runs along each setting, for each prepared state:

| What, N | Nearest, off by | Bound | Likeliest, off by | Bound |
| --- | ---: | ---: | ---: | ---: |
| Bell state, 500 | 0.035 | 0.264 | 0.020 | 0.259 |
| 5,000 | 0.012 | 0.083 | 0.007 | 0.082 |
| Bell state with one qubit depolarized by 1/50, 500 | 0.044 | 0.270 | 0.039 | 0.264 |
| 5,000 | 0.015 | 0.109 | 0.013 | 0.109 |
| 500,000 | 0.0018 | 0.012 | 0.0018 | 0.012 |
| The mixed state of 3 qubits above, 200 | 0.161 | 1 | 0.117 | 1 |
| H with depolarizing by 1/50, 500 | 0.032 | 0.254 | 0.028 | 0.258 |
| 5,000 | 0.011 | 0.076 | 0.011 | 0.078 |
| 500,000 | 0.0010 | 0.008 | 0.0009 | 0.008 |
| The filter of the next section, its lost runs counted, 500 | 0.018 | 0.285 | 0.012 | 0.289 |
| 5,000 | 0.0069 | 0.089 | 0.0051 | 0.090 |
| The CNOT of this page, 500 | 0.046 | 0.67 | 0.021 | 0.69 |
| 5,000 | 0.019 | 0.21 | 0.007 | 0.22 |

With more runs both come nearer, and the likeliest stays ahead by a little. Each row is the mean of 40 gates or Bell pairs with a turn and some noise on one qubit. Each count is moved at random by up to twice its root, in place of drawing every run:

| What, and its axes | N | Nearest, off by | Likeliest, off by | It was nearer in |
| --- | ---: | ---: | ---: | ---: |
| One-qubit processes, x, y and z | 1,000 | 0.0226 | 0.0203 | 31 of 40 |
| | 100,000 | 0.00236 | 0.00219 | 29 |
| | 10,000,000 | 0.000276 | 0.000249 | 35 |
| | 1,000,000,000 | 0.000027 | 0.000025 | 32 |
| The same, from four states and along other axes | 1,000 | 0.0433 | 0.0400 | 27 |
| | 100,000 | 0.00416 | 0.00380 | 20 |
| | 10,000,000 | 0.000450 | 0.000428 | 20 |
| | 1,000,000,000 | 0.000051 | 0.000046 | 28 |
| States of two qubits, x, y and z | 1,000 | 0.0357 | 0.0319 | 35 |
| | 100,000 | 0.00366 | 0.00340 | 26 |
| | 10,000,000 | 0.000410 | 0.000379 | 29 |
| | 1,000,000,000 | 0.000044 | 0.000040 | 35 |
| The same, along other axes | 1,000 | 0.0438 | 0.0410 | 27 |
| | 100,000 | 0.00498 | 0.00494 | 19 |
| | 10,000,000 | 0.000540 | 0.000498 | 27 |
| | 1,000,000,000 | 0.000062 | 0.000059 | 24 |

- **The bounds don't get smaller.** They go by what chance does to the samples, and hold for any estimate. For a process the one of the likeliest is a little larger, since that isn't the nearest. What gets better is the estimate itself.
- **Lost runs and errors of reading go into the likelihood** in place of being divided out: a lost run is one more result, and with `:readout` each result has the chance that the detectors give it. So nothing has to be cut off afterwards.
- **States of up to 4 qubits, and processes on 1 or 2.** It is a search in rounds. For one qubit it takes less than a tenth of a second in SBCL, and for a process on two qubits 3 to 10 seconds. Other Lisps take longer.
- **It isn't there with `:empty`.** When the samples were divided by those of an empty quantum circuit there are no counts left to be likely, so that is an error.
- **Every Lisp finds the same,** since the search is in whole numbers.
- **When does it stop?** When no other state or process can be likelier by more than the factor e^(1/20), which is [proved for what was found](#why-the-bounds-hold). The result has shorter numbers, which make it less likely by no more than that factor again. So no other is likelier than what is returned by more than e^(1/10).
  That holds for up to 10^9 runs in all. With more, the numbers of the result would need more than the 40 binary digits after the point that those of a process have at most. With `:digits` the numbers are as short as you ask, and then it isn't promised.
- **What is returned was proved.** The search has 500 rounds. In the tests, with counts of up to 10^15, it takes fewer than 100, and about 30 as a rule. If it ever ran out of them, that would be an `operation-error` and no estimate.

*The likeliest isn't the most probable.* That would need to say which states are to be expected before anything was measured, and nothing here says so.

## Other axes, and other prepared states

Where `:x`, `:y` or `:z` stands in a context, a list of three rationals can stand whose squares add up to 1. It is a direction on the Bloch sphere, and the three are what the means of X, Y and Z count for in that of the axis.

```lisp
(make-sample-context '((3/5 0 4/5) :y) '((#*00 . 60) (#*01 . 40)))  ; => #<SAMPLE-CONTEXT of 100 along (3/5 0 4/5) y>
```

**Each has an exact gate,** which takes it to z, and no angle has to be rounded:

```lisp
(fidelity (run-quantum-circuit (make-quantum-register 1)
                               (append (prepared-quantum-circuit '((3/5 0 4/5)) '(0)) (axes-quantum-circuit '((3/5 0 4/5)))))
          (make-quantum-register 1))  ; => 1
```

There are such axes as near to any direction as you like: for two rationals *p* and *q* take (2*p*, 2*q*, 1 − *p*² − *q*²) over 1 + *p*² + *q*².

**What it is good for: a machine that isn't quite aligned.** Here the three axes of a machine are each off by a turn of about 1/20, and that is known:

```lisp
(defparameter *axes* '((1599/1601 80/1601 0) (0 1599/1601 80/1601) (80/1601 0 1599/1601)))

(defun samples-called (names number)
  "NUMBER simulated samples of *SOURCE* along each setting of *AXES*, which the contexts call by NAMES."
  (make-state-samples
   (loop for axes in (all-axes 2 *axes*)
         for own in (all-axes 2 names)
         for seed from 1
         collect (make-sample-context own
                                      (sample-runs (make-quantum-register 2 :seed seed) (append *source* (axes-quantum-circuit axes)) '(0 1) number)))))

(loop for names in (list '(:x :y :z) *axes*)
      collect (float (quantum-register-distance (sampled-quantum-register (samples-called names 20000) :estimate :nearest)
                                                (run-quantum-circuit (make-quantum-register 2) *source*))))
;; => (0.040659 0.008047)
```

The first number takes them for x, y and z. The same for more runs and for a gate, with fixed seeds:

| What, runs in all | Taken for x, y and z, off by | As they are, off by | Bound |
| --- | ---: | ---: | ---: |
| Bell state, 18,000 | 0.033 | 0.024 | 0.175 |
| 180,000 | 0.034 | 0.007 | 0.055 |
| 1,800,000 | 0.038 | 0.001 | 0.018 |
| H with depolarizing by 1/50, 18,000 | 0.045 | 0.019 | 0.170 |
| 180,000 | 0.054 | 0.007 | 0.053 |
| 1,800,000 | 0.056 | 0.002 | 0.017 |

More runs don't help when the axes are taken for others.

**What it takes.** Each qubit has a list of axes of its own, three or more that are in no plane, and all combinations of those of all qubits are measured. `(all-axes n axes)` lists them, and [`unseen-axes`](samples.md#unseen-axes-samples-key-limit) says which are missing. For a process each qubit also has a list of prepared states: four or more that are in no plane.
A state is an axis and a bit, in the way of [`prepared-quantum-circuit`](measured-noise.md#prepared-quantum-circuit-axes-bits). When states or axes leave something open, that is an `undetermined-state` error which says what.

**Fewer states.** Four are enough, where x, y and z have six: 0, 1, + and one along y, for which the contexts simply have no runs from the other two. For two qubits that is 144 combinations in place of 324.

```lisp
(defun from-four-states (operations number)
  "Simulated samples of what OPERATIONS do to one qubit, with NUMBER runs from each of 0, 1, + and the state with the bit 0 along y."
  (make-state-samples
   (loop with seed = 0
         for (before . bit) in '((:z . 0) (:z . 1) (:x . 0) (:y . 0))
         append (loop for after in '(:x :y :z)
                      collect (make-sample-context
                               (list before after)
                               (loop for (found . times) in (sample-runs (make-quantum-register 1 :seed (incf seed))
                                                                         (append (prepared-quantum-circuit (list before) (list bit)) operations (axes-quantum-circuit (list after)))
                                                                         '(0) number)
                                     collect (cons (concatenate 'bit-vector (list bit) found) times)))))))

(defparameter *h* '((:h 0) (:depolarize 0 1/50)))

(float (noise-map-distance (sampled-quantum-process (from-four-states *h* 5000)) (make-quantum-process *h*)))  ; => 0.012225
```

With 18,000 runs in all, for this H, the means of 20 samples:

| States before | Combinations | Nearest, off by | Bound | Likeliest, off by |
| --- | ---: | ---: | ---: | ---: |
| all six | 18 | 0.020 | 0.176 | 0.018 |
| 0, 1, + and one along y | 12 | 0.022 | 0.227 | 0.019 |
| four near the corners of a cube that are all as far from each other | 12 | 0.019 | 0.176 | 0.019 |

- **Spread the states out.** Four in the corners do as well as six, and their bound is the same. The common choice has a larger one.
- **More axes than three bring nothing** but more settings, unless they are there anyway.
- **All estimates take them,** `sampled-fidelity`, `agrees-p`, `state-samples-bound` and [`sampled-noise`](measured-noise.md#noise-from-samples) too, with `:readout` and with lost runs. Samples of an empty quantum circuit need the same axes and states.
- **Some functions take x, y and z alone,** and say so: `confirm-quantum-register`, `sampled-groups`, `sampled-order` and `sampled-noise-model`, and `:faithful` gives no second bound with others.
- **The axes have to be known.** The library can't find them from the same samples: a turn of all axes looks like a turn of the state. Nor does it know how far off they are, so that is in no bound.

## Runs that get lost

Photons get lost, and a gate of the photonic back end works in 1 of 9 runs. What a step does is then two things: how often a run of each state gets through, and what happens to it. The runs that were found say only the second, and only when all states lose the same. So count the lost ones.

### `process-context`

The class of contexts of a step that count the lost runs. It is a kind of [`sample-context`](samples.md#sample-context), and goes into `make-state-samples` like any other. Either all contexts of some samples count their lost runs or none does.

### `make-process-context` *before after counts* `&key` *lost*

A context of a step: the axes *before* along which its qubits were prepared, the axes *after* along which they were measured, and the *counts*, whose bits are those that were prepared and then those that were found. *lost* says how many runs each prepared state lost, as a list of conses of a bit vector and a number. It has to be given. A state
that is not in it lost none, and `'()` says that no run was lost at all.

```lisp
(defun counted-samples (operations settings number)
  "Simulated samples of what OPERATIONS do to one qubit, with NUMBER runs of each prepared state along each of SETTINGS, and the lost ones."
  (make-state-samples
   (loop with seed = 0
         for (before after) in settings
         append (loop for bit below 2
                      for found = (sample-runs (make-quantum-register 1 :seed (incf seed))
                                               (append (prepared-quantum-circuit (list before) (list bit)) operations (axes-quantum-circuit (list after)))
                                               '(0) number)
                      collect (make-process-context
                               (list before) (list after)
                               (loop for (own . times) in found collect (cons (concatenate 'bit-vector (list bit) own) times))
                               :lost (list (cons (coerce (list bit) 'bit-vector) (- number (reduce #'+ found :key #'cdr)))))))))

(defparameter *filter* (make-quantum-process '((1 . #2A((1 0) (0 1/2))))))
(defparameter *counted* (counted-samples (list (list *filter* 0)) (all-axes 2) 5000))
*counted*  ; => #<STATE-SAMPLES of 2 qubits, 56223 along 9 settings>
```

This filter lets |0⟩ through always and |1⟩ in 1 of 4 runs. Nothing else has to be said: `sampled-quantum-process`, [`sampled-noise`](measured-noise.md#noise-from-samples) and `sampled-fidelity` see that the lost runs are counted.

```lisp
(defparameter *found-filter* (sampled-quantum-process *counted*))

(mapcar #'float (multiple-value-list (fidelity *found-filter* '(:id 0))))  ; => (0.5596247 0.6248226)
(mapcar #'float (multiple-value-list (fidelity *filter* '(:id 0))))  ; => (0.5625 0.625)
(sampled-fidelity *counted* '(:id 0))  ; => 5623/10000, 11501/1000000, 6247/10000, 6499/1000000
```

- **`sampled-fidelity` returns four values then:** the fidelity and its bound, and how often a run gets through from the even mixture and its bound. Each of the two bounds is wrong with the *chance* at most. A lost run counts as a failure, so divide the first value by the third for the fidelity of the runs that got through.
- **The process loses runs, as the samples show it.** In a program its losses count in [`quantum-register-success-probability`](noise.md#quantum-register-success-probability-quantum-register).
- **The bound of such a process is on the difference of any probability,** lost runs included, where the states of Bell pairs that the two processes leave are measured in any way. For processes that lose nothing that is the trace distance, as it was. In a program the same rule as for [measured noise](measured-noise.md#noise-map-bound-noise-map) adds it up.
- **After a loss, look at the share that is left.** The bound B of [`quantum-register-sampling-bound`](quantum-register.md#quantum-register-sampling-bound-quantum-register) is for probabilities among all runs that were started. Among those that got through, a share P of them, a probability is off by 2B/P at most.
- **When all states lose the same, the found runs alone are right,** and a little nearer. But nobody knows that before the lost ones are counted.
- **When nobody knows how many runs were started,** how often one gets through can't be found. The library asks for the number, and doesn't guess.

From simulated samples, for the filter and for a CZ that works in 1 of 9 runs, with N runs of each prepared state along each setting. The third and fourth columns are about how often a run gets through, and the others about the probability that is off by most:

| Step, N | Gets through | Found, off by | Bound | The process, off by | Bound | Without the count |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Filter, 500 | 0.625 | 0.0027 | 0.021 | 0.022 | 0.28 | 0.43 |
| 5,000 | | 0.0019 | 0.0065 | 0.010 | 0.089 | 0.43 |
| 50,000 | | 0.0007 | 0.0021 | 0.0017 | 0.028 | 0.43 |
| CZ in 1 of 9, 500 | 0.111 | 0.0008 | 0.0048 | 0.008 | 0.65 | 0.89 |
| 5,000 | | 0.0001 | 0.0015 | 0.0027 | 0.20 | 0.89 |
| 50,000 | | 0.0002 | 0.0005 | 0.0010 | 0.065 | 0.89 |

More runs don't help where the count is missing.

**For a state** there is nothing to prepare, and the state of the runs that got through is what they show. That is right when a loss doesn't depend on the result. When it does, it is an error of the detectors: see the next section. A `sample-context` takes the number of its lost runs for that.

**The photonic back end counts its runs already.** `process-context-of-group` of the package `blackfire/back-ends/photonic` makes a context from a sample group:

```lisp
(ql:quickload "open-blackfire/back-ends/photonic")
```

```lisp
(defun photonic-cz-samples (runs)
  "What the CZ of the photonic back end does to each prepared state in RUNS runs, along the settings that its fidelity needs."
  (make-state-samples
   (loop with source = (blackfire/back-ends/photonic:make-photonic-sample-source 2)
         for axes in (fidelity-axes '(:cz 0 1))
         for before = (subseq axes 0 2)
         for after = (subseq axes 2)
         append (loop for bits in '((0 0) (0 1) (1 0) (1 1))
                      collect (blackfire/back-ends/photonic:process-context-of-group
                               before after bits
                               (blackfire/back-ends/photonic:take-sample-group
                                source (append (prepared-quantum-circuit before bits) '((:cz 0 1)) (axes-quantum-circuit after)) runs))))))

(multiple-value-bind (fidelity bound through) (sampled-fidelity (photonic-cz-samples 1000) '(:cz 0 1))
  (list (< (abs (- fidelity 1/9)) 1/50) (< bound 1/30) (< (abs (- through 1/9)) 1/50)))
;; => (T T T)
```

So the library can say from samples what its own gate does: it gets through in 1 of 9 runs, and is a CZ then.

## Errors of reading

A detector can take 0 for 1, or 1 for 0, or miss one of them more often. Then all counts are wrong in the same way, and more runs don't help. But the detectors can be looked at by themselves: prepare each list of bits, read it at once, and count.

### `readout-model`

The class of what is known of some detectors: for each group of qubits that are read together, the share of each list of bits that was found, for each that was there.

### `sampled-readout` *contexts* `&key` *groups*

A `readout-model` from such runs. *contexts* are contexts of 2*n* qubits, or `state-samples`, with the bits that were prepared first, as for a step. Of these the ones along z count, and the others are left out. So samples
of an [empty quantum circuit](measured-noise.md#errors-of-preparing-and-measuring) serve as they are.

- *groups* is a list of lists that have each qubit once, 5 in a group at most. Without it each qubit is read by itself. Then few prepared lists are enough: each qubit has to be prepared as 0 and as 1. A group needs every list of its bits.
- When runs got lost, the contexts are `process-context`s. Nobody knows which detector lost a run, so all qubits are one group then, and the lost runs are one more result.

Detectors of smaller groups are a special case of those of larger ones that hold them, so the ways to group three qubits are in this order:

![Hasse diagram of the five ways to group three qubits that are read: each by itself at the bottom, one pair and one alone in the middle, in three ways, and all three together at the top](assets/images/hasse/readout-groups.svg)

**Higher up more errors can be told, and more runs are needed:** the one at the bottom takes 2 lists of bits, and the one at the top all 8. [`readout-model-excess`](#readout-model-excess-readout-contexts-key-chance) says when one is too low.

Give the model as `:readout` to `sampled-quantum-register`, `sampled-fidelity`, `sampled-quantum-process` or `sampled-noise`. Here both detectors take 0 for 1 in 2 of 100 runs, and 1 for 0 in 6 of 100:

```lisp
(defparameter *detector*
  (make-quantum-operation '((98/100 . #2A((1 0) (0 0))) (2/100 . #2A((0 0) (1 0)))
                            (94/100 . #2A((0 0) (0 1))) (6/100 . #2A((0 1) (0 0))))))

(defun read-samples (quantum-circuit number)
  "NUMBER simulated samples along each setting of two qubits after QUANTUM-CIRCUIT, read by *DETECTOR*."
  (make-state-samples
   (loop for axes in (all-axes 2)
         for seed from 1
         collect (make-sample-context
                  axes (sample-runs (make-quantum-register 2 :seed seed)
                                    (append quantum-circuit (axes-quantum-circuit axes) (list (list *detector* 0) (list *detector* 1)))
                                    '(0 1) number)))))

(defparameter *detectors*
  (sampled-readout
   (list (make-sample-context
          '(:z :z :z :z)
          (loop for (first second) in '((0 0) (0 1) (1 0) (1 1))
                for seed from 100
                append (loop for (found . times) in (sample-runs (make-quantum-register 2 :seed seed)
                                                                 (append (prepared-quantum-circuit '(:z :z) (list first second))
                                                                         (list (list *detector* 0) (list *detector* 1)))
                                                                 '(0 1) 5000)
                             collect (cons (concatenate 'bit-vector (list first second) found) times)))))))

*detectors*  ; => #<READOUT-MODEL of 2 qubits in 2 groups>
(defparameter *read* (read-samples *bell* 5000))
(float (fidelity (sampled-quantum-register *read*) *target*))  ; => 0.8841001
(float (fidelity (sampled-quantum-register *read* :readout *detectors*) *target*))  ; => 0.9895751
(sampled-fidelity *read* *target* :readout *detectors*)  ; => 199743/200000, 93253/1000000
```

The state that was sent is the Bell state itself, so the true fidelity is 1.

**The bound knows that the model has errors too.** It adds what chance did to the model, and half of the *chance* goes to each. So it is larger than that of counts that are right as they are, and the runs for the model should be as many as those of the samples.

**`:readout` or `:empty`, never both.** For a step both take errors of reading back, and with both it would be done twice, so that is an error. Without errors of preparing they agree. `:empty` also turns those of preparing into a [change of view](measured-noise.md#errors-of-preparing-and-measuring), and `:readout` takes them for errors of reading.
For states and for programs there is only `:readout`, since preparing the state is the question. Neither goes with `:faithful`.

From simulated samples with fixed seeds. *N* is the runs along each setting, or of each prepared state, and the same for each list of bits in the model. The distance is that of the state or process from the true one:

| What, and its detectors | N | As it was read | Corrected | Bound |
| --- | ---: | ---: | ---: | ---: |
| Bell state, 0 read as 1 in 2%, 1 as 0 in 6% | 500 | 0.056 | 0.030 | 0.86 |
| | 5,000 | 0.122 | 0.011 | 0.30 |
| | 50,000 | 0.120 | 0.003 | 0.093 |
| Bell state, 1 lost in 20% | 500 | 0.116 | 0.023 | 0.99 |
| | 5,000 | 0.105 | 0.009 | 0.33 |
| | 50,000 | 0.104 | 0.004 | 0.11 |
| H, depolarized by 1/50, the detectors of the first row, `:readout` | 500 | 0.072 | 0.028 | 0.47 |
| | 5,000 | 0.059 | 0.012 | 0.15 |
| | 50,000 | 0.062 | 0.002 | 0.045 |
| The same with `:empty` | 500 | 0.072 | 0.038 | says nothing |
| | 5,000 | 0.059 | 0.011 | 0.21 |
| | 50,000 | 0.062 | 0.004 | 0.057 |

### `readout-model-parts` *readout*

The groups, each as a cons of the list of its qubits and a matrix. The entry in the row *i* and the column *j* is the share of the runs with the bits *j* in which *i* was found, both read as binary numbers, the first qubit first. When the detectors lose runs, the last row is the share that was lost.

```lisp
(mapcar (lambda (part) (cons (car part) (aref (cdr part) 1 0))) (readout-model-parts *detectors*))  ; => (((0) . 1/50) ((1) . 47/2500))
```

### `corrected-mean` *counts readout qubits* `&key` *chance*

The mean of the product of the bits of the list *qubits*, as signs, 1 for the bit 0 and −1 for 1, in the state before the detectors, and a bound on how far off it is. *counts* is what was found in one setting: a context, or a list as `sample-runs` returns it. It works for any number of qubits, as long as the groups are small, and it is the number to take
when a program ends in a mean.

```lisp
(defparameter *last* (sample-runs (make-quantum-register 2 :seed 9) (append *bell* (list (list *detector* 0) (list *detector* 1))) '(0 1) 5000))

(corrected-mean *last* *detectors* '(0 1))  ; => 27769503/28207199, 6757/40000
```

As they were read, such counts have the mean 0.85, and the true one is 1. A corrected mean can be above 1 or below −1.

### `corrected-shares` *counts readout*

The share of each list of bits before the detectors, for 12 qubits at most. **These are no probabilities:** a share can be below 0, because of chance. They are the numbers that give every mean right. So they are no counts either, and `make-sample-context` refuses them: give `:readout` instead, which knows how far off they can be.

```lisp
(mapcar (lambda (entry) (cons (car entry) (float (cdr entry)))) (corrected-shares *last* *detectors*))
;; => ((#*00 . 0.49867436) (#*01 . 0.008335744) (#*10 . -5.7715765e-4) (#*11 . 0.49356705))
```

### `readout-model-excess` *readout contexts* `&key` *chance*

Are the groups of the model really read apart? Detectors can disturb each other, and a model of single qubits then corrects in the wrong direction. This compares the mean of each product of bits in two groups with what the model says, for each list that was prepared, and returns the largest difference over what chance allows.
**Above 1 the groups are not apart,** but for the *chance*. The second value is the list of the qubits where the difference is largest. Put them into one group then. Below 1 says only that these runs don't show it.

```lisp
(defun paired-readings (number)
  "Readings of two qubits that are both read wrong together in 1 of 20 runs, NUMBER of each list of bits."
  (let ((together (make-quantum-operation '((19/20 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1))) (1/20 . #2A((0 0 0 1) (0 0 1 0) (0 1 0 0) (1 0 0 0)))))))
    (list (make-sample-context
           '(:z :z :z :z)
           (loop for (first second) in '((0 0) (0 1) (1 0) (1 1))
                 for seed from 200
                 append (loop for (found . times) in (sample-runs (make-quantum-register 2 :seed seed)
                                                                  (append (prepared-quantum-circuit '(:z :z) (list first second)) (list (list together 0 1)))
                                                                  '(0 1) number)
                              collect (cons (concatenate 'bit-vector (list first second) found) times)))))))

(defparameter *paired* (paired-readings 10000))
(readout-model-excess (sampled-readout *paired*) *paired*)  ; => 906777/500000, (0 1)
(readout-model-excess (sampled-readout *paired* :groups '((0 1))) *paired*)  ; => 0, NIL
```

**What no model here can do:** tell errors of reading from errors of preparing the bits, find errors that depend on what was measured before, or follow detectors that drift. All of this is from simulated samples.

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
9. **A lost run is one more result.** A share or a mean is taken of all runs that were started, and a lost one adds 0. So the means are linear in the chances still, and each bound above holds with two changes. The numbers that a run adds now have 0 among them. And a product that is 1 on all measured qubits has to be found as well, as
   it says how often a run gets through: it adds to *s* a quarter of what another product in its settings does, since a run adds 0 or 1 in place of −1 or 1. ∎
10. **How often each state gets through is kept as it was found.** It is a matrix Q on the qubits before the process: 2ⁿ times the part of the Choi state there. All settings show it together, so it is known far better than the rest. Its eigenvalues are brought between 0 and 1, and the process is the nearest one with this Q, by Dykstra's rule as in step 5.
    *The cut at 1 matters* when counts are corrected by a model that isn't quite right: with one that says too many runs were lost, more would have got through than were started. Left for the last step, which divides every outcome by the same number, the surplus of one state would take runs from all others.
    Asking only for Q ≤ 1, as Knee and others do, adds runs: cutting off negative eigenvalues makes the trace larger, and nothing takes that back. The last step divides by a number a little above 1 where Q would be above 1, so the process is one exactly.
11. **The bound of a process that loses runs** is T + *h*/2, where *h* is how far off the share can be that gets through from the even mixture. *Why:* let Δ be the difference of the two states of Bell pairs. The probability of an event changes by the sum of the positive eigenvalues of Δ at most, or by that of the negative ones. The larger of the two
    is (‖Δ‖₁ + |tr Δ|)/2. Here T is at least ‖Δ‖₁/2 by the proof in [measured noise](measured-noise.md#why-the-bounds-hold), which doesn't ask for the trace 0, and |tr Δ| ≤ *h*. ∎ *h* is what the process itself differs from the counts, and Hoeffding's inequality for these. For a step that forgets its state, and one that loses runs as well, the bound is exact, so *h* can't be left out.
    In a program one use changes a probability by 2ⁿ times as much at most, since what comes before it and after it makes another event of the Bell pairs out of the one that is looked at. So the rule of measured noise adds these bounds up as well. ∎
    *For a result with the probability* P *the state is off by 2B/P at most.* For probabilities *a* and P that are each off by B, *a*/P is off by B/P, and by B/P again because of P. ∎
12. **Counts are corrected by the inverse.** For a group of qubits let Λ have in its column *j* the chances of what is found for the bits *j*. Let *f* give a number to each *j*. With *g* = *f* Λ⁻¹, which gives one to each result, the mean of *g* over what is found is that of *f* over what was there, for any state. ∎ For several groups *g* is a product. With a
    row for lost runs Λ isn't square. The library takes the inverse of its other rows, so that a lost run has the number 0. So a corrected mean is a mean of numbers in a known range still, and the bounds from Hoeffding's and McDiarmid's inequalities hold with this range in place of 2. The ends of the range are products of those of the groups.
13. **How far off that is when Λ was found from counts.** Let M be the runs of the prepared bits with the fewest. *No event in any column of any group is off by more than* t = √(ln(K/δ)/(2M)), *but with the chance* δ, where K counts the events: 2ʳ − 2 for each column of a matrix with *r* rows, added up. *Why:* this is Hoeffding's inequality in one direction for each event but the impossible and the
    sure one, and the other direction is that of the opposite event. ∎ *Then the mean of a product of bits is off by Π(1 + w t) − 1 at most, for any state.* The product goes over the groups, and *w* is the difference of the largest and the smallest number of *g* in each, with 0 among them when runs get lost, for the bits of the product in that group. *Why:* in the
    column *j* the found Λ̂ gives *g* the mean *f*(*j*) exactly, which is 1 or −1. The true one gives it a mean that differs by *w* times the largest difference of an event at most, so by *w t*. The groups are apart, so the mean for one list of bits is a product of such numbers. It is off by at most what the product becomes when all errors add up. A state only mixes these lists. ∎
    For one qubit alone K is 4.
14. **The bound of a corrected mean** is *w* √(ln(4/δ)/(2N)) for its N runs, plus that of step 13 with half of the chance. ∎ The bound of a corrected fidelity adds to the sum in step 2 or 3 the bounds of step 13, each times the number with which its product counts.
15. **The bound of a corrected state or process.** Let *b*(S) be the bound of step 13 for the set S of qubits. Each S has 3^|S| products of x, y and z, so the vector of all means is off by *e* = √(Σ 3^|S| *b*(S)²) at most, and *f* in the bound T becomes *f* + *e*. *For a process it is the same.* Take the row of a product A of what is measured. What Λ does to it is the
    mean of a matrix E in the state before the process, with ‖E‖ ≤ *b*(S), since step 13 holds for any state. The row of errors has the squares tr(E B)²/4ⁿ, for the products B before the process, and they add up to tr(E²)/2ⁿ ≤ *b*(S)². ∎ That takes the prepared states to be right, as the view of [measured noise](measured-noise.md#errors-of-preparing-and-measuring) doesn't.
16. **Are two groups apart?** The mean of a product of bits of both is then the product of the two means. By step 13 each of these is off by 2*t* at most, and by Hoeffding's inequality the mean that was found is off by √(2 ln(2*m*/δ)/N) for *m* comparisons. Each half gets half of the chance. ∎
17. **Another state can be likelier only by so much.** Let result *j* have been found N*ⱼ* times of N, and have the chance *pⱼ* = tr(E*ⱼ* C) in the state or process C. Let R = Σ N*ⱼ* E*ⱼ*/(N *pⱼ*). Then the logarithm of the likelihood, Σ N*ⱼ* ln *pⱼ*, is at most N (tr(R C′) − 1) larger for any other C′. *Why:* ln *x* ≤ *x* − 1, for *x* = *p′ⱼ*/*pⱼ*. ∎
    *Let Y be a Hermitian matrix on the qubits before the process, with the trace* 2ⁿ(1 + *m*). *When R ≤ Y ⊗ 1, no other is likelier by more than the factor* e^(N*m*). *Why:* C′ leaves the even mixture before it, so tr(R C′) is at most the trace of Y over 2ⁿ. ∎ For a state Y is the number 1 + *m*. When runs get lost, C has a second part, for what the process
    loses, on the qubits before it alone. Its R is the sum over the lost runs of each prepared state, and has to be at most Y as well. The library stops when elimination shows this for some Y with N*m* ≤ 1/20.
18. **Where the search goes.** Let *D* be the size of C, and with lost runs that of both parts together. For a number *k* let Φ be 2ᵏ Σ N*ⱼ* ln *pⱼ*/N + ln det C, with the determinants of both parts. It is concave, more so than the likelihood, and falls without end towards the edge of the states. So it has one top, and that is inside. *There no other is likelier by more than the factor* e^(N*D*/2ᵏ).
    *Why:* at the top the slope is a matrix that acts before the process alone: 2ᵏR + C⁻¹ = Z ⊗ 1, and for the second part the same with the same Z. So R ≤ Y ⊗ 1 for Y = Z/2ᵏ. The trace with C gives tr Z/2ⁿ = 2ᵏ + *D*, as tr(R C) = 1. Step 17 does the rest. ∎ The library raises *k* by 4 at a time, to the first for which N*D*/2ᵏ is less than 1/40.
19. **Each step goes up, and the search ends.** Write C = F F\*, and a step as F (1 + *t*X) F\* with a Hermitian X that leaves 0 before the process. Let G be the slope of Φ in X, and *l*² what the second derivative of −Φ makes of X: |X|², from the determinant, and 2ᵏ Σ N*ⱼ* *uⱼ*²/N, where *uⱼ* is the share by which *pⱼ* changes. *For Newton's X, or what the method of conjugate gradients has of it after any
    round, Φ grows by* *l* − ln(1 + *l*) *at least when* *t* = 1/(1 + *l*). *Why:* F\*E*ⱼ*F is not below 0, so no |*uⱼ*| is above the largest size of an eigenvalue of X, which is at most |X| ≤ *l*. So the third derivative is at most 2*l* times the second all along, as for the functions that Nesterov and Nemirovskii call self-concordant. The slope along X is *l*² for each such X. Then Φ grows by *t l*² + *t l* + ln(1 − *t l*) at least. ∎
    A longer step is taken only when Φ still grows there, by its slope, and the whole one when *l* < 1/4, for which the same formula is above 0. *It ends:* the conjugate gradients stop when what is left of G is no longer than 1/2, or *l*/2 if that is more. The second derivative is at least |X|² and at most (1 + 2ᵏ)|X|². So as long as |G| > 1/2, each round raises Φ by more than some fixed number, and Φ has a top.
    When |G| ≤ 1/2, then F\*(2ᵏR − Z ⊗ 1)F = G − 1 is below 0, and tr Z/2ⁿ is at most 2ᵏ + *D* + √*D*/2. So step 17 holds with N*m* ≤ 3/2 N*D*/2ᵏ, which is less than 1/20. ∎ *That is for exact numbers.* The library rounds to 96 binary digits or more, so it takes none of this on trust. It works out Z, and shows by elimination that the differences in step 17 have no eigenvalue below 0. Only then it stops.
    *Rounding the result* makes the logarithm fall by Σ N*ⱼ* (*pⱼ*/*p′ⱼ* − 1) at most, as ln *x* ≤ *x* − 1. The library takes the first number of digits for which that sum is at most 1/25. What is left to 1/20 is for the 48 digits of C itself: they cost N‖Y‖ times the trace norm of what they cut off, which is less than 1/100 for 10⁹ runs. ∎ A process gets 40 digits at most. For a CNOT with a turn the sum was then 0.004, 0.014 and 0.043 with 3 · 10⁹, 10¹⁰ and 3 · 10¹⁰ runs in all, and the last is too much.
    Řeháček and others find the likeliest state by steps C → R C R, and Anis and Lvovsky a process in a similar way. These are simpler. But they can go around in a circle, as the first show, and then a step has to be made smaller. An earlier form of the search here did that, and with a million runs or more it mostly hadn't arrived after 2,000 rounds.
20. **The bounds of the likeliest** are those of any other estimate: steps 2, 3 and 5 of [states from samples](samples.md#why-the-bounds-hold) with the result for S, and step 6 here. They compare it with what the samples show, whatever led to it. A state has one way more, as with `state-samples-bound`: the bound of the state with the smallest one, plus the trace distance from there. ∎
21. **Each axis has an exact gate.** For a unit vector *v* let V be X, Y and Z times its numbers, added up. Then (Z + V) V = Z (Z + V). *Why:* both are 1 + Z V, since V² = Z² = 1. ∎ And (Z + V)² is the number 2 + 2*v*₃. So (Z + V)/√(2 + 2*v*₃) is a gate that takes V to Z. For *v* = −z it would be 0, and X does it. A gate may be given without its root, so its numbers are rational.
22. **Other axes, by least squares.** Write the axes of a qubit as the rows of a matrix M. The weights are the rows of (MᵗM)⁻¹Mᵗ, which give back x, y and z, as weights times M is 1. For states the rows are (1, *v*), so that there are four columns. The weights of several qubits are products. So each mean is a sum of shares times weights, and right on average. *f* in T is √*s* (1 + √(2 ln(1/δ))) again,
    where *s* is the sum over all runs of |*g*|², for what one run adds to F. *Why:* the runs are independent, so the mean of |F − F₀|² is at most that sum. Another result of one run moves F by 2|*g*| at most, as its bits only change signs, so McDiarmid's inequality gives the factor. ∎ For x, y and z and all six states *s* is the one of before. The bound by the largest eigenvalue was proved for these alone,
    so it isn't used for others.
23. **Errors of reading, with other axes.** A mean for a set S of qubits is a sum over settings, each off by *b*(S) at most. So it is off by *b*(S) times the sum of the sizes of the weights, which is a product over the qubits. In step 15, 3^|S| becomes the sum of the squares of these products. ∎ The prepared states don't matter for it: what is found wrong in one setting is the mean of one matrix E in
    each of them, and the weights give back the products of that E.

**States and processes share their code.** What samples show is one object, and a process adds to it only what is left *before*. Two steps have a method for each, and all else is the same.

## Experiments

- *Which settings matter?* Take the W state, `fidelity-axes` of it, and leave one setting out.
- *A gate that goes too far.* Put a turn by a small angle after a gate. The fidelity falls with the square of the angle, and the distance with the angle itself.
- *Is it worth all settings?* Give `sampled-fidelity` the same number of runs along all settings, and along those of `fidelity-axes`. Which bound is smaller?
- *Lose runs on purpose.* Put a filter into the step, and see which fidelity the samples of the runs that got through show.
- *Which detector is the worst?* Make a readout model of a few qubits with other errors each, and look where the bound of `corrected-mean` comes from.
- *Is it likelier?* Work out the probability of some counts for the nearest state and for the likeliest one.
- *How few states?* Take four states that are nearly in a plane, and see what happens to the bound.
- *Correct too much.* Give `corrected-mean` a model of single qubits for a pair that is read wrong together. Is it nearer than the mean as it was read?

## Sources

Read as arXiv texts, in the parts that are named. For one of them the journal's text was compared.

- T. Surawy-Stepney, J. Kahn, R. Kueng and M. Guţă, Projected least-squares quantum process tomography, [arXiv 2107.01060v2](https://arxiv.org/abs/2107.01060v2), sections 2 to 5 and 9: the nearest process, and step 7. [*Quantum* 6, 844 (2022)](https://quantum-journal.org/papers/q-2022-10-20-844/) has the same text as v2. Both have a slip in theorem 3, N in front of
  the exponential where the dimension belongs. The later formulas have it right.
- G. C. Knee, E. Bolduc, J. Leach and E. M. Gauger, Quantum process tomography via completely positive and trace-preserving projection, [arXiv 1803.10062v2](https://arxiv.org/abs/1803.10062v2), appendices B and C: going to each condition in turn, and processes that lose runs. *Phys. Rev. A* 98, 062336 (2018). v2 is later than the journal, and whether they match isn't settled.
- J. Řeháček, Z. Hradil, E. Knill and A. I. Lvovsky, Diluted maximum-likelihood algorithm for quantum tomography, [arXiv quant-ph/0611244v2](https://arxiv.org/abs/quant-ph/0611244v2), sections II to IV: another iteration for states, where it fails, and smaller steps. *Phys. Rev. A* 75, 042108 (2007). Not compared.
- A. Anis and A. I. Lvovsky, Maximum-likelihood coherent-state quantum process tomography, [arXiv 1204.5936v2](https://arxiv.org/abs/1204.5936v2), section 2: another iteration for processes, and loss as one more result. *New J. Phys.* 14, 105021 (2012). Not compared. Steps 17 to 19 here were worked out for this library. That such a barrier and damped steps of Newton's method lead to the top is known from convex programming (Nesterov and Nemirovskii, *Interior-Point Polynomial Algorithms in Convex Programming*, SIAM, 1994, which wasn't looked up for this page).
- M. A. Nielsen, A simple formula for the average gate fidelity of a quantum dynamical operation, [arXiv quant-ph/0205035v2](https://arxiv.org/abs/quant-ph/0205035v2). *Phys. Lett. A* 303, 249 (2002). Not compared.
- I. Bongioanni and others, Experimental quantum process tomography of non trace-preserving maps, [arXiv 1008.5334v1](https://arxiv.org/abs/1008.5334v1), section II: fidelities of processes that lose runs. *Phys. Rev. A* 82, 042307 (2010). Not compared.
- S. T. Flammia and Y.-K. Liu, Direct fidelity estimation from few Pauli measurements, [arXiv 1104.4695v3](https://arxiv.org/abs/1104.4695v3), the first pages: a fidelity from a part of the products. *Phys. Rev. Lett.* 106, 230501 (2011). Not compared.

- F. B. Maciejewski, Z. Zimborás and M. Oszmaniec, Mitigation of readout noise in near-term quantum devices by classical post-processing based on detector tomography, [arXiv 1907.08518v2](https://arxiv.org/abs/1907.08518v2), parts of sections 3 and 4: correcting by the inverse matrix. [*Quantum* 4, 257 (2020)](https://quantum-journal.org/papers/q-2020-04-24-257/) has the same text. The bounds here are our own.

The inequalities of Hoeffding, Maurer and Pontil, and McDiarmid are those of [states from samples](samples.md#sources).
