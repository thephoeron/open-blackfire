# Benchmarks

Written by `benchmarks/compare.lisp`, so change the data and not this page.
[The interactive page](benchmarks-interactive.html) has the same charts with a value for every mark.
[Every number](https://github.com/thephoeron/open-blackfire/blob/main/benchmarks/comparison.md) and
[how to run the benchmark](https://github.com/thephoeron/open-blackfire/tree/main/benchmarks#readme)
are in the folder `benchmarks/`.

Every chart has a scale on which equal steps are equal factors. Only runs in SBCL are drawn, so anyone can repeat them with free software. Even on one kind of machine the same code moved by up to a factor of 2 between runs, so read only larger steps between versions as progress. The charts of what changed time two versions in turn, and find smaller ones. The published times are from other machines, and a factor below 4 between one of them and ours says little.

- **A dot** is a time that was measured, or an exact simulator's published time.
- **A ring** is one of our times that is estimated from fewer runs, or a published time of a simulator that rounds its numbers, or of one where that was not checked.
- **A triangle** is a limit that was passed: the time is more than that.

## Strengths and weaknesses

How many times the best time each simulator takes for the same work. The best one of each row stands at the left. A simulator that failed is in the table under the chart alone. Only circuits with published times are here, and most of those leave little entanglement, which suits a tensor train. For its weakness see the drawn circuits below: they leave large cuts, and their time grows with the cut. There are no published times beside them yet.

![Strengths and weaknesses: how many times the best time each simulator takes](assets/images/benchmarks/strengths.svg)

<details markdown="1"><summary>The numbers</summary>

| Circuit | Simulator | Seconds | Times the best |
| --- | --- | ---: | ---: |
| GHZ, 1,000 qubits, one amplitude | open-blackfire | 0.0033 | 1.0 |
| GHZ, 1,000 qubits, one amplitude | SliQSim | 0.90 | 270 |
| GHZ, 1,000 qubits, one amplitude | FeynmanDD | 0.040 | 12 |
| GHZ, 1,000 qubits, one amplitude | DDSIM | 0.30 | 91 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | open-blackfire | 0.0043 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | SliQSim | 100 | 24000 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | FeynmanDD | 0.20 | 46 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | DDSIM | 0.30 | 70 |
| GHZ, 1,000 qubits, the state | open-blackfire | 0.0024 | 1.0 |
| GHZ, 1,000 qubits, the state | SliQSim | 0.99 | 420 |
| GHZ, 1,000 qubits, the state | DDSIM | 0.87 | 370 |
| Bernstein-Vazirani, 1,000 qubits, the state | open-blackfire | 0.0041 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, the state | SliQSim | 120 | 29000 |
| GHZ, 1,000 qubits, one sample | open-blackfire | 0.0045 | 1.0 |
| GHZ, 1,000 qubits, one sample | SliQSim | 0.91 | 200 |
| GHZ, 1,000 qubits, one sample | FeynmanDD | 0.18 | 40 |
| GHZ, 1,000 qubits, one sample | DDSIM | 0.26 | 58 |
| GHZ, 1,000 qubits, one sample | WCFLOBDD | 0.060 | 13 |
| Bernstein-Vazirani, 1,000 qubits, one sample | open-blackfire | 0.0084 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one sample | SliQSim | 120 | 14000 |
| Bernstein-Vazirani, 1,000 qubits, one sample | FeynmanDD | 0.47 | 56 |
| Bernstein-Vazirani, 1,000 qubits, one sample | DDSIM | error |  |
| Bernstein-Vazirani, 1,000 qubits, one sample | WCFLOBDD | 0.23 | 27 |
| GHZ, 100 qubits, 1,000 samples | open-blackfire | 0.00051 | 1.0 |
| GHZ, 100 qubits, 1,000 samples | Qiskit MPS | 0.020 | 39 |
| GHZ, 100 qubits, 1,000 samples | MIMIQ MPS | 0.0030 | 5.9 |
| GHZ, 100 qubits, 1,000 samples | Quimb MPS | 14 | 28000 |
| GHZ, 100 qubits, 1,000 samples | QMatchaTea MPS | 2.8 | 5600 |
| GHZ, 64 qubits, 30,000 noisy runs | open-blackfire | 2.9 | 1.1 |
| GHZ, 64 qubits, 30,000 noisy runs | Qiskit | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | Atos QLM | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | DDSIM, stochastic | 2.7 | 1.0 |
| Linear networks, 40 qubits, one amplitude | open-blackfire | 0.015 | 3.0 |
| Linear networks, 40 qubits, one amplitude | DDSIM | >3600 | >720000 |
| Linear networks, 40 qubits, one amplitude | FeynmanDD | 0.0050 | 1.0 |
| Linear networks, 40 qubits, one sample | open-blackfire | 0.026 | 1.0 |
| Linear networks, 40 qubits, one sample | DDSIM | >3600 | >140000 |
| Linear networks, 40 qubits, one sample | WCFLOBDD | >3600 | >140000 |
| Linear networks, 40 qubits, one sample | FeynmanDD | 1.6 | 62 |
| Boson sampling, 20 photons, one sample | cl-photonic | 0.62 | 4.7 |
| Boson sampling, 20 photons, one sample | BosonSampling.jl | 0.22 | 1.7 |
| Boson sampling, 20 photons, one sample | Perceval | 0.13 | 1.0 |

</details>

What a simulator keeps decides which circuits are easy for it:

| Simulator | It keeps | What makes that large | Source |
| --- | --- | --- | --- |
| open-blackfire | a tensor train: one matrix of exact numbers for each qubit | the largest cut between left and right qubits, and the digits of the numbers | [The register](register.md) |
| open-blackfire, every amplitude | the exact amplitude of every basis state | the number of qubits: twice as many for each | [The register](register.md) |
| SliQSim | the bits of whole numbers that stand for the amplitudes, as binary decision diagrams | the nodes of the diagrams, and the bits of the numbers | [SliQSim's paper](https://arxiv.org/abs/2007.09304) |
| FeynmanDD | a sum over paths as one decision diagram, made anew for each question | the nodes of the diagram, which depend on the circuit and on the question | [FeynmanDD's paper](https://arxiv.org/abs/2509.08276) |
| DDSIM | a decision diagram with rounded complex numbers on its edges | the nodes of the diagram | [its paper on noise](https://arxiv.org/abs/2012.05620) |

## Progress and growth

For each circuit, our time in every version, and then the time against the number of qubits. The dashed lines are published times.

### GHZ states, every CNOT from the first qubit: the state, then the amplitude or probability of all zeros

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-ghz-amplitude-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 1.6 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 1.5 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.6 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.6 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0033 | exact | 2026-12-24 |
| SliQSim | 0.9 | exact | Table 5, feynmandd |
| FeynmanDD | 0.04 | exact | Table 5, feynmandd |
| DDSIM | 0.3 | floating point | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-ghz-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.021 | 0.016 | 0.016 | 0.017 | 0.00034 | 0.01 | 0.0023 | 0.0019 |
| 500 | 0.41 | 0.38 | 0.40 | 0.40 | 0.0017 | 0.07 | 0.01 | 0.04 |
| 1,000 | 1.6 | 1.5 | 1.6 | 1.6 | 0.0033 | 0.9 | 0.04 | 0.3 |
| 5,000 | 42 | 38 | 45 | 39 | 0.017 | 17.2 | 1.4 | 19.9 |
| 10,000 |  |  |  |  | 0.034 | 74.9 | 6.2 | 142.1 |

</details>

### Bernstein-Vazirani, a hidden string of 1s: the state, then the amplitude or probability of all zeros

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-bernstein-vazirani-amplitude-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 1.7 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.97 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.0 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0043 | exact | 2026-12-24 |
| SliQSim | 104.6 | exact | Table 4, feynmandd |
| FeynmanDD | 0.2 | exact | Table 4, feynmandd |
| DDSIM | 0.3 | floating point | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-bernstein-vazirani-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.026 | 0.011 | 0.015 | 0.011 | 0.00041 | 0.05 | 0.005 | 0.002 |
| 500 | 0.71 | 0.24 | 0.31 | 0.26 | 0.0022 | 3.7 | 0.06 | 0.04 |
| 1,000 | 1.7 | 0.97 | 1.3 | 1.0 | 0.0043 | 104.6 | 0.2 | 0.3 |
| 5,000 | 41 | 25 | 31 | 25 | 0.029 | 506.0 | 5.8 | 19.5 |
| 10,000 |  |  |  |  | 0.071 | 394.3 | 24.2 | 138.7 |

</details>

### GHZ states, every CNOT from the first qubit: the final state

The papers don't say in which order the gates of their circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: the final state](assets/images/benchmarks/progress-ghz-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0024 | exact | 2026-12-24 |
| SliQSim | 0.99 | exact | Table V, sliqsim |
| DDSIM | 0.87 | floating point | Table V, sliqsim |

</details>

![Growth. GHZ states, every CNOT from the first qubit: the final state](assets/images/benchmarks/growth-ghz-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | SliQSim | DDSIM |
| ---: | --- | --- | --- |
| 100 | 0.00025 | 0.01 | 0.01 |
| 500 | 0.0015 | 0.19 | 0.19 |
| 1,000 | 0.0024 | 0.99 | 0.87 |
| 5,000 | 0.012 | 15.2 | 46.21 |
| 10,000 | 0.024 | 66.95 | out of memory |

</details>

### Bernstein-Vazirani, a hidden string of 1s: the final state

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: the final state](assets/images/benchmarks/progress-bernstein-vazirani-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0041 | exact | 2026-12-24 |
| SliQSim | 116.8 | exact | Table V, sliqsim |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: the final state](assets/images/benchmarks/growth-bernstein-vazirani-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | SliQSim |
| ---: | --- | --- |
| 80 | 0.00026 | 0.06 |
| 90 | 0.00030 | 0.07 |
| 100 | 0.00033 | 0.07 |
| 500 | 0.0028 | 4.48 |
| 1,000 | 0.0041 | 116.8 |
| 5,000 | 0.025 | 186.93 |
| 10,000 | 0.062 | 595.74 |

</details>

### GHZ states, every CNOT from the first qubit: one sample of every qubit or photon

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-ghz-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0045 | exact | 2026-12-24 |
| SliQSim | 0.91 | exact | Table 5, feynmandd |
| FeynmanDD | 0.18 | exact | Table 5, feynmandd |
| DDSIM | 0.26 | floating point | Table 5, feynmandd |
| WCFLOBDD | 0.06 | not checked | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: one sample of every qubit or photon](assets/images/benchmarks/growth-ghz-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.021 | 0.019 | 0.00052 | 0.009 | 0.005 | 0.002 | 0.03 |
| 500 | 0.47 | 0.44 | 0.0022 | 0.06 | 0.05 | 0.04 | 0.04 |
| 1,000 | 1.8 | 1.8 | 0.0045 | 0.91 | 0.18 | 0.26 | 0.06 |
| 5,000 | 52 | 44 | 0.025 | 18.73 | 4.14 | 19.58 | 0.22 |
| 10,000 |  |  | 0.046 | 78.12 | 16.68 | 144.98 | 0.43 |

</details>

### Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-bernstein-vazirani-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0084 | exact | 2026-12-24 |
| SliQSim | 118.02 | exact | Table 4, feynmandd |
| FeynmanDD | 0.47 | exact | Table 4, feynmandd |
| DDSIM | error | floating point | Table 4, feynmandd |
| WCFLOBDD | 0.23 | not checked | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon](assets/images/benchmarks/growth-bernstein-vazirani-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.016 | 0.015 | 0.00051 | 0.05 | 0.007 | error | 0.04 |
| 500 | 0.36 | 0.32 | 0.0040 | 3.96 | 0.12 | error | 0.12 |
| 1,000 | 1.3 | 1.3 | 0.0084 | 118.02 | 0.47 | error | 0.23 |
| 5,000 | 34 | 32 | 0.051 | 520.05 | 10.27 | error | 1.21 |
| 10,000 |  |  | 0.13 | 367.66 | 42.74 | error | 2.37 |

</details>

### GHZ states, every CNOT from the first qubit: 1,000 samples

The papers don't say in which order the gates of their circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 100 qubits: 1,000 samples](assets/images/benchmarks/progress-ghz-thousand-samples-100.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 23, estimated | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 22, estimated | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.00051 | exact | 2026-12-24 |
| Qiskit MPS | 0.02 | floating point | Table 2, utility-scale |
| MIMIQ MPS | 0.003 | floating point | Table 2, utility-scale |
| Quimb MPS | 14.34 | floating point | Table 2, utility-scale |
| QMatchaTea MPS | 2.82 | floating point | Table 2, utility-scale |

</details>

### GHZ states, every CNOT from the first qubit: 30,000 noisy runs

The papers don't say in which order the gates of their circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 64 qubits: 30,000 noisy runs](assets/images/benchmarks/progress-ghz-noisy-runs-64.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1500, estimated | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1200, estimated | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 2.9 | exact | 2026-12-24 |
| Qiskit | >3600 | floating point | Table Ia, stochastic |
| Atos QLM | >3600 | floating point | Table Ia, stochastic |
| DDSIM, stochastic | 2.72 | floating point | Table Ia, stochastic |

</details>

![Growth. GHZ states, every CNOT from the first qubit: 30,000 noisy runs](assets/images/benchmarks/growth-ghz-noisy-runs.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | Qiskit | Atos QLM | DDSIM, stochastic |
| ---: | --- | --- | --- | --- | --- | --- |
| 21 | 170 | 150 | 0.23 | 1075.74 | 22.05 | 0.58 |
| 22 | 170 | 160 | 0.25 | 2247.9 | 42.57 | 0.88 |
| 23 | 190 | 180 | 0.27 | >3600 | 155.22 | 0.68 |
| 27 | 250 | 240 | 0.38 |  | 1186.58 | 0.78 |
| 28 | 300 | 250 | 0.41 |  | 2251.19 | 0.89 |
| 29 | 310 | 270 | 0.42 |  | >3600 | 0.88 |
| 63 | 1500 | 1100 | 2.8 |  |  | 2.61 |
| 64 | 1500 | 1200 | 2.9 | >3600 | >3600 | 2.72 |

</details>

### Linear networks of Z, CZ and CCZ gates, 7-local: the state, then the amplitude or probability of all zeros

![Progress. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-linear-network-amplitude-40.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.015 | exact | 2026-12-24 |
| DDSIM | >3600 | floating point | Table 6, feynmandd |
| FeynmanDD | 0.005 | exact | Table 6, feynmandd |

</details>

![Growth. Linear networks of Z, CZ and CCZ gates, 7-local: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-linear-network-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | DDSIM | FeynmanDD |
| ---: | --- | --- | --- |
| 20 | 0.0069 | 0.3 | 0.003 |
| 30 | 0.011 | 1065.42, 4 of 10 over 3600 | 0.003 |
| 40 | 0.015 | >3600 | 0.005 |

</details>

### Linear networks of Z, CZ and CCZ gates, 7-local: one sample of every qubit or photon

![Progress. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-linear-network-sample-40.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.026 | exact | 2026-12-24 |
| DDSIM | >3600 | floating point | Table 6, feynmandd |
| WCFLOBDD | >3600 | not checked | Table 6, feynmandd |
| FeynmanDD | 1.6 | exact | Table 6, feynmandd |

</details>

![Growth. Linear networks of Z, CZ and CCZ gates, 7-local: one sample of every qubit or photon](assets/images/benchmarks/growth-linear-network-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | DDSIM | WCFLOBDD | FeynmanDD |
| ---: | --- | --- | --- | --- |
| 20 | 0.011 | 0.29 | 464.12 | 0.64 |
| 30 | 0.016 | 1428.32, 3 of 10 over 3600 | >3600 | 1.0 |
| 40 | 0.026 | >3600 | >3600 | 1.6 |

</details>

### GHZ states, each CNOT from the qubit before: the final state

![Progress. GHZ states, each CNOT from the qubit before, 1,000 qubits: the final state](assets/images/benchmarks/progress-ghz-chain-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 2.3 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.043 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.054 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.043 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0033 | exact | 2026-12-24 |

</details>

![Growth. GHZ states, each CNOT from the qubit before: the final state](assets/images/benchmarks/growth-ghz-chain-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- | --- |
| 100 | 0.024 | 0.0010 | 0.0013 | 0.0010 | 0.00036 |
| 1,000 | 2.3 | 0.043 | 0.054 | 0.043 | 0.0033 |
| 10,000 | >20 | 3.7 | 4.6 | 3.7 | 0.035 |

</details>

### Drawn Clifford circuits, 6 gates for each qubit: the final state

![Progress. Drawn Clifford circuits, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-clifford-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 0.14 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.11 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.12 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.10 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.020 | exact | 2026-12-24 |

</details>

![Growth. Drawn Clifford circuits, 6 gates for each qubit: the final state](assets/images/benchmarks/growth-clifford-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- | --- |
| 4 | 0.00098 | 0.00011 | 0.00014 | 0.00011 | 0.000060 |
| 6 | 0.0020 | 0.00035 | 0.00048 | 0.00036 | 0.00015 |
| 8 | 0.0034 | 0.00084 | 0.0011 | 0.00086 | 0.00032 |
| 10 | 0.0049 | 0.0015 | 0.0020 | 0.0016 | 0.00075 |
| 12 | 0.050 | 0.030 | 0.039 | 0.029 | 0.0086 |
| 14 | 0.021 | 0.012 | 0.015 | 0.012 | 0.0047 |
| 16 | 0.091 | 0.071 | 0.078 | 0.071 | 0.014 |
| 18 | 0.20 | 0.076 | 0.090 | 0.075 | 0.016 |
| 20 | 0.14 | 0.11 | 0.12 | 0.10 | 0.020 |
| 22 | >20 | >20 | >20 | >20 | 0.76 |
| 24 |  |  |  |  | 0.088 |
| 26 |  |  |  |  | 6.6 |
| 28 |  |  |  |  | 2.9 |
| 30 |  |  |  |  | 1.3 |

</details>

### Drawn circuits with turns, 6 gates for each qubit: the final state

![Progress. Drawn circuits with turns, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-turns-shallow-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 0.049 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.053 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.013 | exact | 2026-12-24 |

</details>

![Growth. Drawn circuits with turns, 6 gates for each qubit: the final state](assets/images/benchmarks/growth-turns-shallow-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- | --- |
| 4 | 0.0011 | 0.00025 | 0.00030 | 0.00027 | 0.00034 |
| 6 | 0.0017 | 0.00050 | 0.00062 | 0.00051 | 0.00057 |
| 8 | 0.0034 | 0.0013 | 0.0015 | 0.0013 | 0.0015 |
| 10 | 0.0096 | 0.0034 | 0.0041 | 0.0035 | 0.0021 |
| 12 | 0.044 | 0.019 | 0.021 | 0.019 | 0.0066 |
| 14 | 0.016 | 0.0054 | 0.0061 | 0.0055 | 0.0037 |
| 16 | 0.31 | 0.24 | 0.26 | 0.24 | 0.034 |
| 18 | 0.19 | 0.11 | 0.15 | 0.12 | 0.019 |
| 20 | 0.049 | 0.029 | 0.053 | 0.029 | 0.013 |
| 22 | >20 | >20 | >20 | >20 | 0.096 |
| 24 |  |  |  |  | 0.28 |
| 26 |  |  |  |  | 0.47 |
| 28 |  |  |  |  | 0.071 |
| 30 |  |  |  |  | 3.3 |

</details>

### Drawn circuits with turns, 20 gates for each qubit: the final state

![Progress. Drawn circuits with turns, 20 gates for each qubit, 7 qubits: the final state](assets/images/benchmarks/progress-turns-deep-state-7.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | >20 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 8.5 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 8.9 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 8.4 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.32 | exact | 2026-12-24 |

</details>

![Growth. Drawn circuits with turns, 20 gates for each qubit: the final state](assets/images/benchmarks/growth-turns-deep-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- | --- |
| 3 | 0.0035 | 0.0014 | 0.0016 | 0.0014 | 0.00073 |
| 4 | 0.047 | 0.041 | 0.059 | 0.041 | 0.0069 |
| 5 | 0.24 | 0.21 | 0.23 | 0.21 | 0.021 |
| 6 | 1.6 | 1.3 | 1.8 | 1.3 | 0.090 |
| 7 | >20 | 8.5 | 8.9 | 8.4 | 0.32 |
| 8 |  | >20 | >20 | >20 | 1.5 |
| 9 |  |  |  |  | 5.5 |
| 10 |  |  |  |  | >20 |

</details>

### Drawn circuits with turns, 20 gates for each qubit, every amplitude kept: the final state

![Progress. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits: the final state](assets/images/benchmarks/progress-turns-deep-amplitudes-state-16.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 1.6 | exact | 2026-12-24 |

</details>

![Growth. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept: the final state](assets/images/benchmarks/growth-turns-deep-amplitudes-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 |
| ---: | --- |
| 3 | 0.00061 |
| 4 | 0.0010 |
| 5 | 0.0012 |
| 6 | 0.0014 |
| 7 | 0.0028 |
| 8 | 0.0049 |
| 10 | 0.015 |
| 12 | 0.056 |
| 14 | 0.22 |
| 16 | 1.6 |
| 18 | >20 |

</details>

### Photonic back end, one sample: one sample of every qubit or photon

![Progress. Photonic back end, one sample, 20 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-photon-sample-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.97 | floating point | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.1 | floating point | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.94 | floating point | 2026-12-23 |
| **open-blackfire 0.6.0** | 1.0 | floating point | 2026-12-24 |

</details>

![Growth. Photonic back end, one sample: one sample of every qubit or photon](assets/images/benchmarks/growth-photon-sample-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 4 | 0.0074 | 0.0080 | 0.0075 | 0.0078 |
| 8 | 0.040 | 0.043 | 0.040 | 0.044 |
| 12 | 0.12 | 0.14 | 0.12 | 0.17 |
| 16 | 0.31 | 0.36 | 0.31 | 0.34 |
| 20 | 0.97 | 1.1 | 0.94 | 1.0 |

</details>

### Photonic back end, exact distribution: the probability of every outcome

![Progress. Photonic back end, exact distribution, 5 qubits: the probability of every outcome](assets/images/benchmarks/progress-photon-exact-distribution-5.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.99 | floating point | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.1 | floating point | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.96 | floating point | 2026-12-23 |
| **open-blackfire 0.6.0** | 1.4 | floating point | 2026-12-24 |

</details>

![Growth. Photonic back end, exact distribution: the probability of every outcome](assets/images/benchmarks/growth-photon-exact-distribution.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 2 | 0.0025 | 0.0022 | 0.0021 | 0.0022 |
| 3 | 0.011 | 0.0079 | 0.0075 | 0.0079 |
| 4 | 0.069 | 0.068 | 0.065 | 0.071 |
| 5 | 0.99 | 1.1 | 0.96 | 1.4 |

</details>

### Boson sampling, one photon in each mode: one sample of every qubit or photon

![Progress. Boson sampling, one photon in each mode, 20 photons: one sample of every qubit or photon](assets/images/benchmarks/progress-boson-sampling-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **cl-photonic 0.5.0** | 0.42 | floating point | 2026-12-23 |
| **cl-photonic 0.6.0** | 0.62 | floating point | 2026-12-24 |
| BosonSampling.jl | 0.22 | floating point | Figure 6b, boson-sampling-jl |
| Perceval | 0.13 | floating point | Figure 6b, boson-sampling-jl |

</details>

![Growth. Boson sampling, one photon in each mode: one sample of every qubit or photon](assets/images/benchmarks/growth-boson-sampling-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Photons | cl-photonic 0.5.0 | cl-photonic 0.6.0 | BosonSampling.jl | Perceval |
| ---: | --- | --- | --- | --- |
| 5 | 0.000039 | 0.000041 |  |  |
| 10 | 0.00047 | 0.00054 | 0.00017 | 0.00028 |
| 15 | 0.012 | 0.017 | 0.004 | 0.0029 |
| 20 | 0.42 | 0.62 | 0.22 | 0.13 |
| 25 | 19 | 21 | 11 | 5.5 |

</details>

## What changed from version to version

### From 0.5.0 to 0.6.0

Both versions were timed in turn, and the newer one twice. The newer one's own times differed by up to a factor of 1.7, the gray band. A triangle at the left edge is more than 1,000 times as fast. Nothing got slower by more than that both times that it was timed.

![Change from 0.5.0 to 0.6.0: the new time over the old](assets/images/benchmarks/change-0.5.0-to-0.6.0.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | Circuit | Task | Before | After | Change |
| ---: | --- | --- | ---: | ---: | --- |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.017 | 0.00034 | 50 times as fast |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.41 | 0.0017 | 250 times as fast |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 2.1 | 0.0033 | 640 times as fast |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 46 | 0.017 | 2800 times as fast |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.019 | 0.00041 | 46 times as fast |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.26 | 0.0022 | 120 times as fast |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 1.1 | 0.0043 | 250 times as fast |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 26 | 0.029 | 930 times as fast |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.022 | 0.00052 | 42 times as fast |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.46 | 0.0022 | 210 times as fast |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 2.2 | 0.0045 | 480 times as fast |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 47 | 0.025 | 1900 times as fast |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.015 | 0.00051 | 30 times as fast |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.34 | 0.0040 | 84 times as fast |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 1.3 | 0.0084 | 160 times as fast |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 36 | 0.051 | 700 times as fast |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 23 | 0.00051 | 45000 times as fast |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 160 | 0.23 | 710 times as fast |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 170 | 0.25 | 680 times as fast |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 180 | 0.27 | 670 times as fast |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 270 | 0.38 | 710 times as fast |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 260 | 0.41 | 640 times as fast |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 280 | 0.42 | 660 times as fast |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 1200 | 2.8 | 420 times as fast |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 1200 | 2.9 | 420 times as fast |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.0013 | 0.00036 | 3.6 times as fast |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.046 | 0.0033 | 14 times as fast |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 4.3 | 0.035 | 120 times as fast |
| 4 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00015 | 0.000060 | 2.5 times as fast |
| 6 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00038 | 0.00015 | 2.5 times as fast |
| 8 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00091 | 0.00032 | 2.9 times as fast |
| 10 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.0016 | 0.00075 | 2.1 times as fast |
| 12 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.032 | 0.0086 | 3.7 times as fast |
| 14 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.019 | 0.0047 | 4.2 times as fast |
| 16 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.11 | 0.014 | 8.3 times as fast |
| 18 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.12 | 0.016 | 7.6 times as fast |
| 20 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.16 | 0.020 | 8.1 times as fast |
| 4 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.00028 | 0.00034 | none |
| 6 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.00053 | 0.00057 | none |
| 8 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0013 | 0.0015 | none |
| 10 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0047 | 0.0021 | 2.3 times as fast |
| 12 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.031 | 0.0066 | 4.7 times as fast |
| 14 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0056 | 0.0037 | none |
| 16 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.26 | 0.034 | 7.8 times as fast |
| 18 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.12 | 0.019 | 6.7 times as fast |
| 20 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.032 | 0.013 | 2.5 times as fast |
| 3 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.0014 | 0.00073 | 1.9 times as fast |
| 4 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.046 | 0.0069 | 6.8 times as fast |
| 5 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.22 | 0.021 | 10 times as fast |
| 6 | Drawn circuits with turns, 20 gates for each qubit | the final state | 1.5 | 0.090 | 16 times as fast |
| 7 | Drawn circuits with turns, 20 gates for each qubit | the final state | 8.5 | 0.32 | 27 times as fast |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0077 | 0.0078 | none |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.042 | 0.044 | none |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.14 | 0.17 | none |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.32 | 0.34 | none |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 1.0 | 1.0 | none |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0024 | 0.0022 | none |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.0081 | 0.0079 | none |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.071 | 0.071 | none |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 1.2 | 1.4 | none |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000040 | 0.000041 | none |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00047 | 0.00054 | none |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.013 | 0.017 | none |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.44 | 0.62 | none |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 17 | 21 | none |

</details>

## Where in a circuit the time goes

The largest circuit of each kind that was finished, in ten parts. A state that grows and numbers that get longer both show in its size. The size doesn't depend on the machine. A tenth that is too short for the clock is drawn at the shortest time that was seen.

### Along the circuit. GHZ states, every CNOT from the first qubit, 10,000 qubits, circuit 1

![Along the circuit. GHZ states, every CNOT from the first qubit, 10,000 qubits, circuit 1](assets/images/benchmarks/inside-ghz.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0021 | 2 | 123,972 |
| 2 | 0.0019 | 2 | 147,972 |
| 3 | 0.0018 | 2 | 171,972 |
| 4 | 0.0024 | 2 | 195,972 |
| 5 | 0.0019 | 2 | 219,972 |
| 6 | 0.0021 | 2 | 243,972 |
| 7 | 0.0021 | 2 | 267,972 |
| 8 | 0.0016 | 2 | 291,972 |
| 9 | 0.0025 | 2 | 315,972 |
| 10 | 0.0020 | 2 | 339,972 |

</details>

### Along the circuit. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, circuit 1

![Along the circuit. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, circuit 1](assets/images/benchmarks/inside-bernstein-vazirani.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0028 | 1 | 100,004 |
| 2 | 0.0024 | 1 | 100,004 |
| 3 | 0.0021 | 1 | 100,004 |
| 4 | 0.0026 | 1 | 100,004 |
| 5 | 0.0021 | 1 | 100,004 |
| 6 | 0.0023 | 1 | 100,004 |
| 7 | 0.0028 | 1 | 100,004 |
| 8 | 0.0059 | 1 | 100,004 |
| 9 | 0.0056 | 1 | 100,004 |
| 10 | 0.0056 | 1 | 100,004 |

</details>

### Along the circuit. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, circuit 2

![Along the circuit. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, circuit 2](assets/images/benchmarks/inside-linear-network.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.000099 | 2 | 1,091 |
| 2 | 0.00025 | 4 | 2,907 |
| 3 | 0.00030 | 4 | 3,867 |
| 4 | 0.00030 | 4 | 3,099 |
| 5 | 0.00020 | 4 | 2,715 |
| 6 | 0.00025 | 4 | 2,811 |
| 7 | 0.00015 | 4 | 1,947 |
| 8 | 0.00020 | 2 | 1,307 |
| 9 | 0.0039 | 20 | 23,067 |
| 10 | 0.0068 | 26 | 39,844 |

</details>

### Along the circuit. GHZ states, each CNOT from the qubit before, 10,000 qubits, circuit 1

![Along the circuit. GHZ states, each CNOT from the qubit before, 10,000 qubits, circuit 1](assets/images/benchmarks/inside-ghz-chain.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0019 | 2 | 123,972 |
| 2 | 0.0034 | 2 | 147,972 |
| 3 | 0.0024 | 2 | 171,972 |
| 4 | 0.0027 | 2 | 195,972 |
| 5 | 0.0031 | 2 | 219,972 |
| 6 | 0.0025 | 2 | 243,972 |
| 7 | 0.0024 | 2 | 267,972 |
| 8 | 0.0034 | 2 | 291,972 |
| 9 | 0.0019 | 2 | 315,972 |
| 10 | 0.0030 | 2 | 339,972 |

</details>

### Along the circuit. Drawn Clifford circuits, 6 gates for each qubit, 30 qubits, circuit 1

![Along the circuit. Drawn Clifford circuits, 6 gates for each qubit, 30 qubits, circuit 1](assets/images/benchmarks/inside-clifford.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 303 |
| 2 | under the clock's tick | 2 | 823 |
| 3 | under the clock's tick | 8 | 8,799 |
| 4 | 0.0040 | 16 | 12,895 |
| 5 | under the clock's tick | 16 | 12,895 |
| 6 | 0.0080 | 64 | 146,383 |
| 7 | 0.0080 | 64 | 146,383 |
| 8 | 0.048 | 64 | 238,543 |
| 9 | 0.088 | 128 | 726,563 |
| 10 | 2.5 | 512 | 9,156,362 |

</details>

### Along the circuit. Drawn circuits with turns, 6 gates for each qubit, 30 qubits, circuit 1

![Along the circuit. Drawn circuits with turns, 6 gates for each qubit, 30 qubits, circuit 1](assets/images/benchmarks/inside-turns-shallow.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 303 |
| 2 | under the clock's tick | 1 | 303 |
| 3 | under the clock's tick | 4 | 2,351 |
| 4 | under the clock's tick | 16 | 18,855 |
| 5 | 0.0040 | 16 | 19,623 |
| 6 | 0.012 | 32 | 86,043 |
| 7 | 0.028 | 64 | 246,839 |
| 8 | 0.31 | 512 | 6,031,746 |
| 9 | 2.1 | 512 | 8,255,462 |
| 10 | 2.4 | 512 | 9,830,861 |

</details>

### Along the circuit. Drawn circuits with turns, 20 gates for each qubit, 9 qubits, circuit 2

![Along the circuit. Drawn circuits with turns, 20 gates for each qubit, 9 qubits, circuit 2](assets/images/benchmarks/inside-turns-deep.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 93 |
| 2 | under the clock's tick | 2 | 245 |
| 3 | under the clock's tick | 8 | 2,468 |
| 4 | 0.0040 | 12 | 4,743 |
| 5 | 0.12 | 16 | 33,342 |
| 6 | 0.90 | 16 | 176,718 |
| 7 | 0.70 | 16 | 218,148 |
| 8 | 1.1 | 16 | 250,168 |
| 9 | 1.6 | 16 | 286,160 |
| 10 | 3.5 | 16 | 389,084 |

</details>

### Along the circuit. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, circuit 2

![Along the circuit. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, circuit 2](assets/images/benchmarks/inside-turns-deep-amplitudes.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Bytes |
| ---: | ---: | ---: |
| 1 | 0.0040 | 131,094 |
| 2 | 0.0080 | 161,080 |
| 3 | 0.0080 | 251,537 |
| 4 | 0.016 | 367,794 |
| 5 | 0.12 | 828,635 |
| 6 | 0.24 | 1,049,402 |
| 7 | 0.21 | 2,354,885 |
| 8 | 0.24 | 2,617,102 |
| 9 | 0.22 | 2,763,881 |
| 10 | 0.46 | 3,430,543 |

</details>

## Where in the library the time goes

The share of the time that was spent in each function itself, by SBCL's profiler, for the same circuits.

### The costliest functions. GHZ states, every CNOT from the first qubit, 10,000 qubits, circuit 1

![The costliest functions. GHZ states, every CNOT from the first qubit, 10,000 qubits, circuit 1](assets/images/benchmarks/functions-ghz.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 12 |
| `hyperlattices/matrices::%exact-matrix` | 6.0 |
| `foreign function pthread_sigmask` | 4.0 |
| `hyperlattices/matrices:%product` | 2.6 |
| `hyperlattices/matrices:%columns` | 2.6 |
| `hyperlattices/matrices::%row-vectors` | 2.2 |
| `hyperlattices/matrices:%content` | 2.2 |
| `hyperlattices/matrices::%whole-matrix-p` | 2.2 |
| `hyperlattices/matrices::%eliminated` | 2.1 |
| `array-dimension` | 2.1 |

</details>

### The costliest functions. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, circuit 1

![The costliest functions. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, circuit 1](assets/images/benchmarks/functions-bernstein-vazirani.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-bignum:bignum-truncate` | 12 |
| `sb-bignum::bignum-ashift-left-unaligned` | 8.5 |
| `sb-bignum::multiply-bignum-and-fixnum-bmi2` | 5.0 |
| `hyperlattices/matrices::%plain-product` | 4.5 |
| `foreign function pthread_sigmask` | 4.1 |
| `sb-bignum::%normalize-bignum-buffer` | 3.5 |
| `sb-bignum:bignum-compare` | 2.0 |
| `hyperlattices/matrices::%exact-matrix` | 1.9 |
| `(lambda (sb-pcl::.arg0.) :in "sys:src;pcl;braid.lisp")` | 1.8 |
| `hyperlattices/matrices:%product` | 1.6 |

</details>

### The costliest functions. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, circuit 2

![The costliest functions. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, circuit 2](assets/images/benchmarks/functions-linear-network.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 11 |
| `sb-kernel:two-arg-gcd` | 8.0 |
| `hyperlattices/matrices::%nclear-entry` | 7.9 |
| `hyperlattices/matrices::%whole-rows` | 6.1 |
| `hyperlattices/matrices::%eliminated` | 4.3 |
| `hyperlattices/matrices:%content` | 4.3 |
| `sb-kernel::integer-/-integer` | 4.3 |
| `hyperlattices/matrices::%whole-matrix-p` | 3.6 |
| `hyperlattices/matrices::%matrix-of-rows` | 2.9 |
| `hyperlattices/matrices::%nreduce-row` | 2.5 |

</details>

### The costliest functions. GHZ states, each CNOT from the qubit before, 10,000 qubits, circuit 1

![The costliest functions. GHZ states, each CNOT from the qubit before, 10,000 qubits, circuit 1](assets/images/benchmarks/functions-ghz-chain.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 5.5 |
| `hyperlattices/matrices::%exact-matrix` | 4.7 |
| `foreign function pthread_sigmask` | 3.6 |
| `hyperlattices/matrices::%row-vectors` | 3.2 |
| `(lambda (sb-pcl::.arg0.) :in "sys:src;pcl;braid.lisp")` | 3.0 |
| `hyperlattices/matrices::%echelon-p` | 2.8 |
| `hyperlattices/tensor-train::%tall` | 2.8 |
| `hyperlattices/tensor-train::%core-image` | 2.4 |
| `sb-kernel:two-arg-gcd` | 2.4 |
| `hyperlattices/matrices::%nreduce-row` | 2.1 |

</details>

### The costliest functions. Drawn Clifford circuits, 6 gates for each qubit, 30 qubits, circuit 1

![The costliest functions. Drawn Clifford circuits, 6 gates for each qubit, 30 qubits, circuit 1](assets/images/benchmarks/functions-clifford.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices:%columns` | 24 |
| `hyperlattices/matrices::%nclear-entry` | 11 |
| `hyperlattices/matrices::%plain-product` | 10 |
| `hyperlattices/matrices::%whole-rows` | 8.5 |
| `hyperlattices/matrices::%whole-matrix-p` | 5.8 |
| `hyperlattices/matrices::%eliminated` | 5.5 |
| `hyperlattices/tensor-train::%side-by-side` | 3.8 |
| `hyperlattices/matrices::%row-vectors` | 3.3 |
| `hyperlattices/tensor-train::%wide` | 2.3 |
| `hyperlattices/matrices::%matrix-of-rows` | 2.2 |

</details>

### The costliest functions. Drawn circuits with turns, 6 gates for each qubit, 30 qubits, circuit 1

![The costliest functions. Drawn circuits with turns, 6 gates for each qubit, 30 qubits, circuit 1](assets/images/benchmarks/functions-turns-shallow.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices:%columns` | 21 |
| `hyperlattices/matrices::%plain-product` | 12 |
| `hyperlattices/matrices::%whole-rows` | 12 |
| `hyperlattices/matrices::%nclear-entry` | 11 |
| `hyperlattices/matrices::%eliminated` | 5.5 |
| `hyperlattices/matrices::%row-vectors` | 3.5 |
| `hyperlattices/tensor-train::%side-by-side` | 3.1 |
| `hyperlattices/matrices::%matrix-of-rows` | 2.5 |
| `hyperlattices/matrices::%whole-matrix-p` | 2.0 |
| `hyperlattices/tensor-train::%column-block` | 1.9 |

</details>

### The costliest functions. Drawn circuits with turns, 20 gates for each qubit, 9 qubits, circuit 2

![The costliest functions. Drawn circuits with turns, 20 gates for each qubit, 9 qubits, circuit 2](assets/images/benchmarks/functions-turns-deep.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-bignum::reduced-ratio-mod` | 26 |
| `sb-bignum::dmod` | 17 |
| `sb-bignum:bignum-truncate` | 16 |
| `sb-bignum::multiply-bignums-bmi2` | 9.5 |
| `sb-bignum::%normalize-bignum-buffer` | 4.0 |
| `sb-bignum:bignum-gcd` | 3.7 |
| `sb-bignum::bignum-buffer-ashift-right` | 3.2 |
| `sb-bignum::make-gcd-bignum-odd` | 2.5 |
| `sb-bignum::subtract-bignum-buffers` | 2.4 |
| `sb-bignum::bignum-ashift-left-unaligned` | 1.7 |

</details>

### The costliest functions. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, circuit 2

![The costliest functions. Drawn circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, circuit 2](assets/images/benchmarks/functions-turns-deep-amplitudes.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-kernel:two-arg-*` | 13 |
| `sb-bignum:bignum-truncate` | 10 |
| `sb-bignum::multiply-bignum-and-fixnum-bmi2` | 10 |
| `sb-bignum::%normalize-bignum` | 9.3 |
| `sb-bignum::%normalize-bignum-buffer` | 6.1 |
| `sb-bignum:add-bignums` | 4.0 |
| `sb-bignum:bignum-compare` | 4.0 |
| `(lambda (hyperlattices/flat-basis::start count step) :in hyperlattices/flat-basis::%two-by-two)` | 3.5 |
| `sb-bignum:add-bignum-fixnum` | 2.9 |
| `foreign function pthread_sigmask` | 2.8 |

</details>

## The runs

- 2026-12-24T16:50:28Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.2.0 (ada74be); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-23T19:48:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.3.0 (992ce71); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700).
- 2026-12-23T20:20:06Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.4.0 (d4630f3); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700); cl-isaac 2.0.2 (84867be).
- 2026-12-23T21:52:10Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.5.0 (3dcb024); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-24T16:57:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (56dca5f); hyperlattices 2.3.0 (a7b88ae); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).

---

Back to [Documentation](index.md)
