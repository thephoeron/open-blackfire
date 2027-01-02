# Changelog

All notable changes to OPEN-BLACKFIRE are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.15.0] - 2027-01-02

### Added

- [Maximum likelihood](docs/tomography.md#the-likeliest-state-and-the-likeliest-process): `sampled-quantum-register` and `sampled-quantum-process` take `:estimate :likelihood`, for states of up to 4 qubits and processes on 1 or 2. In the means of all trials it comes nearer to the truth than the nearest state or process:
  for a CNOT more than twice as near, and for mixed states by a few hundredths of the distance. The bound is proved in the same way, and isn't smaller. Lost runs and errors of reading are part of the likelihood. What is returned is proved to be likeliest but for the factor e^(1/10), with up to 10^9 runs in all, its short numbers included, unless `:digits` asks for shorter ones.
  The search works in whole numbers, so every Lisp finds the same.
- [Any axes](docs/tomography.md#other-axes-and-other-prepared-states) in place of x, y and z: three rationals whose squares add up to 1, each with an exact gate. And any prepared states of a process, four of them at least. All estimates, fidelities, `agrees-p` and `state-samples-bound` take them, with proved bounds.
- `all-axes` takes a list of axes as an optional argument.
- A run on the photonic back end takes a gate of one qubit as an object, as `axes-quantum-circuit` returns it for other axes.
- 24 tests and 52 deliberate breaks, and three more tables of `tests/tools/tomography.lisp`.

### Changed

- `unseen-axes` goes by the axes that each qubit has. For x, y and z it returns what it did.
- The e-mail address of the maintainer in the system definitions and the tools.
- In CI two runners share the tests on Clasp, which took one of them up to 23 minutes. All of them still run.

## [0.14.0] - 2027-01-01

### Added

- [Runs that get lost](docs/tomography.md#runs-that-get-lost): `make-process-context` counts them for each state that was prepared, and `sampled-quantum-process`, `sampled-noise` and `sampled-fidelity` then return how often a run gets through as well, with a proved bound. The process that
  is found loses runs as the samples show it. `make-sample-context` takes `:lost`, and `context-lost` returns it.
- [Errors of reading](docs/tomography.md#errors-of-reading): `sampled-readout` makes a `readout-model` from runs of prepared bits, for detectors apart or in groups, and for those that lose 1 more often than 0. `sampled-quantum-register`, `sampled-fidelity`, `sampled-quantum-process` and
  `sampled-noise` take it as `:readout`, and count in their bounds that it was found from samples too.
- `corrected-mean`, with a proved bound, and `corrected-shares`, for the counts of any program. `readout-model-excess` says when detectors that are taken to be apart aren't.
- `process-context-of-group` in the photonic back end, which counts its runs that were not accepted. Its CZ is found from its own samples: it gets through in 1 of 9 runs.
- A Hasse diagram of the ways to group detectors, 19 tests and 22 deliberate breaks.
- The roadmap has [kinds of measurement](ROADMAP.md#kinds-of-measurement).

### Changed

- The generic functions `sampled-quantum-register`, `sampled-fidelity`, `sampled-noise` and `sampled-quantum-process` let every keyword through, so that a later option breaks no method that somebody wrote for them. The methods here refuse an option that they don't know with an `operation-error`, unless the call has `:allow-other-keys t`.
- CI takes version 2.0.0 of PROTOCOL-PHI, and prints which tests took the longest. On all Lisps but SBCL and Clozure CL it runs the tests in four processes at once, and all of them still.
- A test of confirmed quantum circuits asks for bounds with the chance of one in a billion to be wrong, in place of 1/1000. For one qubit such a bound is wrong as often as its chance says, so the test failed now and then with right bounds.

## [0.13.0] - 2027-01-01

### Added

- [Tomography of states and processes](docs/tomography.md), the first of four parts.
- `fidelity`, exact, of two states or of a process and a gate, and `average-gate-fidelity`. `sampled-fidelity` finds it from counts alone, with a proved bound on both sides, along the few settings of
  `fidelity-axes`.
- `quantum-register-distance`, the trace distance of two states, and `state-samples-bound`, a bound on how far any given state is from the one that samples come from.
- `quantum-process`, a class between `quantum-operation` and `noise-map`, for what a step of a program does, its noise included. It takes a step, as a gate does. `make-quantum-process` makes one from a gate, a quantum circuit, noise or a matrix in any of three
  forms, two of which `quantum-process-choi-matrix` and `quantum-process-pauli-matrix` return.
- `sampled-quantum-process`: the process nearest to samples, with a second bound that is small near a gate, for 3 qubits too, when preparing and measuring can be trusted.
- `sampled-quantum-register` takes `:estimate`. With `:nearest` it keeps the small parts of a mixed state. Without it, it returns what it did.
- Tests of [the statistics of quantum mechanics](docs/quantum-statistics.md): six questions about the counts of whole programs, step by step, which all together refuse a right system once in a million at most, and 14 systems that they have to refuse.
  `tests/tools/quantum-statistics.lisp` asks them again with new seeds.
- Two Hasse diagrams, one of them new, 37 tests and 33 deliberate breaks.

### Changed

- `noise-map` is under `quantum-process`, and so still under `quantum-operation`. `compose-noise-maps` returns a process that takes a step when one of its arguments does.
- `sampled-noise` returns the noise nearest to the samples, in place of some noise near them. It comes nearer to the truth on average, and its bound is smaller. For 3 qubits it takes 20 to 40 seconds, where it took 2.
- Without `:digits` its bound grows by less than a hundredth for the rounding, where it was a tenth. The longer numbers make a program with such noise slower. `:digits 8` is about what it chose before.
- The tests refuse a right count once in a billion, in place of once in a million.

### Fixed

- Noise from samples could stay up to 0.03 away from them, however many there were. When a matrix was nearly a multiple of 1, its eigenvectors got longer or shorter, by rounding, and the noise was then made too small. No bound was wrong. It was so since 0.12.0, and the rounding since 0.10.0.

## [0.12.0] - 2026-12-31

### Added

- [Measured noise](docs/measured-noise.md), in the new package `blackfire/noise`, and a method for the last functor of PROTOCOL-PHI,
  `quantum-chaotic`. It returns a function with the noise of its system in it: on the qubits of each gate, or, with a class as a signature, on
  all qubits after each step.
- `noise-map`, a class under `quantum-operation` for noise as an object. `make-noise-map` makes one by name, from outcomes, from another operation or from
  its one matrix. `noise-map-matrix`, `noise-maps-equal-p`, `noise-map-distance` and `compose-noise-maps` go by that matrix, and
  `quantum-circuit-noise-map` finds that of a whole program on up to 3 qubits.
- `noise-model`, the noise of a whole system in parts, with `make-noise-model`, `noise-model-parts`, `move-noise-model` for other qubits, and
  `system-noise`, which a class of your own can have a method for. `make-virtual-quantum-system` takes a model as `:noise`.
- `quantum-circuit-steps`: a quantum circuit as steps of gates that share no qubit.
- Noise from samples. `sampled-noise` finds that of 1 to 3 qubits, with a proved bound, and divides out errors of preparing and measuring.
  `sampled-noise-model` finds that of a whole system, with noise that pairs share, says how far it is from the samples, and has no proved bound. `noise-model-excess` can refute a
  model. `system-settings` and `prepared-quantum-circuit` say what to run.
- `quantum-register-sampling-bound` counts the use of noise that was found from samples.
- A Hasse diagram, 38 tests and 37 deliberate breaks. Another system, `open-blackfire/test/cl-oqs`, compares noise maps with those of
  [CL-OQS](https://github.com/thephoeron/cl-oqs), and isn't part of the other tests.

### Changed

- `u`, `u[2]` and `u[3]` are one operation each, `:u`, a new gate. They were three, and have the same matrix. So noise after a gate comes once after them.

## [0.11.0] - 2026-12-31

### Added

- [The virtual quantum system](docs/system.md), in the new package `blackfire/system`: a quantum register that programs for
  PROTOCOL-PHI 2.0.0 run on. `make-virtual-quantum-system` makes one from a number of qubits or from a quantum register,
  and all that works on a quantum register works on it.
- Methods for all 36 gates of PROTOCOL-PHI, so that its 26 other names work too, and for `measure` and
  `non-demolition-measurement`. `u-theta` and `u2` are the gates of QGAME, and `u[0]` that of the header of OpenQASM 2.0.
- Methods for the functors `adjoint`, `controlled`, `double-controlled` and `controlled-adjoint`, for any function of a system, with
  controls one by one or as a list.
- A method for `hermitian`, which makes a function Hermitian with one more qubit, as Harrow, Hassidim and Lloyd do with a
  matrix, and one for `doubled`, which does a function together with its complex conjugate on as many other
  qubits, as Coecke and Kissinger do with a box. PROTOCOL-PHI defines neither.
- `function-quantum-circuit`: the operations that a function would do to a system, as a quantum circuit.
- The operations `(:adjoint OPERATION)` and `(:conjugate OPERATION)`, `gate-conjugate`, and the gates `:u-theta` and `:u2`.
- A Hasse diagram of the class, 25 tests and 24 deliberate breaks.

### Changed

- **Every name that refers to a register now says `quantum-register`, and every one that refers to a circuit
  `quantum-circuit`.** The pages, docstrings and messages say so too. The old names are gone, so code that uses one of
  them has to change:

  | Before | Now |
  | --- | --- |
  | the package `blackfire/register` | `blackfire/quantum-register` |
  | the class `register` | `quantum-register` |
  | `make-register` | `make-quantum-register` |
  | `register-qubits` | `quantum-register-qubits` |
  | `register-hyperlattice` | `quantum-register-hyperlattice` |
  | `register-order` | `quantum-register-order` |
  | `register-seed` | `quantum-register-seed` |
  | `register-success-probability` | `quantum-register-success-probability` |
  | `register-error-bound` | `quantum-register-error-bound` |
  | `register-sampling-bound` | `quantum-register-sampling-bound` |
  | `sampled-register`, in `blackfire/samples` | `sampled-quantum-register` |
  | `confirm-register`, in `blackfire/samples` | `confirm-quantum-register` |
  | `run-circuit` | `run-quantum-circuit` |
  | `sample-circuit` | `sample-quantum-circuit` |
  | `axes-circuit`, in `blackfire/samples` | `axes-quantum-circuit` |
  | `circuit-groups`, in `blackfire/samples` | `quantum-circuit-groups` |
  | the argument `:circuit` of `confirm-register` | `:quantum-circuit` |
  | `register-workload`, in `blackfire/benchmarks` | `quantum-register-workload` |
  | `google-circuits`, in `blackfire/benchmarks` | `google-quantum-circuits` |
  | `drawn-circuits`, in `blackfire/benchmarks` | `drawn-quantum-circuits` |
  | the argument `:circuits` of a workload, in `blackfire/benchmarks` | `:quantum-circuits` |

  The files are renamed too: `docs/quantum-register.md` was `docs/register.md`, `src/` and `tests/` have a
  `quantum-register.lisp` in place of `register.lisp`, `benchmarks/` and `tests/tools/` a `quantum-circuits.lisp` in place of
  `circuits.lisp`, and `tests/whole-quantum-circuits.lisp` was `tests/whole-circuits.lisp`. In
  `benchmarks/published.sexp` the key `:circuit` is `:quantum-circuit`.
- `open-blackfire` depends on PROTOCOL-PHI 2.0.0 and closer-mop.
- The refusal of an unknown gate names `:adjoint` and `:conjugate` beside `:controlled`.

## [0.10.0] - 2026-12-31

### Added

- [States from samples](docs/samples.md), in the new package `blackfire/samples`. `make-sample-context` takes counts
  along an axis for each qubit, as `sample-qubits`, `sample-runs` and the photonic back end return them, and
  `make-state-samples` the contexts of one state. `axes-circuit` and `all-axes` give the settings.
- `sampled-register`: a register in the state nearest to samples along all settings of x, y and z, for up to about 6
  qubits. When settings are missing it signals `undetermined-state`, and `unseen-axes` lists them.
- `register-sampling-bound`: how far off such a state can be, and the chance that this is wrong. It is 0 for every
  other register, and stands apart from `register-error-bound`.
- `agrees-p`: whether a state is among those that samples leave open, for any settings.
- `confirm-register`: a bound on the distance between the state of a register and the one that samples come from. For GHZ
  and cluster states of any size two settings are enough. With `:circuit` it confirms the states of shallow circuits
  with T gates and turns too, from samples along the settings that `confirming-axes` returns.
- `sampled-register` with `:groups` estimates groups of qubits one by one, on more than 6 qubits, with `:apart` for groups
  that are known to be independent. `circuit-groups` returns those of a circuit, and `part-samples` the samples of some
  qubits.
- `sampled-groups` and `sampled-order`: groups and an order of the qubits that samples suggest. They are guesses.
- A Hasse diagram of the events that confirm a Bell state, 32 tests, one of them of the photonic back end, and
  23 deliberate breaks.

### Changed

- The list of what comes next in README.md follows ROADMAP.md, with its numbers.
- ROADMAP.md has states from neighbors, for later.

## [0.9.1] - 2026-12-30

### Added

- [Examples of quantum states](docs/states.md): 19 states, pure and mixed, each made by a circuit, and which
  representation suits each of them. The other representations are vectors, density matrices, Bloch vectors, a
  discrete Wigner function, stabilizer tableaus and decision diagrams.
- Hasse diagrams of the events of a Bell state and of its mixture, and of a qubit after the gate T.
- 14 tests of what that page claims.

### Changed

- The table of example states in ROADMAP.md says what suits each state. Four examples are new. One state that
  it called inexact has been exact since 0.8.0, and one that no short circuit makes is replaced.

### Fixed

- A Hasse diagram and a sentence of docs/register.md, and a sentence of docs/noise.md, that GitHub Pages turns
  into tables. Its converter takes a paragraph for a table when each line of it has a | in it.

## [0.9.0] - 2026-12-30

### Added

- Turns by any angle, in every gate that takes one: `(:pi R TOLERANCE)`, `(:radians A TOLERANCE)`, or a
  plain number of radians when `*angle-tolerance*` is set. The angle stands for the simplest exact turn
  within the tolerance, and what stands for −A undoes it exactly. Such an angle always takes a control.
- More angles that are exact: `(:pi R)` when 4*R* is a whole number, and `(:half-tangent T)` for a
  number T with √2.
- `nearest-turn`, which finds that turn, with a bound on what it changes.
- `gate-error-bound` and `register-error-bound`: how far off any probability can be, in any state and
  over a whole run. Both are 0 as long as all is exact. `make-gate` takes an *error-bound* for a matrix
  that its caller has rounded.
- π, the cosine and the sine in whole numbers, with bounds on their errors, so every Lisp finds the same
  turn.
- The Fourier transform in the benchmark, on 18 to 64 qubits, and samples of its result, both beside
  published times. The transform takes 2 to 6 times as long as with decision diagrams, and samples are far
  slower than theirs: 3.7 s and 0.22 s for a million on 16 qubits, 18,000 s and 0.63 s on 48.
- 18 tests of angles, one of the photonic back end, 3 of the benchmark and 22 deliberate breaks. The
  tests use COMPUTABLE-REALS as one more reference, on the Lisps where it runs. The library doesn't
  depend on it.

### Changed

- The reason in an `inexact-operation` for an angle names the new ways to give one.
- A circuit without such angles gives the states, the probabilities and the draws that it gave.

### Fixed

- The benchmark finds the commit in a linked git worktree. It recorded none there.
- Rule 6 of [benchmarks/README.md](benchmarks/README.md) said that damping needs a rational root. Since
  0.8.0 a rational times √2 works too.
- ROADMAP.md said that each more digit of an angle costs about 7 bits, where it is 3.3, and that errors
  add at most, which holds for whole runs and not for a state after a rare result.

## [0.8.0] - 2026-12-26

### Added

- The gates T, its inverse and controlled Hadamard, exactly: `:t`, `:tdg` and `:ch`. The state after
  them is a `root-two-quantum-hyperlattice`, new in HYPERLATTICES 2.4.0, whose probabilities are
  numbers *p* + *q*√2. `register-success-probability`, `measure-qubits` and `operation-outcomes`
  return such numbers too, and a draw against one is exact.
- `make-gate` and `make-quantum-operation` take numbers of `make-root-two-number` in matrices and
  weights.
- Controls on gates whose unitary matrix has √2, such as Hadamard and quarter turns. They were
  refused.
- `:damp` with a rate whose root has √2 in it, such as 1/2.
- Google's random circuits in the benchmark, for as many qubits as SliQSim's and FeynmanDD's papers
  have times for: 16 to 90 with 5 cycles, and 16 to 25 with 10. Their files are not in the
  repository, and [benchmarks/README.md](benchmarks/README.md) says how to get them.
- 14 tests with √2, against whole matrices whose entries are polynomials in e^(iπ/4), and
  14 deliberate breaks.

### Changed

- `open-blackfire` depends on HYPERLATTICES 2.4.0 or later.
- `:t`, `:tdg`, `(:controlled (c) (:h q))` and `(:damp q 1/2)` don't signal `inexact-operation`
  any more. Code that counted on that has to change.
- A circuit without √2 gives the states, the probabilities and the draws that it gave, in the same
  time.
- ROADMAP.md has a language for circuits as its eighth milestone, and the later ones move by one.

## [0.7.0] - 2026-12-24

### Added

- Charts of the benchmark, drawn as SVG by the system itself: [docs/benchmarks.md](docs/benchmarks.md)
  with images, and [an interactive page](docs/benchmarks-interactive.html) where every mark says its
  value, in HTML and CSS without a script. They show our times in every version beside the published
  ones, how both grow with the number of qubits, how far each simulator is from the best time, and
  what each version made faster or slower.
- Every run of the benchmark so far, with one of version 0.2.0. The charts take the last run of
  each version. Runs of steps between versions are kept apart in `benchmarks/results/not-charted/`.
- `benchmarks/pair.lisp`, which times two versions in turn. The newer one is timed twice, and what
  moves between those two times is the band in which nothing counts as faster or slower.
- `benchmarks/profile.lisp`, the functions that take the most time for each kind of circuit, by SBCL's
  profiler, and in each run how the time and the size of the state go along a circuit.
- The linear networks of FeynmanDD's paper in the benchmark, 30 circuits on 20, 30 and 40 qubits with
  their published times, and deep circuits with turns in a register that keeps every amplitude.
- `benchmarks/earlier.lisp`, which times versions from before the benchmark.

### Changed

- The benchmark keeps a number for each circuit. When a circuit changes, its older times leave the
  pages, and those of all others stay.

The library itself is that of 0.6.0.

## [0.6.0] - 2026-12-24

### Added

- `sample-qubits`, what many measurements of one state find, as the lists of bits that come out
  and how many times each does. The register keeps its state. 1,000 samples of a GHZ state of
  100 qubits take 8 ms with the circuit, in place of 23 s.
- `sample-runs`, what many noisy runs of a circuit find, as `sample-qubits` returns it. Runs in the
  same state share the work. 30,000 runs of a GHZ circuit on 64 qubits with three kinds of noise
  after each gate take 3.2 s, in place of 1,200 s.
- `suggest-order`, which looks for an order of the qubits in which the state of a circuit stays
  small, and the argument `:order` of `make-register`, which takes one. `register-order` reads it.
  The usual order stays the default. A random circuit on 40 qubits that doesn't end in 5 s in
  the usual order takes 0.006 s, and three of five on 80 qubits take 0.02 to 0.2 s.
- The argument `:encoding` of `make-register`. With `flat-basis`, new in HYPERLATTICES 2.3.0, a
  register keeps every amplitude, still exact, for deep circuits on up to about 25 qubits. 20 layers of
  a circuit on 16 qubits take 0.13 s, where a tensor train passes 10 s. `tensor-train` stays the
  default.
- Tests of long circuits, against whole matrices, against the amplitudes of circuits on up to 70
  qubits, on 1,000 qubits, and against the same operations one by one. Tests of samples against
  the density matrix, and of draws that agree with a chance in their first 32 or 64 bits. Tests of
  drawn orders against whole matrices, and of the bounds that the search uses. Tests of
  flat registers against whole matrices, amplitudes and tensor trains, and of many noisy runs
  against density matrices. 30 deliberate breaks.

### Changed

- `run-circuit` and `sample-circuit` do all the gates between two operations that need the
  state in one call of `transform-in-turn`, new in HYPERLATTICES 2.3.0, which joins gates that
  share a qubit. States, probabilities, draws and refusals are those of 0.5.0, in less time:
  a GHZ state of 1,000 qubits and one probability take 4.7 ms in place of 1.6 s.
- `sample-circuit` draws an outcome that doesn't depend on the state, such as a flip, before it
  moves the state, so that it goes into the same call as the gates around it. The draws keep
  their order, so a seed gives the bits that it gave.
- `measure-qubits` draws the bits of all qubits before it moves the state, once. The bits and
  the probability are those of 0.5.0. Measuring 1,000 qubits takes 6 ms with the circuit, in
  place of 1.8 s.
- `open-blackfire` depends on HYPERLATTICES 2.3.0 or later. Its faster inner products take the
  mean after an eighth flip on 10 qubits from 1.2 s to 0.07 s.
- The benchmark gives a circuit to the register in parts of as many operations as there are
  qubits. It gave one gate at a time, which nobody does who has the whole circuit. Its circuits
  are the same, and so is its number. It draws 1,000 samples and 30,000 noisy runs by
  `sample-runs`, and also times GHZ and Bernstein-Vazirani states alone, and on 10,000 qubits.

## [0.5.0] - 2026-12-23

### Added

- A benchmark, in `benchmarks/` and the system `open-blackfire/benchmarks`. One command for
  LispWorks and one for SBCL time circuits on the register, runs that are measured, noisy
  runs, and the photonic back end, and write a file of results.
- `benchmarks/published.sexp`, with times that others have published for the same circuits, each
  with its paper and table, and `benchmarks/comparison.md`, a page that is written from them
  and from the results.
- A suite of tests for the benchmark, `open-blackfire/benchmarks/test`, which CI runs. It
  judges no times.

The library itself is that of 0.4.0.

## [0.4.0] - 2026-12-23

### Added

- Operations with several outcomes. The class `quantum-operation` holds a list of weights and
  linear maps, one for each outcome. `make-quantum-operation` makes one from matrices, and
  refuses outcomes whose probabilities could add up to more than 1.
  `quantum-operation-qubits` and `quantum-operation-maps` read it.
- Noise by name, in circuits as gates are: `:bit-flip`, `:phase-flip`, `:bit-phase-flip`,
  `:depolarize` on one or two qubits, `:reset`, `:damp` and `:lose`, with rational chances.
  `noise-names` lists them. A method on `find-operation`, with one on
  `operation-parameter-count`, adds more.
- `measure-qubits`, which returns the bits and their probability, and leaves the register in
  the state that belongs to them.
- `operation-outcomes`, the set of states that an operation can lead to, with their
  probabilities, and `sample-circuit`, which goes on with one that is drawn.
- `make-register` takes a `:seed`, and `register-seed` reads it. The same seed gives the same
  run on every Lisp. `register-success-probability` is the chance of a run that counts.
- A page of documentation, `docs/noise.md`, 17 tests of noise and measurement, and 29
  deliberate breaks. `tests/tools/circuits.lisp` times noise as well.

### Changed

- `open-blackfire` depends on CL-ISAAC 2.0.0 or later. Quicklisp has 1.0.8, which signals an
  error on SBCL after 256 numbers, so CL-ISAAC has to be cloned from GitHub.
- `gate` is a subclass of `quantum-operation`, since a gate is the operation with one outcome,
  which is certain. The classes of gates and their functions stay.
- `run-circuit` and `apply-operation` go on with the mean when an operation has several
  outcomes, and `operation-maps` returns one map for each. For gates nothing changes.
- An `operation-error` for a matrix of a wrong size or for an unknown name is worded anew.

### Fixed

- Two tests of the photonic back end compared rare outcomes with an interval that is too
  narrow for them, so a correct library failed now and then. They use exact binomial tails.
- The test `decoding-patterns` of the photonic back end claimed nothing when it drew a
  bunched photon with one qubit, or a photon in an extra mode with no extra modes. It draws
  only cases that it can check.

## [0.3.0] - 2026-12-23

### Added

- Gates as objects. The class `gate` holds a linear map on qubits of its own, made from a
  matrix and checked once, and `monomial-gate`, `diagonal-gate`, `permutation-gate` and
  `identity-gate` say how a gate acts. `make-gate` reads a matrix and picks the most specific
  class. `gate-qubits` and `gate-map` read a gate.
- `find-gate`, a generic function with a method for each name, and `gate-angle-count`. One
  method on `find-gate` adds a gate that works in circuits, under controls and on any
  qubits. With angles it needs one on `gate-angle-count` too.
- `gate-adjoint` and `controlled-gate`, which make gates from gates.
- An operation can begin with a gate in place of a name.
- A section on gates as objects in `docs/register.md`, with a Hasse diagram of the classes.
- Tests of the gates, one of which settles that each has its textbook matrix for every angle,
  and 16 deliberate breaks. `tests/tools/circuits.lisp` times whole circuits.

### Changed

- `open-blackfire` depends on HYPERLATTICES 2.2.0 or later.
- A gate without angles is made when the library is loaded, and an operation puts its map on
  the register. Circuits on 6 to 64 qubits ran about 4 to 35 times faster than with 0.2.0 on
  HYPERLATTICES 2.1.0, with SBCL. A single turn of one qubit takes about three times as long, 0.02 ms.
- Methods on `find-gate` replace the internal table of gates. Every name of 0.2.0 stays, and
  drawn circuits end in the same states. The reason that an `inexact-operation` gives for a
  controlled gate is worded anew.
- ROADMAP.md has gates as objects as its second milestone, and the later ones move by one.

### Fixed

- The number of a term went on qubit 0 of the register, so the linear map of a gate could
  touch a qubit that the operation does not name. The maps were right.

## [0.2.0] - 2026-12-23

### Added

- The package `blackfire/register`: a register of qubits on a projection hyperlattice of
  HYPERLATTICES, with `make-register`, `register-qubits`, `register-hyperlattice`,
  `apply-operation` and `run-circuit`. Circuits are the lists of operations that the
  photonic back end takes.
- 23 exact gates, listed by `gate-names`, any number of controls with `:controlled`, and
  turns by any angle A for which tan(A/2) is rational. `operation-maps` gives the linear
  maps of an operation.
- The conditions `operation-error` and `inexact-operation`. A gate that no complex
  rational matrix gives, such as T, is refused and never rounded.
- `docs/register.md`, with every exported name and every gate, and
  `tests/tools/examples.lisp`, `tests/tools/exports.lisp` and
  `tests/tools/hasse-diagrams.lisp`, which check its examples, check that nothing is
  missing, and draw its diagram.
- Tests of the register against whole matrices and against the photonic back end, and 20
  deliberate breaks. `BREAKS_PART` runs a part of the breaks.
- ROADMAP.md, the plan for quantum gates and example states, with scripts in
  `tests/tools/gates/` that check what it says.

### Changed

- The folder of the tests and their tools is `tests/`, and was `t/`. The systems and
  packages keep their names.
- `open-blackfire` depends on HYPERLATTICES 2.1.0 or later, which is not in Quicklisp:
  clone it into `~/quicklisp/local-projects/`. It had no dependency before.
- CI checks HYPERLATTICES out from its main branch. The first push of a new branch runs
  the tests only when it differs from main in Lisp source or in the CI itself.
- CI: only SBCL on Linux decides whether a run passes. SBCL on macOS and on
  Windows is optional, in the new workflow `other-systems.yml`, so a run no
  longer waits for them. That workflow stops when a machine is still missing
  after 6 minutes. The time limits of all jobs are shorter: 5 to 20 minutes,
  where they were 45. A download of a Lisp that fails is tried again for about
  a minute.

## [0.1.3] - 2026-12-21

### Added

- Continuous integration with SBCL on macOS (Homebrew) and on Windows
  (sbcl.org's installer). The three SBCL jobs, on Linux, macOS and Windows,
  now decide whether a run passes. The Windows job checks every text file
  out with CR LF line ends, which needs cl-falsify 0.1.2 or later.
- `t/tools/run-tests-lispworks.ps1`, which runs both suites with LispWorks
  (`lw81.exe`) on Windows and reports a pass or a failure, in Windows
  PowerShell 5.1 or PowerShell 7. CI checks it with SBCL.

### Changed

- CI starts on pushes to main and on tags, and once for each commit on a
  pull request. The tests run only when Lisp source or the CI itself has
  changed since the last commit on the branch whose run passed with all
  three SBCL jobs' tests run; otherwise every job is skipped and counts as
  passed. A newer commit on a pull request cancels the run still going for
  an older one.

## [0.1.2] - 2026-12-20

### Added

- A logo for the README and the documentation site: a black flame inside
  a white flame, after the epigraph's black fire upon white fire. The
  black flame fades upward through indigo and violet into a soft glow,
  standing in for the ultraviolet that screens cannot show. It is in
  `docs/assets/images/` as an SVG and a 512-pixel PNG, placed the way
  cl-structural-diff places its logo.

## [0.1.1] - 2026-12-20

### Added

- An epigraph at the top of the README and the documentation home page:
  the Torah written in black fire upon white fire, from Midrash Tanchuma,
  Bereshit 1. The Hebrew is the public-domain Torat Emet text.

### Changed

- The documentation site uses the Minimal theme for GitHub Pages
  (`pages-themes/minimal@v0.2.0`), as cl-structural-diff does, in place
  of the Hacker theme. Its home page is now `docs/index.md`.

## [0.1.0] - 2026-12-19

A clean slate, and the first back end. Version 0.0.1 no longer loaded: on SBCL 2.6.11 with today's
Quicklisp, compiling its IBM Quantum package stops at a name conflict
between `YASON:ENCODE` and `JSON-MOP:ENCODE`. Past that, its 30 request
methods used a variable that was never bound, five of its eight IBM source
files were never loaded, and it targeted `api.quantum-computing.ibm.com`,
which IBM's migration guide says can no longer be used. Under SemVer §4 a
0.y release may remove public API, so 0.1.0 removes all of it rather than
deprecating code that never ran.

### Removed

- The package `open-blackfire/quantum-cloud/ibm-quantum` (nickname
  `obfq/ibm`) and all 71 of its exported symbols: the IBM Quantum v2 JSON
  serialization classes (`check`, `health-response`, `hub`, `backend`,
  `object-storage-info`, `hub-info-hub`, `hub-info-group`,
  `hub-info-project`, `hub-info`, `run-job-response`, `job-input`,
  `object-storage-url`, `job`, `job-data-uploaded-response`, `info-queue`,
  `job-status`, `parameter`, `device-props-gate`, `qubit`,
  `device-properties`, `job-update`, `gate`, `hamiltonian`, `u-channel-lo`,
  `device`, `cmd-def`, `discriminator`, `meas-kernel`, `pulse`,
  `device-defaults`, `jobs-limit`, `backend-status`,
  `booking-hub-info-hub`, `booking-hub-info-group`,
  `booking-hub-info-project`, `booking-hub-info`, `booking`, `date`,
  `access-token`, `api-token`, `urls`, `user`, `version-response`), the
  request methods (`get-user-bookings`,
  `get-device-bookings-by-backend-name`,
  `get-my-jobs-statuses-from-project-versioned`,
  `get-my-jobs-statuses-from-project`, `cancel-job`, `job-data-uploaded`,
  `get-job-download-url`, `get-job-upload-url`, `get-job-properties`,
  `get-result-download-url`, `job-result-downloaded`,
  `get-job-status-versioned`, `get-job-status`, `get-job-versioned`,
  `update-job`, `get-job`, `run-job`, `get-project-devices-with-version`,
  `get-device-with-specific-configuration-by-backend-name-by-name-hub`,
  `get-jobs-limit`, `get-device-properties`, `get-device-queue-status`,
  `all-hubs-as-collaborator`, `health`, `login-with-api-token`, `me`,
  `version`) and `*ibmq-server*`.
- The whole `quantum-cloud/` tree, including the IBM API's OpenAPI files.
- Reading `~/.blackfirerc` and changing YASON's global settings at load
  time.
- The system `open-blackfire/docs`, which had no components.
- The dependencies on closer-mop, protocol-phi, alexandria, serapeum,
  dexador, uri-template, yason, json-mop, cl-strings and simple-config.
  OPEN-BLACKFIRE now depends on nothing; later releases add what they use.
- The packages `open-blackfire/asdf` and `blackfire/asdf` that the .asd
  files made. Both files made a package named `BLACKFIRE/ASDF`, so loading
  both clashed.

### Changed

- The `blackfire` package moved from `blackfire.lisp` to `src/package.lisp`
  and gained a docstring. It still uses only COMMON-LISP and exports
  nothing.
- `VERSION` holds the string `"0.1.0"`. In 0.0.1 it held `0.0.1` unquoted,
  which READ returns as a symbol, so the systems had no valid version.

### Added

- The photonic back end, `open-blackfire/back-ends/photonic` (package
  `blackfire/back-ends/photonic`): runs of dual-rail qubit operations on any
  cl-photonic device, taken as groups of basis-state samples. It exports
  `make-photonic-sample-source`, `take-sample-group`,
  `exact-basis-distribution`, `operations-unitary`, `decode-pattern`,
  `operation-names`, the classes and readers of sources, samples and sample
  groups, and the condition `photonic-operation-error`. A run may hold at
  most one CZ or CNOT, because postselected CZ gates don't cascade.
- A cl-falsify test suite for the core, `open-blackfire/test` (7 tests, 306
  trials), and one for the photonic back end,
  `open-blackfire/back-ends/photonic/test` (15 tests, 1199 trials).
- `t/tools/coverage.lisp`, `t/tools/deliberate-breaks.lisp` and
  `t/tools/cz-cascades.lisp`.
- CI on GitHub Actions: SBCL, Clozure CL, ECL, ABCL, Clasp, CLISP and CMUCL,
  one job each, with only SBCL's result deciding the run.
- This changelog.

## [0.0.1] - 2022-05-14

The first release.

[0.1.0]: https://github.com/thephoeron/open-blackfire/compare/0827557...v0.1.0
[0.0.1]: https://github.com/thephoeron/open-blackfire/tree/0827557
