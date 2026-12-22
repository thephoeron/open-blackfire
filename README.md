<p align="center"><img src="docs/assets/images/open-blackfire-logo.svg" alt="" width="160"></p>

# OPEN-BLACKFIRE

<blockquote>
<p dir="rtl" lang="he">וְהַתּוֹרָה בַּמֶּה הָיְתָה כְתוּבָה? עַל גַּבֵּי אֵשׁ לְבָנָה בְּאֵשׁ שְׁחוֹרָה.</p>
<p>And the Torah, with what was it written? In black fire upon white fire.</p>
<p><em>Midrash Tanchuma, Bereshit 1</em></p>
</blockquote>

Vendor-agnostic Quantum Computing framework for Common Lisp.

## Status

Version 0.1.0 is a clean slate. It removes everything version 0.0.1 held:
an unfinished client for a retired version of IBM Quantum's REST API, which
no longer loaded (see [CHANGELOG.md](./CHANGELOG.md)). The `blackfire`
package exports nothing yet.

What comes next, in this order, with the plan in [ROADMAP.md](./ROADMAP.md):

1. A hyperlattice virtual quantum system, with quantum gates and worked
   examples of quantum states.
2. A specialization of [PROTOCOL-PHI][] on hyperlattice virtual quantum
   systems.
3. The `back-ends` module grows: the photonic back end becomes a full
   gate-model back end, and an adapter to a proposed stand-alone library for
   IBM's quantum cloud joins it.

[PROTOCOL-PHI]: https://github.com/thephoeron/protocol-phi/
[cl-photonic]: https://github.com/thephoeron/cl-photonic/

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
when the selection is made once, at the end: in `t/tools/cz-cascades.lisp`,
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
`(:cz control target)` and `(:cnot control target)`. Every sample keeps its
raw detector pattern, bunched and invalid ones included, its decoded basis
state (or NIL) and the device's sample record. By default each run gets a
lossless simulated device; pass `:device` for any other cl-photonic device,
such as the QuiX preset or a live driver. Gate-model control through
PROTOCOL-PHI comes later.

## Installation

Clone this repository into `~/quicklisp/local-projects/`. The photonic back
end also needs [cl-photonic][], which is not in Quicklisp yet: clone it there
too. Then:

```lisp
(ql:quickload "open-blackfire")
```

The system `blackfire` is another name for `open-blackfire`. Loading either
provides the module `BLACKFIRE` and adds `:blackfire` to `*features*`.

## Running the Tests

The tests use [cl-falsify][], which is not in Quicklisp yet: clone it into
`~/quicklisp/local-projects/` first. Then:

```lisp
(ql:quickload '("open-blackfire/test" "open-blackfire/back-ends/photonic/test"))
(asdf:test-system "open-blackfire")
(asdf:test-system "open-blackfire/back-ends/photonic")
```

Each test states a prediction that could be false, and the property tests
record their seeds, so a failure can be replayed. The photonic tests compare
the back end with an ideal state-vector simulator written in the test file,
with its own gate matrices, and compare sampled groups with exact
distributions by Wilson intervals. A pass means the predictions
survived the trials run: they are corroborated, not proven.

Three tools live in `t/tools/`: `coverage.lisp` (coverage with sb-cover,
report in `./coverage/`), `deliberate-breaks.lisp` (breaks the library on
purpose, in a fresh SBCL for each break, to show that the tests notice) and
`cz-cascades.lisp` (the brute-force check behind the one-CZ limit).

With LispWorks on Windows, `t/tools/run-tests-lispworks.ps1` runs both
suites from the top of the checkout, the way CI runs them with the other
Lisps. It starts `lw81.exe` from the `PATH` (`-Program` names another),
which needs Quicklisp in `quicklisp\` under the folder that LispWorks'
`user-homedir-pathname` names, with cl-falsify and cl-photonic in
`quicklisp\local-projects\`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File t/tools/run-tests-lispworks.ps1
```

It shows what LispWorks printed and ends with `LISPWORKS-TESTS-PASSED` and
exit status 0 when both suites pass, or `LISPWORKS-TESTS-FAILED` and exit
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
one. Results:

| Implementation | Version | Result |
|----------------|---------|--------|
| SBCL | 2.6.11 (sbcl.org binary release) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| Clozure CL | 1.14 (binary release) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| ECL | 21.2.1 (Ubuntu's package; ECL publishes no Linux binaries) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| ABCL | 1.9.2 (abcl.org binary release) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| Clasp | 3.0.1-432-g90f0ff882 (the developers' nightly Ubuntu 24.04 package) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| CLISP | 2.49.93+ (Ubuntu's package 1:2.49.20210628.gitde01f0f-3.1build3) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| CMUCL | 21f (common-lisp.net binary release) | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials |
| SBCL on macOS | 2.6.11 (Homebrew), macOS 26.7.3 arm64 | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials (2026-12-21) |
| SBCL on Windows | 2.6.11 (sbcl.org installer), Windows Server 2025 x86-64, files with CR LF | passes: core 7 tests, 306 trials; photonic 15 tests, 1199 trials (2026-12-21) |

SBCL on Linux decides whether a CI run passes; each of the other Lisps shows
its own result. macOS and Windows are optional: CI doesn't wait for them, and
gives up on one that has no machine after 6 minutes. The Windows job checks every
text file out with CR LF line ends, so the tests run on files with Windows
line ends; that needs cl-falsify 0.1.2 or later. The library is also meant
for LispWorks, which CI can't run: `t/tools/run-tests-lispworks.ps1` runs
the tests with it on Windows, by hand. It has not yet been run with
LispWorks.

## About this release

Version 0.1.0 was prepared by Claude (Anthropic), orchestrated by
"the Phoeron" Colin J.E. Lupton, who wrote OPEN-BLACKFIRE and maintains it.

## License

Copyright &copy; 2022&ndash;2026, "the Phoeron" Colin J.E. Lupton

Released under the MIT License. See [LICENSE](./LICENSE) for more information.
