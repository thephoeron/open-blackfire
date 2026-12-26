;;;; benchmarks/published.sexp

;;;; Results that others have published, copied by hand. READ-RECORDS reads this file.
;;;;
;;;; A record with :SOURCE says where figures come from. A record with :SIMULATOR holds the
;;;; seconds of one simulator on one circuit, as (qubits seconds) pairs in :TIMES, or with
;;;; the text of the table in place of a number. :FROM names its source and :PLACE the table
;;;; or figure. :CIRCUIT and :TASK are those of the workloads in workloads.lisp.

(:source :feynmandd
 :title "FeynmanDD: Quantum Circuit Analysis with Classical Decision Diagrams"
 :authors "Z. Wang, B. Cheng, L. Yuan and Z. Ji"
 :url "https://arxiv.org/abs/2509.08276"
 :read "arXiv v1 of 2025-09-10, on 2026-12-23"
 :published "CAV 2025, doi 10.1007/978-3-031-98685-7_2; not compared with the arXiv version"
 :processor "2 x Intel Xeon Platinum 8358P, 2.60 GHz"
 :threads 1
 :note "The authors ran every simulator themselves, on circuits in their repository, which the arXiv page links: https://github.com/cqs-thu/feynman-decision-diagram, commit 9ec9ff3 of 2025-07-23, benchmark/exp/GHZ/ and benchmark/exp/BV/. Their script benchmark/test_zerotozero.py runs up to 5 circuits at once, each on a thread of its own.")

(:source :sliqsim
 :title "Bit-Slicing the Hilbert Space: Scaling Up Accurate Quantum Circuit Simulation to a New Level"
 :authors "Y.-H. Tsai, J.-H. R. Jiang and C.-S. Jhang"
 :url "https://arxiv.org/abs/2007.09304"
 :read "arXiv v1 of 2020-07-18, on 2026-12-23"
 :published "DAC 2021, doi 10.1109/DAC18074.2021.9586191, under a shorter title; not compared with the arXiv version"
 :processor "Intel Xeon Silver 4210, 2.20 GHz"
 :threads nil
 :note "The paper does not say in which order the gates of the GHZ circuit come, whether one or more threads ran, or whether an amplitude was computed.")

(:source :utility-scale
 :title "Comparative Benchmarking of Utility-Scale Quantum Emulators"
 :authors "A. Leonteva and others"
 :url "https://arxiv.org/abs/2504.14027"
 :read "arXiv v1 of 2025-04-18, on 2026-12-23"
 :published "no published version found"
 :processor "AMD EPYC 4244P, 6 cores"
 :threads 12
 :note "Each time is the least of 4 and includes reading the circuit from a file, optimizing it, and 1,000 samples. The tensor trains are cut to a fidelity of 0.99 or more. The order of the gates is that of the paper's circuit files, which were not read.")

(:source :stochastic
 :title "Stochastic Quantum Circuit Simulation Using Decision Diagrams"
 :authors "T. Grurl, R. Kueng, J. Fuss and R. Wille"
 :url "https://arxiv.org/abs/2012.05620"
 :read "arXiv v1 of 2020-12-10, on 2026-12-23"
 :published "DATE 2021; not compared with the arXiv version"
 :processor nil
 :threads nil
 :note "Each time is that of 30,000 noisy runs, with depolarizing at 0.1 %, amplitude damping at 0.2 % and phase flips at 0.1 % on the qubits of each gate. A depolarized qubit gets I, X, Y or Z, one time in four each, so 0.1 % there is a chance of 0.075 % for an error. The paper does not say in which order the gates of the GHZ circuit or the three kinds of noise come, or whether the time includes measuring the qubits. Its simulator uses several cores, and neither their number nor the machine was found in it.")

(:source :boson-sampling-jl
 :title "BosonSampling.jl: A Julia package for quantum multi-photon interferometry"
 :authors "B. Seron and A. Restivo"
 :url "https://arxiv.org/abs/2212.09537"
 :read "arXiv, on 2026-12-23"
 :published "Quantum 8, 1378 (2024); not compared with the arXiv version"
 :processor "Apple M1, 3.2 GHz"
 :threads nil
 :note "Read from the graph, by the positions of its marks, to about 10 %. The number of modes is not given; the axis says matrix size.")

;;; GHZ states

(:circuit :ghz :task :amplitude :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.01) (500 0.07) (1000 0.9) (5000 17.2) (10000 74.9)))
(:circuit :ghz :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.0023) (500 0.01) (1000 0.04) (5000 1.4) (10000 6.2)))
(:circuit :ghz :task :amplitude :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.0019) (500 0.04) (1000 0.3) (5000 19.9) (10000 142.1)))
(:circuit :ghz :task :sample :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.009) (500 0.06) (1000 0.91) (5000 18.73) (10000 78.12)))
(:circuit :ghz :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.005) (500 0.05) (1000 0.18) (5000 4.14) (10000 16.68)))
(:circuit :ghz :task :sample :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.002) (500 0.04) (1000 0.26) (5000 19.58) (10000 144.98)))
(:circuit :ghz :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 5"
 :times ((100 0.03) (500 0.04) (1000 0.06) (5000 0.22) (10000 0.43)))
(:circuit :ghz-unknown-order :task :state :simulator "SliQSim" :numbers :exact :threads nil
 :from :sliqsim :place "Table V"
 :times ((100 0.01) (500 0.19) (1000 0.99) (5000 15.2) (10000 66.95)))
(:circuit :ghz-unknown-order :task :state :simulator "DDSIM" :numbers :floating-point
 :threads nil :from :sliqsim :place "Table V"
 :times ((100 0.01) (500 0.19) (1000 0.87) (5000 46.21) (10000 "out of memory")))

;;; Bernstein-Vazirani, hidden string of 1s

(:circuit :bernstein-vazirani :task :amplitude :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.05) (500 3.7) (1000 104.6) (5000 506.0) (10000 394.3)))
(:circuit :bernstein-vazirani :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.005) (500 0.06) (1000 0.2) (5000 5.8) (10000 24.2)))
(:circuit :bernstein-vazirani :task :amplitude :simulator "DDSIM" :numbers :floating-point
 :threads 1 :from :feynmandd :place "Table 4"
 :times ((100 0.002) (500 0.04) (1000 0.3) (5000 19.5) (10000 138.7)))
(:circuit :bernstein-vazirani :task :sample :simulator "SliQSim" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.05) (500 3.96) (1000 118.02) (5000 520.05) (10000 367.66)))
(:circuit :bernstein-vazirani :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.007) (500 0.12) (1000 0.47) (5000 10.27) (10000 42.74)))
(:circuit :bernstein-vazirani :task :sample :simulator "DDSIM" :numbers :floating-point
 :threads 1 :from :feynmandd :place "Table 4"
 :times ((100 "error") (500 "error") (1000 "error") (5000 "error") (10000 "error")))
(:circuit :bernstein-vazirani :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 4"
 :times ((100 0.04) (500 0.12) (1000 0.23) (5000 1.21) (10000 2.37)))
(:circuit :bernstein-vazirani :task :state :simulator "SliQSim" :numbers :exact :threads nil
 :from :sliqsim :place "Table V"
 :times ((80 0.06) (90 0.07) (100 0.07) (500 4.48) (1000 116.80) (5000 186.93) (10000 595.74)))

;;; Linear networks, k = 7: means over ten circuits for each size. A string with "of 10 over 3600" is
;;; a mean over those that finished, so the time of all ten is more. SliQSim has no CCZ gate.

(:circuit :linear-network :task :amplitude :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.30) (30 "1065.42, 4 of 10 over 3600") (40 ">3600")))
(:circuit :linear-network :task :amplitude :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.003) (30 0.003) (40 0.005)))
(:circuit :linear-network :task :sample :simulator "DDSIM" :numbers :floating-point :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.29) (30 "1428.32, 3 of 10 over 3600") (40 ">3600")))
(:circuit :linear-network :task :sample :simulator "WCFLOBDD" :numbers :unknown :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 464.12) (30 ">3600") (40 ">3600")))
(:circuit :linear-network :task :sample :simulator "FeynmanDD" :numbers :exact :threads 1
 :from :feynmandd :place "Table 6"
 :times ((20 0.64) (30 1.00) (40 1.60)))

;;; Tensor trains, with 1,000 samples

(:circuit :ghz-unknown-order :task :thousand-samples :simulator "Qiskit MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 0.02)))
(:circuit :ghz-unknown-order :task :thousand-samples :simulator "MIMIQ MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 0.003)))
(:circuit :ghz-unknown-order :task :thousand-samples :simulator "Quimb MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 14.34)))
(:circuit :ghz-unknown-order :task :thousand-samples :simulator "QMatchaTea MPS"
 :numbers :floating-point :threads 12 :from :utility-scale :place "Table 2"
 :times ((100 2.82)))

;;; Noise, 30,000 runs

(:circuit :ghz-unknown-order :task :noisy-runs :simulator "Qiskit" :numbers :floating-point
 :threads nil :from :stochastic :place "Table Ia"
 :times ((21 1075.74) (22 2247.9) (23 ">3600") (64 ">3600")))
(:circuit :ghz-unknown-order :task :noisy-runs :simulator "Atos QLM" :numbers :floating-point
 :threads nil :from :stochastic :place "Table Ia"
 :times ((21 22.05) (22 42.57) (23 155.22) (27 1186.58) (28 2251.19) (29 ">3600") (64 ">3600")))
(:circuit :ghz-unknown-order :task :noisy-runs :simulator "DDSIM, stochastic"
 :numbers :floating-point :threads nil :from :stochastic :place "Table Ia"
 :times ((21 0.58) (22 0.88) (23 0.68) (27 0.78) (28 0.89) (29 0.88) (63 2.61) (64 2.72)))

;;; Photons, one sample

(:circuit :boson-sampling :task :sample :simulator "BosonSampling.jl" :numbers :floating-point
 :threads 1 :from :boson-sampling-jl :place "Figure 6b"
 :times ((10 0.00017) (15 0.0040) (20 0.22) (25 11)))
(:circuit :boson-sampling :task :sample :simulator "Perceval" :numbers :floating-point
 :threads nil :from :boson-sampling-jl :place "Figure 6b"
 :times ((10 0.00028) (15 0.0029) (20 0.13) (25 5.5)))
