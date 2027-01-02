<p align="center"><img src="docs/assets/images/open-blackfire-logo.svg" alt="" width="160"></p>

# OPEN-BLACKFIRE

<blockquote>
<p dir="rtl" lang="he">וְהַתּוֹרָה בַּמֶּה הָיְתָה כְתוּבָה? עַל גַּבֵּי אֵשׁ לְבָנָה בְּאֵשׁ שְׁחוֹרָה.</p>
<p>And the Torah, with what was it written? In black fire upon white fire.</p>
<p><em>Midrash Tanchuma, Bereshit 1</em></p>
</blockquote>

Vendor-agnostic Quantum Computing framework for Common Lisp.

## Status

Version 0.15.0 has the hyperlattice virtual quantum system:
[a quantum register and its gates](#a-quantum-register), and [measurement and
noise](#measurement-and-noise), in the package `blackfire/quantum-register`, and [states from
samples](#states-from-samples) in `blackfire/samples`, and [PROTOCOL-PHI on such a
quantum register](#the-virtual-quantum-system) in `blackfire/system`, and [measured noise](#measured-noise) in `blackfire/noise`, and [the tomography of states and
processes](#tomography) in both of these, with
[examples of quantum states](./docs/states.md) and [a benchmark](#benchmarks). Version 0.1.0 was a clean slate, which removed everything
version 0.0.1 held (see [CHANGELOG.md](./CHANGELOG.md)). The `blackfire` package
itself exports nothing yet.

What comes next, in the order of [ROADMAP.md](./ROADMAP.md) and with its numbers. The first seven
milestones are built. Before the eighth come the last part of
[tomography](./ROADMAP.md#state-and-process-tomography), parts of many qubits, and then more [kinds of measurement](./ROADMAP.md#kinds-of-measurement).

8. A small language for quantum circuits, which runs on such a system and on any other that has
   methods for PROTOCOL-PHI. Its syntax is open.
9. The `back-ends` module grows: the photonic back end becomes a full
   gate-model back end, and an adapter to a proposed stand-alone library for
   IBM's quantum cloud joins it.
10. A full review of the code, its tests and its documentation.

[HYPERLATTICES]: https://github.com/thephoeron/hyperlattices/
[PROTOCOL-PHI]: https://github.com/thephoeron/protocol-phi/
[cl-photonic]: https://github.com/thephoeron/cl-photonic/

## A quantum register

A quantum register holds its qubits' joint state on a projection hyperlattice of
[HYPERLATTICES][], and quantum gates move it. Everything is exact, in complex
rationals and √2:

```lisp
(ql:quickload "open-blackfire")
(defpackage #:my-quantum-circuits
  (:use #:cl #:blackfire/quantum-register #:hyperlattices))
(in-package #:my-quantum-circuits)

(defparameter *bell* (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))))
(defparameter *space* (quantum-register-hyperlattice *bell*))

(density-matrix *space*)
;; => #2A((1/2 0 0 1/2) (0 0 0 0) (0 0 0 0) (1/2 0 0 1/2))
(probability *space* (projection-onto *space* '((1 0 0 1))))  ; => 1
```

There are 29 gates on one to three qubits, and `(:controlled (0 1) (:y 2))` adds any
number of controls to one. A gate is an object, made from its matrix by `make-gate`, and one
method on `find-gate` adds a gate of your own. A turn is exact when it is given by the tangent of half
its angle, as in `(:rx 0 (:half-tangent 1/3))`, or is a multiple of π/4. After the gate T a probability
is a number such as 1/2 + 1/4 √2, still exact.

Any other angle comes with a tolerance, in radians, and stands for the simplest exact turn within it. The
quantum register adds up how far off a run can be, and without a tolerance the angle is refused, never
rounded:

```lisp
(defparameter *turned*
  (run-quantum-circuit (make-quantum-register 1) '((:ry 0 (:pi 1/3 1/1000000)))))
(exact-float (aref (density-matrix (quantum-register-hyperlattice *turned*)) 1 1))  ; => 0.25000038338795333d0
(float (quantum-register-error-bound *turned*) 1d0)  ; => 4.4269817145448087d-7
```

States with structure stay small: a GHZ state of 64 qubits
has no cut above 2.

[The quantum register and its gates](./docs/quantum-register.md) documents every name, with examples.

## Measurement and noise

Measuring a qubit draws its bit with exactly the probability that the state gives it.
Noise goes into a quantum circuit as a gate does, with a rational for its chance.
`run-quantum-circuit` gives the mean of what can happen, `sample-quantum-circuit` makes one run, and
`operation-outcomes` returns every outcome with its probability:

```lisp
(measure-qubits (run-quantum-circuit (make-quantum-register 2 :seed 42) '((:h 0) (:cnot 0 1))) '(0 1))
;; => #*11, 1/2

(defparameter *noisy* '((:h 0) (:cnot 0 1) (:depolarize 0 1/10)))
(density-matrix (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 2) *noisy*)))
;; => #2A((7/15 0 0 13/30) (0 1/30 0 0) (0 0 1/30 0) (13/30 0 0 7/15))
(measure-qubits (sample-quantum-circuit (make-quantum-register 2 :seed 1) *noisy*) '(0 1))
;; => #*00, 1/2
```

`sample-runs` counts what many noisy runs find, and runs in the same state share the work:

```lisp
(sample-runs (make-quantum-register 2 :seed 1) '((:h 0) (:cnot 0 1) (:bit-flip 1 1/10)) '(0 1) 1000)
;; => ((#*00 . 438) (#*01 . 56) (#*10 . 51) (#*11 . 455))
```

There are bit and phase flips, depolarizing on one and two qubits, resets, amplitude damping
and loss, and `make-quantum-operation` takes a list of weights and matrices for any other. A
seed gives one run on every Lisp, by ISAAC-32 of [CL-ISAAC][].

[Measurement and noise](./docs/noise.md) documents every name, with examples.

[Examples of quantum states](./docs/states.md) shows what suits which state: a quantum register, a vector, a Bloch
vector, a stabilizer tableau, a decision diagram and others. None of them suits every state.

[CL-ISAAC]: https://github.com/thephoeron/cl-isaac/

## States from samples

The package `blackfire/samples` goes the other way, from counts to a state. Samples along every setting of the axes
x, y and z give a quantum register in the state nearest to them, with a proved bound on how far off it is and the
chance that the bound is wrong:

```lisp
(use-package '#:blackfire/samples)

(defun samples-along (axes)
  "1,000 samples of a Bell state along AXES."
  (let ((quantum-register (run-quantum-circuit (make-quantum-register 2 :seed 1) '((:h 0) (:cnot 0 1)))))
    (run-quantum-circuit quantum-register (axes-quantum-circuit axes))
    (make-sample-context axes (sample-qubits quantum-register '(0 1) 1000))))

(defparameter *sampled*
  (sampled-quantum-register (make-state-samples (mapcar #'samples-along (all-axes 2)))))
(quantum-register-sampling-bound *sampled*)  ; => 9929/62500, 1/1000
```

That is for about 6 qubits at most, since it takes 3ⁿ settings. Two things do with far fewer:

- **A state that is known already** is confirmed instead: a GHZ state of 64 qubits by two settings, and the state of a
  shallow quantum circuit with T gates and turns by the settings that `confirming-axes` gives.
- **Groups of qubits** are estimated one by one, and nine settings do for any number of pairs. The groups come from a
  quantum circuit, or are guessed from samples and then proved with others.

The samples can come from a quantum register or from the photonic back end. [States from
samples](./docs/samples.md) documents every name, with examples and the proofs.

## The virtual quantum system

The package `blackfire/system` has a quantum register that programs for [PROTOCOL-PHI][] run on. A
program is a function of the system, in the names of that generic interface, and the functors take a
gate or a whole program:

```lisp
(defpackage #:my-programs
  (:use #:cl #:protocol-phi #:blackfire/system))
(in-package #:my-programs)

(defun pair (system a b)
  "Bring the qubits A and B, both 0, to a Bell state."
  (h system a)
  (cnot system a b))

(defparameter *system* (make-virtual-quantum-system 3 :seed 42))
(pair *system* 0 1)
(measure *system* '(0 1))  ; => #*11, 1/2

(defparameter *system* (make-virtual-quantum-system 3))
(pair *system* 0 1)
(funcall (adjoint #'pair) *system* 0 1)
(measure *system* '(0 1))  ; => #*00, 1
(function-quantum-circuit *system* (controlled #'pair) '(2) 0 1)
;; => ((:CONTROLLED (2) (:H 0)) (:CONTROLLED (2) (:CNOT 0 1)))
```

`hermitian` makes any gate or program Hermitian with one more qubit, and `doubled` does it together with its complex conjugate
on as many others. [The virtual quantum system](./docs/system.md) documents every name, with examples.

## Measured noise

The functor `quantum-chaotic` returns a function with the noise of its system in it. By itself, a gate gets noise on its own qubits.
With the class of the system as a signature, all qubits have noise after each step, those that wait included:

```lisp
(use-package '#:blackfire/noise)

(defparameter *system* (make-virtual-quantum-system 3 :noise (make-noise-model :each '(:damp 9/25))))
(length (function-quantum-circuit *system* (quantum-chaotic #'pair) 0 1))                          ; => 5
(length (function-quantum-circuit *system* (quantum-chaotic #'pair 'virtual-quantum-system) 0 1))  ; => 8
```

A model of the noise is made by name, or from samples of a machine: on up to 3 qubits with a proved bound, and on a whole system
with none, but with a check that can refute it. The evidence so far is from simulated samples. [Measured noise](./docs/measured-noise.md) documents every name, with
examples and the proofs.

## Tomography

How near does a source come to the state that it should send, or a step of a machine to its gate? The counts say so directly, with a proved bound and along few
settings. Here a source of Bell pairs depolarizes one qubit with the chance 1/50, so the true fidelity is 49/50:

```lisp
(defparameter *target* (run-quantum-circuit (make-quantum-register 2) '((:h 0) (:cnot 0 1))))

(defun samples-of-a-source (axes)
  "3,000 samples along AXES of a source of Bell pairs with noise."
  (make-sample-context axes (sample-runs (make-quantum-register 2 :seed 1)
                                         (append '((:h 0) (:cnot 0 1) (:depolarize 0 1/50)) (axes-quantum-circuit axes))
                                         '(0 1) 3000)))

(sampled-fidelity (make-state-samples (mapcar #'samples-of-a-source (fidelity-axes *target*))) *target*)
;; => 973333/1000000, 2471/200000
```

`sampled-quantum-process` finds all that a step does to every state, on up to 3 qubits, as an object that runs in a program, and
`quantum-process-choi-matrix` and `quantum-process-pauli-matrix` show it. [Tomography of states and processes](./docs/tomography.md) documents every name and says which
function to use when. It also says how to find [the likeliest state or process](./docs/tomography.md#the-likeliest-state-and-the-likeliest-process), which comes nearer on average for nearly pure states and for gates with little noise, how to
use [other axes than x, y and z](./docs/tomography.md#other-axes-and-other-prepared-states), how to [count runs that get lost](./docs/tomography.md#runs-that-get-lost), and how to take [errors of
reading](./docs/tomography.md#errors-of-reading) back. The evidence is from simulated samples.

## The photonic back end

The system `open-blackfire/back-ends/photonic` (package
`blackfire/back-ends/photonic`) runs lists of qubit operations on any
cl-photonic device and returns the results as groups of basis-state samples.
Each qubit is dual-rail: qubit *q* is modes 2*q* and 2*q*+1, with one photon
between them. Single-qubit gates and SWAP are exact. CZ is the postselected
gate of Ralph, Langford, Bell and White (Phys. Rev. A 65, 062324, 2002): it
adds two vacuum ancilla modes, and a run is accepted with probability 1/9.
CNOT is H, CZ, H on the target.

A run may hold at most one CZ or CNOT. Postselected CZ gates don't cascade
when the selection is made once, at the end: in `tests/tools/cz-cascades.lisp`,
200 drawn runs with one entangling gate all matched the ideal state vector,
but only 130 of 200 with two, and 83 of 200 with three. Some were wholly
wrong.

```lisp
(ql:quickload "open-blackfire/back-ends/photonic")
(in-package #:blackfire/back-ends/photonic)

(let ((source (make-photonic-sample-source 2)))
  (exact-basis-distribution source '((:h 0) (:cnot 0 1))))
;; => 1/2 for #*00 and #*11, 0 for #*01 and #*10, and 1/9 accepted,
;;    as double-floats to within rounding

(let ((group (take-sample-group (make-photonic-sample-source 2)
                                '((:h 0) (:cnot 0 1)) 900)))
  (values (sample-group-frequencies group)
          (sample-group-acceptance-rate group)))
;; => ((#*00 . 49) (#*11 . 56)), 7/60   ; one run; counts vary
```

The operations are `:id :x :y :z :h :s :sdg :t :tdg`, `(:rx q angle)`,
`(:ry q angle)`, `(:rz q angle)`, `(:u3 q theta phi lambda)`, `(:swap a b)`,
`(:cz control target)` and `(:cnot control target)`, with angles in radians. A gate of one qubit from `make-gate` can stand in place of a name, as it does in
what `axes-quantum-circuit` returns for other axes than x, y and z.
Every sample keeps its raw detector pattern, bunched and invalid ones included, its
decoded basis state (or NIL) and the device's sample record. By default each run gets a
lossless simulated device; pass `:device` for any other cl-photonic device,
such as the QuiX preset or a live driver. Gate-model control of it through
PROTOCOL-PHI comes later.

`process-context-of-group` gives a sample group to [tomography](./docs/tomography.md#runs-that-get-lost), with the runs that
were not accepted. So the library finds from samples what its own CZ does: a run gets through 1 time in 9, and does a CZ then.

## Installation

Clone this repository, [HYPERLATTICES][], [CL-ISAAC][] and [PROTOCOL-PHI][] into
`~/quicklisp/local-projects/`. HYPERLATTICES has to be version 2.4.0 or later and CL-ISAAC
2.0.0 or later, and Quicklisp has older ones: its CL-ISAAC 1.0.8 signals an error on SBCL
after 256 random numbers. PROTOCOL-PHI has to be version 2.0.0, which is its tag `v2.0.0`, and not a later one. Version 2.1.0 is planned, and the methods here won't load with it, since it asks
every method for `&key`. Quicklisp doesn't have PROTOCOL-PHI. It needs closer-mop, which Quicklisp fetches. The photonic back end also needs [cl-photonic][], which is not in Quicklisp yet: clone it
there too. Then:

```lisp
(ql:quickload "open-blackfire")
```

The system `blackfire` is another name for `open-blackfire`. Loading either
provides the module `BLACKFIRE` and adds `:blackfire` to `*features*`.

## Benchmarks

`benchmarks/` times the quantum register and puts the times beside those that others have published
for the same quantum circuits: [the charts](./docs/benchmarks.md), [every
number](./benchmarks/comparison.md), and [how to run it and read it](./benchmarks/README.md). From
the top of the checkout, in SBCL:

```
sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/run.lisp
```

These are from SBCL, on one thread of a 2.3 GHz Xeon, or a 2.1 GHz one for 0.5.0. The published
ones are from other machines, so a factor below 4 says little.

| Quantum circuit | Version 0.9.0 | 0.5.0 | Published |
| --- | ---: | ---: | --- |
| Bernstein-Vazirani, 1,000 qubits, and one probability | 0.006 s | 1.0 s | FeynmanDD 0.2 s, DDSIM 0.3 s, SliQSim 104.6 s |
| GHZ, 1,000 qubits, and one probability | 0.003 s | 1.6 s | FeynmanDD 0.04 s, DDSIM 0.3 s, SliQSim 0.9 s |
| GHZ, 10,000 qubits, and one probability | 0.05 s | not run | FeynmanDD 6.2 s, SliQSim 74.9 s, DDSIM 142.1 s |
| GHZ, 100 qubits, 1,000 samples | 0.0005 s | 22 s | tensor trains, on 12 threads: MIMIQ 0.003 s, Qiskit 0.02 s, QMatchaTea 2.82 s, Quimb 14.34 s |
| GHZ, 21 qubits, 30,000 noisy runs | 0.2 s | 150 s | stochastic DDSIM 0.58 s, on several cores; Atos QLM 22 s; Qiskit 1,076 s |
| GHZ, 64 qubits, 30,000 noisy runs | 3.2 s | 1,200 s | stochastic DDSIM 2.72 s, on several cores; Qiskit and Atos QLM more than 3600 s |
| Linear networks of FeynmanDD's paper, 40 qubits, and one probability | 0.017 s | not run | FeynmanDD 0.005 s, DDSIM more than 3600 s |
| The same, one sample | 0.020 s | not run | FeynmanDD 1.6 s, DDSIM and WCFLOBDD more than 3600 s |
| Google's random quantum circuits, with T, 36 qubits, 5 cycles | 0.04 s | no T | DDSIM 0.58 s, SliQSim 26 s |
| The same, 90 qubits | 3.1 s | no T | SliQSim more than 7200 s; DDSIM out of memory, or more than 7200 s |
| The same, 20 qubits, 10 cycles, and one probability | 0.6 s | no T | FeynmanDD 0.03 s, DDSIM 68 s, SliQSim 667 s |
| The same, one sample | 2.4 s | no T | FeynmanDD 35 s, DDSIM 72 s, SliQSim 786 s, WCFLOBDD more than 3600 s |
| Fourier transform of a basis state, 64 qubits | 0.4 s | no such angles | Zulehner and Wille's decision diagrams 0.09 s; ProjectQ and QuIDDPro out of memory |
| A million samples of its result, 16 qubits | 3.7 s | no such angles | Hillmich and others, with decision diagrams 0.22 s, with vectors 0.12 s |
| The same, 48 qubits | 18,000 s, from 1,000 samples | no such angles | with decision diagrams 0.63 s, with vectors out of memory |

The older quantum circuits take as long as in 0.8.0: the same code timed twice differed by up to a
factor of 1.9, and no difference between the versions is larger. The quantum register is far behind
on samples of a Fourier transform.

All of the quantum register's results are exact, but for the Fourier transform: its angles are
within 10⁻¹⁰ radians, and on 64 qubits no probability is off by more than 10⁻⁷. The papers of the
quantum circuits with samples and with noise don't give the order of their gates, so theirs may
differ from ours. These quantum circuits have a lot of structure. Quantum circuits without it stay
hard: 20 gates for each qubit, with turns among them, take seconds on 9 qubits.

## Running the Tests

The tests use [cl-falsify][], which is not in Quicklisp yet: clone it into
`~/quicklisp/local-projects/` first. They compare π, the cosine and the sine with those of
[COMPUTABLE-REALS](https://github.com/stylewarning/computable-reals) too, which Quicklisp fetches. The
library itself doesn't need that. Then:

```lisp
(ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test"
                "open-blackfire/benchmarks/test"))
(asdf:test-system "open-blackfire")
(asdf:test-system "open-blackfire/back-ends/photonic")
(asdf:test-system "open-blackfire/benchmarks")
```

Each test states a prediction that could be false, and the property tests
record their seeds, so a failure can be replayed. The tests of the quantum register compare
it with whole matrices, multiplied out in the test file from textbook matrices of the
gates, and with the photonic back end. The photonic tests compare
the back end with an ideal state-vector simulator written in the test file,
with its own gate matrices, and compare sampled groups with exact
distributions by binomial tails. Noise is compared with what it does to a density
matrix, by whole matrices and partial traces, and drawn runs with the mean by binomial
tails too. The tests of the benchmark check its quantum circuits, its noise, its charts and its pages, and
judge no times. The claims about the example states are tested for drawn states too. The bounds on states from samples
are compared with the trace distance from the true state, for drawn quantum circuits with noise. The gates and functors
of PROTOCOL-PHI are compared with the matrices that define them, phase included, in any mix of up to three functors. What is found as likeliest is
checked by a theorem that says how much likelier anything else can be, for counts that no state explains and for up to a hundred million runs. Noise from samples
is compared with the noise that the samples came from, by matrices worked out in the test file. Six questions ask whether the counts of whole
programs follow [the statistics of quantum mechanics](./docs/quantum-statistics.md), step by step. A
pass means the predictions survived the trials run: they are corroborated, not proven.

These tools live in `tests/tools/`:

- `coverage.lisp`: coverage with sb-cover, report in `./coverage/`.
- `deliberate-breaks.lisp`: breaks the library on purpose, in a fresh SBCL for each
  break, to show that the tests notice.
- `examples.lisp`: runs every example in `docs/` and compares the result with the page.
- `exports.lisp`: checks that `docs/` has every exported name, every gate and every noise.
- `hasse-diagrams.lisp`: writes the Hasse diagrams in the documentation.
- `quantum-circuits.lisp`: times whole quantum circuits, noise and measurement.
- `quantum-statistics.lisp`: asks about the statistics of quantum mechanics again, with new seeds and as many runs as wanted.
- `tomography.lisp`: prints how near states, processes and noise from simulated samples come to the true ones.
- `cz-cascades.lisp`: the brute-force check behind the one-CZ limit.
- `gates/`: the evidence for the [roadmap](./ROADMAP.md).

With LispWorks on Windows, `tests/tools/run-tests-lispworks.ps1` runs all
three suites from the top of the checkout, the way CI runs them with the other
Lisps. It starts `lw81.exe` from the `PATH` (`-Program` names another),
which needs Quicklisp in `quicklisp\` under the folder that LispWorks'
`user-homedir-pathname` names, with cl-falsify, cl-photonic, HYPERLATTICES, CL-ISAAC and PROTOCOL-PHI in
`quicklisp\local-projects\`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/tools/run-tests-lispworks.ps1
```

It shows what LispWorks printed and ends with `LISPWORKS-TESTS-PASSED` and
exit status 0 when all three pass, or `LISPWORKS-TESTS-FAILED` and exit
status 1. It works in Windows PowerShell 5.1 and in PowerShell 7, and reads
CR LF and LF alike. CI runs it with SBCL (`-Lisp sbcl`) on Windows to check
the script itself.

[cl-falsify]: https://github.com/thephoeron/cl-falsify

## Platform Support

CI runs on GitHub Actions for every push to main, every tag and every pull
request, on Ubuntu 24.04 (x86-64) with each Lisp installed from its most
recent binary release. A second workflow runs the tests with SBCL on macOS and
on Windows. The tests run only when Lisp source (`*.lisp`, `*.asd`) or the CI itself
(`.github/workflows/`, `.github/ci/`, `*.ps1`) has changed since the last
commit on the branch whose run passed with the tests of SBCL on Linux run;
otherwise every job finishes as skipped, which GitHub counts as passed. A
newer commit on a pull request cancels the run still going for an older
one. On all but SBCL and Clozure CL they run in four processes at once, and for Clasp on two runners with half of the tests each. Results of version 0.15.0 (2027-01-02), where no other is named:

| Implementation | Version | Result |
|----------------|---------|--------|
| SBCL | 2.6.11 (sbcl.org binary release) | passes: core 299 tests, 16405 trials; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| Clozure CL | 1.14 (binary release) | passes: core 299 tests, 16404 trials, one of the tests skipped; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| ECL | 21.2.1 (Ubuntu's package; ECL publishes no Linux binaries) | passes: core 299 tests, 16404 trials, one of the tests skipped; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| ABCL | 1.9.2 (abcl.org binary release) | passes: core 299 tests, 16405 trials; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| Clasp | 3.0.1-432-g90f0ff882 (the developers' nightly Ubuntu 24.04 package) | passes: core 299 tests, 16404 trials, one of the tests skipped; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| CLISP | 2.49.93+ (Ubuntu's package 1:2.49.20210628.gitde01f0f-3.1build3) | passes: core 299 tests, 16404 trials, one of the tests skipped; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| CMUCL | 21f (common-lisp.net binary release) | passes: core 299 tests, 16404 trials, one of the tests skipped; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| SBCL on macOS | 2.6.11 (Homebrew), macOS 26.7.3 arm64 | passes: core 299 tests, 16405 trials; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| SBCL on Windows | 2.6.11 (sbcl.org installer), Windows Server 2025 x86-64, files with CR LF | passes: core 299 tests, 16405 trials; photonic 22 tests, 1575 trials; benchmark 43 tests, 1561 trials |
| LispWorks on Windows | 8.1.2 | version 0.4.0 passes: core 55 tests, 4305 trials; photonic 17 tests, 1411 trials (2026-12-23); later versions have not been run with it; not in CI, run by the maintainer with `tests/tools/run-tests-lispworks.ps1` |

The test that some skip gives the quantum register an infinite float, which those Lisps don't make.

SBCL on Linux decides whether a CI run passes; each of the other Lisps shows
its own result. macOS and Windows are optional: CI doesn't wait for them, and
gives up on one that has no machine after 6 minutes. The Windows job checks every
text file out with CR LF line ends, so the tests run on files with Windows
line ends; that needs cl-falsify 0.1.2 or later. The library is also meant
for LispWorks, which CI can't run: `tests/tools/run-tests-lispworks.ps1` runs
the tests with it on Windows, by hand.

## About this release

Versions 0.8.0, with the gate T, 0.9.0, with turns by any angle, 0.9.1, with the example states, 0.10.0, with
states from samples, 0.11.0, with programs for PROTOCOL-PHI, 0.12.0, with measured noise, 0.13.0, with fidelities and processes, 0.14.0, with lost runs and errors of reading, and 0.15.0, with maximum likelihood and other axes, were prepared by Claude (Anthropic), orchestrated by "the Phoeron" Colin J.E. Lupton, who wrote OPEN-BLACKFIRE and
maintains it.

## License

Copyright &copy; 2022&ndash;2027, "the Phoeron" Colin J.E. Lupton

Released under the MIT License. See [LICENSE](./LICENSE) for more information.
