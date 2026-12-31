;;;; benchmarks/published.sexp

;;;; Results that others have published, copied by hand. READ-RECORDS reads this file.
;;;;
;;;; A record with :SOURCE says where figures come from. A record with :SIMULATOR holds the
;;;; seconds of one simulator on one quantum circuit, as (qubits seconds) pairs in :TIMES, or with
;;;; the text of the table in place of a number. :FROM names its source and :PLACE the table
;;;; or figure. :QUANTUM-CIRCUIT and :TASK are those of the workloads in workloads.lisp.

(:source :feynmandd
 :title "FeynmanDD: Quantum Circuit Analysis with Classical Decision Diagrams"
 :authors "Z. Wang, B. Cheng, L. Yuan and Z. Ji"
 :url "https://arxiv.org/abs/2509.08276"
 :read "arXiv v1 of 2025-09-10, on 2026-12-23"
 :published "CAV 2025, doi 10.1007/978-3-031-98685-7_2; not compared with the arXiv version"
 :processor "2 x Intel Xeon Platinum 8358P, 2.60 GHz"
 :threads 1
 :note "The authors ran every simulator themselves, on quantum circuits in their repository, which the arXiv page links: https://github.com/cqs-thu/feynman-decision-diagram, commit 9ec9ff3 of 2025-07-23, benchmark/exp/GHZ/ and benchmark/exp/BV/. Their script benchmark/test_zerotozero.py runs up to 5 quantum circuits at once, each on a thread of its own. Google's quantum circuits are those of 10 cycles in inst/rectangular/cz_v2/ of https://github.com/sboixo/GRCS, commit f4981a7 of 2019-01-28, ten for each size, and the times are means over the ten. For WCFLOBDD the authors put H S H for the quarter turn about x and H Z for the one about y.")

(:source :sliqsim
 :title "Bit-Slicing the Hilbert Space: Scaling Up Accurate Quantum Circuit Simulation to a New Level"
 :authors "Y.-H. Tsai, J.-H. R. Jiang and C.-S. Jhang"
 :url "https://arxiv.org/abs/2007.09304"
 :read "arXiv v1 of 2020-07-18, on 2026-12-23"
 :published "DAC 2021, doi 10.1109/DAC18074.2021.9586191, under a shorter title; not compared with the arXiv version"
 :processor "Intel Xeon Silver 4210, 2.20 GHz"
 :threads nil
 :note "The paper does not say in which order the gates of the GHZ quantum circuit come, whether one or more threads ran, or whether an amplitude was computed. Google's quantum circuits are the first 5 cycles of those of 10 cycles in inst/rectangular/cz_v2/ of https://github.com/sboixo/GRCS, commit f4981a7 of 2019-01-28, ten for each size. The paper's mean numbers of gates are those of the ten files up to and with cycle 5. Its times are means over the quantum circuits that finished in 7200 s and 2 GB of memory.")

(:source :utility-scale
 :title "Comparative Benchmarking of Utility-Scale Quantum Emulators"
 :authors "A. Leonteva and others"
 :url "https://arxiv.org/abs/2504.14027"
 :read "arXiv v1 of 2025-04-18, on 2026-12-23"
 :published "no published version found"
 :processor "AMD EPYC 4244P, 6 cores"
 :threads 12
 :note "Each time is the least of 4 and includes reading the quantum circuit from a file, optimizing it, and 1,000 samples. The tensor trains are cut to a fidelity of 0.99 or more. The order of the gates is that of the paper's quantum circuit files, which were not read.")

(:source :stochastic
 :title "Stochastic Quantum Circuit Simulation Using Decision Diagrams"
 :authors "T. Grurl, R. Kueng, J. Fuss and R. Wille"
 :url "https://arxiv.org/abs/2012.05620"
 :read "arXiv v1 of 2020-12-10, on 2026-12-23"
 :published "DATE 2021; not compared with the arXiv version"
 :processor nil
 :threads nil
 :note "Each time is that of 30,000 noisy runs, with depolarizing at 0.1 %, amplitude damping at 0.2 % and phase flips at 0.1 % on the qubits of each gate. A depolarized qubit gets I, X, Y or Z, one time in four each, so 0.1 % there is a chance of 0.075 % for an error. The paper does not say in which order the gates of the GHZ quantum circuit or the three kinds of noise come, or whether the time includes measuring the qubits. Its simulator uses several cores, and neither their number nor the machine was found in it.")

(:source :boson-sampling-jl
 :title "BosonSampling.jl: A Julia package for quantum multi-photon interferometry"
 :authors "B. Seron and A. Restivo"
 :url "https://arxiv.org/abs/2212.09537"
 :read "arXiv, on 2026-12-23"
 :published "Quantum 8, 1378 (2024); not compared with the arXiv version"
 :processor "Apple M1, 3.2 GHz"
 :threads nil
 :note "Read from the graph, by the positions of its marks, to about 10 %. The number of modes is not given; the axis says matrix size.")

(:source :advanced
 :title "Advanced Simulation of Quantum Computations"
 :authors "A. Zulehner and R. Wille"
 :url "https://arxiv.org/abs/1707.00865"
 :read "arXiv v3 of 2018-06-06, on 2026-12-27"
 :published "IEEE Transactions on Computer-Aided Design of Integrated Circuits and Systems 38(5), 2019, doi 10.1109/TCAD.2018.2834427; not compared with the arXiv version"
 :processor "4 cores, 3.8 GHz"
 :threads nil
 :note "Each time is that of the whole run, from the start of the program to its end, from a basis state that was drawn. The quantum circuit has a Hadamard for each qubit and a controlled phase for each pair, n(n+1)/2 gates in all, and the paper does not say in which order the qubits stand. The authors' decision diagrams and QuIDDPro use one core, and the others may use more. The decision diagrams have floating-point numbers of 200 binary digits. The table has times of LIQUi|> too, up to 23 qubits, which are longer than those of ProjectQ at every size.")

(:source :weak-simulation
 :title "Just Like the Real Thing: Fast Weak Simulation of Quantum Computation"
 :authors "S. Hillmich, I. L. Markov and R. Wille"
 :url "https://arxiv.org/abs/2007.15285"
 :read "arXiv v1 of 2020-07-30, on 2026-12-27"
 :published "DAC 2020, doi 10.1109/DAC18072.2020.9218555; not compared with the arXiv version"
 :processor "Intel Core i7-7700K, 4.2 GHz"
 :threads nil
 :note "Each time is that of drawing a million samples from a state that had been worked out before, in CPU seconds. For vectors it includes the sums of the probabilities. The paper does not say from which state the Fourier transform started. From |0...0> its result would have the same amplitude everywhere, and samples of it would take less time here.")

;;; GHZ states

(:quantum-circuit :ghz :task :amplitude :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.01) (500 0.07) (1000 0.9) (5000 17.2) (10000 74.9)))
(:quantum-circuit :ghz :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.0023) (500 0.01) (1000 0.04) (5000 1.4) (10000 6.2)))
(:quantum-circuit :ghz :task :amplitude :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.0019) (500 0.04) (1000 0.3) (5000 19.9) (10000 142.1)))
(:quantum-circuit :ghz :task :sample :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.009) (500 0.06) (1000 0.91) (5000 18.73) (10000 78.12)))
(:quantum-circuit :ghz :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.005) (500 0.05) (1000 0.18) (5000 4.14) (10000 16.68)))
(:quantum-circuit :ghz :task :sample :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.002) (500 0.04) (1000 0.26) (5000 19.58) (10000 144.98)))
(:quantum-circuit :ghz :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.03) (500 0.04) (1000 0.06) (5000 0.22) (10000 0.43)))
(:quantum-circuit :ghz-unknown-order :task :state :simulator "SliQSim" :numbers :exact :threads nil
 :from :sliqsim :place "Table V"
 :times ((100 0.01) (500 0.19) (1000 0.99) (5000 15.2) (10000 66.95)))
(:quantum-circuit :ghz-unknown-order :task :state :simulator "DDSIM" :numbers :floating-point
 :threads nil :from :sliqsim :place "Table V"
 :times ((100 0.01) (500 0.19) (1000 0.87) (5000 46.21) (10000 "out of memory")))

;;; Bernstein-Vazirani, hidden string of 1s

(:quantum-circuit :bernstein-vazirani :task :amplitude :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.05) (500 3.7) (1000 104.6) (5000 506.0) (10000 394.3)))
(:quantum-circuit :bernstein-vazirani :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.005) (500 0.06) (1000 0.2) (5000 5.8) (10000 24.2)))
(:quantum-circuit :bernstein-vazirani :task :amplitude :simulator "DDSIM" :numbers :floating-point
 :threads 1 :from :feynmandd :place "Table 4"
 :times ((100 0.002) (500 0.04) (1000 0.3) (5000 19.5) (10000 138.7)))
(:quantum-circuit :bernstein-vazirani :task :sample :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.05) (500 3.96) (1000 118.02) (5000 520.05) (10000 367.66)))
(:quantum-circuit :bernstein-vazirani :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.007) (500 0.12) (1000 0.47) (5000 10.27) (10000 42.74)))
(:quantum-circuit :bernstein-vazirani :task :sample :simulator "DDSIM" :numbers :floating-point
 :threads 1 :from :feynmandd :place "Table 4"
 :times ((100 "error") (500 "error") (1000 "error") (5000 "error") (10000 "error")))
(:quantum-circuit :bernstein-vazirani :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.04) (500 0.12) (1000 0.23) (5000 1.21) (10000 2.37)))
(:quantum-circuit :bernstein-vazirani :task :state :simulator "SliQSim" :numbers :exact :threads nil
 :from :sliqsim :place "Table V"
 :times ((80 0.06) (90 0.07) (100 0.07) (500 4.48) (1000 116.80) (5000 186.93) (10000 595.74)))

;;; Linear networks, k = 7: means over ten quantum circuits for each size. A string with "of 10 over
;;; 3600" is a mean over those that finished, so the time of all ten is more. SliQSim has no CCZ
;;; gate.

(:quantum-circuit :linear-network :task :amplitude :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.30) (30 "1065.42, 4 of 10 over 3600") (40 ">3600")))
(:quantum-circuit :linear-network :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.003) (30 0.003) (40 0.005)))
(:quantum-circuit :linear-network :task :sample :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.29) (30 "1428.32, 3 of 10 over 3600") (40 ">3600")))
(:quantum-circuit :linear-network :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 464.12) (30 ">3600") (40 ">3600")))
(:quantum-circuit :linear-network :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.64) (30 1.00) (40 1.60)))

;;; Google's random quantum circuits: means over ten quantum circuits for each size. A string with
;;; "of 10" is a mean over those that finished, so the time of all ten is more.

(:quantum-circuit :google-5 :task :state :simulator "SliQSim" :numbers :exact :threads nil
 :from :sliqsim :place "Table VI"
 :times ((16 0.14) (20 1.09) (25 4.38) (30 4.19) (36 25.86) (42 "938.06, 1 of 10 over 7200")
         (49 "2095.56, 1 of 10 over 7200") (56 "1478.19, 5 of 10 over 7200")
         (64 "3339.24, 6 of 10 over 7200") (72 ">7200") (81 ">7200") (90 ">7200")))
(:quantum-circuit :google-5 :task :state :simulator "DDSIM" :numbers :floating-point :threads nil
 :from :sliqsim :place "Table VI"
 :times ((16 "<0.01") (20 0.01) (25 0.01) (30 0.01) (36 0.58)
         (42 "0.16, 4 of 10 out of memory") (49 "4.50, 6 of 10 out of memory")
         (56 "93.24, 3 of 10 out of memory") (64 "10.66, 6 of 10 out of memory")
         (72 "613.29, 8 of 10 out of memory")
         (81 "2.22, 8 of 10 out of memory and 1 over 7200")
         (90 "failed, 7 of 10 out of memory and 3 over 7200")))
(:quantum-circuit :google-10 :task :amplitude :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 2"
 :times ((16 0.64) (20 67.6) (25 ">3600")))
(:quantum-circuit :google-10 :task :amplitude :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 2"
 :times ((16 5.8) (20 666.9) (25 ">3600")))
(:quantum-circuit :google-10 :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 2"
 :times ((16 0.01) (20 0.03) (25 0.04)))
(:quantum-circuit :google-10 :task :sample :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 3"
 :times ((16 0.53) (20 71.65) (25 ">3600")))
(:quantum-circuit :google-10 :task :sample :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 3"
 :times ((16 6.10) (20 785.91) (25 ">3600")))
(:quantum-circuit :google-10 :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 3"
 :times ((16 184.32) (20 ">3600") (25 ">3600")))
(:quantum-circuit :google-10 :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 3"
 :times ((16 4.94) (20 34.66) (25 94.63)))

;;; The Fourier transform

(:quantum-circuit :fourier :task :state :simulator "Zulehner and Wille" :numbers :floating-point :threads 1
 :from :advanced :place "Table I"
 :times ((18 0.01) (20 0.01) (21 0.01) (22 0.01) (23 0.01) (24 0.01) (26 0.02) (29 0.02) (30 0.02)
         (31 0.03) (64 0.09)))
(:quantum-circuit :fourier :task :state :simulator "QuIDDPro" :numbers :floating-point :threads 1
 :from :advanced :place "Table I"
 :times ((18 24.21) (20 2263.38) (21 10208.06) (22 "out of memory") (23 "out of memory")
         (24 "out of memory") (26 "out of memory") (29 "out of memory") (30 "out of memory")
         (31 "out of memory") (64 "out of memory")))
(:quantum-circuit :fourier :task :state :simulator "ProjectQ" :numbers :floating-point :threads nil
 :from :advanced :place "Table I"
 :times ((18 0.87) (20 0.50) (21 0.66) (22 1.06) (23 1.55) (24 3.27) (26 12.84) (29 109.19)
         (30 234.27) (31 "out of memory") (64 "out of memory")))
(:quantum-circuit :fourier :task :state :simulator "QX" :numbers :floating-point :threads nil
 :from :advanced :place "Table I"
 :times ((18 0.27) (20 1.59) (21 3.63) (22 8.06) (23 15.06) (24 31.66) (26 139.23) (29 1270.03)
         (30 "not possible") (31 "not possible") (64 "not possible")))
(:quantum-circuit :fourier :task :million-samples :simulator "Hillmich et al., diagrams"
 :numbers :floating-point :threads nil :from :weak-simulation :place "Table I"
 :times ((16 0.22) (32 0.43) (48 0.63)))
(:quantum-circuit :fourier :task :million-samples :simulator "Hillmich et al., vectors"
 :numbers :floating-point :threads nil :from :weak-simulation :place "Table I"
 :times ((16 0.12) (32 "out of memory") (48 "out of memory")))

;;; Tensor trains, with 1,000 samples

(:quantum-circuit :ghz-unknown-order :task :thousand-samples :simulator "Qiskit MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 0.02)))
(:quantum-circuit :ghz-unknown-order :task :thousand-samples :simulator "MIMIQ MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 0.003)))
(:quantum-circuit :ghz-unknown-order :task :thousand-samples :simulator "Quimb MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 14.34)))
(:quantum-circuit :ghz-unknown-order :task :thousand-samples :simulator "QMatchaTea MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 2.82)))

;;; Noise, 30,000 runs

(:quantum-circuit :ghz-unknown-order :task :noisy-runs :simulator "Qiskit" :numbers :floating-point
 :threads nil :from :stochastic :place "Table Ia"
 :times ((21 1075.74) (22 2247.9) (23 ">3600") (64 ">3600")))
(:quantum-circuit :ghz-unknown-order :task :noisy-runs :simulator "Atos QLM" :numbers :floating-point
 :threads nil :from :stochastic :place "Table Ia"
 :times ((21 22.05) (22 42.57) (23 155.22) (27 1186.58) (28 2251.19) (29 ">3600") (64 ">3600")))
(:quantum-circuit :ghz-unknown-order :task :noisy-runs :simulator "DDSIM, stochastic"
 :numbers :floating-point :threads nil :from :stochastic :place "Table Ia"
 :times ((21 0.58) (22 0.88) (23 0.68) (27 0.78) (28 0.89) (29 0.88) (63 2.61) (64 2.72)))

;;; Photons, one sample

(:quantum-circuit :boson-sampling :task :sample :simulator "BosonSampling.jl" :numbers :floating-point
 :threads 1 :from :boson-sampling-jl :place "Figure 6b"
 :times ((10 0.00017) (15 0.0040) (20 0.22) (25 11)))
(:quantum-circuit :boson-sampling :task :sample :simulator "Perceval" :numbers :floating-point
 :threads nil :from :boson-sampling-jl :place "Figure 6b"
 :times ((10 0.00028) (15 0.0029) (20 0.13) (25 5.5)))
