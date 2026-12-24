# Documentation

<blockquote>
<p dir="rtl" lang="he">וְהַתּוֹרָה בַּמֶּה הָיְתָה כְתוּבָה? עַל גַּבֵּי אֵשׁ לְבָנָה בְּאֵשׁ שְׁחוֹרָה.</p>
<p>And the Torah, with what was it written? In black fire upon white fire.</p>
<p><em>Midrash Tanchuma, Bereshit 1</em></p>
</blockquote>

Vendor-agnostic Quantum Computing framework for Common Lisp. These pages document
version 0.7.0.

| Page | Package | Contents |
| --- | --- | --- |
| [The register and its gates](register.md) | `blackfire/register` | A register of qubits on a projection hyperlattice, the exact gates, T among them, as objects with their classes, circuits, the order of the qubits, and what they cost. |
| [Measurement and noise](noise.md) | `blackfire/register` | Operations with several outcomes: measuring qubits, flips, dephasing, depolarizing, damping, resets and loss with exact chances, the set of outcomes, their mean, and runs from a seed. |

The [README](https://github.com/thephoeron/open-blackfire#readme) describes the photonic
back end, the package `blackfire/back-ends/photonic`, and how to install the library and
run its tests. [Benchmarks](https://github.com/thephoeron/open-blackfire/tree/main/benchmarks)
times the register beside published times of other simulators. The [roadmap](https://github.com/thephoeron/open-blackfire/blob/main/ROADMAP.md)
says what comes next.

---

Copyright &copy; 2022, "the Phoeron" Colin J.E. Lupton.

Back to [//thephoeron.github.io](https://thephoeron.github.io)
