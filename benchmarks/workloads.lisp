;;;; benchmarks/workloads.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; What is timed, and the run over all of it. To time another quantum circuit, add a
;;;; QUANTUM-REGISTER-WORKLOAD to the function QUANTUM-REGISTER-WORKLOADS. To time another kind of
;;;; work, add a subclass of WORKLOAD with methods on TRIALS and FINDINGS.

(in-package #:blackfire/benchmarks)

(defparameter *benchmark-number* 2
  "The number of this benchmark. It goes up whenever a quantum circuit or a way of timing changes,
or a task asks for something else, and *LAST-CHANGES* then says which quantum circuits that touched.
It stays when a quantum circuit is added, or when a version has a faster way to answer the same
question.")

(defparameter *last-changes* '()
  "An association list from the name of a workload to the benchmark number with which its quantum
circuits or its timing last changed. Results are comparable from version to version only since then.
Those of a workload that is not listed are comparable since number 2.")

(defun last-change (name)
  "The benchmark number since which the results of the workload NAME are comparable."
  (or (cdr (assoc name *last-changes*)) 2))

(defparameter *run-limit* 2400
  "The time after which no new size is started, in seconds.")

(defparameter *results* (make-broadcast-stream)
  "The stream to the file of results. By default they go nowhere.")

(defclass workload ()
  ((name :initarg :name :reader workload-name
         :documentation "A keyword, the name of the quantum circuit in published.sexp if it is
there.")
   (task :initarg :task :initform :state :reader workload-task
         :documentation "What is timed after the quantum circuit, a keyword: :STATE for nothing
more, :AMPLITUDE for the probability of finding every qubit in |0>, :SAMPLE, :DISTRIBUTION,
:THOUSAND-SAMPLES or :NOISY-RUNS. :MILLION-SAMPLES is timed without the quantum circuit.")
   (sizes :initarg :sizes :reader workload-sizes
          :documentation "The numbers of qubits or photons to try, in increasing order.")
   (limit :initarg :limit :initform 20 :reader workload-limit
          :documentation "The longest that one call may take, in seconds."))
  (:documentation "Work of one kind, on more and more qubits."))

(defclass quantum-register-workload (workload)
  ((quantum-circuits :initarg :quantum-circuits :reader workload-quantum-circuits
                     :documentation "A function from a number of qubits to a list of quantum
circuits.")
   (encoding :initarg :encoding :initform 'tensor-train :reader workload-encoding
             :documentation "The encoding of the quantum register, TENSOR-TRAIN or FLAT-BASIS."))
  (:documentation "Quantum circuits on the quantum register, gate by gate."))

(defclass runs-workload (quantum-register-workload)
  ((runs :initarg :runs :initform 1 :reader workload-runs
         :documentation "The number of runs that are timed together. The page scales the time
to the number of runs that a published result has."))
  (:default-initargs :task :sample)
  (:documentation "Runs of a quantum circuit on the quantum register, each from a new quantum
register to the bits of all its qubits. The runs have the seeds 1, 2 and so on, so every Lisp draws
the same bits."))

(defclass runs-together-workload (runs-workload)
  ()
  (:documentation "Runs of a quantum circuit on the quantum register, all in one call, from one
quantum register with the seed 1. The number of them is that of a published result, and nothing is
scaled."))

(defclass samples-workload (runs-workload)
  ()
  (:documentation "As many samples as there are runs, in one call, of every qubit of a state that a
quantum circuit has left before the clock starts. The quantum register has the seed 1."))

(defclass sample-workload (workload)
  ()
  (:default-initargs :task :sample)
  (:documentation "One sample at a time from the photonic back end."))

(defclass distribution-workload (workload)
  ()
  (:default-initargs :task :distribution)
  (:documentation "The exact distribution of the photonic back end. A call can't be given up
halfway, so a size whose time is likely to pass the limit is not started."))

(defclass boson-workload (workload)
  ()
  (:default-initargs :task :sample)
  (:documentation "One sample at a time of as many photons as modes, in one unitary drawn
evenly from all, by cl-photonic alone."))

(defgeneric trials (workload size)
  (:documentation "A list of functions of no arguments. Each does the work of WORKLOAD on SIZE
qubits once, from the start, and returns its result."))

(defgeneric findings (workload size result)
  (:documentation "A property list on RESULT, which a trial of WORKLOAD on SIZE qubits returned.")
  (:method (workload size result)
    "Nothing."
    (declare (ignore workload size result))
    '()))

(defgeneric too-long-p (workload times)
  (:documentation "True when the next size of WORKLOAD should not be started. TIMES are the
seconds of one call at the sizes so far, the last one first.")
  (:method (workload times)
    "Never."
    (declare (ignore workload times))
    nil))

;;; Quantum circuits on the quantum register

(defun product-probability (space size vector)
  "The exact probability in the state of SPACE that each of SIZE qubits is found along VECTOR."
  (probability space
               (projection-onto space
                                (product-vector space (make-list size :initial-element vector)))))

(defun call-in-parts (function quantum-circuit length &optional (patience 1))
  "Call FUNCTION on one part of the list QUANTUM-CIRCUIT after another, LENGTH operations each, and
look at the limits after each part. After a part that took more than PATIENCE seconds, the parts are
single operations, so that the limits are seen in time."
  (loop while quantum-circuit
        do (let* ((start (get-internal-real-time))
                  (rest (nthcdr length quantum-circuit)))
             (funcall function (ldiff quantum-circuit rest))
             (check-limits)
             (when (> (seconds-since start) patience)
               (setf length 1))
             (setf quantum-circuit rest))))

(defun run-within-limits (count quantum-circuit &optional (encoding 'tensor-train))
  "The quantum register that QUANTUM-CIRCUIT leaves, from a new one of COUNT qubits in ENCODING. It
does what RUN-QUANTUM-CIRCUIT does, except that it gives it the quantum circuit in parts of COUNT
gates and looks at the limits between them."
  (let ((quantum-register (make-quantum-register count :encoding encoding)))
    (call-in-parts (lambda (part) (run-quantum-circuit quantum-register part)) quantum-circuit count)
    quantum-register))

(defun run-and-read (count quantum-circuit &optional (encoding 'tensor-train))
  "What RUN-WITHIN-LIMITS returns, after the probability of finding every qubit in |0> has
been computed too."
  (let ((quantum-register (run-within-limits count quantum-circuit encoding)))
    (product-probability (quantum-register-hyperlattice quantum-register) count '(1 0))
    quantum-register))

(defmethod trials ((workload quantum-register-workload) size)
  "One for each quantum circuit."
  (let ((function (ecase (workload-task workload)
                    (:state #'run-within-limits)
                    (:amplitude #'run-and-read))))
    (mapcar (lambda (quantum-circuit) (lambda () (funcall function size quantum-circuit (workload-encoding workload))))
            (funcall (workload-quantum-circuits workload) size))))

(defun fingerprint (space size)
  "The exact probability in the state of SPACE that each of SIZE qubits is found along
2|0> + |1>, as its numerator and denominator modulo 2^31 - 1. The arithmetic is exact, so
the same quantum circuit gives the same two numbers on every Lisp. A probability p + q r, for the
root r of 2, gives four, those of p and then those of q."
  (let ((chance (product-probability space size '(2 1))))
    (loop for part in (if (rationalp chance)
                          (list chance)
                          (list (exact-rational-part chance) (exact-root-part chance)))
          collect (mod (numerator part) 2147483647)
          collect (mod (denominator part) 2147483647))))

(defun state-size (space)
  "The number of octets of the state of SPACE when it is written out whole, as HYPERLATTICES writes
it. It grows with the cuts and with the digits of the numbers, and is the same on every machine. A
state with the root of 2 is made of two vectors without it, and the size is that of both."
  (let ((octets 0))
    (write-element space (state-support space)
                   (lambda (octet) (declare (ignore octet)) (incf octets)))
    octets))

(defun largest-cut (space encoding)
  "The largest cut of the state of SPACE in ENCODING, or NIL when that is not a tensor train. Only
there is it kept with the state, and says what the state costs."
  (when (eq 'tensor-train encoding)
    (reduce #'max (schmidt-ranks space) :initial-value 1)))

(defmethod findings ((workload quantum-register-workload) size result)
  "The largest cut of the state, its size and its fingerprint."
  (let ((space (quantum-register-hyperlattice result)))
    (list :largest-cut (largest-cut space (workload-encoding workload))
          :octets (state-size space)
          :fingerprint (fingerprint space size))))

(defun drawn-run (count quantum-circuit seed)
  "The bits of COUNT qubits after a run of QUANTUM-CIRCUIT, drawn from SEED. It does what
SAMPLE-QUANTUM-CIRCUIT and MEASURE-QUBITS do, except that it looks at the limits after each COUNT
operations and at the end."
  (let ((quantum-register (make-quantum-register count :seed seed)))
    (call-in-parts (lambda (part) (sample-quantum-circuit quantum-register part)) quantum-circuit count)
    (prog1 (values (measure-qubits quantum-register (loop for qubit below count collect qubit)))
      (check-limits))))

(defmethod trials ((workload runs-workload) size)
  "One for each quantum circuit: a list of the bits of each run."
  (mapcar (lambda (quantum-circuit)
            (lambda ()
              (loop for seed from 1 to (workload-runs workload)
                    collect (drawn-run size quantum-circuit seed))))
          (funcall (workload-quantum-circuits workload) size)))

(defmethod trials ((workload runs-together-workload) size)
  "One for each quantum circuit: a list of conses of the bits that runs found and how many did. A
call can't be given up halfway, so the limits are looked at when it is done."
  (mapcar (lambda (quantum-circuit)
            (lambda ()
              (prog1 (sample-runs (make-quantum-register size :seed 1) quantum-circuit
                                  (loop for qubit below size collect qubit)
                                  (workload-runs workload))
                (check-limits))))
          (funcall (workload-quantum-circuits workload) size)))

(defmethod trials ((workload samples-workload) size)
  "One for each quantum circuit: a list of conses of the bits that samples found and how many did. A
call can't be given up halfway, so the limits are looked at when it is done."
  (loop for quantum-circuit in (funcall (workload-quantum-circuits workload) size)
        for quantum-register = (run-quantum-circuit (make-quantum-register size :seed 1) quantum-circuit)
        collect (let ((quantum-register quantum-register))
                  (lambda ()
                    (prog1 (sample-qubits quantum-register (loop for qubit below size collect qubit)
                                          (workload-runs workload))
                      (check-limits))))))

(defun number-of-bits (bits number)
  "The digits of NUMBER in base 2 followed by BITS, as a number modulo 2^31 - 1."
  (loop for bit across bits do (setf number (mod (+ (* 2 number) bit) 2147483647)))
  number)

(defmethod findings ((workload runs-workload) size result)
  "The number of runs, and as their fingerprint how many bits are 1 and all the bits, read as
one number, modulo 2^31 - 1."
  (declare (ignore size))
  (list :runs (workload-runs workload)
        :fingerprint (list (loop for bits in result sum (count 1 bits))
                           (let ((number 0))
                             (dolist (bits result number)
                               (setf number (number-of-bits bits number)))))))

(defmethod findings ((workload runs-together-workload) size result)
  "The number of runs, that they were together, and as their fingerprint how many bits are 1 and
all the bits and counts in one number, modulo 2^31 - 1."
  (declare (ignore size))
  (list :runs (workload-runs workload)
        :together t
        :fingerprint (list (loop for (bits . count) in result sum (* count (count 1 bits)))
                           (let ((number 0))
                             (loop for (bits . count) in result
                                   do (setf number (mod (+ (* 65536 (number-of-bits bits number))
                                                           count)
                                                        2147483647)))
                             number))))

(defmethod findings ((workload samples-workload) size result)
  "The number of samples. They have no fingerprint: each round goes on with the draws where the one
before stopped, and how many rounds there are depends on the time that they take."
  (declare (ignore size result))
  (list :runs (workload-runs workload)))

;;; Photons. The back end is another system, so its functions are found by name.

(defun photonic (name &rest arguments)
  "Call the function NAME of the photonic back end with ARGUMENTS."
  (apply #'uiop:symbol-call "BLACKFIRE/BACK-ENDS/PHOTONIC" name arguments))

(defun even-run (count)
  "H on each of COUNT qubits and one CNOT, the most that the photonic back end allows. All
basis states come out equally likely."
  (append (loop for qubit below count collect (list :h qubit)) '((:cnot 0 1))))

(defun make-uniform (seed)
  "A function of no arguments that returns double-floats from 0 below 1, the same ones from
the same SEED on every Lisp."
  (let ((draw (make-draw seed)))
    (lambda () (/ (funcall draw 4294967296) 4294967296d0))))

(defmethod trials ((workload sample-workload) size)
  "One, that takes a sample."
  (let ((source (photonic "MAKE-PHOTONIC-SAMPLE-SOURCE" size))
        (run (even-run size))
        (uniform (make-uniform size)))
    (list (lambda () (photonic "TAKE-SAMPLE-GROUP" source run 1 :uniform uniform)))))

(defmethod trials ((workload distribution-workload) size)
  "One, that computes the distribution."
  (let ((source (photonic "MAKE-PHOTONIC-SAMPLE-SOURCE" size))
        (run (even-run size)))
    (list (lambda () (photonic "EXACT-BASIS-DISTRIBUTION" source run)))))

(defmethod findings ((workload distribution-workload) size result)
  "The largest distance of a probability from the right one, which is 2^-SIZE."
  (list :largest-error (loop for (nil . chance) in result
                             maximize (abs (- chance (expt 0.5d0 size))))))

(defmethod too-long-p ((workload distribution-workload) times)
  "Expect the time to grow twice as fast as it last did."
  (and (rest times)
       (> (* 2 (first times) (/ (first times) (second times))) (workload-limit workload))))

(defmethod trials ((workload boson-workload) size)
  "One, that takes a sample."
  (let* ((uniform (make-uniform size))
         (unitary (uiop:symbol-call "CL-PHOTONIC" "RANDOM-UNITARY" size :uniform uniform))
         (input (make-list size :initial-element 1)))
    (list (lambda ()
            (uiop:symbol-call "CL-PHOTONIC" "BOSON-SAMPLES" unitary input 1 :uniform uniform)))))

(defmethod too-long-p ((workload boson-workload) times)
  "Expect the time to double with each photon, over the five between two sizes."
  (> (* 32 (first times)) (workload-limit workload)))

;;; All the workloads

(defun one-quantum-circuit (function)
  "The function that gives FUNCTION's quantum circuit for a number of qubits as the only one."
  (lambda (count) (list (funcall function count))))

(defun drawn (gate gates-per-qubit)
  "The function that gives three drawn quantum circuits for a number of qubits."
  (lambda (count) (drawn-quantum-circuits gate count (* gates-per-qubit count))))

(defun evens (from to)
  "The even numbers from FROM to TO, for an even FROM."
  (loop for size from from to to by 2 collect size))

(defun google-workloads ()
  "Google's random quantum circuits, or none when the environment doesn't say where their files are.
Every size has published results."
  (cond ((google-folder)
         (flet ((up-to (cycles) (lambda (count) (google-quantum-circuits count cycles))))
           (list (make-instance 'quantum-register-workload
                                :name :google-5 :sizes (mapcar #'first *google-lattices*)
                                :limit 60 :quantum-circuits (up-to 5))
                 (make-instance 'quantum-register-workload
                                :name :google-10 :task :amplitude :sizes '(16 20 25) :limit 60
                                :quantum-circuits (up-to 10))
                 (make-instance 'runs-workload
                                :name :google-10 :sizes '(16 20 25) :limit 60
                                :quantum-circuits (up-to 10)))))
        (t (format t "BLACKFIRE_GRCS names no folder, so Google's random quantum circuits are left out.~%")
           '())))

(defun quantum-register-workloads ()
  "The kinds of quantum circuit for the quantum register: those of STANDING-WORKLOADS, and
Google's."
  (append (standing-workloads) (google-workloads)))

(defun standing-workloads ()
  "The kinds of quantum circuit for the quantum register whose quantum circuits are in this
repository. All but the last five have published results at these sizes."
  (list (make-instance 'quantum-register-workload
                       :name :ghz :task :amplitude :sizes '(100 500 1000 5000 10000) :limit 90
                       :quantum-circuits (one-quantum-circuit #'ghz))
        (make-instance 'quantum-register-workload
                       :name :bernstein-vazirani :task :amplitude
                       :sizes '(100 500 1000 5000 10000)
                       :limit 90 :quantum-circuits (one-quantum-circuit #'bernstein-vazirani))
        (make-instance 'quantum-register-workload
                       :name :ghz :sizes '(100 500 1000 5000 10000) :limit 90
                       :quantum-circuits (one-quantum-circuit #'ghz))
        (make-instance 'quantum-register-workload
                       :name :bernstein-vazirani :sizes '(80 90 100 500 1000 5000 10000)
                       :limit 90 :quantum-circuits (one-quantum-circuit #'bernstein-vazirani))
        (make-instance 'runs-workload
                       :name :ghz :sizes '(100 500 1000 5000 10000) :limit 120
                       :quantum-circuits (one-quantum-circuit #'ghz))
        (make-instance 'runs-workload
                       :name :bernstein-vazirani :sizes '(100 500 1000 5000 10000) :limit 120
                       :quantum-circuits (one-quantum-circuit #'bernstein-vazirani))
        (make-instance 'runs-together-workload
                       :name :ghz :task :thousand-samples :sizes '(100) :runs 1000 :limit 60
                       :quantum-circuits (one-quantum-circuit #'ghz))
        (make-instance 'runs-together-workload
                       :name :ghz :task :noisy-runs :sizes '(21 22 23 27 28 29 63 64) :runs 30000
                       :limit 60 :quantum-circuits (one-quantum-circuit (lambda (count) (with-noise (ghz count)))))
        (make-instance 'quantum-register-workload
                       :name :linear-network :task :amplitude :sizes '(20 30 40)
                       :quantum-circuits #'linear-networks)
        (make-instance 'runs-workload
                       :name :linear-network :sizes '(20 30 40) :quantum-circuits #'linear-networks)
        (make-instance 'quantum-register-workload
                       :name :fourier :sizes '(18 20 21 22 23 24 26 29 30 31 64)
                       :quantum-circuits #'fouriers)
        (make-instance 'samples-workload
                       :name :fourier :task :million-samples :sizes '(16) :runs 1000000 :limit 90
                       :quantum-circuits (one-quantum-circuit (lambda (count) (first (fouriers count)))))
        (make-instance 'samples-workload
                       :name :fourier :task :million-samples :sizes '(32 48) :runs 1000 :limit 90
                       :quantum-circuits (one-quantum-circuit (lambda (count) (first (fouriers count)))))
        (make-instance 'quantum-register-workload
                       :name :ghz-chain :sizes '(100 1000 10000)
                       :quantum-circuits (one-quantum-circuit #'ghz-chain))
        (make-instance 'quantum-register-workload
                       :name :clifford :sizes (evens 4 30) :quantum-circuits (drawn #'clifford-gate 6))
        (make-instance 'quantum-register-workload
                       :name :turns-shallow :sizes (evens 4 30) :quantum-circuits (drawn #'turn-gate 6))
        (make-instance 'quantum-register-workload
                       :name :turns-deep :sizes (loop for size from 3 to 20 collect size)
                       :quantum-circuits (drawn #'turn-gate 20))
        (make-instance 'quantum-register-workload
                       :name :turns-deep-amplitudes :encoding 'flat-basis
                       :sizes '(3 4 5 6 7 8 10 12 14 16 18 20)
                       :quantum-circuits (drawn #'turn-gate 20))))

(defun photonic-workloads ()
  "The kinds of work for photons, or none when the photonic back end can't be loaded."
  (handler-case
      (progn
        (handler-bind ((warning #'muffle-warning))
          (let ((*standard-output* (make-broadcast-stream)))
            (asdf:load-system "open-blackfire/back-ends/photonic")))
        (list (make-instance 'sample-workload :name :photon-sample :sizes '(4 8 12 16 20))
              (make-instance 'distribution-workload :name :photon-exact :sizes '(2 3 4 5 6))
              (make-instance 'boson-workload :name :boson-sampling :sizes '(5 10 15 20 25))))
    (error (condition)
      (format t "The photonic back end can't be loaded, so it is left out: ~A~%" condition)
      '())))

(defun workloads ()
  "All the kinds of work, in the order of a run."
  (append (quantum-register-workloads) (photonic-workloads)))

;;; The run

(defun duration (seconds)
  "SECONDS in a readable unit."
  (cond ((< seconds 1d-3) (format nil "~,1F us" (* 1d6 seconds)))
        ((< seconds 1) (format nil "~,2F ms" (* 1d3 seconds)))
        (t (format nil "~,2F s" seconds))))

(defun report (facts)
  "Print one line on the result FACTS."
  (format t "~(~20A~) ~5D qubits, #~D: " (getf facts :workload) (getf facts :qubits)
          (getf facts :trial))
  (if (getf facts :stopped)
      (format t "stopped, ~A" (case (getf facts :stopped)
                                (:time (format nil "more than ~D s" (getf facts :limit)))
                                (:memory "too much memory")
                                (t (getf facts :stopped))))
      (format t "~10@A (~A to ~A)~@[, largest cut ~D~]~@[, state ~{~D/~D~^ ~}~]"
              (duration (getf facts :median)) (duration (getf facts :least))
              (duration (getf facts :greatest)) (getf facts :largest-cut)
              (getf facts :fingerprint)))
  (terpri)
  (finish-output))

(defun write-record (record)
  "Write the property list RECORD on a line of its own to *RESULTS*, at once."
  (with-standard-io-syntax
    (let ((*print-readably* nil))
      (write record :stream *results* :pretty nil)))
  (terpri *results*)
  (finish-output *results*))

(defun trial-outcome (workload size trial)
  "The times and the findings of TRIAL, or :STOPPED with the reason and the limit."
  (handler-case (multiple-value-bind (times result) (time-trial trial)
                  (append times (findings workload size result)))
    (out-of-bounds (condition)
      (list :stopped (out-of-bounds-reason condition) :limit (workload-limit workload)))
    (storage-condition () (list :stopped :memory))
    (error (condition) (list :stopped (first-line (princ-to-string condition))))))

(defun time-size (workload size)
  "The results of the trials of WORKLOAD on SIZE qubits, a list of property lists. The last
has :STOPPED in place of a time when a limit was passed."
  (loop for trial in (trials workload size)
        for number from 1
        for facts = (list* :workload (workload-name workload) :task (workload-task workload)
                           :qubits size :trial number
                           (trial-outcome workload size trial))
        do (report facts)
           (write-record facts)
        collect facts
        until (getf facts :stopped)))

(defun time-workload (workload start)
  "Time WORKLOAD at each size, until a limit is passed. START is when the run began."
  (let ((*call-limit* (workload-limit workload)) (times '()))
    (loop for size in (workload-sizes workload)
          for results = (time-size workload size)
          until (or (getf (first (last results)) :stopped)
                    (> (seconds-since start) *run-limit*)
                    (progn (push (getf (first results) :median) times)
                           (too-long-p workload times))))))

(defun heading ()
  "The property list on what is timed, where and when."
  (append (list :benchmark *benchmark-number*
                :date (timestamp)
                :lisp (list (lisp-implementation-type) (lisp-version))
                :fixnum-bits (integer-length most-positive-fixnum)
                :libraries (remove nil (mapcar #'library
                                               '("open-blackfire" "hyperlattices"
                                                 "cl-photonic" "cl-isaac"))))
          (machine)))

(defun result-file (heading folder)
  "A new name in FOLDER for the results under HEADING."
  (merge-pathnames (format nil "~A-~(~A~).sexp"
                           (remove #\: (getf heading :date))
                           (remove-if-not #'alphanumericp (first (getf heading :lisp))))
                   folder))

(defun results-folder ()
  "The folder of the results in this checkout."
  (asdf:system-relative-pathname "open-blackfire" "benchmarks/results/"))

(defun run-benchmark (&key (workloads (workloads)) (folder (results-folder)))
  "Time each of WORKLOADS, print each result as it comes, and write it to a new file in
FOLDER. Last comes what happens along each kind of quantum circuit. Returns the file."
  (let* ((start (get-internal-real-time))
         (heading (heading))
         (file (result-file heading folder)))
    (format t "~&~{~S ~S~%~}~%" heading)
    (finish-output)
    ;; Appending writes to the file itself, so a run that is stopped keeps its results.
    (with-open-file (*results* (ensure-directories-exist file)
                               :direction :output :if-exists :append :if-does-not-exist :create)
      (write-record heading)
      (dolist (workload workloads)
        (time-workload workload start)))
    ;; Not every Lisp reads a file while it is being written, so it was closed.
    (let ((records (rest (read-records file))))
      (with-open-file (*results* file :direction :output :if-exists :append)
        (write-courses workloads records)))
    (format t "~%Took ~D s. The results are in benchmarks/results/~A.~%"
            (round (seconds-since start)) (file-namestring file))
    (finish-output)
    file))
