# open-blackfire and published simulators

Written by `benchmarks/compare.lisp`, so change the data and not this page.
[README.md](./README.md) says how to read it. All times are in seconds.

## Published circuits

### GHZ states, every CNOT from the first qubit: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00047 | 0.042 | 0.01 | 0.0023 | 0.0019 |
| 500 | 0.0022 | 1.1 | 0.07 | 0.01 | 0.04 |
| 1,000 | 0.0044 | 4.1 | 0.9 | 0.04 | 0.3 |
| 5,000 | 0.022 | >90 | 17.2 | 1.4 | 19.9 |
| 10,000 | 0.048 |  | 74.9 | 6.2 | 142.1 |

- SliQSim, FeynmanDD, DDSIM: Table 5 of [feynmandd](#feynmandd).

### GHZ states, every CNOT from the first qubit: one sample of every qubit or photon

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point | WCFLOBDD, arithmetic not checked |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00064 | 0.051 | 0.009 | 0.005 | 0.002 | 0.03 |
| 500 | 0.0032 | 1.2 | 0.06 | 0.05 | 0.04 | 0.04 |
| 1,000 | 0.0060 | 4.7 | 0.91 | 0.18 | 0.26 | 0.06 |
| 5,000 | 0.026 | >120 | 18.73 | 4.14 | 19.58 | 0.22 |
| 10,000 | 0.052 |  | 78.12 | 16.68 | 144.98 | 0.43 |

- SliQSim, FeynmanDD, DDSIM, WCFLOBDD: Table 5 of [feynmandd](#feynmandd).

### GHZ states, the order of the gates not known: the final state

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | SliQSim, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: |
| 100 | 0.00029 | 0.01 | 0.01 |
| 500 | 0.0015 | 0.19 | 0.19 |
| 1,000 | 0.0031 | 0.99 | 0.87 |
| 5,000 | 0.015 | 15.2 | 46.21 |
| 10,000 | 0.032 | 66.95 | out of memory |

- open-blackfire ran the circuit with every CNOT from the first qubit.
- SliQSim, DDSIM: Table V of [sliqsim](#sliqsim).

### Bernstein-Vazirani, a hidden string of 1s: the state, then the amplitude or probability of all zeros

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00053 | 0.042 | 0.05 | 0.005 | 0.002 |
| 500 | 0.0029 | 0.97 | 3.7 | 0.06 | 0.04 |
| 1,000 | 0.0059 | 3.2 | 104.6 | 0.2 | 0.3 |
| 5,000 | 0.037 | 81 | 506.0 | 5.8 | 19.5 |
| 10,000 | 0.093 |  | 394.3 | 24.2 | 138.7 |

- SliQSim, FeynmanDD, DDSIM: Table 4 of [feynmandd](#feynmandd).

### Bernstein-Vazirani, a hidden string of 1s: one sample of every qubit or photon

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | SliQSim, exact | FeynmanDD, exact | DDSIM, floating point | WCFLOBDD, arithmetic not checked |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00066 | 0.044 | 0.05 | 0.007 | error | 0.04 |
| 500 | 0.0029 | 0.93 | 3.96 | 0.12 | error | 0.12 |
| 1,000 | 0.0059 | 3.5 | 118.02 | 0.47 | error | 0.23 |
| 5,000 | 0.041 | 97 | 520.05 | 10.27 | error | 1.21 |
| 10,000 | 0.090 |  | 367.66 | 42.74 | error | 2.37 |

- SliQSim, FeynmanDD, DDSIM, WCFLOBDD: Table 4 of [feynmandd](#feynmandd).

### Bernstein-Vazirani, a hidden string of 1s: the final state

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | SliQSim, exact |
| ---: | ---: | ---: |
| 80 | 0.00035 | 0.06 |
| 90 | 0.00037 | 0.07 |
| 100 | 0.00036 | 0.07 |
| 500 | 0.0019 | 4.48 |
| 1,000 | 0.0044 | 116.8 |
| 5,000 | 0.035 | 186.93 |
| 10,000 | 0.086 | 595.74 |

- SliQSim: Table V of [sliqsim](#sliqsim).

### GHZ states, the order of the gates not known: 1,000 samples

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | Qiskit MPS, floating point | MIMIQ MPS, floating point | Quimb MPS, floating point | QMatchaTea MPS, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 0.00051 | 81 | 0.02 | 0.003 | 14.34 | 2.82 |

- open-blackfire ran the circuit with every CNOT from the first qubit.
- open-blackfire 0.6.0's time is that of all 1,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- open-blackfire 0.5.0's time is that of 100 runs, times 10. Each run starts from a new register, measures every qubit and uses one thread.
- Qiskit MPS, MIMIQ MPS, Quimb MPS, QMatchaTea MPS: Table 2 of [utility-scale](#utility-scale).

### GHZ states, the order of the gates not known: 30,000 noisy runs

| Qubits | **open-blackfire 0.6.0**, exact, SBCL, run 3 | **open-blackfire 0.5.0**, exact, LispWorks, run 2 | Qiskit, floating point | Atos QLM, floating point | DDSIM, stochastic, floating point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 21 | 0.23 | 430 | 1075.74 | 22.05 | 0.58 |
| 22 | 0.26 | 430 | 2247.9 | 42.57 | 0.88 |
| 23 | 0.31 | 480 | >3600 | 155.22 | 0.68 |
| 27 | 0.46 | 850 |  | 1186.58 | 0.78 |
| 28 | 0.53 | 760 |  | 2251.19 | 0.89 |
| 29 | 0.40 | 1000 |  | >3600 | 0.88 |
| 63 | 2.8 | 3900 |  |  | 2.61 |
| 64 | 3.2 | 2600 | >3600 | >3600 | 2.72 |

- open-blackfire ran the circuit with every CNOT from the first qubit.
- open-blackfire 0.6.0's time is that of all 30,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end.
- open-blackfire 0.5.0's time is that of 100 runs, times 300. Each run starts from a new register, measures every qubit and uses one thread.
- Qiskit, Atos QLM, DDSIM, stochastic: Table Ia of [stochastic](#stochastic).

### Boson sampling, one photon in each mode: one sample of every qubit or photon

| Qubits | **cl-photonic 0.6.0**, floating point, SBCL, run 3 | **cl-photonic 0.6.0**, floating point, LispWorks, run 2 | BosonSampling.jl, floating point | Perceval, floating point |
| ---: | ---: | ---: | ---: | ---: |
| 5 | 0.000044 | 0.00012 |  |  |
| 10 | 0.00051 | 0.0030 | 0.00017 | 0.00028 |
| 15 | 0.0096 | 0.13 | 0.004 | 0.0029 |
| 20 | 0.48 | 6.3 | 0.22 | 0.13 |
| 25 | 17 |  | 11 | 5.5 |

- BosonSampling.jl, Perceval: Figure 6b of [boson-sampling-jl](#boson-sampling-jl).

## Every circuit, version by version

### SBCL, Intel(R) Xeon(R) Processor @ 2.10GHz

| Qubits | Circuit | Task | 0.5.0, run 1 | 0.6.0, run 3 |
| ---: | --- | --- | ---: | ---: |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.017 | 0.00047 |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.40 | 0.0022 |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 1.6 | 0.0044 |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 39 | 0.022 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.011 | 0.00053 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.26 | 0.0029 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 1.0 | 0.0059 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 25 | 0.037 |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.019 | 0.00064 |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.44 | 0.0032 |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 1.8 | 0.0060 |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 44 | 0.026 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.015 | 0.00066 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.32 | 0.0029 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 1.3 | 0.0059 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 32 | 0.041 |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 22 | 0.00051 |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 150 | 0.23 |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 160 | 0.26 |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 180 | 0.31 |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 240 | 0.46 |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 250 | 0.53 |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 270 | 0.40 |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 1100 | 2.8 |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 1200 | 3.2 |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.0010 | 0.00033 |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.043 | 0.0037 |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 3.7 | 0.044 |
| 4 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00011 | 0.000072 |
| 6 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00036 | 0.00016 |
| 8 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00086 | 0.00034 |
| 10 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.0016 | 0.00054 |
| 12 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.029 | 0.0079 |
| 14 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.012 | 0.0043 |
| 16 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.071 | 0.013 |
| 18 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.075 | 0.015 |
| 20 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.10 | 0.017 |
| 22 | Drawn Clifford circuits, 6 gates for each qubit | the final state | >20 | 0.88 |
| 4 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.00027 | 0.00026 |
| 6 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.00051 | 0.00054 |
| 8 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0013 | 0.0010 |
| 10 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0035 | 0.0024 |
| 12 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.019 | 0.0074 |
| 14 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0055 | 0.0031 |
| 16 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.24 | 0.044 |
| 18 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.12 | 0.017 |
| 20 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.029 | 0.0081 |
| 22 | Drawn circuits with turns, 6 gates for each qubit | the final state | >20 | 0.11 |
| 3 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.0014 | 0.00094 |
| 4 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.041 | 0.0081 |
| 5 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.21 | 0.021 |
| 6 | Drawn circuits with turns, 20 gates for each qubit | the final state | 1.3 | 0.11 |
| 7 | Drawn circuits with turns, 20 gates for each qubit | the final state | 8.4 | 0.40 |
| 8 | Drawn circuits with turns, 20 gates for each qubit | the final state | >20 | 1.7 |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.0075 | 0.0095 |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.040 | 0.050 |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.12 | 0.14 |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.31 | 0.34 |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 0.94 | 1.0 |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0021 | 0.0028 |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.0075 | 0.010 |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.065 | 0.090 |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 0.96 | 1.2 |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.000038 | 0.000044 |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00043 | 0.00051 |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.010 | 0.0096 |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.37 | 0.48 |
| 25 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 14 | 17 |
| 10,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros |  | 0.048 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros |  | 0.093 |
| 100 | GHZ states, every CNOT from the first qubit | the final state |  | 0.00029 |
| 500 | GHZ states, every CNOT from the first qubit | the final state |  | 0.0015 |
| 1,000 | GHZ states, every CNOT from the first qubit | the final state |  | 0.0031 |
| 5,000 | GHZ states, every CNOT from the first qubit | the final state |  | 0.015 |
| 10,000 | GHZ states, every CNOT from the first qubit | the final state |  | 0.032 |
| 80 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.00035 |
| 90 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.00037 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.00036 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.0019 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.0044 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.035 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | the final state |  | 0.086 |
| 10,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon |  | 0.052 |
| 10,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon |  | 0.090 |
| 24 | Drawn Clifford circuits, 6 gates for each qubit | the final state |  | 0.071 |
| 26 | Drawn Clifford circuits, 6 gates for each qubit | the final state |  | 7.0 |
| 28 | Drawn Clifford circuits, 6 gates for each qubit | the final state |  | 3.3 |
| 30 | Drawn Clifford circuits, 6 gates for each qubit | the final state |  | 1.3 |
| 24 | Drawn circuits with turns, 6 gates for each qubit | the final state |  | 0.36 |
| 26 | Drawn circuits with turns, 6 gates for each qubit | the final state |  | 0.51 |
| 28 | Drawn circuits with turns, 6 gates for each qubit | the final state |  | 0.090 |
| 30 | Drawn circuits with turns, 6 gates for each qubit | the final state |  | 4.1 |
| 9 | Drawn circuits with turns, 20 gates for each qubit | the final state |  | 6.2 |
| 10 | Drawn circuits with turns, 20 gates for each qubit | the final state |  | >20 |

### LispWorks, Intel(R) Core(TM) i9-8950HK CPU @ 2.90GHz

| Qubits | Circuit | Task | 0.5.0, run 2 |
| ---: | --- | --- | ---: |
| 100 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 0.042 |
| 500 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 1.1 |
| 1,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | 4.1 |
| 5,000 | GHZ states, every CNOT from the first qubit | the state, then the amplitude or probability of all zeros | >90 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.042 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 0.97 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 3.2 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | the state, then the amplitude or probability of all zeros | 81 |
| 100 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 0.051 |
| 500 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 1.2 |
| 1,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | 4.7 |
| 5,000 | GHZ states, every CNOT from the first qubit | one sample of every qubit or photon | >120 |
| 100 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.044 |
| 500 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 0.93 |
| 1,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 3.5 |
| 5,000 | Bernstein-Vazirani, a hidden string of 1s | one sample of every qubit or photon | 97 |
| 100 | GHZ states, every CNOT from the first qubit | 1,000 samples | 81 |
| 21 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 430 |
| 22 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 430 |
| 23 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 480 |
| 27 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 850 |
| 28 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 760 |
| 29 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 1000 |
| 63 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 3900 |
| 64 | GHZ states, every CNOT from the first qubit | 30,000 noisy runs | 2600 |
| 100 | GHZ states, each CNOT from the qubit before | the final state | 0.0028 |
| 1,000 | GHZ states, each CNOT from the qubit before | the final state | 0.066 |
| 10,000 | GHZ states, each CNOT from the qubit before | the final state | 5.5 |
| 4 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00036 |
| 6 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.00093 |
| 8 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.0022 |
| 10 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.0036 |
| 12 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.053 |
| 14 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.025 |
| 16 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.13 |
| 18 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.13 |
| 20 | Drawn Clifford circuits, 6 gates for each qubit | the final state | 0.18 |
| 22 | Drawn Clifford circuits, 6 gates for each qubit | the final state | >20 |
| 4 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.00083 |
| 6 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0015 |
| 8 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0032 |
| 10 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.0079 |
| 12 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.039 |
| 14 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.013 |
| 16 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.42 |
| 18 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.21 |
| 20 | Drawn circuits with turns, 6 gates for each qubit | the final state | 0.064 |
| 22 | Drawn circuits with turns, 6 gates for each qubit | the final state | >20 |
| 3 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.0034 |
| 4 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.055 |
| 5 | Drawn circuits with turns, 20 gates for each qubit | the final state | 0.27 |
| 6 | Drawn circuits with turns, 20 gates for each qubit | the final state | 1.7 |
| 7 | Drawn circuits with turns, 20 gates for each qubit | the final state | >20 |
| 4 | Photonic back end, one sample | one sample of every qubit or photon | 0.013 |
| 8 | Photonic back end, one sample | one sample of every qubit or photon | 0.076 |
| 12 | Photonic back end, one sample | one sample of every qubit or photon | 0.26 |
| 16 | Photonic back end, one sample | one sample of every qubit or photon | 0.77 |
| 20 | Photonic back end, one sample | one sample of every qubit or photon | 6.9 |
| 2 | Photonic back end, exact distribution | the probability of every outcome | 0.0039 |
| 3 | Photonic back end, exact distribution | the probability of every outcome | 0.015 |
| 4 | Photonic back end, exact distribution | the probability of every outcome | 0.14 |
| 5 | Photonic back end, exact distribution | the probability of every outcome | 2.7 |
| 5 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.00012 |
| 10 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.0030 |
| 15 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 0.13 |
| 20 | Boson sampling, one photon in each mode | one sample of every qubit or photon | 6.3 |

## The runs

1. 2026-12-23T21:52:10Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473148 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.5.0 (3dcb024); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
2. 2026-12-23T22:48:43Z: LispWorks 8.1.2, Intel(R) Core(TM) i9-8950HK CPU @ 2.90GHz, 17021513728, Microsoft Windows 11 Pro; open-blackfire 0.5.0 (37bc037); hyperlattices 2.2.0 (f8fbd84); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).
3. 2026-12-24T01:30:23Z: SBCL 2.6.11, Intel(R) Xeon(R) Processor @ 2.10GHz, 16473144 kB, Linux 6.18.44-fc-v5705; open-blackfire 0.6.0 (0505fe4); hyperlattices 2.3.0 (4e5db0b); cl-photonic 0.6.0 (5fad7f6); cl-isaac 2.0.2 (84867be).

## The sources

### feynmandd

Z. Wang, B. Cheng, L. Yuan and Z. Ji, *FeynmanDD: Quantum Circuit Analysis with Classical Decision Diagrams*, https://arxiv.org/abs/2509.08276.

- Read: arXiv v1 of 2025-09-10, on 2026-12-23.
- Published: CAV 2025, doi 10.1007/978-3-031-98685-7_2; not compared with the arXiv version.
- Machine: 2 x Intel Xeon Platinum 8358P, 2.60 GHz.
- Threads: 1.
- The authors ran every simulator themselves, on circuits in their repository, which the arXiv page links: https://github.com/cqs-thu/feynman-decision-diagram, commit 9ec9ff3 of 2025-07-23, benchmark/exp/GHZ/ and benchmark/exp/BV/. Their script benchmark/test_zerotozero.py runs up to 5 circuits at once, each on a thread of its own.

### sliqsim

Y.-H. Tsai, J.-H. R. Jiang and C.-S. Jhang, *Bit-Slicing the Hilbert Space: Scaling Up Accurate Quantum Circuit Simulation to a New Level*, https://arxiv.org/abs/2007.09304.

- Read: arXiv v1 of 2020-07-18, on 2026-12-23.
- Published: DAC 2021, doi 10.1109/DAC18074.2021.9586191, under a shorter title; not compared with the arXiv version.
- Machine: Intel Xeon Silver 4210, 2.20 GHz.
- Threads: not stated for every figure.
- The paper does not say in which order the gates of the GHZ circuit come, whether one or more threads ran, or whether an amplitude was computed.

### utility-scale

A. Leonteva and others, *Comparative Benchmarking of Utility-Scale Quantum Emulators*, https://arxiv.org/abs/2504.14027.

- Read: arXiv v1 of 2025-04-18, on 2026-12-23.
- Published: no published version found.
- Machine: AMD EPYC 4244P, 6 cores.
- Threads: 12.
- Each time is the least of 4 and includes reading the circuit from a file, optimizing it, and 1,000 samples. The tensor trains are cut to a fidelity of 0.99 or more. The order of the gates is that of the paper's circuit files, which were not read.

### stochastic

T. Grurl, R. Kueng, J. Fuss and R. Wille, *Stochastic Quantum Circuit Simulation Using Decision Diagrams*, https://arxiv.org/abs/2012.05620.

- Read: arXiv v1 of 2020-12-10, on 2026-12-23.
- Published: DATE 2021; not compared with the arXiv version.
- Machine: not stated.
- Threads: not stated for every figure.
- Each time is that of 30,000 noisy runs, with depolarizing at 0.1 %, amplitude damping at 0.2 % and phase flips at 0.1 % on the qubits of each gate. A depolarized qubit gets I, X, Y or Z, one time in four each, so 0.1 % there is a chance of 0.075 % for an error. The paper does not say in which order the gates of the GHZ circuit or the three kinds of noise come, or whether the time includes measuring the qubits. Its simulator uses several cores, and neither their number nor the machine was found in it.

### boson-sampling-jl

B. Seron and A. Restivo, *BosonSampling.jl: A Julia package for quantum multi-photon interferometry*, https://arxiv.org/abs/2212.09537.

- Read: arXiv, on 2026-12-23.
- Published: Quantum 8, 1378 (2024); not compared with the arXiv version.
- Machine: Apple M1, 3.2 GHz.
- Threads: not stated for every figure.
- Read from the graph, by the positions of its marks, to about 10 %. The number of modes is not given; the axis says matrix size.

