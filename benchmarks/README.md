# Benchmarks of OPEN-BLACKFIRE

This folder times the register on fixed circuits, and puts the times beside published times of
other simulators. [comparison.md](comparison.md) is the page to read. This one says how to run
the benchmark, how to read the page, and how to add to it.

## Run it

It needs Quicklisp in the home folder and, in `quicklisp/local-projects/`, what OPEN-BLACKFIRE
itself needs there:
[HYPERLATTICES](https://github.com/thephoeron/hyperlattices) 2.3.0 or later and
[CL-ISAAC](https://github.com/thephoeron/cl-isaac) 2.0.0 or later, since Quicklisp's versions
are older. With [cl-photonic](https://github.com/thephoeron/cl-photonic) there too, it times
the photonic back end as well.

From the top of the checkout, in LispWorks:

```
lw81.exe -init - -siteinit - -build benchmarks/run.lisp
```

and in SBCL:

```
sbcl --dynamic-space-size 4GB --non-interactive --no-userinit --load benchmarks/run.lisp
```

If Quicklisp stops because it can't rename `system-index.txt` in `quicklisp/local-projects/`,
which can happen on Windows when another program has the file open, close other Lisps, delete
that file and start again. Quicklisp writes a new one.

It takes about ten minutes, and starts nothing new after 20. A size that goes past its time
limit is stopped, and larger ones are not tried. The results are written to
`results/` one circuit at a time, so a run that is broken off keeps what it had. At the end it
writes `comparison.md` anew with the new results. Close other programs first.

After a run that was broken off, or a change to `published.sexp` or to the files in `results/`,
write the page alone:

```
lw81.exe -init - -siteinit - -build benchmarks/compare.lisp
```

or in SBCL:

```
sbcl --non-interactive --no-userinit --load benchmarks/compare.lisp
```

The tests are `(asdf:test-system "open-blackfire/benchmarks")`.

## What is in the folder

| File | What it holds |
| --- | --- |
| `run.lisp`, `compare.lisp` | The two commands above |
| `circuits.lisp` | The circuits |
| `workloads.lisp` | What is timed, at which sizes, and the results files |
| `timing.lisp`, `machine.lisp` | The clock and the limits, and what a results file says of the machine |
| `published.sexp` | The published times, each with its paper, table, threads and numbers |
| `results/` | One file for each run |
| `comparison.lisp` | Makes `comparison.md` from the published times and the results |

## How to read a comparison

1. **A row compares one task on one circuit.** The circuits are the published ones gate for
   gate, or the section says what differs or is not known.
2. **The machines differ.** Two papers that timed SliQSim on the same circuits differ by up to
   2.7 between them. So a factor below 4 between a published time and ours says little.
3. **The numbers differ.** OPEN-BLACKFIRE keeps every digit. Each column says whether its
   simulator does, or rounds.
4. **Threads are given** where a source gives them. OPEN-BLACKFIRE uses one, also for the noisy
   runs, which others spread over many.
5. **Many runs are one call.** Where a published time is that of 1,000 samples or 30,000 noisy
   runs, ours is that of as many runs by
   [`sample-runs`](../docs/noise.md#sample-runs-register-circuit-qubits-number), in which runs in
   the same state share the work. Before version 0.6.0 there was no such call, so older results
   are for 100 runs, each from a new register, and the page multiplies them.
6. **The noise is as close as exact numbers allow.** Depolarizing and phase flips have the
   published chances. Amplitude damping has the rate 0.1999 % in place of 0.2 %, since the
   register needs a rational root of 1 less the rate.
7. **There is no total score,** and a circuit on which OPEN-BLACKFIRE is slower stays.
8. **Progress is measured against ourselves:** two versions on the same machine, in the same
   Lisp, with the same benchmark number. The benchmark number goes up when a circuit or a
   size that was timed before changes.

A time is the median of up to five rounds, each of 0.2 seconds or more. A circuit that takes
longer than three seconds is timed once.

## Add to it

- **A circuit:** write a function of the number of qubits in `circuits.lisp`, make a
  `register-workload` of it in `workloads.lisp`, and give its state to the test
  `circuits-leave-the-right-state`.
- **A published time:** add a record to `published.sexp`, and its source if it is new. Give the
  table or figure it was read in, and say so when it was read off a graph. Then write the page
  anew.
- **A run:** commit its file in `results/` together with `comparison.md`. For a file from
  another machine, put it in `results/` and write the page anew.
