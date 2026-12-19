# OPEN-BLACKFIRE

Vendor-agnostic Quantum Computing framework for Common Lisp.

## Status

Version 0.1.0 is a clean slate. It removes everything version 0.0.1 held:
an unfinished client for a retired version of IBM Quantum's REST API, which
no longer loaded (see [CHANGELOG.md](./CHANGELOG.md)). The `blackfire`
package exports nothing yet.

What comes next, in this order:

1. A hyperlattice virtual quantum system.
2. A specialization of [PROTOCOL-PHI][] on hyperlattice virtual quantum
   systems.
3. A `back-ends` module holding the adapters to hardware and cloud
   libraries: [cl-photonic][] for linear-optical quantum computing, and a
   proposed stand-alone library for IBM's quantum cloud.

[PROTOCOL-PHI]: https://github.com/thephoeron/protocol-phi/
[cl-photonic]: https://github.com/thephoeron/cl-photonic/

## Installation

Clone this repository into `~/quicklisp/local-projects/`, then:

```lisp
(ql:quickload "open-blackfire")
```

The system `blackfire` is another name for `open-blackfire`. Loading either
provides the module `BLACKFIRE` and adds `:blackfire` to `*features*`.

## Running the Tests

The tests use [cl-falsify][], which is not in Quicklisp yet: clone it into
`~/quicklisp/local-projects/` first. Then:

```lisp
(ql:quickload "open-blackfire/test")
(asdf:test-system "open-blackfire")
```

Each test states a prediction that could be false, and the property test
records its seed, so a failure can be replayed. A pass means the predictions
survived the trials run: they are corroborated, not proven.

Two tools live in `t/tools/`: `coverage.lisp` (coverage with sb-cover,
report in `./coverage/`) and `deliberate-breaks.lisp` (breaks the library on
purpose, in a fresh SBCL for each break, to show that the tests notice).

[cl-falsify]: https://github.com/thephoeron/cl-falsify

## Platform Support

CI runs the test suite on GitHub Actions for every push and pull request that
changes Lisp code, a system definition or the CI itself, on Ubuntu 24.04
(x86-64), with each Lisp installed from its most recent binary release:

| Implementation | Version | Result |
|----------------|---------|--------|
| SBCL | 2.6.11 (sbcl.org binary release) | passes: 7 tests, 306 trials |
| Clozure CL | 1.14 (binary release) | passes: 7 tests, 306 trials |
| ECL | 21.2.1 (Ubuntu's package; ECL publishes no Linux binaries) | passes: 7 tests, 306 trials |
| ABCL | 1.9.2 (abcl.org binary release) | passes: 7 tests, 306 trials |
| Clasp | 3.0.1-432-g90f0ff882 (the developers' nightly Ubuntu 24.04 package) | passes: 7 tests, 306 trials |
| CLISP | 2.49.93+ (Ubuntu's package 1:2.49.20210628.gitde01f0f-3.1build3) | passes: 7 tests, 306 trials |
| CMUCL | 21f (common-lisp.net binary release) | passes: 7 tests, 306 trials |

Only SBCL's result decides whether a CI run passes; each of the others shows
its own result. The library is also meant for LispWorks, which CI can't run.

## About this release

Version 0.1.0 was prepared by Claude (Anthropic), orchestrated by
"the Phoeron" Colin J.E. Lupton, who wrote OPEN-BLACKFIRE and maintains it.

## License

Copyright &copy; 2022&ndash;2026, "the Phoeron" Colin J.E. Lupton

Released under the MIT License. See [LICENSE](./LICENSE) for more information.
