;;;; benchmarks/comparison.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Writes benchmarks/comparison.md from the results in benchmarks/results/ and the figures
;;;; in benchmarks/published.sexp.
;;;;
;;;; A record is a property list. A run is the list of the records of one file of results,
;;;; its heading first.

(in-package #:blackfire/benchmarks)

(defparameter *titles*
  '((:ghz . "GHZ states, every CNOT from the first qubit")
    (:ghz-chain . "GHZ states, each CNOT from the qubit before")
    (:ghz-unknown-order . "GHZ states, the order of the gates not known")
    (:bernstein-vazirani . "Bernstein-Vazirani, a hidden string of 1s")
    (:clifford . "Drawn Clifford quantum circuits, 6 gates for each qubit")
    (:turns-shallow . "Drawn quantum circuits with turns, 6 gates for each qubit")
    (:turns-deep . "Drawn quantum circuits with turns, 20 gates for each qubit")
    (:turns-deep-amplitudes . "Drawn quantum circuits with turns, 20 gates for each qubit, every amplitude kept")
    (:linear-network . "Linear networks of Z, CZ and CCZ gates, 7-local")
    (:fourier . "Fourier transform of a basis state")
    (:google-5 . "Google's random quantum circuits, the first 5 cycles")
    (:google-10 . "Google's random quantum circuits, 10 cycles")
    (:photon-sample . "Photonic back end, one sample")
    (:photon-exact . "Photonic back end, exact distribution")
    (:boson-sampling . "Boson sampling, one photon in each mode"))
  "What each quantum circuit is called on the page.")

(defparameter *tasks*
  '((:state . "the final state")
    (:amplitude . "the state, then the amplitude or probability of all zeros")
    (:sample . "one sample of every qubit or photon")
    (:distribution . "the probability of every outcome")
    (:thousand-samples . "1,000 samples")
    (:million-samples . "1,000,000 samples, without the quantum circuit")
    (:noisy-runs . "30,000 noisy runs"))
  "What each task is called on the page.")

(defparameter *run-counts*
  '((:thousand-samples . 1000)
    (:million-samples . 1000000)
    (:noisy-runs . 30000))
  "The number of runs in a published time of each task that has many.")

(defparameter *means*
  '(:linear-network :google-5 :google-10)
  "The quantum circuits whose published time is the mean over several, so that ours has to be one
too. The time on any other quantum circuit is the median.")

(defparameter *stand-ins*
  '((:ghz-unknown-order . :ghz))
  "The quantum circuits that the page compares with a published one whose gates are not all known.")

(defun title-of (keyword titles)
  "What the association list TITLES calls KEYWORD, or its name in lower case."
  (or (cdr (assoc keyword titles))
      (substitute #\Space #\- (string-downcase keyword))))

;;; Reading

(defun comparable-run (run)
  "RUN without the records of quantum circuits that have changed since, as *LAST-CHANGES* says."
  (let ((number (getf (first run) :benchmark)))
    (cons (first run)
          (remove-if (lambda (record) (< number (last-change (getf record :workload))))
                     (rest run)))))

(defun read-runs (folder)
  "The runs in the files of FOLDER, the oldest first, and of each pair of runs in its folder pairs/
the one of the newer version. Records that can't be compared with today's are left out, and so are
runs with none left."
  (sort (loop for file in (append (directory (merge-pathnames "*.sexp" folder))
                                  (directory (merge-pathnames "pairs/*/new.sexp" folder)))
              for run = (comparable-run (read-records file))
              when (rest run) collect run)
        #'string< :key (lambda (run) (getf (first run) :date))))

;;; Runs

(defun run-lisp (run)
  "The name of the Lisp of RUN."
  (first (getf (first run) :lisp)))

(defun library-version (run library)
  "The version of LIBRARY, a string, that RUN used."
  (second (assoc library (getf (first run) :libraries) :test #'string=)))

(defun run-version (run)
  "The version of open-blackfire that RUN timed."
  (library-version run "open-blackfire"))

(defun run-place (run)
  "A list of the processor and the Lisp of RUN. Times are compared from version to version
only where it is the same."
  (list (getf (first run) :processor) (run-lisp run)))

(defun places (runs)
  "Each place of RUNS once, in the order they first appear."
  (remove-duplicates (mapcar #'run-place runs) :test #'equal :from-end t))

(defun runs-at (place runs)
  "Those of RUNS at PLACE, in the same order."
  (remove place runs :key #'run-place :test-not #'equal))

(defun latest-runs (runs)
  "The last of RUNS at each place."
  (mapcar (lambda (place) (first (last (runs-at place runs)))) (places runs)))

(defun median (numbers)
  "The middle one of NUMBERS, the greater of two."
  (elt (sort (copy-list numbers) #'<) (floor (length numbers) 2)))

(defun mean (numbers)
  "The mean of NUMBERS."
  (/ (reduce #'+ numbers) (length numbers)))

(defun scaled-time (record)
  "The median seconds of RECORD. When its task has many runs and only some were timed, it is
multiplied to give the time of all."
  (* (getf record :median)
     (/ (or (cdr (assoc (getf record :task) *run-counts*)) 1)
        (getf record :runs 1))))

(defun run-time (run quantum-circuit task qubits)
  "The seconds that RUN gives to TASK on QUANTUM-CIRCUIT with QUBITS qubits: the median over its
trials, or the mean when QUANTUM-CIRCUIT is one of *MEANS*, a string when one of them was stopped,
or NIL when there is none."
  (let* ((records (remove-if-not (lambda (record)
                                   (and (eq quantum-circuit (getf record :workload))
                                        (eq task (getf record :task))
                                        (eql qubits (getf record :qubits))))
                                 (rest run)))
         (stopped (find-if (lambda (record) (getf record :stopped)) records)))
    (cond ((null records) nil)
          ((null stopped)
           (let ((times (mapcar #'scaled-time records)))
             (if (member quantum-circuit *means*) (mean times) (median times))))
          ((eq :time (getf stopped :stopped)) (format nil ">~D" (getf stopped :limit)))
          (t "stopped"))))

;;; Formatting

(defun two-digits (seconds)
  "The positive number SECONDS as a decimal of two significant digits."
  (let ((exact (rational seconds)))
    (if (>= exact 995/100)
        (let ((unit (loop for unit = 1 then (* 10 unit)
                          until (< (/ exact unit) 995/10)
                          finally (return unit))))
          (format nil "~D" (* unit (round exact unit))))
        (let ((places (loop for places from 1
                            until (>= (* exact (expt 10 places)) 995/100)
                            finally (return places))))
          (decimal (round (* exact (expt 10 places))) places)))))

(defun decimal (integer places)
  "INTEGER over 10^PLACES as a decimal."
  (multiple-value-bind (whole rest) (floor integer (expt 10 places))
    (format nil "~D.~V,'0D" whole places rest)))

(defun published-digits (seconds)
  "SECONDS of a published figure, with the digits it was published with."
  (if (floatp seconds)
      (string-right-trim "." (format nil "~F" seconds))
      (princ-to-string seconds)))

(defun cell (seconds format)
  "What a table shows for SECONDS: nothing for NIL, a string as it is, and else what the
function FORMAT makes of it."
  (cond ((null seconds) "")
        ((stringp seconds) seconds)
        (t (funcall format seconds))))

(defun run-number (run runs)
  "The number of RUN on the page: its place in RUNS, from 1."
  (1+ (position run runs)))

(defun row (cells)
  "The line of a Markdown table with CELLS."
  (format nil "| ~{~A~^ | ~} |" cells))

(defun table (headings rows)
  "The lines of a Markdown table with HEADINGS and ROWS, lists of strings. The names of
quantum circuits and tasks start on the left, and numbers end on the right."
  (list* (row headings)
         (row (mapcar (lambda (heading) (if (member heading '("Quantum circuit" "Task") :test #'string=) "---" "---:")) headings))
         (mapcar #'row rows)))

;;; The page

(defun series (published)
  "Those records of PUBLISHED that hold the times of a simulator."
  (remove-if-not (lambda (record) (getf record :simulator)) published))

(defun series-key (series)
  "The quantum circuit and the task of SERIES, a list."
  (list (getf series :quantum-circuit) (getf series :task)))

(defun sizes-of (quantum-circuit task published runs)
  "The numbers of qubits that RUNS or the series PUBLISHED have for TASK on QUANTUM-CIRCUIT, in
increasing order."
  (sort (remove-duplicates
         (append (loop for one in published append (mapcar #'first (getf one :times)))
                 (loop for run in runs
                       append (loop for record in (rest run)
                                    when (and (eq quantum-circuit (getf record :workload))
                                              (eq task (getf record :task)))
                                      collect (getf record :qubits)))))
        #'<))

(defun our-numbers (quantum-circuit)
  "How our times on QUANTUM-CIRCUIT are computed, in words. The quantum register is exact, but the
turns of a Fourier transform are not. cl-photonic, which is under the photonic back end too, works
in double-floats."
  (case quantum-circuit
    ((:boson-sampling :photon-sample :photon-exact) "floating point")
    (:fourier "turns to 1e-10")
    (t "exact")))

(defun run-heading (run quantum-circuit number)
  "The heading of the column of RUN, which has NUMBER on the page, for QUANTUM-CIRCUIT. Boson
sampling is timed in cl-photonic alone."
  (let ((library (if (eq :boson-sampling quantum-circuit) "cl-photonic" "open-blackfire")))
    (format nil "**~A ~A**, ~A, ~A, run ~D" library (library-version run library)
            (our-numbers quantum-circuit) (run-lisp run) number)))

(defun published-heading (series)
  "The heading of the column of SERIES."
  (format nil "~A, ~A" (getf series :simulator)
          (ecase (getf series :numbers)
            (:exact "exact")
            (:floating-point "floating point")
            (:unknown "arithmetic not checked"))))

(defun source-line (series)
  "The line that says where SERIES come from, all from one source."
  (format nil "- ~{~A~^, ~}: ~A of [~(~A~)](#~(~A~))."
          (mapcar (lambda (one) (getf one :simulator)) series)
          (getf (first series) :place) (getf (first series) :from) (getf (first series) :from)))

(defun remarks (quantum-circuit task runs)
  "The lines on how the times of RUNS for TASK stand in for the published ones on QUANTUM-CIRCUIT."
  (append
   (when (assoc quantum-circuit *stand-ins*)
     (list "- open-blackfire ran the quantum circuit with every CNOT from the first qubit."))
   (when (eq :fourier quantum-circuit)
     (list "- open-blackfire takes the simplest exact turns within 1e-10 radians, and all else is exact. On 64 qubits no probability is off by more than 1e-7. Turns by a half and a quarter of pi are exact."
           "- The basis states are drawn, three for each size, and one for samples."))
   (when (member quantum-circuit *means*)
     (list "- Every time is the mean over the same ten quantum circuits, less those that a remark leaves out."))
   (loop for (version timed together)
           in (remove-duplicates
               (loop for run in runs
                     append (loop for record in (rest run)
                                  when (and (eq task (getf record :task))
                                            (getf record :runs))
                                    collect (list (run-version run)
                                                  (getf record :runs)
                                                  (getf record :together))))
               :test #'equal :from-end t)
         for all = (cdr (assoc task *run-counts*))
         when all
           collect (cond
                     ((eq :million-samples task)
                      (format nil "- open-blackfire ~A's time is that of ~:D samples in one call~[~;~:;, times ~:*~:D~], on one thread, from a state that was made before the clock started."
                              version timed (/ all timed)))
                     (together
                       (format nil "- open-blackfire ~A's time is that of all ~:D run~:P in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end."
                               version timed))
                     (t (format nil "- open-blackfire ~A's time is that of ~:D run~:P, times ~:D. Each run starts from a new quantum register, measures every qubit and uses one thread."
                               version timed (/ all timed)))))))

(defun section (key published runs)
  "The lines of the section on KEY, a list of a quantum circuit and a task: a table with a column
for the last of RUNS at each place, and for each series of PUBLISHED on it."
  (destructuring-bind (quantum-circuit task) key
    (let* ((columns (remove-if-not (lambda (one) (equal key (series-key one))) published))
           (our-quantum-circuit (or (cdr (assoc quantum-circuit *stand-ins*)) quantum-circuit))
           (ours (remove-if-not (lambda (run) (sizes-of our-quantum-circuit task '() (list run)))
                                (latest-runs runs))))
      (append
       (list (format nil "### ~A: ~A" (title-of quantum-circuit *titles*) (title-of task *tasks*)) "")
       (table (append (list "Qubits")
                      (mapcar (lambda (run) (run-heading run quantum-circuit (run-number run runs))) ours)
                      (mapcar #'published-heading columns))
              (loop for size in (sizes-of our-quantum-circuit task columns ours)
                    collect (append (list (format nil "~:D" size))
                                    (mapcar (lambda (run)
                                              (cell (run-time run our-quantum-circuit task size) #'two-digits))
                                            ours)
                                    (mapcar (lambda (one)
                                              (cell (second (assoc size (getf one :times)))
                                                    #'published-digits))
                                            columns))))
       (unless ours (list "" "open-blackfire has not been timed on this yet."))
       (list "")
       (when ours (remarks quantum-circuit task ours))
       (loop for source in (remove-duplicates (mapcar (lambda (one) (getf one :from)) columns)
                                              :from-end t)
             collect (source-line (remove source columns
                                          :key (lambda (one) (getf one :from)) :test-not #'eq)))
       (list "")))))

(defun version-table (place all)
  "The lines on every version that the runs ALL timed at PLACE: one column for each run."
  (let ((runs (runs-at place all)))
    (append
     (list (format nil "### ~A, ~A" (second place) (or (first place) "processor not known")) "")
     (table (list* "Qubits" "Quantum circuit" "Task"
                   (mapcar (lambda (run)
                             (format nil "~A, run ~D" (run-version run)
                                     (run-number run all)))
                           runs))
            (loop for (quantum-circuit task size)
                    in (remove-duplicates
                        (loop for run in runs
                              append (loop for (quantum-circuit task size) in (run-keys run)
                                           collect (list quantum-circuit task size)))
                        :test #'equal :from-end t)
                  collect (list* (format nil "~:D" size)
                                 (title-of quantum-circuit *titles*)
                                 (title-of task *tasks*)
                                 (mapcar (lambda (run)
                                           (cell (run-time run quantum-circuit task size) #'two-digits))
                                         runs))))
     (list ""))))

(defun run-line (number run)
  "The line on the machine and the libraries of RUN, which has NUMBER on the page."
  (destructuring-bind (&key date lisp libraries processor memory system &allow-other-keys)
      (first run)
    (format nil "~D. ~A: ~{~A ~A~}, ~{~A~^, ~}~{; ~A~}." number date lisp
            (remove nil (list processor memory system))
            (loop for (name version commit changed) in libraries
                  collect (format nil "~A ~A~@[ (~A~@[, changed~])~]" name version
                                  (and commit (subseq commit 0 7)) changed)))))

(defun source-lines (source)
  "The lines on SOURCE, a record of the published figures."
  (destructuring-bind (&key ((:source name)) title authors url read published processor threads
                         note)
      source
    (list (format nil "### ~(~A~)" name)
          ""
          (format nil "~A, *~A*, ~A." authors title url)
          ""
          (format nil "- Read: ~A." read)
          (format nil "- Published: ~A." published)
          (format nil "- Machine: ~A." (or processor "not stated"))
          (format nil "- Threads: ~A." (or threads "not stated for every figure"))
          (format nil "- ~A" note)
          "")))

(defun comparison (published runs)
  "The lines of the page that compares RUNS, the oldest first, with the records PUBLISHED."
  (let ((series (series published)))
    (append
     (list "# open-blackfire and published simulators"
           ""
           "Written by `benchmarks/compare.lisp`, so change the data and not this page."
           "[README.md](./README.md) says how to read it. All times are in seconds."
           ""
           "## Published quantum circuits"
           "")
     (loop for key in (remove-duplicates (mapcar #'series-key series) :test #'equal :from-end t)
           append (section key series runs))
     (list "## Every quantum circuit, version by version" "")
     (loop for place in (places runs) append (version-table place runs))
     (list "## The runs" "")
     (loop for run in runs for number from 1 collect (run-line number run))
     (list "" "## The sources" "")
     (loop for record in published when (getf record :source) append (source-lines record)))))

(defun write-comparison (&key (published (benchmarks-file "published.sexp"))
                           (folder (results-folder))
                           (page (benchmarks-file "comparison.md")))
  "Write the page of COMPARISON to the file PAGE from the figures in the file PUBLISHED and the
results in FOLDER. Returns PAGE."
  (let ((lines (comparison (read-records published) (read-runs folder))))
    (with-open-file (stream page :direction :output :if-exists :supersede)
      (dolist (line lines page)
        (write-line line stream)))))
