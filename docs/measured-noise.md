# Measured noise

Package: `blackfire/noise`, in the system `open-blackfire`.

[Noise by name](noise.md#noise-by-name) is an operation that a program names, with a chance that somebody chose. Measured noise is what a machine
showed. This page has three things: noise as an object, for a few qubits or for a whole system; a way to find it from samples; and
`quantum-chaotic`, the functor of PROTOCOL-PHI that takes a function and returns the same function with the noise of the system in it.

The functor adds measured noise. Its name makes no claim that the system is chaotic.

**What the evidence is.** Every number on this page that is about samples comes from simulated ones, whose errors are the same in each run. Nothing here was tried on hardware, where
errors drift. Noise on up to 3 qubits comes with [a proved bound](#why-the-bounds-hold). [The noise of a whole system](#a-whole-system-from-samples) that is found from samples has **no proved bound**, only a check that can refute it.

- [Quick start](#quick-start)
- [Operators on their own qubits, and on the whole system](#operators-on-their-own-qubits-and-on-the-whole-system)
- [The functor](#the-functor)
- [The noise of a system](#the-noise-of-a-system)
- [Steps](#steps)
- [Noise as an object](#noise-as-an-object)
- [Noise from samples](#noise-from-samples)
- [Errors of preparing and measuring](#errors-of-preparing-and-measuring)
- [A whole system from samples](#a-whole-system-from-samples)
- [Noise of another machine](#noise-of-another-machine)
- [What it costs](#what-it-costs)
- [Why the bounds hold](#why-the-bounds-hold)
- [Experiments](#experiments)
- [Sources](#sources)

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-noise-models
  (:use #:cl #:protocol-phi #:blackfire/system #:blackfire/quantum-register #:blackfire/samples #:blackfire/noise)
  (:shadowing-import-from #:blackfire/quantum-register #:quantum-operation)
  (:import-from #:hyperlattices #:density-matrix #:exact-float #:exact-sum))

(in-package #:my-noise-models)
```

A system of two qubits. After each step every qubit loses energy, and a CNOT has errors of its own:

```lisp
(defparameter *noise*
  (make-noise-model :each '(:damp 9/25) :gates '((:cnot :depolarize 1/50))))

(defun bell-pair (system)
  "Make a Bell pair."
  (h system 0)
  (cnot system 0 1))

(defun state (system)
  "The density matrix of SYSTEM."
  (density-matrix (quantum-register-hyperlattice system)))

(defparameter *system* (make-virtual-quantum-system 2 :noise *noise*))
(funcall (quantum-chaotic #'h 'virtual-quantum-system) *system* 0)
(state *system*)
;; => #2A((17/25 0 2/5 0) (0 0 0 0) (2/5 0 8/25 0) (0 0 0 0))
```

The gates of the system stay exact. Only what `quantum-chaotic` returns has the noise:

```lisp
(function-quantum-circuit *system* #'bell-pair)  ; => ((:H 0) (:CNOT 0 1))
(length (function-quantum-circuit *system* (quantum-chaotic #'bell-pair 'virtual-quantum-system)))  ; => 8
```

These are the two gates, damping of both qubits after each, and what the CNOT adds on its two qubits.

## Operators on their own qubits, and on the whole system

An operator acts on the qubits that it is given. What happens meanwhile to the others is a property of the machine and not of the operator. So
there are two questions, and they have two answers:

- *What does a noisy gate do?* It does the gate, and then what the system's noise does to the qubits of this gate. That is a **noisy operator**.
- *What happens to the machine while it does the gate?* The gate is done, and all qubits have their noise, those that wait included. That is an **operator on a noisy system**.

| | Its own qubits | Qubits that wait |
| --- | --- | --- |
| A gate, or noise by name such as `(:damp 0 19/100)` | yes | never |
| `(quantum-chaotic #'h)` | the gate, and what the system's noise does to these qubits | never |
| `(quantum-chaotic #'h 'virtual-quantum-system)` | the same | the system's noise |

**When they agree.** *If no qubit waits in any step, and each part of the noise lies on the qubits of one gate of the step, both give the same state, exactly.* Each part then belongs to one gate,
and both forms do it whole. Parts of different gates act on different qubits, so their order doesn't matter, and those of one gate keep theirs. ∎

**When they differ.** These numbers are exact.

*A qubit waits.* A Bell pair stands beside a third qubit, which gets an X. Phases flip with the chance 1/20:

```lisp
(defun bell-chance (system)
  "Undo the Bell pair on qubits 0 and 1, and return the exact probability that it was one."
  (cnot system 0 1)
  (h system 0)
  (let ((state (state system)))
    (exact-sum (aref state 0 0) (aref state 1 1))))

(defun x-beside-a-pair (noisy-x)
  "The probability that a Bell pair survives NOISY-X on a third qubit."
  (let ((system (make-virtual-quantum-system 3 :noise (make-noise-model :each '(:phase-flip 1/20)))))
    (bell-pair system)
    (funcall noisy-x system 2)
    (bell-chance system)))

(x-beside-a-pair (quantum-chaotic #'x))                          ; => 1
(x-beside-a-pair (quantum-chaotic #'x 'virtual-quantum-system))  ; => 181/200
```

*Noise is shared.* When both qubits of a pair flip together, the pair stays as it is. When each flips by itself, it breaks with the chance 9/50. One
qubit alone has the same noise in both, so noise that is given gate by gate can't tell them apart:

```lisp
(defparameter *both-flip*
  (make-noise-map '((9/10 . #2A((1 0 0 0) (0 1 0 0) (0 0 1 0) (0 0 0 1)))
                    (1/10 . #2A((0 0 0 1) (0 0 1 0) (0 1 0 0) (1 0 0 0))))))

(defun broken (model)
  "The probability that a pair which a noisy CNOT made has two different bits."
  (let ((system (make-virtual-quantum-system 2 :noise model)))
    (h system 0)
    (funcall (quantum-chaotic #'cnot 'virtual-quantum-system) system 0 1)
    (let ((state (state system)))
      (exact-sum (aref state 1 1) (aref state 2 2)))))

(broken (make-noise-model :parts (list (list *both-flip* 0 1))))  ; => 0
(broken (make-noise-model :each '(:bit-flip 1/10)))               ; => 9/50
```

*It adds up.* A GHZ state made with one CNOT after another, with damping by 79/1600. The longer the program, the longer the first qubits wait:

```lisp
(defun equal-bits (count &rest signature)
  "The probability that all bits of a noisy GHZ state on COUNT qubits are equal."
  (let ((system (make-virtual-quantum-system count :noise (make-noise-model :each '(:damp 79/1600)))))
    (funcall (apply #'quantum-chaotic
                    (lambda (system)
                      (h system 0)
                      (loop for qubit from 1 below count do (cnot system (1- qubit) qubit)))
                    signature)
             system)
    (let ((state (state system))
          (last (1- (expt 2 count))))
      (/ (round (* 1000 (exact-float (exact-sum (aref state 0 0) (aref state last last))))) 1000d0))))

(loop for count in '(2 3 5)
      collect (list count (equal-bits count) (equal-bits count 'virtual-quantum-system)))
;; => ((2 0.955d0 0.955d0) (3 0.914d0 0.896d0) (5 0.843d0 0.764d0))
```

**Which one to use.** For a program on a machine, use the signature. Without it the result is right for one gate by itself, or for a machine whose qubits lose nothing while they wait.

## The functor

### `(quantum-chaotic` *function* `&optional` *signature*`)`

The function of PROTOCOL-PHI, with a method for any function of a virtual quantum system. It returns a function that takes the same arguments. Nothing happens to a system
yet, and no noise is needed at that time: the noise is that of the system which the result is called with.

*function* is a gate's generic function, or a program of your own that takes a system first. *signature* says which method of it is meant: the class of the system or its name, or
a list of classes for the first arguments, as `find-method` takes them, such as `(virtual-quantum-system t)`. The class alone is enough for every gate of PROTOCOL-PHI, since they are specialized on
the system only.

| | Without a signature | With one |
| --- | --- | --- |
| The result is | a noisy operator | an operator on a noisy system |
| Noise on | the qubits of each gate, after it | all qubits, after each [step](#steps) |
| Shared noise that reaches out of the gate | what it does to the gate's qubits, with the others in the even mixture | all of it |

What is checked, and when:

- *At once:* the signature names classes, the first of which is a class of quantum systems. A generic function has a method for them, its own or an inherited one. The function has no noise of this kind already. A plain
  function has no methods, so nothing more can be said of it.
- *When the result is called:* the system is an instance of the class or of a subclass, and it has noise.

Everything else is an `operation-error`, and the state stays as it was:

```lisp
(quantum-chaotic #'h 'no-such-class)
;; signals OPERATION-ERROR: The quantum register refused NO-SUCH-CLASS: a signature is a class of quantum systems, or a list of classes that begins with one
(handler-case (funcall (quantum-chaotic #'h) (make-virtual-quantum-system 1) 0)
  (operation-error (refusal) (operation-error-reason refusal)))
;; => "it has no noise: make it with :NOISE and a model of MAKE-NOISE-MODEL"
```

A subclass gets its own method and its own noise by ordinary dispatch. The signature says what a system must be at least, and never forces an inherited method on it.

**With the other functors:**

| Call | Result |
| --- | --- |
| `(quantum-chaotic (adjoint #'f) …)`, and the same with `controlled` and `hermitian` | the undone, controlled or Hermitian program with noise. A gate with its controls is one gate |
| `(quantum-chaotic (doubled #'f) …)` | noise on each of the two copies. That is another thing than the noisy program doubled |
| `(adjoint (quantum-chaotic #'f …))` | an error. Nothing undoes noise |
| `(controlled (quantum-chaotic #'f …))`, `hermitian` | an error. Noise doesn't say [what it does with a control](noise.md#no-controls-on-noise) |
| `(doubled (quantum-chaotic #'f …))` | an error. The [one matrix](#noise-map-matrix-noise-map) of the noisy program is what holds both copies |
| `(quantum-chaotic (quantum-chaotic #'f …) …)` | an error. It has the noise already |

Noise that a program has by itself stays, and gets no more. For many runs, take the noisy program [as a quantum circuit](system.md#a-program-as-a-quantum-circuit) to `sample-runs`:

```lisp
(defparameter *system* (make-virtual-quantum-system 2 :noise *noise* :seed 1))
(sample-runs *system*
             (function-quantum-circuit *system* (quantum-chaotic #'bell-pair 'virtual-quantum-system))
             '(0 1) 1000)
;; => ((#*00 . 700) (#*01 . 82) (#*10 . 86) (#*11 . 132))
```

## The noise of a system

### `noise-model`

The class of the noise of a whole system. One matrix for *n* qubits would have 16ⁿ entries. So a model is a list of *parts*, each of them noise on one qubit or a few.
Parts can overlap, so that neighbors can share noise, and they are done in their order.

### `make-noise-model` `&key` *each parts gates steps*

- *each* is noise on one qubit, which every qubit has after each step.
- *parts* is a list of operations with noise, such as `(:bit-flip 0 1/100)`, or `(*both-flip* 1 2)` for a [noise map](#noise-as-an-object). They come after *each*.
- *gates* is a list of conses `(key . noise)`: what a gate adds on its own qubits, before all that. A key is a gate's name with its qubits, such as `(:cnot 2 3)`, its name, or a number of qubits. The
  first of these three kinds that fits counts. The noise has as many qubits as the gate, or it has one and is then on each of them.
- *steps* is the rule by which a program is cut into [steps](#steps).

All noise is as [`make-noise-map`](#make-noise-map-noise-key-bound-chance) takes it. A model may say that there is none: `(make-noise-model)`.

### `noise-model-parts` *model qubits*

What the model does to a system of that many qubits after a step, but for what gates add: a list of operations in their order.

```lisp
(mapcar #'rest (noise-model-parts (make-noise-model :each '(:damp 9/25) :parts (list (list *both-flip* 0 1))) 3))
;; => ((0) (1) (2) (0 1))
```

### `move-noise-model` *model qubits*

The same model on other qubits: the one at place *k* in the list *qubits* stands for the qubit *k*. See [noise of another machine](#noise-of-another-machine).

### `system-noise` *system*

The model of a system, which `quantum-chaotic` asks for when its result is called. `make-virtual-quantum-system` takes it as `:noise`. A class of your own can give the
same noise to all its systems, by `:default-initargs` or by a method here:

```lisp
(defclass my-machine (virtual-quantum-system)
  ()
  (:metaclass blackfire-class)
  (:documentation "Systems with the noise of my machine."))

(defmethod system-noise ((system my-machine))
  "Damping of each qubit."
  (make-noise-model :each '(:damp 9/25)))

(defparameter *machine* (make-instance 'my-machine :start 1))
(x *machine* 0)
(funcall (quantum-chaotic #'id 'my-machine) *machine* 0)
(state *machine*)  ; => #2A((9/25 0) (0 16/25))
```

A system without noise signals an `operation-error`.

## Steps

A program is a flat list of operations. A **step** is a set of gates that share no qubit, and the noise of a system comes after each.

### `quantum-circuit-steps` *quantum-circuit qubits*

The operations of the list *quantum-circuit* as a list of steps. Each gate goes in the first step after everything that its qubits had before. So there are as few steps as the longest chain of
gates that share qubits, and without noise the state is the same. Noise that is in the list already takes no step, and goes with the last gate before it.

```lisp
(quantum-circuit-steps '((:h 0) (:cnot 0 1) (:h 2) (:damp 2 9/25) (:h 3) (:cnot 2 3)) 4)
;; => (((:H 0) (:H 2) (:DAMP 2 9/25) (:H 3)) ((:CNOT 0 1) (:CNOT 2 3)))
```

**The rule belongs to the noise.** With one gate in a step these six operations would take five steps in place of two, and have more than twice the noise. So a model holds the rule, as its *steps*: `:earliest`
is this one, `:one-by-one` has one gate in each step, and a function of your own takes the list and the number of qubits and returns the steps. They must have the same operations, in the same order on each qubit.

**Wrap a program once, as a whole.** *F and then G, each wrapped with a signature, give the same as both wrapped at once if no gate of G goes into a step of F,* since the steps are then the same. When one
does, there are fewer steps in the whole than in the pieces, and less noise. Without a signature, or with one gate in a step, the pieces always give the same as the whole.

## Noise as an object

![Hasse diagram of four classes: GATE and QUANTUM-PROCESS are under QUANTUM-OPERATION, and NOISE-MAP is under QUANTUM-PROCESS](assets/images/hasse/noise.svg)

### `noise-map`

The class of noise on some qubits, under [`quantum-process`](tomography.md#quantum-process), which is under [`quantum-operation`](noise.md#quantum-operations-as-objects). So an instance is an operation in every quantum circuit, as in `(noise 0 1)`. It is never a gate, even when
only one thing can happen, as for a turn that goes too far: it takes no step, and nothing undoes it. A `quantum-process` that isn't noise by itself, such as a gate with its noise, takes a step. The functions below take both, and `compose-noise-maps` returns one that takes a step when
one of its arguments does.

### `make-noise-map` *noise* `&key` *bound chance*

*noise* is one of these:

- a name with its parameters, such as `(:damp 19/100)`, or `(:depolarize 1/50 2)` for two qubits
- a list of outcomes, as [`make-quantum-operation`](noise.md#make-quantum-operation-outcomes) takes it
- a quantum operation, or a gate, such as a small turn that a machine adds
- the [one matrix](#noise-map-matrix-noise-map) of the noise, on up to 4 qubits

*bound* and *chance* are for noise that somebody measured elsewhere, and are what [`noise-map-bound`](#noise-map-bound-noise-map) returns. All numbers are exact. What isn't noise is refused:

```lisp
(make-noise-map #2A((1 0 0 0) (0 0 1 0) (0 1 0 0) (0 0 0 1)))
;; signals OPERATION-ERROR: The quantum register refused #2A((1 0 0 0) (0 0 1 0) (0 1 0 0) (0 0 0 1)): it is the matrix of no noise: no outcomes have it
```

That matrix exchanges the rows and columns of a state, which keeps every state of one qubit a state, but not one half of a Bell pair.

### `noise-map-matrix` *noise-map*

Noise takes the state R to Σ *w* K R K\*, over its outcomes. Take the entries of R row by row as one vector. Then noise is one matrix, Σ *w* K ⊗ K̄, with K̄ the complex conjugate of K. This is equation 4.5 of Wood, Biamonte and Cory. For
a gate U it is U ⊗ Ū, which is what [`doubled`](system.md#doubled) does.

```lisp
(noise-map-matrix (make-noise-map '(:damp 9/25)))
;; => #2A((1 0 0 9/25) (0 4/5 0 0) (0 0 4/5 0) (0 0 0 16/25))
```

It has 16ⁿ entries for *n* qubits, 65,536 for 4, which are the most.

**It is what to compare.** Two lists of outcomes can be the same noise. A phase flip half of the time does what a measurement does that nobody reads:

```lisp
(noise-maps-equal-p (make-noise-map '(:phase-flip 1/2))
                    (make-noise-map '((1 . #2A((1 0) (0 0))) (1 . #2A((0 0) (0 1))))))
;; => T
```

**It stretches some vectors,** when noise moves the even mixture, as damping and resets do. So it is no gate, and can't run on a state beside its conjugate as `doubled` does.

### `noise-maps-equal-p` *first second*

True when both do the same to every state, exactly.

### `compose-noise-maps` *first* `&rest` *more*

The noise map that does *first*, and then each of *more*. Its outcomes are found from the matrix, 4ⁿ at most.

### `noise-map-distance` *first second*

A rational that the trace distance of the states that both leave of Bell pairs, of which they act on one half each, is not above. A program with one in place of the other, once, gives no probability that is
off by more than 2ⁿ times that.

```lisp
(noise-map-distance (make-noise-map '(:damp 9/25)) (make-noise-map '(:damp 79/1600)))
;; => 50421/200000
```

### `quantum-circuit-noise-map` *quantum-circuit qubits*

What a whole quantum circuit does to up to 3 qubits, with its gates and its noise, as one noise map. So two noisy programs can be compared for every state at once:

```lisp
(noise-maps-equal-p (quantum-circuit-noise-map '((:x 0) (:phase-flip 0 1/5) (:x 0)) 1)
                    (make-noise-map '(:phase-flip 1/5)))
;; => T
```

### `noise-map-bound` *noise-map*

How far the noise can be from the true one because it was [found from samples](#noise-from-samples), as the trace distance of the states that both leave of Bell pairs, and the chance that this is wrong. For noise that loses runs it is the most that the probability of any result of a measurement of these states differs,
lost runs included. Both are 0 for noise that is given.

A quantum register adds this up. Each time that noise on *n* qubits with the bound T is done, the bound B of
[`quantum-register-sampling-bound`](quantum-register.md#quantum-register-sampling-bound-quantum-register) becomes B + 2ⁿT(1 + 2B). The chance counts once for each noise map, however often it is done.

```lisp
(defparameter *measured* (make-noise-map '(:damp 9/25) :bound 1/1000 :chance 1/100))
(quantum-register-sampling-bound
 (run-quantum-circuit (make-quantum-register 1) (list '(:x 0) (list *measured* 0) (list *measured* 0))))
;; => 501/125000, 1/100
```

`sample-runs` leaves its system as it was. For the bound on what it finds, run the same quantum circuit once with `sample-quantum-circuit`, and read it there.

## Noise from samples

To find noise on *n* qubits, prepare them in known states, do what has the noise, and measure. A run is told by 2*n* axes, those of preparing first, and by 2*n* bits. So the counts go into
[`make-sample-context`](samples.md#make-sample-context-axes-counts-key-lost) as they are, as if they came from 2*n* qubits.

### `prepared-quantum-circuit` *axes bits*

The gates that prepare a qubit for each axis and bit. Along x and z that is the state with this bit. Along y it is the one with the other bit: the state that one half of a Bell pair is in when the
other half was measured, and found with this bit. [Any other axis](tomography.md#other-axes-and-other-prepared-states) (*a* *b* *c*) goes the same way: for the bit 0 it is the state along (*a* −*b* *c*), and for 1 the opposite one.

```lisp
(prepared-quantum-circuit '(:x :y :z) '(0 0 1))  ; => ((:H 0) (:H 1) (:SDG 1) (:X 2))
```

This plays the machine, which has damping and two kinds of flips after an idle gate:

```lisp
(defparameter *true-noise* '((:damp 0 19/100) (:bit-flip 0 1/50) (:phase-flip 0 1/20)))

(defun machine-samples (operations number &key (seed 0) reading)
  "Samples of what OPERATIONS do to one qubit, with NUMBER runs of each prepared state. READING is what happens before the bits are read."
  (make-state-samples
   (loop for (before after) in (all-axes 2)
         collect (make-sample-context
                  (list before after)
                  (loop for bit below 2
                        append (loop for (found . times)
                                       in (sample-runs (make-quantum-register 1 :seed (incf seed))
                                                       (append (prepared-quantum-circuit (list before) (list bit)) operations
                                                               (axes-quantum-circuit (list after)) reading)
                                                       '(0) number)
                                     collect (cons (concatenate 'bit-vector (list bit) found) times)))))))

(defparameter *found* (sampled-noise (machine-samples *true-noise* 50000)))
(noise-map-bound *found*)  ; => 23741/1000000, 1/1000
(noise-map-distance *found* (quantum-circuit-noise-map *true-noise* 1))  ; => 1707/500000
```

### `sampled-noise` *samples* `&key` *chance empty gate digits readout*

The noise map that the samples are nearest to, for 1 to 3 qubits. As the second value it returns how much of the bound is the way from the samples to the nearest noise.

- *samples* need all 9ⁿ settings of `(all-axes (* 2 n))`, or an `undetermined-state` error names some that are missing. They can have [other axes, and fewer prepared states](tomography.md#other-axes-and-other-prepared-states), too. In each setting each prepared state counts the same, however many runs it had, and each has to have one at least.
- *chance* is that of a wrong bound, 1/1000 if none is given.
- *empty* is samples of the [empty quantum circuit](#errors-of-preparing-and-measuring), with the same axes and prepared states.
- *gate* is an exact operation such as `(:cnot 0 1)`. The samples are then those of this gate with its noise after it, and the noise is what is returned.
- *readout* is a [readout model](tomography.md#errors-of-reading), which takes back errors of reading in place of *empty*.
- *digits* is how many binary digits after the point the numbers of the result have, from 1 to 40. Without it these are as few as make the bound larger by less than a hundredth, since [long numbers are slow](#what-it-costs).

The result is noise exactly: its probabilities add up to 1. Small parts are kept, and they matter, as small errors are what noise is made of. [`sampled-quantum-register`](samples.md#sampled-quantum-register-samples-key-chance-seed-groups-apart-estimate-readout) leaves
them out where that makes its bound smaller, so it is not the way to find noise. To find a gate together with its noise, take [`sampled-quantum-process`](tomography.md#processes-from-samples), which can also take [the likeliest one](tomography.md#the-likeliest-state-and-the-likeliest-process), and to find only how near it comes to
the gate, [`sampled-fidelity`](tomography.md#the-fidelity-from-counts), which takes far fewer runs.

From simulated samples, by `tests/tools/tomography.lisp`:

| Noise | Runs of each prepared state | True distance | Bound | of it the way |
| --- | ---: | ---: | ---: | ---: |
| Damping by 0.19 and two flips | 5,000 | 0.012 | 0.075 | 0.001 |
| | 50,000 | 0.005 | 0.024 | 0.000 |
| | 500,000 | 0.001 | 0.008 | 0.000 |
| Depolarizing by 1/1000 | 50,000 | 0.002 | 0.025 | 0.001 |
| | 500,000 | 0.001 | 0.008 | 0.000 |
| A CNOT with depolarizing by 1/50 and damping by 79/1600 on each qubit | 2,500 | 0.041 | 0.291 | 0.030 |
| | 25,000 | 0.013 | 0.089 | 0.007 |

- **The bound is cautious.** The distance was below a quarter of it each time.
- **Since 0.13.0 the noise is the nearest one** to what the samples show, and not only near it. For a CNOT with 3,000 runs that took the mean distance from 0.050 to 0.033.
- **Weak noise needs repeated gates.** An error of 1/1000 is as large as the distance here. Sample ten or fifty of the same gate in a row, and use the result as the noise of that block. *How often it errs* is the easier question: [the fidelity from counts](tomography.md#the-fidelity-from-counts) was
  0.001 off, or less, with 50,000 runs, and its bound a sixth of this one, or less.
- **Three qubits are the end.** One takes 9 settings, two take 81 and three 729. With 100 runs of each prepared state this bound says nothing for three. For a gate with its noise there is [a second one](tomography.md#sampled-quantum-process-samples-key-chance-empty-digits-faithful-readout-estimate) that does, when preparing and measuring can be trusted.

**When runs get lost,** give contexts that [count them](tomography.md#runs-that-get-lost). The noise then loses runs as the samples show it.

**Does the noise remember?** A model of steps takes each step to have the same noise, whatever came before. To test that, find the noise of one step and that of two steps, and compare the second with the first done
twice. If they are farther apart than their bounds, the noise remembers something, or it changed between the samples:

```lisp
(defun remembers-p (once twice)
  "True if the noise TWICE of two steps can't be the noise ONCE of one step, done two times."
  (let ((composed (compose-noise-maps once once)))
    (> (noise-map-distance composed twice)
       (* 2 (+ (noise-map-bound composed) (noise-map-bound twice))))))

(remembers-p (sampled-noise (machine-samples '((:damp 0 9/25)) 50000))
             (sampled-noise (machine-samples '((:damp 0 9/25) (:damp 0 9/25)) 50000 :seed 100)))
;; => NIL
```

The factor 2 turns a bound on the trace distance into one on the length that `noise-map-distance` goes by, for one qubit.

## Errors of preparing and measuring

On a machine, preparing and measuring have errors too, often larger than those of a gate. They are in all samples, so they would be taken for noise. Samples of the *empty quantum circuit*, where the qubits are prepared and measured at once,
show them alone. Give these as *empty*, and they are divided out. Here a 1 is read as 0
one time in 20:

```lisp
(defparameter *reading* '((:reset 0 1/20)))
(defparameter *with* (machine-samples '((:damp 0 79/1600)) 500000 :reading *reading*))
(defparameter *empty* (machine-samples '() 500000 :seed 50 :reading *reading*))

(let ((true (make-noise-map '(:damp 79/1600))))
  (list (noise-map-distance (sampled-noise *with*) true)
        (noise-map-distance (sampled-noise *with* :empty *empty*) true)))
;; => (7351/125000 937/500000)
```

- **It takes twice the samples, and the bound is about twice as large.** For damping by 79/1600 with a reset by 1/50 before reading and a flip by 1/200 before preparing:

  | Runs of each prepared state | | True distance | Bound |
  | ---: | --- | ---: | ---: |
  | 50,000 | left in | 0.026 | 0.024 |
  | | divided out | 0.004 | 0.056 |
  | 500,000 | left in | 0.025 | 0.009 |
  | | divided out | 0.001 | 0.017 |

  With the errors left in, the distance is above the bound. The bound is then right about what it says: how far the result is from what the samples show, errors of preparing and measuring included.
- **What is left is the noise as these samples show it.** Reading is gone altogether. Preparing is left as a change of view: the result is B⁻¹ E B, for the noise E and the map B of preparing, and the bound is on the distance to that.
- **No samples can tell more.** Two machines with other noise and other errors of preparing can give the same samples, for any number of steps. The literature calls that freedom the gauge. For a CNOT, Chen and others showed that part of the noise can't be learned so.
- **When the second value is most of the bound,** no noise fits the samples well, and that doesn't get better with more runs. Errors of preparing and measuring do that.

With too few samples to divide by, `sampled-noise` signals an `operation-error`.

**When preparing is right and only reading has errors,** a [readout model](tomography.md#errors-of-reading) does the same with a smaller bound, and it works for states and programs too.

## A whole system from samples

> **There is no proved bound for this.** A model that is found this way is a guess of a certain form. The check below can refute it and never proves it. All that is known of how well it works comes from simulated samples.

All qubits are prepared and measured at once, with the step between. What two qubits show then is the noise on them with all others in the even mixture.

### `system-settings` *qubits*

The settings that show every pair, as a list of lists of 2*n* axes. There are 9 for one qubit, 81 for 2 to 10, and 161 for up to 100, since two qubits meet each pair of their 9 choices once in 81 settings.
That uses the lines over the field with 9 elements.

### `sampled-noise-model` *samples* `&key` *pairs empty digits*

A [`noise-model`](#noise-model) from samples along these settings. Each qubit gets noise of its own, of any kind. Then each of *pairs*, a list of lists of two qubits, gets shared noise: errors by the
nine products of two Pauli matrices, such as X on both, each coming by itself, and small turns about them, such as ZZ. Name the pairs that can share noise. Without shared noise, parts for it only add errors of chance.

*empty* is samples of the empty quantum circuit. The errors of preparing and measuring are then divided out for each qubit, and must not be shared. *digits* is as for `sampled-noise`, and 12 if none is given.

In each setting every prepared state should have as many runs as any other, or be drawn with the same chance.

The second value is how far the model is from what the samples show of one qubit or of one of *pairs*, where that is most, in the measure of [`sampled-noise`](#sampled-noise-samples-key-chance-empty-gate-digits-readout), and the third is the list of
these qubits. Chance alone makes some of it. **When more samples don't make it small, the pair shares noise of another form.**

**The more noise a pair shares, the more samples it takes.** Shared noise hides what each qubit has by itself. These are models from simulated samples along all 81 settings, for two qubits that flip together with this chance beside damping of one by 79/1600. Each row is 12 models:

| Chance of both flips | Runs of each prepared state | True distance | The second value |
| ---: | ---: | ---: | ---: |
| 1/20 | 1,000 | 0.020 to 0.029 | 0.072 to 0.088 |
| | 10,000 | 0.006 to 0.008 | 0.023 to 0.027 |
| 1/5 | 1,000 | 0.022 to 0.032 | 0.071 to 0.092 |
| | 10,000 | 0.007 to 0.012 | 0.023 to 0.028 |
| 3/10 | 1,000 | 0.026 to 0.038 | 0.081 to 0.092 |
| | 10,000 | 0.007 to 0.014 | 0.024 to 0.030 |
| 2/5 | 1,000 | 0.041 to 0.071 | 0.089 to 0.114 |
| | 10,000 | 0.010 to 0.024 | 0.028 to 0.035 |
| 9/20 | 1,000 | refused | |
| | 10,000 | 0.019 to 0.045 | 0.032 to 0.052 |

When so little is left of a qubit that chance would make more than a tenth of what is found for it, the samples are refused with an `operation-error`. At 1/2 nothing is left, and no number of samples is enough.

**Every part of such a model has the bound 1.** So `quantum-register-sampling-bound` is 1 after its noise, and that says nothing, which is the truth. If you know that no qubits share noise, make a model of the
[`sampled-noise`](#sampled-noise-samples-key-chance-empty-gate-digits-readout) of each qubit, or of separate pairs. These parts have proved bounds, and the bound of the quantum register is right as long as nothing else is shared.

### `noise-model-excess` *model samples* `&key` *chance empty most*

How far the samples are from what the model says, over what chance allows. **Above 1 the model isn't the noise that the samples come from,** and that is wrong with the *chance* at most, 1/1000 if none is given. Below 1 proves nothing.
The second value is the list of the qubits where it is largest.

It compares the means of all products of Pauli matrices before and after the step that are on *most* qubits together, 3 if none is given, wherever a setting shows them. Use other samples than those that the model was made from. A good
addition is the three settings with one axis for all qubits, before and after, with many runs: they show errors on any set of qubits.

Here two qubits that aren't neighbors flip together. The model was given the pairs of neighbors alone, and the check finds the others:

```lisp
(defun system-samples (count operations number settings &optional (seed 0))
  "Samples of what OPERATIONS do to COUNT qubits along SETTINGS, with NUMBER runs of each prepared state."
  (let ((qubits (loop for qubit below count collect qubit)))
    (make-state-samples
     (loop for axes in settings
           collect (make-sample-context
                    axes
                    (loop for state below (expt 2 count)
                          for bits = (loop for qubit in qubits collect (ldb (byte 1 (- count 1 qubit)) state))
                          append (loop for (found . times)
                                         in (sample-runs (make-quantum-register count :seed (incf seed))
                                                         (append (prepared-quantum-circuit (subseq axes 0 count) bits) operations
                                                                 (axes-quantum-circuit (subseq axes count)))
                                                         qubits number)
                                       collect (cons (concatenate 'bit-vector bits found) times))))))))

(defparameter *step* (list '(:damp 0 79/1600) '(:damp 1 79/1600) '(:damp 2 79/1600) (list *both-flip* 0 2)))
(defparameter *model* (sampled-noise-model (system-samples 3 *step* 1000 (system-settings 3)) :pairs '((0 1) (1 2))))
(defparameter *same-axis*
  (system-samples 3 *step* 1000 (loop for axis in '(:x :y :z) collect (make-list 6 :initial-element axis)) 5000))

(noise-model-excess *model* *same-axis*)  ; => 1213439/200000, (0 2)
(noise-model-excess (sampled-noise-model (system-samples 3 *step* 1000 (system-settings 3)) :pairs '((0 1) (1 2) (0 2)))
                    *same-axis*)
;; => 272747/1000000, (0 1)
```

**A model from samples is never quite the noise,** since it has their errors of chance, and the check doesn't allow for these. So give the check no more runs in a setting than the model was made from. With
ten times as many the excess of the second model is 0.66 here, and with a hundred times as many 2.05, which refutes it too, and rightly: more samples would make a better one.

Even with as many runs the excess can be above 1 for a model of the right form, when a pair shares strong noise. For the models of the table above it was up to 0.74 with the chance 1/20, 0.73 with 1/5, 1.03 with 3/10, 1.77 with 2/5 and 3.06 with 9/20. So
look at how it changes: with ten times the samples for both, an error of chance stays about as large in this measure, and noise of another form grows by a factor of 3.

**What parts miss.**

- *Noise of three qubits at once.* Some of it shows in no pair: when an even number of three qubits always flips, every two of them look like two coins. With *most* 3 the check sees it.
- *Shared noise of another form,* such as a CNOT that happens sometimes.
- *What is of second order.* A turn that a pair shares also turns one qubit when the other isn't in the even mixture after noise such as a reset, and that is taken for the qubit's own. With a reset by 1/5, phase flips by 1/5 and a turn with the half-tangent 1/5 the model was off by 0.084 from exact shares, with half of each by 0.024 and with a quarter by 0.007. With very many runs the check sees that too.
- *Pairs that nobody named.* Look at all pairs. Harper and others found shared errors between distant qubits of a machine with 14.

## Noise of another machine

A model moves to another machine together with the program and its layout, shared noise included, exactly:

```lisp
(defparameter *here* (make-noise-model :each '(:damp 9/25) :parts (list (list *both-flip* 0 1))))
(defparameter *there* (move-noise-model *here* '(2 0)))

(mapcar #'rest (last (noise-model-parts *there* 3)))  ; => ((2 0))
```

- *The layout belongs to the noise.* The same program on other qubits, with the noise left where it was, is another noisy program.
- *Neighbors have to stay neighbors.* Noise that qubits share here has a place there only when the two are a pair there too.
- *Other native gates are another program.* A CNOT that a machine makes of H, CZ and H takes three steps and has the noise three times. Write the program in the gates of the machine first.
- *The noise that the other machine has of its own stays.* Noise can be added there and not taken away.
- *Time counts only as steps.* How long a step is on each machine is yours to know.

There is evidence against more than that: a model trained on one machine was much worse on another of the same maker, in a preprint by Al Farib and others.

## What it costs

Noise from samples has longer numbers than noise by name. This is a GHZ program with damping after each gate on its qubits, in milliseconds, with SBCL 2.7.0 on one core of a cloud machine, from one run of a script:

| Damping by 79/1600 | The mean on 3 qubits | on 4 qubits | 1,000 runs on 10 qubits |
| --- | ---: | ---: | ---: |
| by name | 0.3 | 0.8 | 4 |
| as `sampled-noise` returns it, from 50,000 runs of each prepared state | 41 | 400 | 1,180 |
| with 8 digits | 22 | 250 | 64 |
| with 10 digits | 32 | 340 | 470 |
| with 24 digits | 310 | 2,040 | 2,470 |

**Fewer digits are faster, and cost a little of the bound:** here it is 0.0255 without `:digits`, and 0.0287 with 8 of them. Before 0.13.0 the library chose 8 here by itself.

Finding noise takes `sampled-noise` 4 ms for one qubit, 0.1 seconds for two, and 20 to 40 seconds for three with 100 runs of each prepared state. Before 0.13.0 those were 2 seconds, for noise that isn't the nearest. `quantum-circuit-noise-map` took 1.3 ms for the GHZ program on 3 qubits. For qubits in a row, with noise that
neighbors share, `sampled-noise-model` took 0.2 seconds for 3 qubits, 0.8 for 5 and 1.6 for 10. `noise-model-excess` took 0.03 seconds, 0.5 and 84.

- **For 10 qubits check pairs first,** with `:most 2`: that took 4 seconds.
- **For more than 3 qubits use `sample-runs`,** and few digits. The mean grows by a factor of 10 with each qubit.
- **Give SBCL a larger heap for long programs with noise from samples:** `sbcl --dynamic-space-size 4096`. With the 1 GB that it starts with it can run out, for small states too, as its GCD now and then takes half a gigabyte for two long numbers.
  The table's last row needs that.

## Why the bounds hold

**The numbers.** For *n* qubits let *d* = 2ⁿ. Let F have the mean of each product of Pauli matrices after the noise, for each product before it, and F₀ what endlessly many runs would show. F is the one matrix in another basis with vectors of
equal length, so the root |·| of the sum of the squared entries is the same for both. The Choi matrix of the noise has the entries of the one matrix in another order, and over *d* it is the state that the noise leaves of Bell pairs.

**The bound T** of `noise-map-bound`, for the noise Y that is returned:

> T = (|Y − F| + *f*)/2, where |F − F₀| ≤ *f* = √*s* (1 + √(2 ln(1/δ))), but with the chance δ.

*Why.* The Choi matrix has *d*² rows. So half the sum of the absolute values of its eigenvalues is at most *d*|M|/2, and over *d* that is |M|/2. And |Y − F₀| ≤ |Y − F| + |F − F₀|. The first of these is worked out from the two
matrices, in rationals, so it covers whatever was done to get Y. For the second take a product that *k* settings show. Let *s* be the sum of 1/*k*² times 4⁻ⁿ Σ 1/*n*ᵢ, over these settings and the numbers *n*ᵢ of runs of the
prepared states, and then over all products. The mean of |F − F₀|² is at most *s*. One other result moves F by some *c*, and the *c*² add up to 4*s*, so the inequality of McDiarmid gives the rest. ∎

A product that is 1 on all measured qubits adds nothing to *s*: its mean is that of the prepared states, which is known. For one qubit with N runs in each setting *s* is 10/N, and for two 122/N.

It needs no state that fits. F₀ is linear and keeps the trace, and nothing else is asked of it. So it holds for samples that no noise fits, and is then a bound on the distance to what they show.

**In a program.** *When F₀ is noise, one use of Y in its place changes no probability by more than d T.* Any vector of the *d*-dimensional system and more is √*d* (A ⊗ 1) times the Bell vector, with ‖A‖ ≤ 1. What comes afterwards makes no distance
larger, and the uses add up. ∎ When F₀ isn't noise, what comes before may be no state, by the bound B so far. The sum of the absolute values of its eigenvalues is then at most 1 + 2B, so the use adds *d* T (1 + 2B). ∎ The quantum register uses this one, since it always holds.

**Errors of preparing and measuring.** The samples show F₀ = A E B, for the noise E between preparing, B, and measuring, A. The empty quantum circuit shows N₀ = A B. So N₀⁻¹F₀ = B⁻¹ E B.
*A and B need not be noise.* Each state is prepared by gates of its own, with errors of their own. But the means use the states only in fixed sums. Let B take 1 to the mean of all prepared states, times 2, and the Pauli matrix of an axis to the
difference of its two states. That is a linear map, and there is one like it for the axes of measuring. ∎

Let F and N be what was found, X = N⁻¹F, and *b* the most that N⁻¹ stretches a vector. When |F − F₀| ≤ *f* and |N − N₀| ≤ *g*, each with half of the chance, and *b g* < 1, then

> |X − X₀| ≤ *b*(*f* + *g*‖X‖)/(1 − *b g*), for X₀ = B⁻¹ E B.

*Why.* N(X − X₀) = (F − F₀) − (N − N₀)X₀, and X₀ = X − (X − X₀). ∎ This takes the place of *f* in T, and X that of F.

**The check.** Each mean is a sum over independent runs of numbers between −*c* and *c*. For the sum *v* of the *c*² the inequality of Hoeffding says that it is off by more than √(2*v* ln(2/δ)) with the chance δ at most. With *m* means
to compare, δ/*m* for each is δ for all. ∎ What the model says about a mean is worked out by taking the product back through the parts, the last one first. What samples of the empty quantum circuit leave open is added to what is allowed.

**The shared noise of a pair.** Let F be the table of two qubits, and F₁ and F₂ those of each alone. The shared noise S has nine rates and nine angles. Errors by the product A with the rate *h*, each by itself, keep the products that commute with A and take the others
times e^(−2*h*), and a turn about A mixes each of these others with one more. Let S₁ and S₂ be what S does to one qubit when the other is in the even mixture. The model says S (S₁⁻¹F₁ ⊗ S₂⁻¹F₂) for the pair: what is left of each qubit when S is divided out comes first, and then S.
The rates and angles are those for which this is nearest to F, by least squares, from no shared noise on. Each step solves the linear problem, a little damped as Levenberg and Marquardt do, and is taken only when it brings the model nearer to F. *So this is never farther from F than no shared noise at all is.* ∎ What is left of each qubit is then made to be noise exactly, as above.
Nothing says that no other rates and angles are nearer still, or bounds what other forms of shared noise do to them. That is why there is no bound.

The division makes errors of chance larger, by 1/(1 − 2*p*) for a qubit that flips together with another with the chance *p*. When the factor is above 2, and times √*s* for one qubit it is above 1/10, the samples are refused. They are refused too when nothing of a qubit can be told from chance and the model is farther from F than chance allows.

## Experiments

- *Forth and back.* Take a program, and then its noisy `adjoint`, and see how often the machine finds back to |0…0⟩, for longer and longer programs.
- *Who waits longest?* Write one program with its gates in another order, and compare both with a signature and without.
- *Drift.* Take samples of the same step in the morning and in the evening, and compare the two noise maps with their bounds.
- *Is it the gate, or the machine?* Find the noise of an idle step and of a step with one CNOT, and see which qubits differ.

## Sources

Read as arXiv texts, and compared with no journal's version. Where arXiv says how they relate, it is said here.

- C. J. Wood, J. D. Biamonte and D. G. Cory, Tensor networks and graphical calculus for open quantum systems, [arXiv 1111.6950v3](https://arxiv.org/abs/1111.6950v3), sections III to V. *Quant. Inf. Comp.* 15 (2015). arXiv calls v3 the published version.
- G. M. D'Ariano and P. Lo Presti, [arXiv quant-ph/0211133v1](https://arxiv.org/abs/quant-ph/0211133v1): noise from one half of an entangled state. *Phys. Rev. Lett.* 91, 047902 (2003). Whether v1 matches it isn't settled.
- E. van den Berg and others, [arXiv 2201.09866v2](https://arxiv.org/abs/2201.09866v2): noise of a whole layer of gates, with errors on one qubit and on connected pairs. *Nature Physics* (2023). They turn all noise into chances of Pauli errors first. The parts here keep damping and turns, and have no such theorem on their error.
- R. Harper, S. T. Flammia and J. J. Wallman, Efficient learning of quantum noise, [arXiv 1907.13022](https://arxiv.org/abs/1907.13022), its record alone. *Nature Physics* 16, 1184 (2020).
- J. Cotler and F. Wilczek, Quantum overlapping tomography, [arXiv 1908.02754v2](https://arxiv.org/abs/1908.02754v2), its record alone: few settings show all small groups of many qubits. *Phys. Rev. Lett.* 124, 100401 (2020).
- E. Nielsen and others, Gate set tomography, [arXiv 2009.07301v2](https://arxiv.org/abs/2009.07301v2), the parts on the gauge. *Quantum* 5, 557 (2021). v2 was revised for publication.
- S. Chen and others, The learnability of Pauli noise, [arXiv 2206.06362v2](https://arxiv.org/abs/2206.06362v2), abstract and introduction. *Nature Communications* 14, 52 (2023). arXiv calls it close to the accepted version.
- M. Sarovar and others, Detecting crosstalk errors, [arXiv 1908.09855v3](https://arxiv.org/abs/1908.09855v3), its definitions. *Quantum* 4, 321 (2020). arXiv calls v3 the published version.
- S. Al Farib and others, Few-shot cross-device transfer, [arXiv 2604.24397v1](https://arxiv.org/abs/2604.24397v1), abstract and introduction. A preprint without a journal reference.
- F. A. Pollock and others, [arXiv 1512.00589v3](https://arxiv.org/abs/1512.00589v3), its record alone: noise with memory in full, which this page only tests for. *Phys. Rev. A* 97, 012127 (2018).
