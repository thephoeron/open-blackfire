# Benchmarks

Written by `benchmarks/compare.lisp`, so change the data and not this page.
[The interactive page](benchmarks-interactive.html) has the same charts with a value for every mark.
[Every number](https://github.com/thephoeron/open-blackfire/blob/main/benchmarks/comparison.md) and
[how to run the benchmark](https://github.com/thephoeron/open-blackfire/tree/main/benchmarks#readme)
are in the folder `benchmarks/`.

Every chart has a scale on which equal steps are equal factors. Only runs in SBCL are drawn, so anyone can repeat them with free software. Even on one kind of machine the same code moved by up to a factor of 2 between runs, so read only larger steps between versions as progress. The charts of what changed time two versions in turn, and find smaller ones. The published times are from other machines, and a factor below 4 between one of them and ours says little.

- **A dot** is a time that was measured, or an exact simulator's published time.
- **A ring** is one of our times that is estimated from fewer runs, or a published time of a simulator that rounds its numbers.
- **A triangle** is a limit that was passed: the time is more than that.

## Strengths and weaknesses

How many times the best time each simulator takes for the same work. The best one of each row stands at the left. A simulator that failed is in the table under the chart alone. Only circuits with published times are here, and most of those leave little entanglement, which suits a tensor train. For its weakness see the drawn circuits below: they leave large cuts, and their time grows with the cut. There are no published times beside them yet.

![Strengths and weaknesses: how many times the best time each simulator takes](assets/images/benchmarks/strengths.svg)

<details markdown="1"><summary>The numbers</summary>

| Circuit | Simulator | Seconds | Times the best |
| --- | --- | ---: | ---: |
| GHZ, 1,000 qubits, one amplitude | open-blackfire | 0.0044 | 1.0 |
| GHZ, 1,000 qubits, one amplitude | SliQSim | 0.90 | 210 |
| GHZ, 1,000 qubits, one amplitude | FeynmanDD | 0.040 | 9.1 |
| GHZ, 1,000 qubits, one amplitude | DDSIM | 0.30 | 69 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | open-blackfire | 0.0059 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | SliQSim | 100 | 18000 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | FeynmanDD | 0.20 | 34 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | DDSIM | 0.30 | 51 |
| GHZ, 1,000 qubits, the state | open-blackfire | 0.0031 | 1.0 |
| GHZ, 1,000 qubits, the state | SliQSim | 0.99 | 320 |
| GHZ, 1,000 qubits, the state | DDSIM | 0.87 | 280 |
| Bernstein-Vazirani, 1,000 qubits, the state | open-blackfire | 0.0044 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, the state | SliQSim | 120 | 26000 |
| GHZ, 1,000 qubits, one sample | open-blackfire | 0.0060 | 1.0 |
| GHZ, 1,000 qubits, one sample | SliQSim | 0.91 | 150 |
| GHZ, 1,000 qubits, one sample | FeynmanDD | 0.18 | 30 |
| GHZ, 1,000 qubits, one sample | DDSIM | 0.26 | 43 |
| GHZ, 1,000 qubits, one sample | WCFLOBDD | 0.060 | 10 |
| Bernstein-Vazirani, 1,000 qubits, one sample | open-blackfire | 0.0059 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one sample | SliQSim | 120 | 20000 |
| Bernstein-Vazirani, 1,000 qubits, one sample | FeynmanDD | 0.47 | 79 |
| Bernstein-Vazirani, 1,000 qubits, one sample | DDSIM | error |  |
| Bernstein-Vazirani, 1,000 qubits, one sample | WCFLOBDD | 0.23 | 39 |
| GHZ, 100 qubits, 1,000 samples | open-blackfire | 0.00051 | 1.0 |
| GHZ, 100 qubits, 1,000 samples | Qiskit MPS | 0.020 | 39 |
| GHZ, 100 qubits, 1,000 samples | MIMIQ MPS | 0.0030 | 5.9 |
| GHZ, 100 qubits, 1,000 samples | Quimb MPS | 14 | 28000 |
| GHZ, 100 qubits, 1,000 samples | QMatchaTea MPS | 2.8 | 5600 |
| GHZ, 64 qubits, 30,000 noisy runs | open-blackfire | 3.2 | 1.2 |
| GHZ, 64 qubits, 30,000 noisy runs | Qiskit | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | Atos QLM | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | DDSIM, stochastic | 2.7 | 1.0 |
| Boson sampling, 20 photons, one sample | cl-photonic | 0.48 | 3.7 |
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

### GHZ states, every CNOT from the first qubit: qubits

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-ghz-amplitude-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 1.5 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.6 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.6 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0044 | exact | 2026-12-24 |
| SliQSim | 0.9 | exact | Table 5, feynmandd |
| FeynmanDD | 0.04 | exact | Table 5, feynmandd |
| DDSIM | 0.3 | floating point | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: qubits](assets/images/benchmarks/growth-ghz-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.016 | 0.016 | 0.017 | 0.00047 | 0.01 | 0.0023 | 0.0019 |
| 500 | 0.38 | 0.40 | 0.40 | 0.0022 | 0.07 | 0.01 | 0.04 |
| 1,000 | 1.5 | 1.6 | 1.6 | 0.0044 | 0.9 | 0.04 | 0.3 |
| 5,000 | 38 | 45 | 39 | 0.022 | 17.2 | 1.4 | 19.9 |
| 10,000 |  |  |  | 0.048 | 74.9 | 6.2 | 142.1 |

</details>

### Bernstein-Vazirani, a hidden string of 1s: qubits

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-bernstein-vazirani-amplitude-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.97 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.0 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0059 | exact | 2026-12-24 |
| SliQSim | 104.6 | exact | Table 4, feynmandd |
| FeynmanDD | 0.2 | exact | Table 4, feynmandd |
| DDSIM | 0.3 | floating point | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: qubits](assets/images/benchmarks/growth-bernstein-vazirani-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.011 | 0.015 | 0.011 | 0.00053 | 0.05 | 0.005 | 0.002 |
| 500 | 0.24 | 0.31 | 0.26 | 0.0029 | 3.7 | 0.06 | 0.04 |
| 1,000 | 0.97 | 1.3 | 1.0 | 0.0059 | 104.6 | 0.2 | 0.3 |
| 5,000 | 25 | 31 | 25 | 0.037 | 506.0 | 5.8 | 19.5 |
| 10,000 |  |  |  | 0.093 | 394.3 | 24.2 | 138.7 |

</details>

### GHZ states, every CNOT from the first qubit: qubits

The papers don't say in which order the gates of their circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: the final state](assets/images/benchmarks/progress-ghz-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0031 | exact | 2026-12-24 |
| SliQSim | 0.99 | exact | Table V, sliqsim |
| DDSIM | 0.87 | floating point | Table V, sliqsim |

</details>

![Growth. GHZ states, every CNOT from the first qubit: qubits](assets/images/benchmarks/growth-ghz-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | SliQSim | DDSIM |
| ---: | --- | --- | --- |
| 100 | 0.00029 | 0.01 | 0.01 |
| 500 | 0.0015 | 0.19 | 0.19 |
| 1,000 | 0.0031 | 0.99 | 0.87 |
| 5,000 | 0.015 | 15.2 | 46.21 |
| 10,000 | 0.032 | 66.95 | out of memory |

</details>

### Bernstein-Vazirani, a hidden string of 1s: qubits

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: the final state](assets/images/benchmarks/progress-bernstein-vazirani-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0044 | exact | 2026-12-24 |
| SliQSim | 116.8 | exact | Table V, sliqsim |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: qubits](assets/images/benchmarks/growth-bernstein-vazirani-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | SliQSim |
| ---: | --- | --- |
| 80 | 0.00035 | 0.06 |
| 90 | 0.00037 | 0.07 |
| 100 | 0.00036 | 0.07 |
| 500 | 0.0019 | 4.48 |
| 1,000 | 0.0044 | 116.8 |
| 5,000 | 0.035 | 186.93 |
| 10,000 | 0.086 | 595.74 |

</details>

### GHZ states, every CNOT from the first qubit: qubits

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-ghz-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0060 | exact | 2026-12-24 |
| SliQSim | 0.91 | exact | Table 5, feynmandd |
| FeynmanDD | 0.18 | exact | Table 5, feynmandd |
| DDSIM | 0.26 | floating point | Table 5, feynmandd |
| WCFLOBDD | 0.06 | not checked | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: qubits](assets/images/benchmarks/growth-ghz-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.021 | 0.019 | 0.00064 | 0.009 | 0.005 | 0.002 | 0.03 |
| 500 | 0.47 | 0.44 | 0.0032 | 0.06 | 0.05 | 0.04 | 0.04 |
| 1,000 | 1.8 | 1.8 | 0.0060 | 0.91 | 0.18 | 0.26 | 0.06 |
| 5,000 | 52 | 44 | 0.026 | 18.73 | 4.14 | 19.58 | 0.22 |
| 10,000 |  |  | 0.052 | 78.12 | 16.68 | 144.98 | 0.43 |

</details>

### Bernstein-Vazirani, a hidden string of 1s: qubits

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-bernstein-vazirani-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0059 | exact | 2026-12-24 |
| SliQSim | 118.02 | exact | Table 4, feynmandd |
| FeynmanDD | 0.47 | exact | Table 4, feynmandd |
| DDSIM | error | floating point | Table 4, feynmandd |
| WCFLOBDD | 0.23 | not checked | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: qubits](assets/images/benchmarks/growth-bernstein-vazirani-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.016 | 0.015 | 0.00066 | 0.05 | 0.007 | error | 0.04 |
| 500 | 0.36 | 0.32 | 0.0029 | 3.96 | 0.12 | error | 0.12 |
| 1,000 | 1.3 | 1.3 | 0.0059 | 118.02 | 0.47 | error | 0.23 |
| 5,000 | 34 | 32 | 0.041 | 520.05 | 10.27 | error | 1.21 |
| 10,000 |  |  | 0.090 | 367.66 | 42.74 | error | 2.37 |

</details>

### GHZ states, every CNOT from the first qubit: qubits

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

### GHZ states, every CNOT from the first qubit: qubits

The papers don't say in which order the gates of their circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 64 qubits: 30,000 noisy runs](assets/images/benchmarks/progress-ghz-noisy-runs-64.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1500, estimated | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1200, estimated | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 3.2 | exact | 2026-12-24 |
| Qiskit | >3600 | floating point | Table Ia, stochastic |
| Atos QLM | >3600 | floating point | Table Ia, stochastic |
| DDSIM, stochastic | 2.72 | floating point | Table Ia, stochastic |

</details>

![Growth. GHZ states, every CNOT from the first qubit: qubits](assets/images/benchmarks/growth-ghz-noisy-runs.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | Qiskit | Atos QLM | DDSIM, stochastic |
| ---: | --- | --- | --- | --- | --- | --- |
| 21 | 170 | 150 | 0.23 | 1075.74 | 22.05 | 0.58 |
| 22 | 170 | 160 | 0.26 | 2247.9 | 42.57 | 0.88 |
| 23 | 190 | 180 | 0.31 | >3600 | 155.22 | 0.68 |
| 27 | 250 | 240 | 0.46 |  | 1186.58 | 0.78 |
| 28 | 300 | 250 | 0.53 |  | 2251.19 | 0.89 |
| 29 | 310 | 270 | 0.40 |  | >3600 | 0.88 |
| 63 | 1500 | 1100 | 2.8 |  |  | 2.61 |
| 64 | 1500 | 1200 | 3.2 | >3600 | >3600 | 2.72 |

</details>

### GHZ states, each CNOT from the qubit before: qubits

![Progress. GHZ states, each CNOT from the qubit before, 1,000 qubits: the final state](assets/images/benchmarks/progress-ghz-chain-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.043 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.054 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.043 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0037 | exact | 2026-12-24 |

</details>

![Growth. GHZ states, each CNOT from the qubit before: qubits](assets/images/benchmarks/growth-ghz-chain-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 100 | 0.0010 | 0.0013 | 0.0010 | 0.00033 |
| 1,000 | 0.043 | 0.054 | 0.043 | 0.0037 |
| 10,000 | 3.7 | 4.6 | 3.7 | 0.044 |

</details>

### Drawn Clifford circuits, 6 gates for each qubit: qubits

![Progress. Drawn Clifford circuits, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-clifford-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.11 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.12 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.10 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.017 | exact | 2026-12-24 |

</details>

![Growth. Drawn Clifford circuits, 6 gates for each qubit: qubits](assets/images/benchmarks/growth-clifford-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 4 | 0.00011 | 0.00014 | 0.00011 | 0.000072 |
| 6 | 0.00035 | 0.00048 | 0.00036 | 0.00016 |
| 8 | 0.00084 | 0.0011 | 0.00086 | 0.00034 |
| 10 | 0.0015 | 0.0020 | 0.0016 | 0.00054 |
| 12 | 0.030 | 0.039 | 0.029 | 0.0079 |
| 14 | 0.012 | 0.015 | 0.012 | 0.0043 |
| 16 | 0.071 | 0.078 | 0.071 | 0.013 |
| 18 | 0.076 | 0.090 | 0.075 | 0.015 |
| 20 | 0.11 | 0.12 | 0.10 | 0.017 |
| 22 | >20 | >20 | >20 | 0.88 |
| 24 |  |  |  | 0.071 |
| 26 |  |  |  | 7.0 |
| 28 |  |  |  | 3.3 |
| 30 |  |  |  | 1.3 |

</details>

### Drawn circuits with turns, 6 gates for each qubit: qubits

![Progress. Drawn circuits with turns, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-turns-shallow-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.053 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0081 | exact | 2026-12-24 |

</details>

![Growth. Drawn circuits with turns, 6 gates for each qubit: qubits](assets/images/benchmarks/growth-turns-shallow-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 4 | 0.00025 | 0.00030 | 0.00027 | 0.00026 |
| 6 | 0.00050 | 0.00062 | 0.00051 | 0.00054 |
| 8 | 0.0013 | 0.0015 | 0.0013 | 0.0010 |
| 10 | 0.0034 | 0.0041 | 0.0035 | 0.0024 |
| 12 | 0.019 | 0.021 | 0.019 | 0.0074 |
| 14 | 0.0054 | 0.0061 | 0.0055 | 0.0031 |
| 16 | 0.24 | 0.26 | 0.24 | 0.044 |
| 18 | 0.11 | 0.15 | 0.12 | 0.017 |
| 20 | 0.029 | 0.053 | 0.029 | 0.0081 |
| 22 | >20 | >20 | >20 | 0.11 |
| 24 |  |  |  | 0.36 |
| 26 |  |  |  | 0.51 |
| 28 |  |  |  | 0.090 |
| 30 |  |  |  | 4.1 |

</details>

### Drawn circuits with turns, 20 gates for each qubit: qubits

![Progress. Drawn circuits with turns, 20 gates for each qubit, 7 qubits: the final state](assets/images/benchmarks/progress-turns-deep-state-7.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 8.5 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 8.9 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 8.4 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.40 | exact | 2026-12-24 |

</details>

![Growth. Drawn circuits with turns, 20 gates for each qubit: qubits](assets/images/benchmarks/growth-turns-deep-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 3 | 0.0014 | 0.0016 | 0.0014 | 0.00094 |
| 4 | 0.041 | 0.059 | 0.041 | 0.0081 |
| 5 | 0.21 | 0.23 | 0.21 | 0.021 |
| 6 | 1.3 | 1.8 | 1.3 | 0.11 |
| 7 | 8.5 | 8.9 | 8.4 | 0.40 |
| 8 | >20 | >20 | >20 | 1.7 |
| 9 |  |  |  | 6.2 |
| 10 |  |  |  | >20 |

</details>

### Photonic back end, one sample: qubits

![Progress. Photonic back end, one sample, 20 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-photon-sample-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.97 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.1 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.94 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 1.0 | exact | 2026-12-24 |

</details>

![Growth. Photonic back end, one sample: qubits](assets/images/benchmarks/growth-photon-sample-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 4 | 0.0074 | 0.0080 | 0.0075 | 0.0095 |
| 8 | 0.040 | 0.043 | 0.040 | 0.050 |
| 12 | 0.12 | 0.14 | 0.12 | 0.14 |
| 16 | 0.31 | 0.36 | 0.31 | 0.34 |
| 20 | 0.97 | 1.1 | 0.94 | 1.0 |

</details>

### Photonic back end, exact distribution: qubits

![Progress. Photonic back end, exact distribution, 5 qubits: the probability of every outcome](assets/images/benchmarks/progress-photon-exact-distribution-5.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.3.0** | 0.99 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 1.1 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.96 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 1.2 | exact | 2026-12-24 |

</details>

![Growth. Photonic back end, exact distribution: qubits](assets/images/benchmarks/growth-photon-exact-distribution.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 |
| ---: | --- | --- | --- | --- |
| 2 | 0.0025 | 0.0022 | 0.0021 | 0.0028 |
| 3 | 0.011 | 0.0079 | 0.0075 | 0.010 |
| 4 | 0.069 | 0.068 | 0.065 | 0.090 |
| 5 | 0.99 | 1.1 | 0.96 | 1.2 |

</details>

### Boson sampling, one photon in each mode: photons

![Progress. Boson sampling, one photon in each mode, 20 photons: one sample of every qubit or photon](assets/images/benchmarks/progress-boson-sampling-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **cl-photonic 0.5.0** | 0.42 | floating point | 2026-12-23 |
| **cl-photonic 0.6.0** | 0.48 | floating point | 2026-12-24 |
| BosonSampling.jl | 0.22 | floating point | Figure 6b, boson-sampling-jl |
| Perceval | 0.13 | floating point | Figure 6b, boson-sampling-jl |

</details>

![Growth. Boson sampling, one photon in each mode: photons](assets/images/benchmarks/growth-boson-sampling-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Photons | cl-photonic 0.5.0 | cl-photonic 0.5.0 | cl-photonic 0.6.0 | cl-photonic 0.6.0 | BosonSampling.jl | Perceval |
| ---: | --- | --- | --- | --- | --- | --- |
| 5 | 0.000041 | 0.000039 | 0.000038 | 0.000044 |  |  |
| 10 | 0.00045 | 0.00047 | 0.00043 | 0.00051 | 0.00017 | 0.00028 |
| 15 | 0.011 | 0.012 | 0.010 | 0.0096 | 0.004 | 0.0029 |
| 20 | 0.39 | 0.42 | 0.37 | 0.48 | 0.22 | 0.13 |
| 25 | 15 | 19 | 14 | 17 | 11 | 5.5 |

</details>

## The runs

- 2026-12-23T19:48:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.3.0 (992ce71); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700).
- 2026-12-23T20:20:06Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.4.0 (d4630f3); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700); cl-isaac 2.0.2 (84867be).
- 2026-12-23T21:52:10Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.5.0 (3dcb024); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-24T01:30:23Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (0505fe4); hyperlattices 2.3.0 (4e5db0b); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).

---

Back to [Documentation](index.md)
