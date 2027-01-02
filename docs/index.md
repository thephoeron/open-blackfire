# Documentation

<blockquote>
<p dir="rtl" lang="he">וְהַתּוֹרָה בַּמֶּה הָיְתָה כְתוּבָה? עַל גַּבֵּי אֵשׁ לְבָנָה בְּאֵשׁ שְׁחוֹרָה.</p>
<p>And the Torah, with what was it written? In black fire upon white fire.</p>
<p><em>Midrash Tanchuma, Bereshit 1</em></p>
</blockquote>

Vendor-agnostic Quantum Computing framework for Common Lisp. These pages document
version 0.15.0.

| Page | Package | Contents |
| --- | --- | --- |
| [The quantum register and its gates](quantum-register.md) | `blackfire/quantum-register` | A quantum register of qubits on a projection hyperlattice, the gates, exact or as near as you ask for, as objects with their classes, how far off a run can be, quantum circuits, the order of the qubits, and what they cost. |
| [Measurement and noise](noise.md) | `blackfire/quantum-register` | Operations with several outcomes: measuring qubits, flips, dephasing, depolarizing, damping, resets and loss with exact chances, the set of outcomes, their mean, and runs from a seed. |
| [States from samples](samples.md) | `blackfire/samples` | From counts to states: groups of samples from a quantum register or a back end, the states that agree with them, a quantum register in the nearest state with a proved bound on its error, for groups of qubits too, few samples that confirm a state or a quantum circuit that is known, and guesses at how the qubits are entangled. |
| [The virtual quantum system](system.md) | `blackfire/system` | A quantum register that programs for PROTOCOL-PHI run on: its 36 gates and their other names, angles in radians, measurement, and the functors, which undo a whole program, put controls on it, make it Hermitian, do it together with its complex conjugate, or do it with the noise of the system. |
| [Measured noise](measured-noise.md) | `blackfire/noise` | Noise as an object, for a few qubits or a whole system: made by name, from outcomes, from its one matrix or from samples, compared, composed and moved to another machine, and the functor that puts it on a gate's own qubits or on the whole system. |
| [Tomography of states and processes](tomography.md) | `blackfire/samples` and `blackfire/noise` | How near a state is to another or a step to its gate, exactly or straight from counts; processes as objects, with their Choi and Pauli transfer matrices; the process that samples show, the nearest or the likeliest; axes and prepared states of any kind; runs that get lost; errors of reading, and how to take them back; and which function to use when. |
| [The statistics of quantum mechanics](quantum-statistics.md) | the tests | Six questions that the tests ask about the counts of whole programs, why each is sound, how small a fault they find, and what a pass doesn't say. |
| [Examples of quantum states](states.md) | `blackfire/quantum-register` | 19 states, pure and mixed, each made by a quantum circuit, and which representation suits each: a hyperlattice, a vector, a density matrix, a Bloch vector, a Wigner function, a stabilizer tableau or a decision diagram. |
| [Benchmarks](benchmarks.md), and [the same with a value for every mark](benchmarks-interactive.html) | `blackfire/benchmarks` | Charts of the times of each version beside published times of other simulators: progress, growth, strengths and weaknesses, and where the time goes. |

The [README](https://github.com/thephoeron/open-blackfire#readme) describes the photonic
back end, the package `blackfire/back-ends/photonic`, and how to install the library and
run its tests. The folder
[benchmarks](https://github.com/thephoeron/open-blackfire/tree/main/benchmarks) has the
benchmark, its runs and every number. The [roadmap](https://github.com/thephoeron/open-blackfire/blob/main/ROADMAP.md)
says what comes next.

---

Copyright &copy; 2022, "the Phoeron" Colin J.E. Lupton.

Back to [//thephoeron.github.io](https://thephoeron.github.io)
