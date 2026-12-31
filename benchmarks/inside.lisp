;;;; benchmarks/inside.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Where the time goes: along a quantum circuit, and in which functions.

(in-package #:blackfire/benchmarks)

;;; Along a quantum circuit

(defun tenths (quantum-circuit)
  "The list QUANTUM-CIRCUIT in ten parts in order, whose lengths differ by at most one."
  (let ((length (length quantum-circuit)))
    (loop for tenth below 10
          collect (subseq quantum-circuit (floor (* tenth length) 10) (floor (* (1+ tenth) length) 10)))))

(defun timed-tenths (count parts encoding)
  "A new quantum register of COUNT qubits in ENCODING after PARTS, the TENTHS of a quantum circuit,
and as a second value the seconds that each part took."
  (let ((quantum-register (make-quantum-register count :encoding encoding)))
    (values quantum-register
            (loop for part in parts
                  collect (let ((start (get-internal-real-time)))
                            (run-quantum-circuit quantum-register part)
                            (seconds-since start))))))

(defun mean-tenths (count parts encoding least)
  "The mean of the seconds that TIMED-TENTHS gives for each part, over as many turns as fill LEAST
seconds, but at least one. A clock that ticks slowly is then right on average."
  (loop with start = (get-internal-real-time)
        with sums = (mapcar (constantly 0) parts)
        for turns from 1
        do (setf sums (mapcar #'+ sums (nth-value 1 (timed-tenths count parts encoding))))
        until (>= (seconds-since start) least)
        finally (return (mapcar (lambda (sum) (/ sum turns)) sums))))

(defun course (count quantum-circuit &optional (encoding 'tensor-train) (least 1))
  "What happens to a quantum register of COUNT qubits in ENCODING along QUANTUM-CIRCUIT: for each
tenth of the quantum circuit a list of the seconds that it takes, the LARGEST-CUT after it, and the
octets of the state after it. The times are MEAN-TENTHS over LEAST seconds. The cuts and octets are
looked up in a pass of their own."
  (let* ((parts (tenths quantum-circuit))
         (seconds (mean-tenths count parts encoding least))
         (quantum-register (make-quantum-register count :encoding encoding)))
    (loop for part in parts for time in seconds
          do (run-quantum-circuit quantum-register part)
          collect (let ((space (quantum-register-hyperlattice quantum-register)))
                    (list time (largest-cut space encoding) (state-size space))))))

(defun largest-finished (workload records)
  "The largest number of qubits on which every trial of WORKLOAD in RECORDS was finished, or NIL."
  (loop for size in (workload-sizes workload)
        for time = (run-time (cons '() records) (workload-name workload) (workload-task workload)
                             size)
        while (realp time)
        maximize size))

(defun slowest-trial (workload size records)
  "The number of the trial of WORKLOAD on SIZE qubits that took longest in RECORDS."
  (let ((slowest nil))
    (dolist (record records (getf slowest :trial))
      (when (and (equal (size-key record)
                        (list (workload-name workload) (workload-task workload) size))
                 (or (null slowest) (> (getf record :median) (getf slowest :median))))
        (setf slowest record)))))

(defun one-of-each-kind (workloads)
  "The first of WORKLOADS with each name that is quantum circuits on the quantum register and not
runs of them."
  (remove-duplicates (remove 'quantum-register-workload workloads :key #'type-of :test-not #'eq)
                     :key #'workload-name :from-end t))

(defun course-record (workload records)
  "The property list on the COURSE of WORKLOAD on the most qubits that it finished in RECORDS, for
the trial that took longest there, or NIL when there is none of ten gates or more."
  (let ((size (largest-finished workload records)))
    (when size
      (let* ((trial (slowest-trial workload size records))
             (quantum-circuit (elt (funcall (workload-quantum-circuits workload) size) (1- trial))))
        (when (>= (length quantum-circuit) 10)
          (list :course (workload-name workload) :qubits size :trial trial
                :tenths (course size quantum-circuit (workload-encoding workload))))))))

(defun write-courses (workloads records)
  "Write the COURSE-RECORD of each kind of quantum circuit among WORKLOADS to *RESULTS*. RECORDS are
the results so far."
  (dolist (workload (one-of-each-kind workloads))
    (let ((record (course-record workload records)))
      (when record
        (format t "along a quantum circuit: ~(~A~) on ~D qubits~%" (workload-name workload)
                (getf record :qubits))
        (finish-output)
        (write-record record)))))

;;; In which functions

(defun profile-line (line)
  "The name of the function in LINE, a line of the flat report of SBCL's profiler, and as a second
value the percentage of the time that was spent in the function itself, or NIL when LINE is about no
function. Such a line has a number, four pairs of a count and a percentage, of which the third may
be split otherwise, a dash or a count of calls, and the name."
  (let ((words (remove "" (uiop:split-string line :separator " ") :test #'string=)))
    (when (and (> (length words) 8)
               (every #'digit-char-p (first words))
               (every #'digit-char-p (second words)))
      (values (format nil "~{~A~^ ~}" (nthcdr 8 words))
              (let ((dot (position #\. (third words))))
                (if dot
                    (+ (parse-integer (third words) :end dot)
                       (/ (parse-integer (third words) :start (1+ dot))
                          (expt 10 (- (length (third words)) dot 1))))
                    (parse-integer (third words))))))))

(defun profile (function seconds)
  "The ten functions in which the most time was spent while FUNCTION was called again and again for
SECONDS: a list of lists of a name and a percentage of the time. It needs SBCL's profiler."
  #+sbcl (require :sb-sprof)
  #-sbcl (error "The profile is taken with SBCL's profiler, and this is not SBCL.")
  (flet ((profiler (name &rest arguments)
           (apply #'uiop:symbol-call "SB-SPROF" name arguments)))
    (profiler "RESET")
    (profiler "START-PROFILING" :max-samples 100000 :sample-interval 0.002 :mode :cpu)
    (unwind-protect
         (loop with start = (get-internal-real-time)
               do (funcall function)
               while (< (seconds-since start) seconds))
      (profiler "STOP-PROFILING"))
    (with-input-from-string (report (with-output-to-string (stream)
                                      (profiler "REPORT" :type :flat :max 24 :stream stream)))
      (loop for line = (read-line report nil)
            while line
            for (name percentage) = (multiple-value-list (profile-line line))
            when (and name (< (length functions) 10))
              collect (list name percentage) into functions
            finally (return functions)))))

(defun profile-workloads (records &key (seconds 3) (workloads (quantum-register-workloads))
                                       (folder (merge-pathnames "profiles/" (results-folder))))
  "Take the PROFILE of each kind of quantum circuit among WORKLOADS on the most qubits that it
finished in RECORDS, for the trial that took longest there, and write them to a new file in FOLDER.
Returns the file."
  (let* ((heading (heading)) (file (result-file heading folder)))
    (with-open-file (*results* (ensure-directories-exist file)
                               :direction :output :if-exists :append :if-does-not-exist :create)
      (write-record heading)
      (dolist (workload (one-of-each-kind workloads) file)
        (let ((size (largest-finished workload records)))
          (when size
            (let ((trial (slowest-trial workload size records)))
              (format t "profile: ~(~A~) on ~D qubits~%" (workload-name workload) size)
              (finish-output)
              (write-record
               (list :profile (workload-name workload) :task (workload-task workload)
                     :qubits size :trial trial
                     :functions (profile (elt (trials workload size) (1- trial)) seconds))))))))))

(defun profile-last-run ()
  "PROFILE-WORKLOADS with the records of the last run in results/ of the version that is loaded."
  (let* ((version (asdf:component-version (asdf:find-system "open-blackfire")))
         (run (find version (read-runs (results-folder)) :key #'run-version :test #'equal
                                                         :from-end t)))
    (unless run
      (error "There is no run of version ~A in ~A." version (results-folder)))
    (profile-workloads (rest run))))
