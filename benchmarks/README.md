# Benchmarks of OPEN-BLACKFIRE

This folder times the quantum register on fixed quantum circuits, and puts the times beside
published times of other simulators. [comparison.md](comparison.md) is the page to read. This one
says how to run the benchmark, how to read the page, and how to add to it.

## Run it

It needs Quicklisp in the home folder and, in `quicklisp/local-projects/`, what OPEN-BLACKFIRE
itself needs there:
[HYPERLATTICES](https://github.com/thephoeron/hyperlattices) 2.4.0 or later and
[CL-ISAAC](https://github.com/thephoeron/cl-isaac) 2.0.0 or later, since Quicklisp's versions
are older. With [cl-photonic](https://github.com/thephoeron/cl-photonic) there too, it times
the photonic back end as well.

From the top of the checkout, in SBCL:

```
sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/run.lisp
```

If Quicklisp stops because it can't rename `system-index.txt` in `quicklisp/local-projects/`,
which can happen on Windows when another program has the file open, close other Lisps, delete
that file and start again. Quicklisp writes a new one.

Google's random quantum circuits are timed only when their files are there. They are not in this
repository. The papers took them from [sboixo/GRCS](https://github.com/sboixo/GRCS), and so does the
benchmark, from its commit f4981a7 of 2019-01-28. Clone that, unpack the twelve archives in
`inst/rectangular/cz_v2/` that have a time in the papers, and name the folder:

```
git clone https://github.com/sboixo/GRCS.git
cd GRCS/inst/rectangular/cz_v2
for size in 4x4 4x5 5x5 5x6 6x6 6x7 7x7 7x8 8x8 8x9 9x9 9x10; do tar xzf $size.tar.gz; done
export BLACKFIRE_GRCS=$PWD/
```

The benchmark takes about ten minutes, and as long again with Google's quantum circuits. After 40
minutes it starts nothing new. A size that goes past its time limit is stopped, and larger ones are
not tried. The results are written to `results/` one quantum circuit at a time, so a run that is
broken off keeps what it had. At the end it notes how each kind of quantum circuit goes, tenth by
tenth, and writes the pages anew with the new results. Close other programs first.

After a run that was broken off, or a change to `published.sexp` or to the files in `results/`,
write the pages alone:

```
sbcl --non-interactive --no-userinit --load benchmarks/compare.lisp
```

The tests are `(asdf:test-system "open-blackfire/benchmarks")`.

## Time two versions in turn

Two runs of the same code can differ by a factor of 2, even on one kind of machine. So a new version
is also timed in turn with the one before it, one kind of work after another: the old version, the
new one, and the new one again. How far the last two are apart is the band in which nothing counts as
faster or slower. What is slower by more than that is timed once more, and counts only when it is
slower again.

Check out the earlier version, 0.5.0 or later, and the HYPERLATTICES that it needs, each in a folder
of its own. Name both folders, with a colon between them, or a semicolon on Windows:

```
export BLACKFIRE_OLDER=../older/open-blackfire/:../older/hyperlattices/
sbcl --non-interactive --no-userinit --load benchmarks/pair.lisp
```

It takes about half an hour, and as long again with Google's quantum circuits. It writes to
`results/pairs/`.

## See where the time goes

This asks SBCL's profiler for the ten functions that take the most time on the largest quantum
circuit of each kind that the last run of this version finished, and writes them to
`results/profiles/`:

```
sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/profile.lisp
```

## What is in the folder

| File | What it holds |
| --- | --- |
| `run.lisp`, `compare.lisp`, `pair.lisp`, `profile.lisp` | The commands above |
| `one.lisp` | What `pair.lisp` starts for each kind of work and version |
| `earlier.lisp` | Times versions 0.2.0 to 0.4.0, which have no benchmark of their own |
| `quantum-circuits.lisp`, `linear-networks.sexp` | The quantum circuits |
| `workloads.lisp`, `inside.lisp`, `pairs.lisp` | What is timed, at which sizes, and the results files |
| `timing.lisp`, `machine.lisp` | The clock and the limits, and what a results file says of the machine |
| `published.sexp` | The published times, each with its paper, table, threads and numbers |
| `results/` | One file for each run |
| `results/pairs/`, `results/profiles/` | One folder for each pair of versions, and one file for each profile |
| `results/not-charted/` | Runs of an older benchmark, and of steps between two versions. The pages leave them out |
| `comparison.lisp` | Makes `comparison.md` from the published times and the results |
| `drawing.lisp`, `charts.lisp`, `pages.lisp` | Draw the charts, and make the pages in `docs/` |

The charts are in [docs/benchmarks.md](../docs/benchmarks.md), and with a value for every mark on
[the interactive page](https://thephoeron.github.io/open-blackfire/benchmarks-interactive.html).

## How to read a comparison

1. **A row compares one task on one quantum circuit.** The quantum circuits are the published ones
   gate for gate, or the section says what differs or is not known.
2. **The machines differ.** Two papers that timed SliQSim on the same quantum circuits differ by up to
   2.7 between them. So a factor below 4 between a published time and ours says little.
3. **The numbers differ.** OPEN-BLACKFIRE keeps every digit. Each column says whether its
   simulator does, or rounds. The turns of the Fourier transform have no exact numbers. There
   OPEN-BLACKFIRE takes exact turns within 1e-10 radians of them, and keeps every digit from there on.
4. **Threads are given** where a source gives them. OPEN-BLACKFIRE uses one, also for the noisy
   runs, which others spread over many.
5. **Many runs are one call.** Where a published time is that of 1,000 samples or 30,000 noisy
   runs, ours is that of as many runs by
   [`sample-runs`](../docs/noise.md#sample-runs-quantum-register-quantum-circuit-qubits-number), in which runs in
   the same state share the work. Before version 0.6.0 there was no such call, so older results
   are for 100 runs, each from a new quantum register, and the page multiplies them. A million
   samples of the Fourier transform are timed whole on 16 qubits. On more, where nearly every sample
   is new, the page multiplies the time of 1,000.
6. **The noise is as close as exact numbers allow.** Depolarizing and phase flips have the
   published chances. Amplitude damping has the rate 0.1999 % in place of 0.2 %, since the
   quantum register needs the root of 1 less the rate to be a rational, or a rational times √2.
7. **Google's quantum circuits are the first ten files of each size** with 10 cycles,
   `inst_4x4_10_0.txt` to `inst_4x4_10_9.txt` for 16 qubits. SliQSim's paper cut them to 5 cycles.
   Its numbers of gates are those of the cycles 0 to 5, and so ours are too. The papers average the
   times of the quantum circuits that finished, so where some failed, their time is too short.
8. **There is no total score,** and a quantum circuit on which OPEN-BLACKFIRE is slower stays.
9. **Progress is measured against ourselves:** two versions on the same machine, in the same
   Lisp, with the same quantum circuits. `*last-changes*` in `workloads.lisp` has the benchmark
   number at which a quantum circuit or its sizes last changed. Older records of that quantum circuit
   are then left out of the pages, and those of all other quantum circuits stay.

A time is the median of up to five rounds, each of 0.2 seconds or more. A quantum circuit that takes
longer than three seconds is timed once. A linear network is ten quantum circuits for each size, and
its time is their mean, as in the paper. So it is for Google's quantum circuits. Where any other
kind has several quantum circuits, its time is their median.

## Add to it

- **A quantum circuit:** write a function of the number of qubits in `quantum-circuits.lisp`, make a
  `quantum-register-workload` of it in `workloads.lisp`, and give its state to the test
  `quantum-circuits-leave-the-right-state`.
- **A published time:** add a record to `published.sexp`, and its source if it is new. Give the
  table or figure it was read in, and say so when it was read off a graph. Then write the pages
  anew.
- **A run:** commit its file in `results/` together with the pages. For a file from another machine,
  put it in `results/` and write the pages anew. A file in `results/` is never changed or removed
  afterwards. For each new version, time a pair with the version before and take a profile. The newer
  half of the pair then stands for that version on the pages.
