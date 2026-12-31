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

How many times the best time each simulator takes for the same work. The best one of each row stands at the left. A simulator that failed is in the table under the chart alone. Only quantum circuits with published times are here, and most of those leave little entanglement, which suits a tensor train. For its weakness see the drawn quantum circuits below: they leave large cuts, and their time grows with the cut. There are no published times beside them yet.

![Strengths and weaknesses: how many times the best time each simulator takes](assets/images/benchmarks/strengths.svg)

<details markdown="1"><summary>The numbers</summary>

| Quantum circuit | Simulator | Seconds | Times the best |
| --- | --- | ---: | ---: |
| GHZ, 1,000 qubits, one amplitude | open-blackfire | 0.0029 | 1.0 |
| GHZ, 1,000 qubits, one amplitude | SliQSim | 0.90 | 310 |
| GHZ, 1,000 qubits, one amplitude | FeynmanDD | 0.040 | 14 |
| GHZ, 1,000 qubits, one amplitude | DDSIM | 0.30 | 100 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | open-blackfire | 0.0056 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | SliQSim | 100 | 19000 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | FeynmanDD | 0.20 | 36 |
| Bernstein-Vazirani, 1,000 qubits, one amplitude | DDSIM | 0.30 | 54 |
| GHZ, 1,000 qubits, the state | open-blackfire | 0.0020 | 1.0 |
| GHZ, 1,000 qubits, the state | SliQSim | 0.99 | 490 |
| GHZ, 1,000 qubits, the state | DDSIM | 0.87 | 430 |
| Bernstein-Vazirani, 1,000 qubits, the state | open-blackfire | 0.0037 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, the state | SliQSim | 120 | 32000 |
| GHZ, 1,000 qubits, one sample | open-blackfire | 0.0044 | 1.0 |
| GHZ, 1,000 qubits, one sample | SliQSim | 0.91 | 210 |
| GHZ, 1,000 qubits, one sample | FeynmanDD | 0.18 | 41 |
| GHZ, 1,000 qubits, one sample | DDSIM | 0.26 | 59 |
| GHZ, 1,000 qubits, one sample | WCFLOBDD | 0.060 | 14 |
| Bernstein-Vazirani, 1,000 qubits, one sample | open-blackfire | 0.0066 | 1.0 |
| Bernstein-Vazirani, 1,000 qubits, one sample | SliQSim | 120 | 18000 |
| Bernstein-Vazirani, 1,000 qubits, one sample | FeynmanDD | 0.47 | 71 |
| Bernstein-Vazirani, 1,000 qubits, one sample | DDSIM | error |  |
| Bernstein-Vazirani, 1,000 qubits, one sample | WCFLOBDD | 0.23 | 35 |
| GHZ, 100 qubits, 1,000 samples | open-blackfire | 0.00046 | 1.0 |
| GHZ, 100 qubits, 1,000 samples | Qiskit MPS | 0.020 | 43 |
| GHZ, 100 qubits, 1,000 samples | MIMIQ MPS | 0.0030 | 6.5 |
| GHZ, 100 qubits, 1,000 samples | Quimb MPS | 14 | 31000 |
| GHZ, 100 qubits, 1,000 samples | QMatchaTea MPS | 2.8 | 6100 |
| GHZ, 64 qubits, 30,000 noisy runs | open-blackfire | 3.2 | 1.2 |
| GHZ, 64 qubits, 30,000 noisy runs | Qiskit | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | Atos QLM | >3600 | >1300 |
| GHZ, 64 qubits, 30,000 noisy runs | DDSIM, stochastic | 2.7 | 1.0 |
| Linear networks, 40 qubits, one amplitude | open-blackfire | 0.017 | 3.3 |
| Linear networks, 40 qubits, one amplitude | DDSIM | >3600 | >720000 |
| Linear networks, 40 qubits, one amplitude | FeynmanDD | 0.0050 | 1.0 |
| Linear networks, 40 qubits, one sample | open-blackfire | 0.020 | 1.0 |
| Linear networks, 40 qubits, one sample | DDSIM | >3600 | >180000 |
| Linear networks, 40 qubits, one sample | WCFLOBDD | >3600 | >180000 |
| Linear networks, 40 qubits, one sample | FeynmanDD | 1.6 | 81 |
| Fourier transform, 64 qubits, the state | open-blackfire | 0.40 | 4.4 |
| Fourier transform, 64 qubits, the state | Zulehner and Wille | 0.090 | 1.0 |
| Fourier transform, 64 qubits, the state | QuIDDPro | out of memory |  |
| Fourier transform, 64 qubits, the state | ProjectQ | out of memory |  |
| Fourier transform, 64 qubits, the state | QX | not possible |  |
| Fourier transform, 48 qubits, 1,000,000 samples | open-blackfire | 18000 | 29000 |
| Fourier transform, 48 qubits, 1,000,000 samples | Hillmich et al., diagrams | 0.63 | 1.0 |
| Fourier transform, 48 qubits, 1,000,000 samples | Hillmich et al., vectors | out of memory |  |
| Google, 5 cycles, 36 qubits, the state | open-blackfire | 0.040 | 1.0 |
| Google, 5 cycles, 36 qubits, the state | SliQSim | 26 | 650 |
| Google, 5 cycles, 36 qubits, the state | DDSIM | 0.58 | 15 |
| Google, 10 cycles, 20 qubits, one amplitude | open-blackfire | 0.62 | 21 |
| Google, 10 cycles, 20 qubits, one amplitude | DDSIM | 68 | 2300 |
| Google, 10 cycles, 20 qubits, one amplitude | SliQSim | 670 | 22000 |
| Google, 10 cycles, 20 qubits, one amplitude | FeynmanDD | 0.030 | 1.0 |
| Google, 10 cycles, 20 qubits, one sample | open-blackfire | 2.4 | 1.0 |
| Google, 10 cycles, 20 qubits, one sample | DDSIM | 72 | 30 |
| Google, 10 cycles, 20 qubits, one sample | SliQSim | 790 | 330 |
| Google, 10 cycles, 20 qubits, one sample | WCFLOBDD | >3600 | >1500 |
| Google, 10 cycles, 20 qubits, one sample | FeynmanDD | 35 | 14 |
| Boson sampling, 20 photons, one sample | cl-photonic | 0.26 | 2.0 |
| Boson sampling, 20 photons, one sample | BosonSampling.jl | 0.22 | 1.7 |
| Boson sampling, 20 photons, one sample | Perceval | 0.13 | 1.0 |

</details>

What a simulator keeps decides which quantum circuits are easy for it:

| Simulator | It keeps | What makes that large | Source |
| --- | --- | --- | --- |
| open-blackfire | a tensor train: one matrix of exact numbers for each qubit | the largest cut between left and right qubits, and the digits of the numbers | [The quantum register](quantum-register.md) |
| open-blackfire, every amplitude | the exact amplitude of every basis state | the number of qubits: twice as many for each | [The quantum register](quantum-register.md) |
| SliQSim | the bits of whole numbers that stand for the amplitudes, as binary decision diagrams | the nodes of the diagrams, and the bits of the numbers | [SliQSim's paper](https://arxiv.org/abs/2007.09304) |
| FeynmanDD | a sum over paths as one decision diagram, made anew for each question | the nodes of the diagram, which depend on the quantum circuit and on the question | [FeynmanDD's paper](https://arxiv.org/abs/2509.08276) |
| DDSIM | a decision diagram with rounded complex numbers on its edges | the nodes of the diagram | [its paper on noise](https://arxiv.org/abs/2012.05620) |

## Progress and growth

For each quantum circuit, our time in every version, and then the time against the number of qubits. The dashed lines are published times.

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
| **open-blackfire 0.8.0** | 0.0039 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0029 | exact | 2026-12-30 |
| SliQSim | 0.9 | exact | Table 5, feynmandd |
| FeynmanDD | 0.04 | exact | Table 5, feynmandd |
| DDSIM | 0.3 | floating point | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-ghz-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.021 | 0.016 | 0.016 | 0.017 | 0.00034 | 0.00029 | 0.00029 | 0.01 | 0.0023 | 0.0019 |
| 500 | 0.41 | 0.38 | 0.40 | 0.40 | 0.0017 | 0.0015 | 0.0014 | 0.07 | 0.01 | 0.04 |
| 1,000 | 1.6 | 1.5 | 1.6 | 1.6 | 0.0033 | 0.0039 | 0.0029 | 0.9 | 0.04 | 0.3 |
| 5,000 | 42 | 38 | 45 | 39 | 0.017 | 0.019 | 0.015 | 17.2 | 1.4 | 19.9 |
| 10,000 |  |  |  |  | 0.034 | 0.040 | 0.046 | 74.9 | 6.2 | 142.1 |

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
| **open-blackfire 0.8.0** | 0.0055 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0056 | exact | 2026-12-30 |
| SliQSim | 104.6 | exact | Table 4, feynmandd |
| FeynmanDD | 0.2 | exact | Table 4, feynmandd |
| DDSIM | 0.3 | floating point | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-bernstein-vazirani-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | FeynmanDD | DDSIM |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.026 | 0.011 | 0.015 | 0.011 | 0.00041 | 0.00034 | 0.00051 | 0.05 | 0.005 | 0.002 |
| 500 | 0.71 | 0.24 | 0.31 | 0.26 | 0.0022 | 0.0018 | 0.0027 | 3.7 | 0.06 | 0.04 |
| 1,000 | 1.7 | 0.97 | 1.3 | 1.0 | 0.0043 | 0.0055 | 0.0056 | 104.6 | 0.2 | 0.3 |
| 5,000 | 41 | 25 | 31 | 25 | 0.029 | 0.029 | 0.037 | 506.0 | 5.8 | 19.5 |
| 10,000 |  |  |  |  | 0.071 | 0.079 | 0.068 | 394.3 | 24.2 | 138.7 |

</details>

### GHZ states, every CNOT from the first qubit: the final state

The papers don't say in which order the gates of their quantum circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: the final state](assets/images/benchmarks/progress-ghz-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0024 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.0022 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0020 | exact | 2026-12-30 |
| SliQSim | 0.99 | exact | Table V, sliqsim |
| DDSIM | 0.87 | floating point | Table V, sliqsim |

</details>

![Growth. GHZ states, every CNOT from the first qubit: the final state](assets/images/benchmarks/growth-ghz-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | DDSIM |
| ---: | --- | --- | --- | --- | --- |
| 100 | 0.00025 | 0.00022 | 0.00020 | 0.01 | 0.01 |
| 500 | 0.0015 | 0.0012 | 0.0010 | 0.19 | 0.19 |
| 1,000 | 0.0024 | 0.0022 | 0.0020 | 0.99 | 0.87 |
| 5,000 | 0.012 | 0.011 | 0.010 | 15.2 | 46.21 |
| 10,000 | 0.024 | 0.022 | 0.021 | 66.95 | out of memory |

</details>

### Bernstein-Vazirani, a hidden string of 1s: the final state

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: the final state](assets/images/benchmarks/progress-bernstein-vazirani-state-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.0041 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.0035 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0037 | exact | 2026-12-30 |
| SliQSim | 116.8 | exact | Table V, sliqsim |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: the final state](assets/images/benchmarks/growth-bernstein-vazirani-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim |
| ---: | --- | --- | --- | --- |
| 80 | 0.00026 | 0.00026 | 0.00022 | 0.06 |
| 90 | 0.00030 | 0.00028 | 0.00025 | 0.07 |
| 100 | 0.00033 | 0.00030 | 0.00028 | 0.07 |
| 500 | 0.0028 | 0.0018 | 0.0015 | 4.48 |
| 1,000 | 0.0041 | 0.0035 | 0.0037 | 116.8 |
| 5,000 | 0.025 | 0.026 | 0.026 | 186.93 |
| 10,000 | 0.062 | 0.075 | 0.068 | 595.74 |

</details>

### GHZ states, every CNOT from the first qubit: one sample of every qubit or photon

![Progress. GHZ states, every CNOT from the first qubit, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-ghz-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.8 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0045 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.0043 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0044 | exact | 2026-12-30 |
| SliQSim | 0.91 | exact | Table 5, feynmandd |
| FeynmanDD | 0.18 | exact | Table 5, feynmandd |
| DDSIM | 0.26 | floating point | Table 5, feynmandd |
| WCFLOBDD | 0.06 | not checked | Table 5, feynmandd |

</details>

![Growth. GHZ states, every CNOT from the first qubit: one sample of every qubit or photon](assets/images/benchmarks/growth-ghz-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.021 | 0.019 | 0.00052 | 0.00042 | 0.00044 | 0.009 | 0.005 | 0.002 | 0.03 |
| 500 | 0.47 | 0.44 | 0.0022 | 0.0021 | 0.0021 | 0.06 | 0.05 | 0.04 | 0.04 |
| 1,000 | 1.8 | 1.8 | 0.0045 | 0.0043 | 0.0044 | 0.91 | 0.18 | 0.26 | 0.06 |
| 5,000 | 52 | 44 | 0.025 | 0.023 | 0.022 | 18.73 | 4.14 | 19.58 | 0.22 |
| 10,000 |  |  | 0.046 | 0.054 | 0.067 | 78.12 | 16.68 | 144.98 | 0.43 |

</details>

### Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon

![Progress. Bernstein-Vazirani, a hidden string of 1s, 1,000 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-bernstein-vazirani-sample-1000.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1.3 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.0084 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.0067 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0066 | exact | 2026-12-30 |
| SliQSim | 118.02 | exact | Table 4, feynmandd |
| FeynmanDD | 0.47 | exact | Table 4, feynmandd |
| DDSIM | error | floating point | Table 4, feynmandd |
| WCFLOBDD | 0.23 | not checked | Table 4, feynmandd |

</details>

![Growth. Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon](assets/images/benchmarks/growth-bernstein-vazirani-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | FeynmanDD | DDSIM | WCFLOBDD |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.016 | 0.015 | 0.00051 | 0.00055 | 0.00059 | 0.05 | 0.007 | error | 0.04 |
| 500 | 0.36 | 0.32 | 0.0040 | 0.0027 | 0.0027 | 3.96 | 0.12 | error | 0.12 |
| 1,000 | 1.3 | 1.3 | 0.0084 | 0.0067 | 0.0066 | 118.02 | 0.47 | error | 0.23 |
| 5,000 | 34 | 32 | 0.051 | 0.034 | 0.040 | 520.05 | 10.27 | error | 1.21 |
| 10,000 |  |  | 0.13 | 0.085 | 0.092 | 367.66 | 42.74 | error | 2.37 |

</details>

### GHZ states, every CNOT from the first qubit: 1,000 samples

The papers don't say in which order the gates of their quantum circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 100 qubits: 1,000 samples](assets/images/benchmarks/progress-ghz-thousand-samples-100.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 23, estimated | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 22, estimated | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.00051 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.00054 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.00046 | exact | 2026-12-30 |
| Qiskit MPS | 0.02 | floating point | Table 2, utility-scale |
| MIMIQ MPS | 0.003 | floating point | Table 2, utility-scale |
| Quimb MPS | 14.34 | floating point | Table 2, utility-scale |
| QMatchaTea MPS | 2.82 | floating point | Table 2, utility-scale |

</details>

### GHZ states, every CNOT from the first qubit: 30,000 noisy runs

The papers don't say in which order the gates of their quantum circuit come. Ours has every CNOT from the first qubit.

![Progress. GHZ states, every CNOT from the first qubit, 64 qubits: 30,000 noisy runs](assets/images/benchmarks/progress-ghz-noisy-runs-64.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.4.0** | 1500, estimated | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 1200, estimated | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 2.9 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 2.8 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 3.2 | exact | 2026-12-30 |
| Qiskit | >3600 | floating point | Table Ia, stochastic |
| Atos QLM | >3600 | floating point | Table Ia, stochastic |
| DDSIM, stochastic | 2.72 | floating point | Table Ia, stochastic |

</details>

![Growth. GHZ states, every CNOT from the first qubit: 30,000 noisy runs](assets/images/benchmarks/growth-ghz-noisy-runs.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | Qiskit | Atos QLM | DDSIM, stochastic |
| ---: | --- | --- | --- | --- | --- | --- | --- | --- |
| 21 | 170 | 150 | 0.23 | 0.20 | 0.18 | 1075.74 | 22.05 | 0.58 |
| 22 | 170 | 160 | 0.25 | 0.26 | 0.19 | 2247.9 | 42.57 | 0.88 |
| 23 | 190 | 180 | 0.27 | 0.31 | 0.21 | >3600 | 155.22 | 0.68 |
| 27 | 250 | 240 | 0.38 | 0.32 | 0.29 |  | 1186.58 | 0.78 |
| 28 | 300 | 250 | 0.41 | 0.38 | 0.41 |  | 2251.19 | 0.89 |
| 29 | 310 | 270 | 0.42 | 0.35 | 0.32 |  | >3600 | 0.88 |
| 63 | 1500 | 1100 | 2.8 | 2.8 | 2.7 |  |  | 2.61 |
| 64 | 1500 | 1200 | 2.9 | 2.8 | 3.2 | >3600 | >3600 | 2.72 |

</details>

### Linear networks of Z, CZ and CCZ gates, 7-local: the state, then the amplitude or probability of all zeros

![Progress. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-linear-network-amplitude-40.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.015 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.011 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.017 | exact | 2026-12-30 |
| DDSIM | >3600 | floating point | Table 6, feynmandd |
| FeynmanDD | 0.005 | exact | Table 6, feynmandd |

</details>

![Growth. Linear networks of Z, CZ and CCZ gates, 7-local: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-linear-network-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | DDSIM | FeynmanDD |
| ---: | --- | --- | --- | --- | --- |
| 20 | 0.0069 | 0.0056 | 0.0068 | 0.3 | 0.003 |
| 30 | 0.011 | 0.0089 | 0.011 | 1065.42, 4 of 10 over 3600 | 0.003 |
| 40 | 0.015 | 0.011 | 0.017 | >3600 | 0.005 |

</details>

### Linear networks of Z, CZ and CCZ gates, 7-local: one sample of every qubit or photon

![Progress. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-linear-network-sample-40.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 0.026 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.023 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.020 | exact | 2026-12-30 |
| DDSIM | >3600 | floating point | Table 6, feynmandd |
| WCFLOBDD | >3600 | not checked | Table 6, feynmandd |
| FeynmanDD | 1.6 | exact | Table 6, feynmandd |

</details>

![Growth. Linear networks of Z, CZ and CCZ gates, 7-local: one sample of every qubit or photon](assets/images/benchmarks/growth-linear-network-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 | DDSIM | WCFLOBDD | FeynmanDD |
| ---: | --- | --- | --- | --- | --- | --- |
| 20 | 0.011 | 0.0082 | 0.0088 | 0.29 | 464.12 | 0.64 |
| 30 | 0.016 | 0.017 | 0.017 | 1428.32, 3 of 10 over 3600 | >3600 | 1.0 |
| 40 | 0.026 | 0.023 | 0.020 | >3600 | >3600 | 1.6 |

</details>

### Fourier transform of a basis state: the final state

![Progress. Fourier transform of a basis state, 64 qubits: the final state](assets/images/benchmarks/progress-fourier-state-64.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.9.0** | 0.40 | turns to 1e-10 | 2026-12-30 |
| Zulehner and Wille | 0.09 | floating point | Table I, advanced |
| QuIDDPro | out of memory | floating point | Table I, advanced |
| ProjectQ | out of memory | floating point | Table I, advanced |
| QX | not possible | floating point | Table I, advanced |

</details>

![Growth. Fourier transform of a basis state: the final state](assets/images/benchmarks/growth-fourier-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.9.0 | Zulehner and Wille | QuIDDPro | ProjectQ | QX |
| ---: | --- | --- | --- | --- | --- |
| 18 | 0.023 | 0.01 | 24.21 | 0.87 | 0.27 |
| 20 | 0.030 | 0.01 | 2263.38 | 0.5 | 1.59 |
| 21 | 0.054 | 0.01 | 10208.06 | 0.66 | 3.63 |
| 22 | 0.061 | 0.01 | out of memory | 1.06 | 8.06 |
| 23 | 0.063 | 0.01 | out of memory | 1.55 | 15.06 |
| 24 | 0.057 | 0.01 | out of memory | 3.27 | 31.66 |
| 26 | 0.069 | 0.02 | out of memory | 12.84 | 139.23 |
| 29 | 0.083 | 0.02 | out of memory | 109.19 | 1270.03 |
| 30 | 0.085 | 0.02 | out of memory | 234.27 | not possible |
| 31 | 0.11 | 0.03 | out of memory | out of memory | not possible |
| 64 | 0.40 | 0.09 | out of memory | out of memory | not possible |

</details>

### Fourier transform of a basis state: 1,000,000 samples, without the quantum circuit

![Progress. Fourier transform of a basis state, 48 qubits: 1,000,000 samples, without the quantum circuit](assets/images/benchmarks/progress-fourier-million-samples-48.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.9.0** | 18000, estimated | turns to 1e-10 | 2026-12-30 |
| Hillmich et al., diagrams | 0.63 | floating point | Table I, weak-simulation |
| Hillmich et al., vectors | out of memory | floating point | Table I, weak-simulation |

</details>

![Growth. Fourier transform of a basis state: 1,000,000 samples, without the quantum circuit](assets/images/benchmarks/growth-fourier-million-samples.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.9.0 | Hillmich et al., diagrams | Hillmich et al., vectors |
| ---: | --- | --- | --- |
| 16 | 3.7 | 0.22 | 0.12 |
| 32 | 4300 | 0.43 | out of memory |
| 48 | 18000 | 0.63 | out of memory |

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
| **open-blackfire 0.8.0** | 0.0035 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.0028 | exact | 2026-12-30 |

</details>

![Growth. GHZ states, each CNOT from the qubit before: the final state](assets/images/benchmarks/growth-ghz-chain-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 100 | 0.024 | 0.0010 | 0.0013 | 0.0010 | 0.00036 | 0.00037 | 0.00027 |
| 1,000 | 2.3 | 0.043 | 0.054 | 0.043 | 0.0033 | 0.0035 | 0.0028 |
| 10,000 | >20 | 3.7 | 4.6 | 3.7 | 0.035 | 0.041 | 0.030 |

</details>

### Drawn Clifford quantum circuits, 6 gates for each qubit: the final state

![Progress. Drawn Clifford quantum circuits, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-clifford-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 0.14 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.11 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.12 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.10 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.020 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.017 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.014 | exact | 2026-12-30 |

</details>

![Growth. Drawn Clifford quantum circuits, 6 gates for each qubit: the final state](assets/images/benchmarks/growth-clifford-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 4 | 0.00098 | 0.00011 | 0.00014 | 0.00011 | 0.000060 | 0.000058 | 0.000067 |
| 6 | 0.0020 | 0.00035 | 0.00048 | 0.00036 | 0.00015 | 0.00017 | 0.00017 |
| 8 | 0.0034 | 0.00084 | 0.0011 | 0.00086 | 0.00032 | 0.00039 | 0.00039 |
| 10 | 0.0049 | 0.0015 | 0.0020 | 0.0016 | 0.00075 | 0.00058 | 0.00063 |
| 12 | 0.050 | 0.030 | 0.039 | 0.029 | 0.0086 | 0.0073 | 0.0059 |
| 14 | 0.021 | 0.012 | 0.015 | 0.012 | 0.0047 | 0.0032 | 0.0046 |
| 16 | 0.091 | 0.071 | 0.078 | 0.071 | 0.014 | 0.0096 | 0.011 |
| 18 | 0.20 | 0.076 | 0.090 | 0.075 | 0.016 | 0.013 | 0.011 |
| 20 | 0.14 | 0.11 | 0.12 | 0.10 | 0.020 | 0.017 | 0.014 |
| 22 | >20 | >20 | >20 | >20 | 0.76 | 0.92 | 0.70 |
| 24 |  |  |  |  | 0.088 | 0.065 | 0.074 |
| 26 |  |  |  |  | 6.6 | 8.2 | 6.4 |
| 28 |  |  |  |  | 2.9 | >20 | 2.2 |
| 30 |  |  |  |  | 1.3 |  | 0.88 |

</details>

### Drawn quantum circuits with turns, 6 gates for each qubit: the final state

![Progress. Drawn quantum circuits with turns, 6 gates for each qubit, 20 qubits: the final state](assets/images/benchmarks/progress-turns-shallow-state-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | 0.049 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 0.053 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 0.029 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.013 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.0084 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.012 | exact | 2026-12-30 |

</details>

![Growth. Drawn quantum circuits with turns, 6 gates for each qubit: the final state](assets/images/benchmarks/growth-turns-shallow-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 4 | 0.0011 | 0.00025 | 0.00030 | 0.00027 | 0.00034 | 0.00019 | 0.00027 |
| 6 | 0.0017 | 0.00050 | 0.00062 | 0.00051 | 0.00057 | 0.00033 | 0.00045 |
| 8 | 0.0034 | 0.0013 | 0.0015 | 0.0013 | 0.0015 | 0.00086 | 0.00092 |
| 10 | 0.0096 | 0.0034 | 0.0041 | 0.0035 | 0.0021 | 0.0017 | 0.0019 |
| 12 | 0.044 | 0.019 | 0.021 | 0.019 | 0.0066 | 0.0058 | 0.0060 |
| 14 | 0.016 | 0.0054 | 0.0061 | 0.0055 | 0.0037 | 0.0026 | 0.0027 |
| 16 | 0.31 | 0.24 | 0.26 | 0.24 | 0.034 | 0.035 | 0.037 |
| 18 | 0.19 | 0.11 | 0.15 | 0.12 | 0.019 | 0.016 | 0.019 |
| 20 | 0.049 | 0.029 | 0.053 | 0.029 | 0.013 | 0.0084 | 0.012 |
| 22 | >20 | >20 | >20 | >20 | 0.096 | 0.11 | 0.10 |
| 24 |  |  |  |  | 0.28 | 0.29 | 0.22 |
| 26 |  |  |  |  | 0.47 | 0.46 | 0.44 |
| 28 |  |  |  |  | 0.071 | 0.086 | 0.076 |
| 30 |  |  |  |  | 3.3 | 3.6 | 2.9 |

</details>

### Drawn quantum circuits with turns, 20 gates for each qubit: the final state

![Progress. Drawn quantum circuits with turns, 20 gates for each qubit, 7 qubits: the final state](assets/images/benchmarks/progress-turns-deep-state-7.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.2.0** | >20 | exact | 2026-12-24 |
| **open-blackfire 0.3.0** | 8.5 | exact | 2026-12-23 |
| **open-blackfire 0.4.0** | 8.9 | exact | 2026-12-23 |
| **open-blackfire 0.5.0** | 8.4 | exact | 2026-12-23 |
| **open-blackfire 0.6.0** | 0.32 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 0.31 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.30 | exact | 2026-12-30 |

</details>

![Growth. Drawn quantum circuits with turns, 20 gates for each qubit: the final state](assets/images/benchmarks/growth-turns-deep-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.2.0 | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- | --- |
| 3 | 0.0035 | 0.0014 | 0.0016 | 0.0014 | 0.00073 | 0.00059 | 0.00073 |
| 4 | 0.047 | 0.041 | 0.059 | 0.041 | 0.0069 | 0.0051 | 0.0073 |
| 5 | 0.24 | 0.21 | 0.23 | 0.21 | 0.021 | 0.021 | 0.022 |
| 6 | 1.6 | 1.3 | 1.8 | 1.3 | 0.090 | 0.086 | 0.094 |
| 7 | >20 | 8.5 | 8.9 | 8.4 | 0.32 | 0.31 | 0.30 |
| 8 |  | >20 | >20 | >20 | 1.5 | 1.5 | 1.6 |
| 9 |  |  |  |  | 5.5 | 5.9 | 5.8 |
| 10 |  |  |  |  | >20 | >20 | >20 |

</details>

### Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept: the final state

![Progress. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits: the final state](assets/images/benchmarks/progress-turns-deep-amplitudes-state-16.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.6.0** | 1.6 | exact | 2026-12-24 |
| **open-blackfire 0.8.0** | 1.6 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 1.7 | exact | 2026-12-30 |

</details>

![Growth. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept: the final state](assets/images/benchmarks/growth-turns-deep-amplitudes-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- |
| 3 | 0.00061 | 0.00056 | 0.00055 |
| 4 | 0.0010 | 0.00084 | 0.00081 |
| 5 | 0.0012 | 0.00097 | 0.00097 |
| 6 | 0.0014 | 0.0012 | 0.0018 |
| 7 | 0.0028 | 0.0026 | 0.0036 |
| 8 | 0.0049 | 0.0049 | 0.0039 |
| 10 | 0.015 | 0.016 | 0.013 |
| 12 | 0.056 | 0.062 | 0.055 |
| 14 | 0.22 | 0.23 | 0.21 |
| 16 | 1.6 | 1.6 | 1.7 |
| 18 | >20 | >20 | >20 |

</details>

### Google's random quantum circuits, the first 5 cycles: the final state

![Progress. Google's random quantum circuits, the first 5 cycles, 36 qubits: the final state](assets/images/benchmarks/progress-google-5-state-36.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.8.0** | 0.033 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.040 | exact | 2026-12-30 |
| SliQSim | 25.86 | exact | Table VI, sliqsim |
| DDSIM | 0.58 | floating point | Table VI, sliqsim |

</details>

![Growth. Google's random quantum circuits, the first 5 cycles: the final state](assets/images/benchmarks/growth-google-5-state.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.8.0 | open-blackfire 0.9.0 | SliQSim | DDSIM |
| ---: | --- | --- | --- | --- |
| 16 | 0.0024 | 0.0026 | 0.14 | <0.01 |
| 20 | 0.0084 | 0.010 | 1.09 | 0.01 |
| 25 | 0.012 | 0.014 | 4.38 | 0.01 |
| 30 | 0.024 | 0.028 | 4.19 | 0.01 |
| 36 | 0.033 | 0.040 | 25.86 | 0.58 |
| 42 | 0.098 | 0.11 | 938.06, 1 of 10 over 7200 | 0.16, 4 of 10 out of memory |
| 49 | 0.17 | 0.19 | 2095.56, 1 of 10 over 7200 | 4.50, 6 of 10 out of memory |
| 56 | 0.27 | 0.34 | 1478.19, 5 of 10 over 7200 | 93.24, 3 of 10 out of memory |
| 64 | 0.38 | 0.36 | 3339.24, 6 of 10 over 7200 | 10.66, 6 of 10 out of memory |
| 72 | 1.3 | 1.3 | >7200 | 613.29, 8 of 10 out of memory |
| 81 | 1.5 | 1.7 | >7200 | 2.22, 8 of 10 out of memory and 1 over 7200 |
| 90 | 2.8 | 3.1 | >7200 | failed, 7 of 10 out of memory and 3 over 7200 |

</details>

### Google's random quantum circuits, 10 cycles: the state, then the amplitude or probability of all zeros

![Progress. Google's random quantum circuits, 10 cycles, 20 qubits: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/progress-google-10-amplitude-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.8.0** | 0.53 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.62 | exact | 2026-12-30 |
| DDSIM | 67.6 | floating point | Table 2, feynmandd |
| SliQSim | 666.9 | exact | Table 2, feynmandd |
| FeynmanDD | 0.03 | exact | Table 2, feynmandd |

</details>

![Growth. Google's random quantum circuits, 10 cycles: the state, then the amplitude or probability of all zeros](assets/images/benchmarks/growth-google-10-amplitude.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.8.0 | open-blackfire 0.9.0 | DDSIM | SliQSim | FeynmanDD |
| ---: | --- | --- | --- | --- | --- |
| 16 | 0.055 | 0.060 | 0.64 | 5.8 | 0.01 |
| 20 | 0.53 | 0.62 | 67.6 | 666.9 | 0.03 |
| 25 | 0.84 | 0.99 | >3600 | >3600 | 0.04 |

</details>

### Google's random quantum circuits, 10 cycles: one sample of every qubit or photon

![Progress. Google's random quantum circuits, 10 cycles, 20 qubits: one sample of every qubit or photon](assets/images/benchmarks/progress-google-10-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **open-blackfire 0.8.0** | 2.4 | exact | 2026-12-26 |
| **open-blackfire 0.9.0** | 2.4 | exact | 2026-12-30 |
| DDSIM | 71.65 | floating point | Table 3, feynmandd |
| SliQSim | 785.91 | exact | Table 3, feynmandd |
| WCFLOBDD | >3600 | not checked | Table 3, feynmandd |
| FeynmanDD | 34.66 | exact | Table 3, feynmandd |

</details>

![Growth. Google's random quantum circuits, 10 cycles: one sample of every qubit or photon](assets/images/benchmarks/growth-google-10-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.8.0 | open-blackfire 0.9.0 | DDSIM | SliQSim | WCFLOBDD | FeynmanDD |
| ---: | --- | --- | --- | --- | --- | --- |
| 16 | 0.17 | 0.16 | 0.53 | 6.1 | 184.32 | 4.94 |
| 20 | 2.4 | 2.4 | 71.65 | 785.91 | >3600 | 34.66 |
| 25 | 4.0 | 3.8 | >3600 | >3600 | >3600 | 94.63 |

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
| **open-blackfire 0.8.0** | 0.90 | floating point | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.93 | floating point | 2026-12-30 |

</details>

![Growth. Photonic back end, one sample: one sample of every qubit or photon](assets/images/benchmarks/growth-photon-sample-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- |
| 4 | 0.0074 | 0.0080 | 0.0075 | 0.0078 | 0.0065 | 0.0079 |
| 8 | 0.040 | 0.043 | 0.040 | 0.044 | 0.035 | 0.035 |
| 12 | 0.12 | 0.14 | 0.12 | 0.17 | 0.11 | 0.12 |
| 16 | 0.31 | 0.36 | 0.31 | 0.34 | 0.28 | 0.28 |
| 20 | 0.97 | 1.1 | 0.94 | 1.0 | 0.90 | 0.93 |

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
| **open-blackfire 0.8.0** | 0.99 | floating point | 2026-12-26 |
| **open-blackfire 0.9.0** | 0.96 | floating point | 2026-12-30 |

</details>

![Growth. Photonic back end, exact distribution: the probability of every outcome](assets/images/benchmarks/growth-photon-exact-distribution.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | open-blackfire 0.3.0 | open-blackfire 0.4.0 | open-blackfire 0.5.0 | open-blackfire 0.6.0 | open-blackfire 0.8.0 | open-blackfire 0.9.0 |
| ---: | --- | --- | --- | --- | --- | --- |
| 2 | 0.0025 | 0.0022 | 0.0021 | 0.0022 | 0.0018 | 0.0021 |
| 3 | 0.011 | 0.0079 | 0.0075 | 0.0079 | 0.0071 | 0.0097 |
| 4 | 0.069 | 0.068 | 0.065 | 0.071 | 0.064 | 0.064 |
| 5 | 0.99 | 1.1 | 0.96 | 1.4 | 0.99 | 0.96 |

</details>

### Boson sampling, one photon in each mode: one sample of every qubit or photon

![Progress. Boson sampling, one photon in each mode, 20 photons: one sample of every qubit or photon](assets/images/benchmarks/progress-boson-sampling-sample-20.svg)

<details markdown="1"><summary>The numbers</summary>

| Simulator | Seconds | Numbers | From |
| --- | ---: | --- | --- |
| **cl-photonic 0.5.0** | 0.42 | floating point | 2026-12-23 |
| **cl-photonic 0.6.0** | 0.33 | floating point | 2026-12-26 |
| **cl-photonic 0.8.0** | 0.26 | floating point | 2026-12-30 |
| BosonSampling.jl | 0.22 | floating point | Figure 6b, boson-sampling-jl |
| Perceval | 0.13 | floating point | Figure 6b, boson-sampling-jl |

</details>

![Growth. Boson sampling, one photon in each mode: one sample of every qubit or photon](assets/images/benchmarks/growth-boson-sampling-sample.svg)

<details markdown="1"><summary>The numbers</summary>

| Photons | cl-photonic 0.5.0 | cl-photonic 0.6.0 | cl-photonic 0.8.0 | BosonSampling.jl | Perceval |
| ---: | --- | --- | --- | --- | --- |
| 5 | 0.000039 | 0.000037 | 0.000030 |  |  |
| 10 | 0.00047 | 0.00045 | 0.00036 | 0.00017 | 0.00028 |
| 15 | 0.012 | 0.0088 | 0.0074 | 0.004 | 0.0029 |
| 20 | 0.42 | 0.33 | 0.26 | 0.22 | 0.13 |
| 25 | 19 | 12 | 10 | 11 | 5.5 |

</details>

## What changed from version to version

### From 0.8.0 to 0.9.0

Both versions were timed in turn, and the newer one twice. The newer one's own times differed by up to a factor of 1.9, the gray band. A triangle at the left edge is more than 1,000 times as fast. Nothing got slower by more than that both times that it was timed.

![Change from 0.8.0 to 0.9.0: the new time over the old](assets/images/benchmarks/change-0.8.0-to-0.9.0.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | Quantum circuit | Task | Before | After | Change |
| ---: | --- | --- | ---: | ---: | --- |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.00029 | 0.00029 | none |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0019 | 0.0014 | none |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0028 | 0.0029 | none |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.015 | 0.015 | none |
| 10,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.031 | 0.046 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.00035 | 0.00051 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0025 | 0.0027 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0056 | 0.0056 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.038 | 0.037 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.066 | 0.068 | none |
| 100 | GHZ states, every CNOT from the first qubit | the final state | 0.00021 | 0.00020 | none |
| 500 | GHZ states, every CNOT from the first qubit | the final state | 0.0010 | 0.0010 | none |
| 1,000 | GHZ states, every CNOT from the first qubit | the final state | 0.0029 | 0.0020 | none |
| 5,000 | GHZ states, every CNOT from the first qubit | the final state | 0.015 | 0.010 | none |
| 10,000 | GHZ states, every CNOT from the first qubit | the final state | 0.024 | 0.021 | none |
| 80 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00021 | 0.00022 | none |
| 90 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00024 | 0.00025 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00026 | 0.00028 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0014 | 0.0015 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0030 | 0.0037 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.022 | 0.026 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.086 | 0.068 | none |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.00059 | 0.00044 | none |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0021 | 0.0021 | none |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0047 | 0.0044 | none |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.026 | 0.022 | none |
| 10,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.045 | 0.067 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.00047 | 0.00059 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0023 | 0.0027 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0046 | 0.0066 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.030 | 0.040 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.098 | 0.092 | none |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 0.00044 | 0.00046 | none |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.18 | 0.18 | none |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.20 | 0.19 | none |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.21 | 0.21 | none |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.30 | 0.29 | none |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.31 | 0.41 | none |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.32 | 0.32 | none |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.1 | 2.7 | none |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.4 | 3.2 | none |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0051 | 0.0068 | none |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0090 | 0.011 | none |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.014 | 0.017 | none |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.011 | 0.0088 | none |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.019 | 0.017 | none |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.024 | 0.020 | none |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.00027 | 0.00027 | none |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.0028 | 0.0028 | none |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 0.029 | 0.030 | none |
| 4 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.000066 | 0.000067 | none |
| 6 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00018 | 0.00017 | none |
| 8 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00033 | 0.00039 | none |
| 10 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00059 | 0.00063 | none |
| 12 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0074 | 0.0059 | none |
| 14 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0028 | 0.0046 | none |
| 16 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0077 | 0.011 | none |
| 18 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.015 | 0.011 | none |
| 20 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.014 | 0.014 | none |
| 22 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.83 | 0.70 | none |
| 24 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.062 | 0.074 | none |
| 26 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 6.5 | 6.4 | none |
| 28 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 2.9 | 2.2 | none |
| 30 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 1.2 | 0.88 | none |
| 4 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00022 | 0.00027 | none |
| 6 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00030 | 0.00045 | none |
| 8 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00069 | 0.00092 | none |
| 10 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0015 | 0.0019 | none |
| 12 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0051 | 0.0060 | none |
| 14 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0027 | 0.0027 | none |
| 16 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.028 | 0.037 | none |
| 18 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.022 | 0.019 | none |
| 20 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.011 | 0.012 | none |
| 22 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.12 | 0.10 | none |
| 24 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.39 | 0.22 | none |
| 26 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.56 | 0.44 | none |
| 28 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.11 | 0.076 | none |
| 30 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 3.4 | 2.9 | none |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.00072 | 0.00073 | none |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.0080 | 0.0073 | none |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.020 | 0.022 | none |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.068 | 0.094 | none |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.24 | 0.30 | none |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 1.2 | 1.6 | none |
| 9 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 5.4 | 5.8 | none |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00048 | 0.00055 | none |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0012 | 0.00081 | none |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0016 | 0.00097 | none |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0019 | 0.0018 | none |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0024 | 0.0036 | none |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0041 | 0.0039 | none |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.012 | 0.013 | none |
| 12 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.057 | 0.055 | none |
| 14 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.23 | 0.21 | none |
| 16 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 1.9 | 1.7 | none |
| 16 | Google's random quantum circuits, the first 5 cycles | the final state | 0.0023 | 0.0026 | none |
| 20 | Google's random quantum circuits, the first 5 cycles | the final state | 0.010 | 0.010 | none |
| 25 | Google's random quantum circuits, the first 5 cycles | the final state | 0.014 | 0.014 | none |
| 30 | Google's random quantum circuits, the first 5 cycles | the final state | 0.023 | 0.028 | none |
| 36 | Google's random quantum circuits, the first 5 cycles | the final state | 0.036 | 0.040 | none |
| 42 | Google's random quantum circuits, the first 5 cycles | the final state | 0.11 | 0.11 | none |
| 49 | Google's random quantum circuits, the first 5 cycles | the final state | 0.18 | 0.19 | none |
| 56 | Google's random quantum circuits, the first 5 cycles | the final state | 0.29 | 0.34 | none |
| 64 | Google's random quantum circuits, the first 5 cycles | the final state | 0.33 | 0.36 | none |
| 72 | Google's random quantum circuits, the first 5 cycles | the final state | 1.3 | 1.3 | none |
| 81 | Google's random quantum circuits, the first 5 cycles | the final state | 1.5 | 1.7 | none |
| 90 | Google's random quantum circuits, the first 5 cycles | the final state | 2.8 | 3.1 | none |
| 16 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.057 | 0.060 | none |
| 20 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.59 | 0.62 | none |
| 25 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.81 | 0.99 | none |
| 16 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 0.19 | 0.16 | none |
| 20 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 2.5 | 2.4 | none |
| 25 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 3.8 | 3.8 | none |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0060 | 0.0079 | none |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.036 | 0.035 | none |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.10 | 0.12 | none |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.28 | 0.28 | none |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 0.84 | 0.93 | none |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0026 | 0.0021 | none |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.0066 | 0.0097 | none |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.062 | 0.064 | none |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 0.95 | 0.96 | none |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000044 | 0.000030 | none |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00048 | 0.00036 | none |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.012 | 0.0074 | none |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.40 | 0.26 | none |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 12 | 10 | none |

</details>

### From 0.7.0 to 0.8.0

Both versions were timed in turn, and the newer one twice. The newer one's own times differed by up to a factor of 1.5, the gray band. A triangle at the left edge is more than 1,000 times as fast. Nothing got slower by more than that both times that it was timed.

![Change from 0.7.0 to 0.8.0: the new time over the old](assets/images/benchmarks/change-0.7.0-to-0.8.0.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | Quantum circuit | Task | Before | After | Change |
| ---: | --- | --- | ---: | ---: | --- |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.00041 | 0.00029 | none |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0017 | 0.0015 | none |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0029 | 0.0039 | none |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.018 | 0.019 | none |
| 10,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.036 | 0.040 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.00036 | 0.00034 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0020 | 0.0018 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0038 | 0.0055 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.035 | 0.029 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.068 | 0.079 | none |
| 100 | GHZ states, every CNOT from the first qubit | the final state | 0.00023 | 0.00022 | none |
| 500 | GHZ states, every CNOT from the first qubit | the final state | 0.0012 | 0.0012 | none |
| 1,000 | GHZ states, every CNOT from the first qubit | the final state | 0.0022 | 0.0022 | none |
| 5,000 | GHZ states, every CNOT from the first qubit | the final state | 0.013 | 0.011 | none |
| 10,000 | GHZ states, every CNOT from the first qubit | the final state | 0.023 | 0.022 | none |
| 80 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00023 | 0.00026 | none |
| 90 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00027 | 0.00028 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00037 | 0.00030 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0020 | 0.0018 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0042 | 0.0035 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.030 | 0.026 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.080 | 0.075 | none |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.00077 | 0.00042 | 1.8 times as fast |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0036 | 0.0021 | 1.7 times as fast |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0071 | 0.0043 | 1.7 times as fast |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.035 | 0.023 | 1.5 times as fast |
| 10,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.074 | 0.054 | none |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.00046 | 0.00055 | none |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0027 | 0.0027 | none |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0056 | 0.0067 | none |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.030 | 0.034 | none |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.080 | 0.085 | none |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 0.00041 | 0.00054 | none |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.19 | 0.20 | none |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.28 | 0.26 | none |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.27 | 0.31 | none |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.32 | 0.32 | none |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.41 | 0.38 | none |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.38 | 0.35 | none |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.6 | 2.8 | none |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.7 | 2.8 | none |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0059 | 0.0056 | none |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0097 | 0.0089 | none |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.013 | 0.011 | none |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.0078 | 0.0082 | none |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.013 | 0.017 | none |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.019 | 0.023 | none |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.00037 | 0.00037 | none |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.0033 | 0.0035 | none |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 0.035 | 0.041 | none |
| 4 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.000057 | 0.000058 | none |
| 6 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00017 | 0.00017 | none |
| 8 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00029 | 0.00039 | none |
| 10 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00040 | 0.00058 | none |
| 12 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0075 | 0.0073 | none |
| 14 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0026 | 0.0032 | none |
| 16 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0084 | 0.0096 | none |
| 18 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0095 | 0.013 | none |
| 20 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.016 | 0.017 | none |
| 22 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.81 | 0.92 | none |
| 24 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.053 | 0.065 | none |
| 26 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 6.1 | 8.2 | none |
| 4 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00017 | 0.00019 | none |
| 6 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00044 | 0.00033 | none |
| 8 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00084 | 0.00086 | none |
| 10 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0018 | 0.0017 | none |
| 12 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0058 | 0.0058 | none |
| 14 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0023 | 0.0026 | none |
| 16 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.033 | 0.035 | none |
| 18 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.019 | 0.016 | none |
| 20 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0089 | 0.0084 | none |
| 22 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.092 | 0.11 | none |
| 24 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.28 | 0.29 | none |
| 26 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.36 | 0.46 | none |
| 28 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.062 | 0.086 | none |
| 30 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 3.2 | 3.6 | none |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.00071 | 0.00059 | none |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.0057 | 0.0051 | none |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.017 | 0.021 | none |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.079 | 0.086 | none |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.24 | 0.31 | none |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 1.2 | 1.5 | none |
| 9 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 5.1 | 5.9 | none |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00061 | 0.00056 | none |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00098 | 0.00084 | none |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0010 | 0.00097 | none |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0011 | 0.0012 | none |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0037 | 0.0026 | none |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0041 | 0.0049 | none |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.013 | 0.016 | none |
| 12 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.052 | 0.062 | none |
| 14 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.21 | 0.23 | none |
| 16 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 1.8 | 1.6 | none |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0069 | 0.0065 | none |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.034 | 0.035 | none |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.11 | 0.11 | none |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.26 | 0.28 | none |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 0.77 | 0.90 | none |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0020 | 0.0018 | none |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.0070 | 0.0071 | none |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.061 | 0.064 | none |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 0.96 | 0.99 | none |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000036 | 0.000037 | none |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00038 | 0.00045 | none |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.0091 | 0.0088 | none |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.28 | 0.33 | none |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 12 | 12 | none |

</details>

### From 0.5.0 to 0.6.0

Both versions were timed in turn, and the newer one twice. The newer one's own times differed by up to a factor of 1.7, the gray band. A triangle at the left edge is more than 1,000 times as fast. Nothing got slower by more than that both times that it was timed.

![Change from 0.5.0 to 0.6.0: the new time over the old](assets/images/benchmarks/change-0.5.0-to-0.6.0.svg)

<details markdown="1"><summary>The numbers</summary>

| Qubits | Quantum circuit | Task | Before | After | Change |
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
| 4 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00015 | 0.000060 | 2.5 times as fast |
| 6 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00038 | 0.00015 | 2.5 times as fast |
| 8 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00091 | 0.00032 | 2.9 times as fast |
| 10 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0016 | 0.00075 | 2.1 times as fast |
| 12 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.032 | 0.0086 | 3.7 times as fast |
| 14 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.019 | 0.0047 | 4.2 times as fast |
| 16 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.11 | 0.014 | 8.3 times as fast |
| 18 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.12 | 0.016 | 7.6 times as fast |
| 20 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.16 | 0.020 | 8.1 times as fast |
| 4 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00028 | 0.00034 | none |
| 6 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00053 | 0.00057 | none |
| 8 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0013 | 0.0015 | none |
| 10 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0047 | 0.0021 | 2.3 times as fast |
| 12 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.031 | 0.0066 | 4.7 times as fast |
| 14 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0056 | 0.0037 | none |
| 16 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.26 | 0.034 | 7.8 times as fast |
| 18 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.12 | 0.019 | 6.7 times as fast |
| 20 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.032 | 0.013 | 2.5 times as fast |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.0014 | 0.00073 | 1.9 times as fast |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.046 | 0.0069 | 6.8 times as fast |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.22 | 0.021 | 10 times as fast |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 1.5 | 0.090 | 16 times as fast |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 8.5 | 0.32 | 27 times as fast |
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

## Where in a quantum circuit the time goes

The largest quantum circuit of each kind that was finished, in ten parts. A state that grows and numbers that get longer both show in its size. The size doesn't depend on the machine. A tenth that is too short for the clock is drawn at the shortest time that was seen.

### Along the quantum circuit. GHZ states, every CNOT from the first qubit, 10,000 qubits, quantum circuit 1

![Along the quantum circuit. GHZ states, every CNOT from the first qubit, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/inside-ghz.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0016 | 2 | 123,972 |
| 2 | 0.0017 | 2 | 147,972 |
| 3 | 0.0014 | 2 | 171,972 |
| 4 | 0.0017 | 2 | 195,972 |
| 5 | 0.0017 | 2 | 219,972 |
| 6 | 0.0012 | 2 | 243,972 |
| 7 | 0.0018 | 2 | 267,972 |
| 8 | 0.0015 | 2 | 291,972 |
| 9 | 0.0016 | 2 | 315,972 |
| 10 | 0.0016 | 2 | 339,972 |

</details>

### Along the quantum circuit. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, quantum circuit 1

![Along the quantum circuit. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/inside-bernstein-vazirani.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0026 | 1 | 100,004 |
| 2 | 0.0040 | 1 | 100,004 |
| 3 | 0.0028 | 1 | 100,004 |
| 4 | 0.0028 | 1 | 100,004 |
| 5 | 0.0016 | 1 | 100,004 |
| 6 | 0.0036 | 1 | 100,004 |
| 7 | 0.0026 | 1 | 100,004 |
| 8 | 0.0072 | 1 | 100,004 |
| 9 | 0.0062 | 1 | 100,004 |
| 10 | 0.0068 | 1 | 100,004 |

</details>

### Along the quantum circuit. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, quantum circuit 5

![Along the quantum circuit. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, quantum circuit 5](assets/images/benchmarks/inside-linear-network.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.00013 | 2 | 923 |
| 2 | 0.00033 | 4 | 2,931 |
| 3 | 0.00027 | 4 | 2,643 |
| 4 | 0.00047 | 4 | 3,027 |
| 5 | 0.00033 | 4 | 2,451 |
| 6 | 0.00047 | 4 | 3,315 |
| 7 | 0.00033 | 2 | 1,331 |
| 8 | 0.00040 | 2 | 1,331 |
| 9 | 0.0054 | 20 | 29,491 |
| 10 | 0.0087 | 22 | 44,861 |

</details>

### Along the quantum circuit. Fourier transform of a basis state, 64 qubits, quantum circuit 2

![Along the quantum circuit. Fourier transform of a basis state, 64 qubits, quantum circuit 2](assets/images/benchmarks/inside-fourier.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.023 | 1 | 1,358 |
| 2 | 0.025 | 1 | 5,353 |
| 3 | 0.025 | 1 | 8,281 |
| 4 | 0.030 | 1 | 11,884 |
| 5 | 0.035 | 1 | 15,651 |
| 6 | 0.037 | 1 | 20,014 |
| 7 | 0.042 | 1 | 24,223 |
| 8 | 0.037 | 1 | 27,116 |
| 9 | 0.037 | 1 | 29,305 |
| 10 | 0.034 | 1 | 28,885 |

</details>

### Along the quantum circuit. GHZ states, each CNOT from the qubit before, 10,000 qubits, quantum circuit 1

![Along the quantum circuit. GHZ states, each CNOT from the qubit before, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/inside-ghz-chain.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | 0.0037 | 2 | 123,972 |
| 2 | 0.0024 | 2 | 147,972 |
| 3 | 0.0028 | 2 | 171,972 |
| 4 | 0.0033 | 2 | 195,972 |
| 5 | 0.0030 | 2 | 219,972 |
| 6 | 0.0033 | 2 | 243,972 |
| 7 | 0.0026 | 2 | 267,972 |
| 8 | 0.0031 | 2 | 291,972 |
| 9 | 0.0035 | 2 | 315,972 |
| 10 | 0.0031 | 2 | 339,972 |

</details>

### Along the quantum circuit. Drawn Clifford quantum circuits, 6 gates for each qubit, 30 qubits, quantum circuit 1

![Along the quantum circuit. Drawn Clifford quantum circuits, 6 gates for each qubit, 30 qubits, quantum circuit 1](assets/images/benchmarks/inside-clifford.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 303 |
| 2 | under the clock's tick | 2 | 823 |
| 3 | under the clock's tick | 8 | 8,799 |
| 4 | 0.0040 | 16 | 12,895 |
| 5 | under the clock's tick | 16 | 12,895 |
| 6 | 0.0080 | 64 | 146,383 |
| 7 | 0.0040 | 64 | 146,383 |
| 8 | 0.024 | 64 | 238,543 |
| 9 | 0.056 | 128 | 726,563 |
| 10 | 1.6 | 512 | 9,156,362 |

</details>

### Along the quantum circuit. Drawn quantum circuits with turns, 6 gates for each qubit, 30 qubits, quantum circuit 3

![Along the quantum circuit. Drawn quantum circuits with turns, 6 gates for each qubit, 30 qubits, quantum circuit 3](assets/images/benchmarks/inside-turns-shallow.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 303 |
| 2 | under the clock's tick | 1 | 303 |
| 3 | under the clock's tick | 4 | 695 |
| 4 | under the clock's tick | 4 | 799 |
| 5 | under the clock's tick | 16 | 14,065 |
| 6 | 0.0040 | 32 | 38,988 |
| 7 | 0.012 | 64 | 143,192 |
| 8 | 0.024 | 128 | 542,149 |
| 9 | 0.42 | 512 | 6,160,500 |
| 10 | 3.2 | 1,024 | 23,482,851 |

</details>

### Along the quantum circuit. Drawn quantum circuits with turns, 20 gates for each qubit, 9 qubits, quantum circuit 2

![Along the quantum circuit. Drawn quantum circuits with turns, 20 gates for each qubit, 9 qubits, quantum circuit 2](assets/images/benchmarks/inside-turns-deep.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 93 |
| 2 | under the clock's tick | 2 | 245 |
| 3 | under the clock's tick | 8 | 2,468 |
| 4 | 0.0040 | 12 | 4,743 |
| 5 | 0.14 | 16 | 33,342 |
| 6 | 0.76 | 16 | 176,718 |
| 7 | 0.64 | 16 | 218,148 |
| 8 | 1.1 | 16 | 250,168 |
| 9 | 1.9 | 16 | 286,160 |
| 10 | 4.3 | 16 | 389,084 |

</details>

### Along the quantum circuit. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, quantum circuit 2

![Along the quantum circuit. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, quantum circuit 2](assets/images/benchmarks/inside-turns-deep-amplitudes.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Bytes |
| ---: | ---: | ---: |
| 1 | 0.012 | 131,094 |
| 2 | 0.0080 | 161,080 |
| 3 | 0.044 | 251,537 |
| 4 | 0.024 | 367,794 |
| 5 | 0.076 | 828,635 |
| 6 | 0.27 | 1,049,402 |
| 7 | 0.29 | 2,354,885 |
| 8 | 0.34 | 2,617,102 |
| 9 | 0.32 | 2,763,881 |
| 10 | 0.48 | 3,430,543 |

</details>

### Along the quantum circuit. Google's random quantum circuits, the first 5 cycles, 90 qubits, quantum circuit 10

![Along the quantum circuit. Google's random quantum circuits, the first 5 cycles, 90 qubits, quantum circuit 10](assets/images/benchmarks/inside-google-5.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 903 |
| 2 | under the clock's tick | 1 | 903 |
| 3 | under the clock's tick | 2 | 1,207 |
| 4 | 0.0080 | 2 | 3,679 |
| 5 | 0.020 | 32 | 458,407 |
| 6 | 0.024 | 32 | 535,399 |
| 7 | 0.40 | 32 | 559,975 |
| 8 | 0.63 | 64 | 2,719,180 |
| 9 | 0.54 | 64 | 2,782,700 |
| 10 | 1.6 | 64 | 2,789,868 |

</details>

### Along the quantum circuit. Google's random quantum circuits, 10 cycles, 25 qubits, quantum circuit 5

![Along the quantum circuit. Google's random quantum circuits, 10 cycles, 25 qubits, quantum circuit 5](assets/images/benchmarks/inside-google-10.svg)

<details markdown="1"><summary>The numbers</summary>

| Tenth | Seconds | Largest cut | Bytes |
| ---: | ---: | ---: | ---: |
| 1 | under the clock's tick | 1 | 253 |
| 2 | under the clock's tick | 2 | 653 |
| 3 | under the clock's tick | 8 | 8,133 |
| 4 | 0.0040 | 8 | 14,917 |
| 5 | 0.0040 | 8 | 25,413 |
| 6 | 0.044 | 32 | 151,109 |
| 7 | 0.076 | 32 | 158,936 |
| 8 | 0.14 | 64 | 612,604 |
| 9 | 0.38 | 64 | 574,125 |
| 10 | 2.4 | 64 | 640,254 |

</details>

## Where in the library the time goes

The share of the time that was spent in each function itself, by SBCL's profiler, for the same quantum circuits.

### The costliest functions. GHZ states, every CNOT from the first qubit, 10,000 qubits, quantum circuit 1

![The costliest functions. GHZ states, every CNOT from the first qubit, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/functions-ghz.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 11 |
| `foreign function pthread_sigmask` | 4.0 |
| `hyperlattices/matrices::%exact-matrix` | 3.3 |
| `hyperlattices/matrices::%row-vectors` | 2.6 |
| `hyperlattices/matrices:%matrix` | 2.2 |
| `sb-kernel:list-reverse-into-vector` | 2.2 |
| `hyperlattices/matrices:%product` | 2.0 |
| `sb-bignum::multiply-bignum-and-fixnum-bmi2` | 1.9 |
| `hyperlattices/matrices:%columns` | 1.9 |
| `(lambda (sb-pcl::.arg0.) :in "sys:src;pcl;braid.lisp")` | 1.8 |

</details>

### The costliest functions. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, quantum circuit 1

![The costliest functions. Bernstein-Vazirani, a hidden string of 1s, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/functions-bernstein-vazirani.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-bignum:bignum-truncate` | 10 |
| `sb-bignum::bignum-ashift-left-unaligned` | 5.8 |
| `sb-bignum:bignum-truncate-single-digit` | 5.2 |
| `hyperlattices/matrices::%plain-product` | 4.0 |
| `foreign function pthread_sigmask` | 3.5 |
| `sb-bignum::multiply-bignum-and-fixnum-bmi2` | 3.1 |
| `hyperlattices/matrices::%exact-matrix` | 2.7 |
| `sb-bignum::%normalize-bignum-buffer` | 2.3 |
| `sb-bignum:bignum-compare` | 2.2 |
| `(lambda (sb-pcl::.arg0.) :in "sys:src;pcl;braid.lisp")` | 2.0 |

</details>

### The costliest functions. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, quantum circuit 5

![The costliest functions. Linear networks of Z, CZ and CCZ gates, 7-local, 40 qubits, quantum circuit 5](assets/images/benchmarks/functions-linear-network.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 14 |
| `hyperlattices/matrices::%nclear-entry` | 8.2 |
| `hyperlattices/matrices::%whole-rows` | 7.3 |
| `sb-kernel:two-arg-gcd` | 5.0 |
| `hyperlattices/matrices:%content` | 3.9 |
| `sb-kernel::integer-/-integer` | 3.8 |
| `hyperlattices/matrices::%whole-matrix-p` | 3.2 |
| `hyperlattices/matrices::%eliminated` | 3.1 |
| `hyperlattices/matrices::%nreduce-row` | 2.0 |
| `hyperlattices/matrices:%matrix` | 2.0 |

</details>

### The costliest functions. Fourier transform of a basis state, 64 qubits, quantum circuit 2

![The costliest functions. Fourier transform of a basis state, 64 qubits, quantum circuit 2](assets/images/benchmarks/functions-fourier.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 6.3 |
| `sb-bignum::make-gcd-bignum-odd` | 4.9 |
| `sb-bignum::bignum-gcd-order-and-subtract` | 4.6 |
| `sb-bignum::bignum-binary-gcd` | 4.1 |
| `sb-bignum::%normalize-bignum-buffer` | 4.1 |
| `hyperlattices/matrices::%whole-rows` | 3.8 |
| `sb-bignum::bignum-buffer-ashift-right` | 3.4 |
| `sb-kernel::integer-/-integer` | 3.2 |
| `sb-bignum::reduced-ratio-mod` | 3.1 |
| `hyperlattices/matrices:%matrix` | 2.2 |

</details>

### The costliest functions. GHZ states, each CNOT from the qubit before, 10,000 qubits, quantum circuit 1

![The costliest functions. GHZ states, each CNOT from the qubit before, 10,000 qubits, quantum circuit 1](assets/images/benchmarks/functions-ghz-chain.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 6.7 |
| `hyperlattices/tensor-train::%core-image` | 4.9 |
| `hyperlattices/matrices::%whole-rows` | 3.2 |
| `foreign function pthread_sigmask` | 3.1 |
| `hyperlattices/matrices::%eliminated` | 2.8 |
| `hyperlattices/matrices::%row-vectors` | 2.8 |
| `hyperlattices/matrices::%exact-matrix` | 2.8 |
| `(lambda (sb-pcl::.arg0.) :in "sys:src;pcl;braid.lisp")` | 2.5 |
| `hyperlattices/matrices:%columns` | 2.2 |
| `hyperlattices/linear-map::%join-hubs` | 1.8 |

</details>

### The costliest functions. Drawn Clifford quantum circuits, 6 gates for each qubit, 30 qubits, quantum circuit 1

![The costliest functions. Drawn Clifford quantum circuits, 6 gates for each qubit, 30 qubits, quantum circuit 1](assets/images/benchmarks/functions-clifford.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices:%columns` | 28 |
| `hyperlattices/matrices::%nclear-entry` | 13 |
| `hyperlattices/matrices::%plain-product` | 9.0 |
| `hyperlattices/matrices::%eliminated` | 7.6 |
| `hyperlattices/matrices::%whole-rows` | 7.3 |
| `hyperlattices/matrices::%whole-matrix-p` | 4.2 |
| `hyperlattices/tensor-train::%side-by-side` | 3.4 |
| `hyperlattices/matrices::%row-vectors` | 3.1 |
| `hyperlattices/tensor-train::%wide` | 2.9 |
| `hyperlattices/matrices::%matrix-of-rows` | 2.3 |

</details>

### The costliest functions. Drawn quantum circuits with turns, 6 gates for each qubit, 30 qubits, quantum circuit 3

![The costliest functions. Drawn quantum circuits with turns, 6 gates for each qubit, 30 qubits, quantum circuit 3](assets/images/benchmarks/functions-turns-shallow.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices:%columns` | 18 |
| `hyperlattices/matrices::%nclear-entry` | 14 |
| `hyperlattices/matrices::%whole-rows` | 13 |
| `hyperlattices/matrices::%plain-product` | 12 |
| `hyperlattices/matrices::%eliminated` | 5.9 |
| `hyperlattices/matrices::%row-vectors` | 3.6 |
| `hyperlattices/matrices::%matrix-of-rows` | 2.9 |
| `sb-kernel:two-arg-*` | 2.4 |
| `hyperlattices/matrices::%whole-matrix-p` | 2.4 |
| `hyperlattices/matrices:%product` | 2.1 |

</details>

### The costliest functions. Drawn quantum circuits with turns, 20 gates for each qubit, 9 qubits, quantum circuit 2

![The costliest functions. Drawn quantum circuits with turns, 20 gates for each qubit, 9 qubits, quantum circuit 2](assets/images/benchmarks/functions-turns-deep.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-bignum::reduced-ratio-mod` | 27 |
| `sb-bignum::dmod` | 17 |
| `sb-bignum:bignum-truncate` | 15 |
| `sb-bignum::multiply-bignums-bmi2` | 9.6 |
| `sb-bignum::%normalize-bignum-buffer` | 3.4 |
| `sb-bignum:bignum-gcd` | 3.1 |
| `sb-bignum::make-gcd-bignum-odd` | 2.9 |
| `sb-bignum::bignum-buffer-ashift-right` | 2.8 |
| `sb-bignum::subtract-bignum-buffers` | 2.0 |
| `sb-kernel:two-arg-*` | 1.5 |

</details>

### The costliest functions. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, quantum circuit 2

![The costliest functions. Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept, 16 qubits, quantum circuit 2](assets/images/benchmarks/functions-turns-deep-amplitudes.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-kernel:two-arg-*` | 16 |
| `sb-bignum:bignum-truncate` | 10 |
| `sb-bignum::multiply-bignum-and-fixnum-bmi2` | 8.8 |
| `sb-bignum::%normalize-bignum-buffer` | 6.1 |
| `sb-bignum:add-bignums` | 5.2 |
| `sb-bignum::%normalize-bignum` | 4.6 |
| `(lambda (hyperlattices/flat-basis::start count step) :in hyperlattices/flat-basis::%two-by-two)` | 3.8 |
| `sb-kernel:two-arg-<` | 3.1 |
| `sb-kernel:two-arg-+` | 2.5 |
| `foreign function pthread_sigmask` | 2.3 |

</details>

### The costliest functions. Google's random quantum circuits, the first 5 cycles, 90 qubits, quantum circuit 10

![The costliest functions. Google's random quantum circuits, the first 5 cycles, 90 qubits, quantum circuit 10](assets/images/benchmarks/functions-google-5.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `hyperlattices/matrices::%plain-product` | 13 |
| `hyperlattices/matrices::%whole-rows` | 9.9 |
| `hyperlattices/matrices:%columns` | 9.6 |
| `hyperlattices/matrices::%nclear-entry` | 7.3 |
| `hyperlattices/matrices::%eliminated` | 6.6 |
| `hyperlattices/matrices::%whole-matrix-p` | 4.9 |
| `hyperlattices/matrices::%row-vectors` | 3.6 |
| `hyperlattices/tensor-train::%side-by-side` | 3.6 |
| `hyperlattices/matrices::%whole-number-p` | 3.4 |
| `hyperlattices/tensor-train::%wide` | 3.2 |

</details>

### The costliest functions. Google's random quantum circuits, 10 cycles, 25 qubits, quantum circuit 5

![The costliest functions. Google's random quantum circuits, 10 cycles, 25 qubits, quantum circuit 5](assets/images/benchmarks/functions-google-10.svg)

<details markdown="1"><summary>The numbers</summary>

| Function | Share of the time, % |
| --- | --- |
| `sb-kernel:two-arg-*` | 6.7 |
| `sb-kernel:two-arg-gcd` | 5.2 |
| `realpart` | 5.0 |
| `sb-bignum:bignum-truncate-single-digit` | 4.9 |
| `imagpart` | 4.9 |
| `hyperlattices/matrices::%nclear-entry` | 4.6 |
| `sb-kernel:two-arg-+` | 3.6 |
| `generic-*` | 3.6 |
| `hyperlattices/matrices::%plain-product` | 3.0 |
| `sb-bignum:bignum-truncate` | 2.9 |

</details>

## The runs

- 2026-12-24T16:50:28Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.2.0 (ada74be); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-23T19:48:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.3.0 (992ce71); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700).
- 2026-12-23T20:20:06Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.4.0 (d4630f3); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700); cl-isaac 2.0.2 (84867be).
- 2026-12-23T21:52:10Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.5.0 (3dcb024); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-24T16:57:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (56dca5f); hyperlattices 2.3.0 (a7b88ae); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-26T17:59:36Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.8.0 (798280c); hyperlattices 2.4.0 (3d76ea1); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
- 2026-12-30T17:17:03Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473216 kB, Linux 6.18.44-fc-v5796; open-blackfire 0.9.0 (8d04156); hyperlattices 2.4.0 (c5cd73b); cl-photonic 0.8.0 (43acae6); cl-isaac 2.1.2 (d7d4c33).

---

Back to [Documentation](index.md)
