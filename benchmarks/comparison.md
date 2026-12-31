# open-blackfire and published simulators

Written by `benchmarks/compare.lisp`, so change the data and not this page.
[README.md](./README.md) says how to read it. All times are in seconds.

## Published quantum circuits

### GHZ states, every CNOT from the first qubit: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00034 | 0.00029 | 0.01 | 0.0023 | 0.0019 |
| 500 | 0.0017 | 0.0014 | 0.07 | 0.01 | 0.04 |
| 1,000 | 0.0033 | 0.0029 | 0.9 | 0.04 | 0.3 |
| 5,000 | 0.017 | 0.015 | 17.2 | 1.4 | 19.9 |
| 10,000 | 0.034 | 0.046 | 74.9 | 6.2 | 142.1 |

- SliQSim, FeynmanDD, DDSIM: Table 5 of [feynmandd](#feynmandd).

### GHZ states, every CNOT from the first qubit: one sample of every qubit or photon

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point | WCFLOBDD, arithmetic not checked |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00052 | 0.00044 | 0.009 | 0.005 | 0.002 | 0.03 |
| 500 | 0.0022 | 0.0021 | 0.06 | 0.05 | 0.04 | 0.04 |
| 1,000 | 0.0045 | 0.0044 | 0.91 | 0.18 | 0.26 | 0.06 |
| 5,000 | 0.025 | 0.022 | 18.73 | 4.14 | 19.58 | 0.22 |
| 10,000 | 0.046 | 0.067 | 78.12 | 16.68 | 144.98 | 0.43 |

- SliQSim, FeynmanDD, DDSIM, WCFLOBDD: Table 5 of [feynmandd](#feynmandd).

### GHZ states, the order of the gates not known: the final state

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00025 | 0.00020 | 0.01 | 0.01 |
| 500 | 0.0015 | 0.0010 | 0.19 | 0.19 |
| 1,000 | 0.0024 | 0.0020 | 0.99 | 0.87 |
| 5,000 | 0.012 | 0.010 | 15.2 | 46.21 |
| 10,000 | 0.024 | 0.021 | 66.95 | out of memory |

- open-blackfire ran the quantum circuit with every CNOT from the first qubit.
- SliQSim, DDSIM: Table V of [sliqsim](#sliqsim).

### Bernstein-Vazirani, a hidden string of 1s: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00041 | 0.00051 | 0.05 | 0.005 | 0.002 |
| 500 | 0.0022 | 0.0027 | 3.7 | 0.06 | 0.04 |
| 1,000 | 0.0043 | 0.0056 | 104.6 | 0.2 | 0.3 |
| 5,000 | 0.029 | 0.037 | 506.0 | 5.8 | 19.5 |
| 10,000 | 0.071 | 0.068 | 394.3 | 24.2 | 138.7 |

- SliQSim, FeynmanDD, DDSIM: Table 4 of [feynmandd](#feynmandd).

### Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point | WCFLOBDD, arithmetic not checked |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00051 | 0.00059 | 0.05 | 0.007 | error | 0.04 |
| 500 | 0.0040 | 0.0027 | 3.96 | 0.12 | error | 0.12 |
| 1,000 | 0.0084 | 0.0066 | 118.02 | 0.47 | error | 0.23 |
| 5,000 | 0.051 | 0.040 | 520.05 | 10.27 | error | 1.21 |
| 10,000 | 0.13 | 0.092 | 367.66 | 42.74 | error | 2.37 |

- SliQSim, FeynmanDD, DDSIM, WCFLOBDD: Table 4 of [feynmandd](#feynmandd).

### Bernstein-Vazirani, a hidden string of 1s: the final state

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact |
| ---: | ---: | ---: | ---: |
| 80 | 0.00026 | 0.00022 | 0.06 |
| 90 | 0.00030 | 0.00025 | 0.07 |
| 100 | 0.00033 | 0.00028 | 0.07 |
| 500 | 0.0028 | 0.0015 | 4.48 |
| 1,000 | 0.0041 | 0.0037 | 116.8 |
| 5,000 | 0.025 | 0.026 | 186.93 |
| 10,000 | 0.062 | 0.068 | 595.74 |

- SliQSim: Table V of [sliqsim](#sliqsim).

### Linear networks of Z, CZ and CCZ gates, 7-local: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | DDSIM, floating point | FeynmanDD, exact |
| ---: | ---: | ---: | ---: | ---: |
| 20 | 0.0069 | 0.0068 | 0.3 | 0.003 |
| 30 | 0.011 | 0.011 | 1065.42, 4 of 10 over 3600 | 0.003 |
| 40 | 0.015 | 0.017 | >3600 | 0.005 |

- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out.
- DDSIM, FeynmanDD: Table 6 of [feynmandd](#feynmandd).

### Linear networks of Z, CZ and CCZ gates, 7-local: one sample of every qubit or photon

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | DDSIM, floating point | WCFLOBDD, arithmetic not checked | FeynmanDD, exact |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 20 | 0.011 | 0.0088 | 0.29 | 464.12 | 0.64 |
| 30 | 0.016 | 0.017 | 1428.32, 3 of 10 over 3600 | >3600 | 1.0 |
| 40 | 0.026 | 0.020 | >3600 | >3600 | 1.6 |

- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out.
- DDSIM, WCFLOBDD, FeynmanDD: Table 6 of [feynmandd](#feynmandd).

### Google's random quantum circuits, the first 5 cycles: the final state

| Qubits | **open-blackfire 0.9.0**, exact, SBCL, run 10 | SliQSim, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: |
| 16 | 0.0026 | 0.14 | <0.01 |
| 20 | 0.010 | 1.09 | 0.01 |
| 25 | 0.014 | 4.38 | 0.01 |
| 30 | 0.028 | 4.19 | 0.01 |
| 36 | 0.040 | 25.86 | 0.58 |
| 42 | 0.11 | 938.06, 1 of 10 over 7200 | 0.16, 4 of 10 out of memory |
| 49 | 0.19 | 2095.56, 1 of 10 over 7200 | 4.50, 6 of 10 out of memory |
| 56 | 0.34 | 1478.19, 5 of 10 over 7200 | 93.24, 3 of 10 out of memory |
| 64 | 0.36 | 3339.24, 6 of 10 over 7200 | 10.66, 6 of 10 out of memory |
| 72 | 1.3 | >7200 | 613.29, 8 of 10 out of memory |
| 81 | 1.7 | >7200 | 2.22, 8 of 10 out of memory and 1 over 7200 |
| 90 | 3.1 | >7200 | failed, 7 of 10 out of memory and 3 over 7200 |

- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out.
- SliQSim, DDSIM: Table VI of [sliqsim](#sliqsim).

### Google's random quantum circuits, 10 cycles: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.9.0**, exact, SBCL, run 10 | DDSIM, floating point | SliQSim, exact | FeynmanDD, exact |
| ---: | ---: | ---: | ---: | ---: |
| 16 | 0.060 | 0.64 | 5.8 | 0.01 |
| 20 | 0.62 | 67.6 | 666.9 | 0.03 |
| 25 | 0.99 | >3600 | >3600 | 0.04 |

- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out.
- DDSIM, SliQSim, FeynmanDD: Table 2 of [feynmandd](#feynmandd).

### Google's random quantum circuits, 10 cycles: one sample of every qubit or photon

| Qubits | **open-blackfire 0.9.0**, exact, SBCL, run 10 | DDSIM, floating point | SliQSim, exact | WCFLOBDD, arithmetic not checked | FeynmanDD, exact |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 16 | 0.16 | 0.53 | 6.1 | 184.32 | 4.94 |
| 20 | 2.4 | 71.65 | 785.91 | >3600 | 34.66 |
| 25 | 3.8 | >3600 | >3600 | >3600 | 94.63 |

- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out.
- DDSIM, SliQSim, WCFLOBDD, FeynmanDD: Table 3 of [feynmandd](#feynmandd).

### Fourier transform of a basis state: the final state

| Qubits | **open-blackfire 0.9.0**, turns to 1e-10, SBCL, run 10 | Zulehner and Wille, floating point | QuIDDPro, floating point | ProjectQ, floating point | QX, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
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

- open-blackfire takes the simplest exact turns within 1e-10 radians, and all else is exact. On 64 qubits no probability is off by more than 1e-7. Turns by a half and a quarter of pi are exact.
- The basis states are drawn, three for each size, and one for samples.
- Zulehner and Wille, QuIDDPro, ProjectQ, QX: Table I of [advanced](#advanced).

### Fourier transform of a basis state: 1,000,000 samples, without the quantum circuit

| Qubits | **open-blackfire 0.9.0**, turns to 1e-10, SBCL, run 10 | Hillmich et al., diagrams, floating point | Hillmich et al., vectors, floating point |
| ---: | ---: | ---: | ---: |
| 16 | 3.7 | 0.22 | 0.12 |
| 32 | 4300 | 0.43 | out of memory |
| 48 | 18000 | 0.63 | out of memory |

- open-blackfire takes the simplest exact turns within 1e-10 radians, and all else is exact. On 64 qubits no probability is off by more than 1e-7. Turns by a half and a quarter of pi are exact.
- The basis states are drawn, three for each size, and one for samples.
- open-blackfire 0.9.0's time is that of 1,000,000 samples in one call, on one thread, from a state that was made before the clock started.
- open-blackfire 0.9.0's time is that of 1,000 samples in one call, times 1,000, on one thread, from a state that was made before the clock started.
- Hillmich et al., diagrams, Hillmich et al., vectors: Table I of [weak-simulation](#weak-simulation).

### GHZ states, the order of the gates not known: 1,000 samples

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | Qiskit MPS, floating point | MIMIQ MPS, floating point | Quimb MPS, floating point | QMatchaTea MPS, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00051 | 0.00046 | 0.02 | 0.003 | 14.34 | 2.82 |

- open-blackfire ran the quantum circuit with every CNOT from the first qubit.
- open-blackfire 0.6.0's time is that of all 1,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- open-blackfire 0.9.0's time is that of all 1,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- Qiskit MPS, MIMIQ MPS, Quimb MPS, QMatchaTea MPS: Table 2 of [utility-scale](#utility-scale).

### GHZ states, the order of the gates not known: 30,000 noisy runs

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 6 | **open-blackfire 0.9.0**, exact, SBCL, run 10 | Qiskit, floating point | Atos QLM, floating point | DDSIM, stochastic, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 21 | 0.23 | 0.18 | 1075.74 | 22.05 | 0.58 |
| 22 | 0.25 | 0.19 | 2247.9 | 42.57 | 0.88 |
| 23 | 0.27 | 0.21 | >3600 | 155.22 | 0.68 |
| 27 | 0.38 | 0.29 |  | 1186.58 | 0.78 |
| 28 | 0.41 | 0.41 |  | 2251.19 | 0.89 |
| 29 | 0.42 | 0.32 |  | >3600 | 0.88 |
| 63 | 2.8 | 2.7 |  |  | 2.61 |
| 64 | 2.9 | 3.2 | >3600 | >3600 | 2.72 |

- open-blackfire ran the quantum circuit with every CNOT from the first qubit.
- open-blackfire 0.6.0's time is that of all 30,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- open-blackfire 0.9.0's time is that of all 30,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- Qiskit, Atos QLM, DDSIM, stochastic: Table Ia of [stochastic](#stochastic).

### Boson sampling, one photon in each mode: one sample of every qubit or photon

| Qubits | **cl-photonic 0.6.0**, floating point, SBCL, run 6 | **cl-photonic 0.8.0**, floating point, SBCL, run 10 | BosonSampling.jl, floating point | Perceval, floating point |
| ---: | ---: | ---: | ---: | ---: |
| 5 | 0.000041 | 0.000030 |  |  |
| 10 | 0.00054 | 0.00036 | 0.00017 | 0.00028 |
| 15 | 0.017 | 0.0074 | 0.004 | 0.0029 |
| 20 | 0.62 | 0.26 | 0.22 | 0.13 |
| 25 | 21 | 10 | 11 | 5.5 |

- BosonSampling.jl, Perceval: Figure 6b of [boson-sampling-jl](#boson-sampling-jl).

## Every quantum circuit, version by version

### SBCL, Intel(R) Xeon(R) Processor @ 2.10GHz

| Qubits | Quantum circuit | Task | 0.3.0, run 1 | 0.4.0, run 2 | 0.5.0, run 3 | 0.6.0, run 4 | 0.2.0, run 5 | 0.6.0, run 6 |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.016 | 0.016 | 0.017 | 0.00047 | 0.021 | 0.00034 |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.38 | 0.40 | 0.40 | 0.0022 | 0.41 | 0.0017 |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 1.5 | 1.6 | 1.6 | 0.0044 | 1.6 | 0.0033 |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 38 | 45 | 39 | 0.022 | 42 | 0.017 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.011 | 0.015 | 0.011 | 0.00053 | 0.026 | 0.00041 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.24 | 0.31 | 0.26 | 0.0029 | 0.71 | 0.0022 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.97 | 1.3 | 1.0 | 0.0059 | 1.7 | 0.0043 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 25 | 31 | 25 | 0.037 | 41 | 0.029 |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.0010 | 0.0013 | 0.0010 | 0.00033 | 0.024 | 0.00036 |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.043 | 0.054 | 0.043 | 0.0037 | 2.3 | 0.0033 |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 3.7 | 4.6 | 3.7 | 0.044 | >20 | 0.035 |
| 4 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00011 | 0.00014 | 0.00011 | 0.000072 | 0.00098 | 0.000060 |
| 6 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00035 | 0.00048 | 0.00036 | 0.00016 | 0.0020 | 0.00015 |
| 8 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00084 | 0.0011 | 0.00086 | 0.00034 | 0.0034 | 0.00032 |
| 10 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0015 | 0.0020 | 0.0016 | 0.00054 | 0.0049 | 0.00075 |
| 12 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.030 | 0.039 | 0.029 | 0.0079 | 0.050 | 0.0086 |
| 14 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.012 | 0.015 | 0.012 | 0.0043 | 0.021 | 0.0047 |
| 16 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.071 | 0.078 | 0.071 | 0.013 | 0.091 | 0.014 |
| 18 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.076 | 0.090 | 0.075 | 0.015 | 0.20 | 0.016 |
| 20 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.11 | 0.12 | 0.10 | 0.017 | 0.14 | 0.020 |
| 22 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | >20 | >20 | >20 | 0.88 | >20 | 0.76 |
| 4 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00025 | 0.00030 | 0.00027 | 0.00026 | 0.0011 | 0.00034 |
| 6 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00050 | 0.00062 | 0.00051 | 0.00054 | 0.0017 | 0.00057 |
| 8 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0013 | 0.0015 | 0.0013 | 0.0010 | 0.0034 | 0.0015 |
| 10 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0034 | 0.0041 | 0.0035 | 0.0024 | 0.0096 | 0.0021 |
| 12 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.019 | 0.021 | 0.019 | 0.0074 | 0.044 | 0.0066 |
| 14 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0054 | 0.0061 | 0.0055 | 0.0031 | 0.016 | 0.0037 |
| 16 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.24 | 0.26 | 0.24 | 0.044 | 0.31 | 0.034 |
| 18 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.11 | 0.15 | 0.12 | 0.017 | 0.19 | 0.019 |
| 20 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.029 | 0.053 | 0.029 | 0.0081 | 0.049 | 0.013 |
| 22 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | >20 | >20 | >20 | 0.11 | >20 | 0.096 |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.0014 | 0.0016 | 0.0014 | 0.00094 | 0.0035 | 0.00073 |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.041 | 0.059 | 0.041 | 0.0081 | 0.047 | 0.0069 |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.21 | 0.23 | 0.21 | 0.021 | 0.24 | 0.021 |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 1.3 | 1.8 | 1.3 | 0.11 | 1.6 | 0.090 |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 8.5 | 8.9 | 8.4 | 0.40 | >20 | 0.32 |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | >20 | >20 | >20 | 1.7 |  | 1.5 |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0074 | 0.0080 | 0.0075 | 0.0095 |  | 0.0078 |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.040 | 0.043 | 0.040 | 0.050 |  | 0.044 |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.12 | 0.14 | 0.12 | 0.14 |  | 0.17 |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.31 | 0.36 | 0.31 | 0.34 |  | 0.34 |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 0.97 | 1.1 | 0.94 | 1.0 |  | 1.0 |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0025 | 0.0022 | 0.0021 | 0.0028 |  | 0.0022 |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.011 | 0.0079 | 0.0075 | 0.010 |  | 0.0079 |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.069 | 0.068 | 0.065 | 0.090 |  | 0.071 |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 0.99 | 1.1 | 0.96 | 1.2 |  | 1.4 |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000041 | 0.000039 | 0.000038 | 0.000044 |  | 0.000041 |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00045 | 0.00047 | 0.00043 | 0.00051 |  | 0.00054 |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.011 | 0.012 | 0.010 | 0.0096 |  | 0.017 |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.39 | 0.42 | 0.37 | 0.48 |  | 0.62 |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 15 | 19 | 14 | 17 |  | 21 |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  | 0.021 | 0.019 | 0.00064 |  | 0.00052 |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  | 0.47 | 0.44 | 0.0032 |  | 0.0022 |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  | 1.8 | 1.8 | 0.0060 |  | 0.0045 |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  | 52 | 44 | 0.026 |  | 0.025 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  | 0.016 | 0.015 | 0.00066 |  | 0.00051 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  | 0.36 | 0.32 | 0.0029 |  | 0.0040 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  | 1.3 | 1.3 | 0.0059 |  | 0.0084 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  | 34 | 32 | 0.041 |  | 0.051 |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples |  | 23 | 22 | 0.00051 |  | 0.00051 |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 170 | 150 | 0.23 |  | 0.23 |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 170 | 160 | 0.26 |  | 0.25 |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 190 | 180 | 0.31 |  | 0.27 |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 250 | 240 | 0.46 |  | 0.38 |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 300 | 250 | 0.53 |  | 0.41 |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 310 | 270 | 0.40 |  | 0.42 |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 1500 | 1100 | 2.8 |  | 2.8 |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs |  | 1500 | 1200 | 3.2 |  | 2.9 |
| 10,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros |  |  |  | 0.048 |  | 0.034 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros |  |  |  | 0.093 |  | 0.071 |
| 100 | GHZ states, every CNOT from the first qubit | the final state |  |  |  | 0.00029 |  | 0.00025 |
| 500 | GHZ states, every CNOT from the first qubit | the final state |  |  |  | 0.0015 |  | 0.0015 |
| 1,000 | GHZ states, every CNOT from the first qubit | the final state |  |  |  | 0.0031 |  | 0.0024 |
| 5,000 | GHZ states, every CNOT from the first qubit | the final state |  |  |  | 0.015 |  | 0.012 |
| 10,000 | GHZ states, every CNOT from the first qubit | the final state |  |  |  | 0.032 |  | 0.024 |
| 80 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.00035 |  | 0.00026 |
| 90 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.00037 |  | 0.00030 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.00036 |  | 0.00033 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.0019 |  | 0.0028 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.0044 |  | 0.0041 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.035 |  | 0.025 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  |  |  | 0.086 |  | 0.062 |
| 10,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  |  |  | 0.052 |  | 0.046 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  |  |  | 0.090 |  | 0.13 |
| 24 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state |  |  |  | 0.071 |  | 0.088 |
| 26 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state |  |  |  | 7.0 |  | 6.6 |
| 28 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state |  |  |  | 3.3 |  | 2.9 |
| 30 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state |  |  |  | 1.3 |  | 1.3 |
| 24 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state |  |  |  | 0.36 |  | 0.28 |
| 26 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state |  |  |  | 0.51 |  | 0.47 |
| 28 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state |  |  |  | 0.090 |  | 0.071 |
| 30 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state |  |  |  | 4.1 |  | 3.3 |
| 9 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state |  |  |  | 6.2 |  | 5.5 |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state |  |  |  | >20 |  | >20 |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros |  |  |  |  |  | 0.0069 |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros |  |  |  |  |  | 0.011 |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros |  |  |  |  |  | 0.015 |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon |  |  |  |  |  | 0.011 |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon |  |  |  |  |  | 0.016 |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon |  |  |  |  |  | 0.026 |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.00061 |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.0010 |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.0012 |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.0014 |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.0028 |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.0049 |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.015 |
| 12 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.056 |
| 14 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 0.22 |
| 16 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | 1.6 |
| 18 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state |  |  |  |  |  | >20 |

### SBCL, Intel(R) Xeon(R) Processor @ 2.30GHz

| Qubits | Quantum circuit | Task | 0.8.0, run 7 | 0.8.0, run 8 | 0.9.0, run 9 | 0.9.0, run 10 |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.00027 | 0.00029 | 0.00027 | 0.00029 |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0013 | 0.0015 | 0.0014 | 0.0014 |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.0027 | 0.0039 | 0.0034 | 0.0029 |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.014 | 0.019 | 0.018 | 0.015 |
| 10,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.029 | 0.040 | 0.038 | 0.046 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.00038 | 0.00034 | 0.00037 | 0.00051 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0018 | 0.0018 | 0.0019 | 0.0027 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.0036 | 0.0055 | 0.0038 | 0.0056 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.030 | 0.029 | 0.025 | 0.037 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.068 | 0.079 | 0.066 | 0.068 |
| 100 | GHZ states, every CNOT from the first qubit | the final state | 0.00031 | 0.00022 | 0.00020 | 0.00020 |
| 500 | GHZ states, every CNOT from the first qubit | the final state | 0.0011 | 0.0012 | 0.0010 | 0.0010 |
| 1,000 | GHZ states, every CNOT from the first qubit | the final state | 0.0024 | 0.0022 | 0.0022 | 0.0020 |
| 5,000 | GHZ states, every CNOT from the first qubit | the final state | 0.014 | 0.011 | 0.010 | 0.010 |
| 10,000 | GHZ states, every CNOT from the first qubit | the final state | 0.024 | 0.022 | 0.021 | 0.021 |
| 80 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00025 | 0.00026 | 0.00021 | 0.00022 |
| 90 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00030 | 0.00028 | 0.00024 | 0.00025 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.00031 | 0.00030 | 0.00027 | 0.00028 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0018 | 0.0018 | 0.0015 | 0.0015 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.0047 | 0.0035 | 0.0030 | 0.0037 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.028 | 0.026 | 0.022 | 0.026 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the final state | 0.080 | 0.075 | 0.058 | 0.068 |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.00064 | 0.00042 | 0.00040 | 0.00044 |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0021 | 0.0021 | 0.0020 | 0.0021 |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.0046 | 0.0043 | 0.0040 | 0.0044 |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.028 | 0.023 | 0.022 | 0.022 |
| 10,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.055 | 0.054 | 0.041 | 0.067 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.00044 | 0.00055 | 0.00042 | 0.00059 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0021 | 0.0027 | 0.0022 | 0.0027 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.0044 | 0.0067 | 0.0052 | 0.0066 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.028 | 0.034 | 0.029 | 0.040 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.069 | 0.085 | 0.074 | 0.092 |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 0.00043 | 0.00054 | 0.00042 | 0.00046 |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.18 | 0.20 | 0.27 | 0.18 |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.21 | 0.26 | 0.30 | 0.19 |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.22 | 0.31 | 0.32 | 0.21 |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.31 | 0.32 | 0.42 | 0.29 |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.30 | 0.38 | 0.46 | 0.41 |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 0.31 | 0.35 | 0.48 | 0.32 |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.0 | 2.8 | 3.2 | 2.7 |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2.1 | 2.8 | 2.8 | 3.2 |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0050 | 0.0056 | 0.0055 | 0.0068 |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.0083 | 0.0089 | 0.0090 | 0.011 |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | the state, then the amplitude or probability of all zeros | 0.011 | 0.011 | 0.0098 | 0.017 |
| 20 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.0077 | 0.0082 | 0.0067 | 0.0088 |
| 30 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.012 | 0.017 | 0.012 | 0.017 |
| 40 | Linear networks of Z, CZ and CCZ gates, 7-local | one sample of every qubit or photon | 0.016 | 0.023 | 0.019 | 0.020 |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.00027 | 0.00037 | 0.00027 | 0.00027 |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.0027 | 0.0035 | 0.0029 | 0.0028 |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 0.028 | 0.041 | 0.041 | 0.030 |
| 4 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.000044 | 0.000058 | 0.000046 | 0.000067 |
| 6 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00011 | 0.00017 | 0.00011 | 0.00017 |
| 8 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00025 | 0.00039 | 0.00031 | 0.00039 |
| 10 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.00038 | 0.00058 | 0.00069 | 0.00063 |
| 12 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0055 | 0.0073 | 0.0079 | 0.0059 |
| 14 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0024 | 0.0032 | 0.0042 | 0.0046 |
| 16 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0077 | 0.0096 | 0.012 | 0.011 |
| 18 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.0084 | 0.013 | 0.014 | 0.011 |
| 20 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.011 | 0.017 | 0.011 | 0.014 |
| 22 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.64 | 0.92 | 0.79 | 0.70 |
| 24 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.050 | 0.065 | 0.068 | 0.074 |
| 26 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 4.6 | 8.2 | 6.2 | 6.4 |
| 28 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 2.1 | >20 | 2.8 | 2.2 |
| 30 | Drawn Clifford quantum circuits, 6 gates for each qubit | the final state | 0.89 |  | 1.3 | 0.88 |
| 4 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00016 | 0.00019 | 0.00022 | 0.00027 |
| 6 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00030 | 0.00033 | 0.00047 | 0.00045 |
| 8 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.00067 | 0.00086 | 0.0011 | 0.00092 |
| 10 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0014 | 0.0017 | 0.0015 | 0.0019 |
| 12 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0049 | 0.0058 | 0.0047 | 0.0060 |
| 14 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0026 | 0.0026 | 0.0018 | 0.0027 |
| 16 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.034 | 0.035 | 0.030 | 0.037 |
| 18 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.017 | 0.016 | 0.022 | 0.019 |
| 20 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.0066 | 0.0084 | 0.011 | 0.012 |
| 22 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.081 | 0.11 | 0.089 | 0.10 |
| 24 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.29 | 0.29 | 0.36 | 0.22 |
| 26 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.43 | 0.46 | 0.51 | 0.44 |
| 28 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 0.058 | 0.086 | 0.065 | 0.076 |
| 30 | Drawn quantum circuits with turns, 6 gates for each qubit | the final state | 3.4 | 3.6 | 3.0 | 2.9 |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.00084 | 0.00059 | 0.00094 | 0.00073 |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.0075 | 0.0051 | 0.0053 | 0.0073 |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.019 | 0.021 | 0.018 | 0.022 |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.068 | 0.086 | 0.071 | 0.094 |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 0.26 | 0.31 | 0.29 | 0.30 |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 1.2 | 1.5 | 1.6 | 1.6 |
| 9 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | 3.8 | 5.9 | 5.9 | 5.8 |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit | the final state | >20 | >20 | >20 | >20 |
| 3 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00050 | 0.00056 | 0.00052 | 0.00055 |
| 4 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00081 | 0.00084 | 0.00083 | 0.00081 |
| 5 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.00092 | 0.00097 | 0.0011 | 0.00097 |
| 6 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0011 | 0.0012 | 0.0012 | 0.0018 |
| 7 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0022 | 0.0026 | 0.0027 | 0.0036 |
| 8 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.0037 | 0.0049 | 0.0038 | 0.0039 |
| 10 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.011 | 0.016 | 0.011 | 0.013 |
| 12 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.044 | 0.062 | 0.047 | 0.055 |
| 14 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 0.18 | 0.23 | 0.19 | 0.21 |
| 16 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 1.2 | 1.6 | 1.8 | 1.7 |
| 18 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | 8.6 | >20 | >20 | >20 |
| 20 | Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept | the final state | >20 |  |  |  |
| 16 | Google's random quantum circuits, the first 5 cycles | the final state | 0.0024 | 0.0024 | 0.0026 | 0.0026 |
| 20 | Google's random quantum circuits, the first 5 cycles | the final state | 0.0077 | 0.0084 | 0.0078 | 0.010 |
| 25 | Google's random quantum circuits, the first 5 cycles | the final state | 0.011 | 0.012 | 0.012 | 0.014 |
| 30 | Google's random quantum circuits, the first 5 cycles | the final state | 0.024 | 0.024 | 0.026 | 0.028 |
| 36 | Google's random quantum circuits, the first 5 cycles | the final state | 0.041 | 0.033 | 0.039 | 0.040 |
| 42 | Google's random quantum circuits, the first 5 cycles | the final state | 0.088 | 0.098 | 0.096 | 0.11 |
| 49 | Google's random quantum circuits, the first 5 cycles | the final state | 0.14 | 0.17 | 0.15 | 0.19 |
| 56 | Google's random quantum circuits, the first 5 cycles | the final state | 0.24 | 0.27 | 0.27 | 0.34 |
| 64 | Google's random quantum circuits, the first 5 cycles | the final state | 0.30 | 0.38 | 0.33 | 0.36 |
| 72 | Google's random quantum circuits, the first 5 cycles | the final state | 1.1 | 1.3 | 1.1 | 1.3 |
| 81 | Google's random quantum circuits, the first 5 cycles | the final state | 1.2 | 1.5 | 1.3 | 1.7 |
| 90 | Google's random quantum circuits, the first 5 cycles | the final state | 2.7 | 2.8 | 3.1 | 3.1 |
| 16 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.054 | 0.055 | 0.053 | 0.060 |
| 20 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.52 | 0.53 | 0.52 | 0.62 |
| 25 | Google's random quantum circuits, 10 cycles | the state, then the amplitude or probability of all zeros | 0.77 | 0.84 | 0.69 | 0.99 |
| 16 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 0.20 | 0.17 | 0.15 | 0.16 |
| 20 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 2.4 | 2.4 | 2.2 | 2.4 |
| 25 | Google's random quantum circuits, 10 cycles | one sample of every qubit or photon | 4.2 | 4.0 | 3.7 | 3.8 |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0083 | 0.0065 | 0.0083 | 0.0079 |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.035 | 0.035 | 0.035 | 0.035 |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.11 | 0.11 | 0.10 | 0.12 |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.27 | 0.28 | 0.26 | 0.28 |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 0.86 | 0.90 | 0.78 | 0.93 |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0020 | 0.0018 | 0.0017 | 0.0021 |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.0069 | 0.0071 | 0.0061 | 0.0097 |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.059 | 0.064 | 0.067 | 0.064 |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 0.88 | 0.99 | 0.76 | 0.96 |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000031 | 0.000037 | 0.000031 | 0.000030 |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00036 | 0.00045 | 0.00033 | 0.00036 |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.0089 | 0.0088 | 0.0074 | 0.0074 |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.30 | 0.33 | 0.30 | 0.26 |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 10 | 12 | 15 | 10 |
| 18 | Fourier transform of a basis state | the final state |  |  | 0.022 | 0.023 |
| 20 | Fourier transform of a basis state | the final state |  |  | 0.029 | 0.030 |
| 21 | Fourier transform of a basis state | the final state |  |  | 0.031 | 0.054 |
| 22 | Fourier transform of a basis state | the final state |  |  | 0.035 | 0.061 |
| 23 | Fourier transform of a basis state | the final state |  |  | 0.038 | 0.063 |
| 24 | Fourier transform of a basis state | the final state |  |  | 0.044 | 0.057 |
| 26 | Fourier transform of a basis state | the final state |  |  | 0.048 | 0.069 |
| 29 | Fourier transform of a basis state | the final state |  |  | 0.062 | 0.083 |
| 30 | Fourier transform of a basis state | the final state |  |  | 0.067 | 0.085 |
| 31 | Fourier transform of a basis state | the final state |  |  | 0.070 | 0.11 |
| 64 | Fourier transform of a basis state | the final state |  |  | 0.28 | 0.40 |
| 16 | Fourier transform of a basis state | 1,000,000 samples, without the quantum circuit |  |  | 4.2 | 3.7 |
| 32 | Fourier transform of a basis state | 1,000,000 samples, without the quantum circuit |  |  | 5600 | 4300 |
| 48 | Fourier transform of a basis state | 1,000,000 samples, without the quantum circuit |  |  | 22000 | 18000 |
| 6 | Photonic back end, exact distribution | the probability of every outcome |  |  | 15 |  |

## The runs

1. 2026-12-23T19:48:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.3.0 (992ce71); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700).
2. 2026-12-23T20:20:06Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.4.0 (d4630f3); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.5.0 (2e98700); cl-isaac 2.0.2 (84867be).
3. 2026-12-23T21:52:10Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.5.0 (3dcb024); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
4. 2026-12-24T01:30:23Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (0505fe4); hyperlattices 2.3.0 (4e5db0b); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
5. 2026-12-24T16:50:28Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.2.0 (ada74be); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
6. 2026-12-24T16:57:30Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (56dca5f); hyperlattices 2.3.0 (a7b88ae); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
7. 2026-12-26T17:14:26Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.8.0 (a4c45ef); hyperlattices 2.4.0 (3d76ea1); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
8. 2026-12-26T17:59:36Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.8.0 (798280c); hyperlattices 2.4.0 (3d76ea1); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
9. 2026-12-30T16:53:11Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473216 kB, Linux 6.18.44-fc-v5796; open-blackfire 0.9.0 (8d04156); hyperlattices 2.4.0 (c5cd73b); cl-photonic 0.8.0 (43acae6); cl-isaac 2.1.2 (d7d4c33).
10. 2026-12-30T17:17:03Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.30GHz, 16473216 kB, Linux 6.18.44-fc-v5796; open-blackfire 0.9.0 (8d04156); hyperlattices 2.4.0 (c5cd73b); cl-photonic 0.8.0 (43acae6); cl-isaac 2.1.2 (d7d4c33).

## The sources

### feynmandd

Z. Wang, B. Cheng, L. Yuan and Z. Ji, *FeynmanDD: Quantum Circuit Analysis with Classical Decision Diagrams*, https://arxiv.org/abs/2509.08276.

- Read: arXiv v1 of 2025-09-10, on 2026-12-23.
- Published: CAV 2025, doi 10.1007/978-3-031-98685-7_2; not compared with the arXiv version.
- Machine: 2 x Intel Xeon Platinum 8358P, 2.60 GHz.
- Threads: 1.
- The authors ran every simulator themselves, on quantum circuits in their repository, which the arXiv page links: https://github.com/cqs-thu/feynman-decision-diagram, commit 9ec9ff3 of 2025-07-23, benchmark/exp/GHZ/ and benchmark/exp/BV/. Their script benchmark/test_zerotozero.py runs up to 5 quantum circuits at once, each on a thread of its own. Google's quantum circuits are those of 10 cycles in inst/rectangular/cz_v2/ of https://github.com/sboixo/GRCS, commit f4981a7 of 2019-01-28, ten for each size, and the times are means over the ten. For WCFLOBDD the authors put H S H for the quarter turn about x and H Z for the one about y.

### sliqsim

Y.-H. Tsai, J.-H. R. Jiang and C.-S. Jhang, *Bit-Slicing the Hilbert Space: Scaling Up Accurate Quantum Circuit Simulation to a New Level*, https://arxiv.org/abs/2007.09304.

- Read: arXiv v1 of 2020-07-18, on 2026-12-23.
- Published: DAC 2021, doi 10.1109/DAC18074.2021.9586191, under a shorter title; not compared with the arXiv version.
- Machine: Intel Xeon Silver 4210, 2.20 GHz.
- Threads: not stated for every figure.
- The paper does not say in which order the gates of the GHZ quantum circuit come, whether one or more threads ran, or whether an amplitude was computed. Google's quantum circuits are the first 5 cycles of those of 10 cycles in inst/rectangular/cz_v2/ of https://github.com/sboixo/GRCS, commit f4981a7 of 2019-01-28, ten for each size. The paper's mean numbers of gates are those of the ten files up to and with cycle 5. Its times are means over the quantum circuits that finished in 7200 s and 2 GB of memory.

### utility-scale

A. Leonteva and others, *Comparative Benchmarking of Utility-Scale Quantum Emulators*, https://arxiv.org/abs/2504.14027.

- Read: arXiv v1 of 2025-04-18, on 2026-12-23.
- Published: no published version found.
- Machine: AMD EPYC 4244P, 6 cores.
- Threads: 12.
- Each time is the least of 4 and includes reading the quantum circuit from a file, optimizing it, and 1,000 samples. The tensor trains are cut to a fidelity of 0.99 or more. The order of the gates is that of the paper's quantum circuit files, which were not read.

### stochastic

T. Grurl, R. Kueng, J. Fuss and R. Wille, *Stochastic Quantum Circuit Simulation Using Decision Diagrams*, https://arxiv.org/abs/2012.05620.

- Read: arXiv v1 of 2020-12-10, on 2026-12-23.
- Published: DATE 2021; not compared with the arXiv version.
- Machine: not stated.
- Threads: not stated for every figure.
- Each time is that of 30,000 noisy runs, with depolarizing at 0.1 %, amplitude damping at 0.2 % and phase flips at 0.1 % on the qubits of each gate. A depolarized qubit gets I, X, Y or Z, one time in four each, so 0.1 % there is a chance of 0.075 % for an error. The paper does not say in which order the gates of the GHZ quantum circuit or the three kinds of noise come, or whether the time includes measuring the qubits. Its simulator uses several cores, and neither their number nor the machine was found in it.

### boson-sampling-jl

B. Seron and A. Restivo, *BosonSampling.jl: A Julia package for quantum multi-photon interferometry*, https://arxiv.org/abs/2212.09537.

- Read: arXiv, on 2026-12-23.
- Published: Quantum 8, 1378 (2024); not compared with the arXiv version.
- Machine: Apple M1, 3.2 GHz.
- Threads: not stated for every figure.
- Read from the graph, by the positions of its marks, to about 10 %. The number of modes is not given; the axis says matrix size.

### advanced

A. Zulehner and R. Wille, *Advanced Simulation of Quantum Computations*, https://arxiv.org/abs/1707.00865.

- Read: arXiv v3 of 2018-06-06, on 2026-12-27.
- Published: IEEE Transactions on Computer-Aided Design of Integrated Circuits and Systems 38(5), 2019, doi 10.1109/TCAD.2018.2834427; not compared with the arXiv version.
- Machine: 4 cores, 3.8 GHz.
- Threads: not stated for every figure.
- Each time is that of the whole run, from the start of the program to its end, from a basis state that was drawn. The quantum circuit has a Hadamard for each qubit and a controlled phase for each pair, n(n+1)/2 gates in all, and the paper does not say in which order the qubits stand. The authors' decision diagrams and QuIDDPro use one core, and the others may use more. The decision diagrams have floating-point numbers of 200 binary digits. The table has times of LIQUi|> too, up to 23 qubits, which are longer than those of ProjectQ at every size.

### weak-simulation

S. Hillmich, I. L. Markov and R. Wille, *Just Like the Real Thing: Fast Weak Simulation of Quantum Computation*, https://arxiv.org/abs/2007.15285.

- Read: arXiv v1 of 2020-07-30, on 2026-12-27.
- Published: DAC 2020, doi 10.1109/DAC18072.2020.9218555; not compared with the arXiv version.
- Machine: Intel Core i7-7700K, 4.2 GHz.
- Threads: not stated for every figure.
- Each time is that of drawing a million samples from a state that had been worked out before, in CPU seconds. For vectors it includes the sums of the probabilities. The paper does not say from which state the Fourier transform started. From |0...0> its result would have the same amplitude everywhere, and samples of it would take less time here.

