;;;; benchmarks/pairs.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Two versions timed in turn on one machine, and what changed from one to the other.
;;;;
;;;; Unchanged code can take half as long or twice as long an hour later, on a machine that others
;;;; use too. So for each kind of work the older version, the newer one and the newer one once more
;;;; are timed within minutes, each in a Lisp of its own. How far the newer version's two times lie
;;;; apart is the band in which nothing is called a change.

(in-package #:blackfire/benchmarks)

;;; What changed

(defun size-key (record)
  "The quantum circuit, the task and the number of qubits of RECORD, a list."
  (list (getf record :workload) (getf record :task) (getf record :qubits)))

(defun run-keys (run)
  "The SIZE-KEY of each record of RUN that has one, once each and in order."
  (remove-duplicates (mapcar #'size-key (remove-if-not (lambda (record) (getf record :workload))
                                                       (rest run)))
                     :test #'equal :from-end t))

(defun changes (old new)
  "What became of each time from the run OLD to the run NEW: a list of lists of a quantum circuit, a
task, a number of qubits, and the new time over the old. Sizes that one of them did not finish are
left out."
  (loop for (quantum-circuit task qubits) in (run-keys new)
        for before = (run-time old quantum-circuit task qubits)
        for after = (run-time new quantum-circuit task qubits)
        when (and (realp before) (realp after))
          collect (list quantum-circuit task qubits (/ after before))))

(defun band (new again)
  "The factor B such that every time of the same version in the runs NEW and AGAIN is between 1/B
and B times the other."
  (loop for (nil nil nil ratio) in (changes new again)
        maximize (max ratio (/ ratio)) into widest
        finally (return (or widest 1))))

(defun slower (old new band)
  "Those of the CHANGES from the run OLD to the run NEW that are slower by more than the factor
BAND."
  (remove-if-not (lambda (change) (> (fourth change) band)) (changes old new)))

(defun confirmed (slower second-changes band)
  "Those of the changes SLOWER that are slower than BAND among SECOND-CHANGES too."
  (remove-if-not (lambda (change)
                   (let ((second (find (subseq change 0 3) second-changes
                                       :test #'equal :key (lambda (other) (subseq other 0 3)))))
                     (and second (> (fourth second) band))))
                 slower))

(defun read-pair (folder)
  "The runs of the pair in FOLDER: a property list with :OLD, :NEW, :AGAIN, and, when some work was
timed a second time, :OLD-2 and :NEW-2. Records of quantum circuits that have changed since are left
out."
  (loop for key in '(:old :new :again :old-2 :new-2)
        for file = (merge-pathnames (format nil "~(~A~).sexp" key) folder)
        when (probe-file file)
          append (list key (comparable-run (read-records file)))))

(defun read-pairs (folder)
  "The pairs in the folder pairs/ of FOLDER, the oldest first."
  (sort (mapcar #'read-pair (directory-folders (merge-pathnames "pairs/" folder)))
        #'string< :key (lambda (pair) (getf (first (getf pair :new)) :date))))

(defun directory-folders (folder)
  "The folders in FOLDER, or none when there is no FOLDER."
  (and (uiop:directory-exists-p folder) (uiop:subdirectories folder)))

(defun pair-slowdowns (pair)
  "The changes in PAIR that are slower than its band both times."
  (let ((band (band (getf pair :new) (getf pair :again))))
    (confirmed (slower (getf pair :old) (getf pair :new) band)
               (and (getf pair :old-2) (changes (getf pair :old-2) (getf pair :new-2)))
               band)))

;;; The run

(defun lisp-command (script)
  "The command, a list of strings, that starts this Lisp anew and loads SCRIPT."
  #+sbcl (list sb-ext:*runtime-pathname* "--dynamic-space-size" "4GB" "--non-interactive"
               "--no-userinit" "--load" (uiop:native-namestring script))
  #-sbcl (error "Pairs of runs are timed in SBCL, and this is not SBCL: ~A can't be started."
                script))

(defun library-folders (first)
  "The folders in FIRST, a list, and then those that this Lisp has the benchmark's libraries from."
  (append first
          (loop for name in '("open-blackfire" "hyperlattices" "cl-photonic" "cl-isaac")
                for system = (asdf:find-system name nil)
                when system collect (asdf:system-source-directory system))))

(defun time-once (work folders)
  "The records of a run of WORK, a string such as GHZ/SAMPLE, with the libraries in FOLDERS, in a
Lisp of its own. The list is empty when that version has no such work."
  (uiop:with-temporary-file (:pathname name)
    (let ((results (merge-pathnames
                    (make-pathname :directory (list :relative (pathname-name name))
                                   :name nil :type nil)
                    (uiop:pathname-directory-pathname name))))
      (ensure-directories-exist results)
      (unwind-protect
           (progn
             ;; ASDF looks in the last folder that was pushed first, so the list goes in backwards.
             (setf (uiop:getenv "BLACKFIRE_FOLDERS")
                   (format nil (concatenate 'string "~{~A~^" (string (uiop:inter-directory-separator)) "~}")
                           (mapcar #'uiop:native-namestring (reverse folders)))
                   (uiop:getenv "BLACKFIRE_WORK") work
                   (uiop:getenv "BLACKFIRE_RESULTS") (uiop:native-namestring results))
             (uiop:run-program (lisp-command (benchmarks-file "one.lisp"))
                               :output *standard-output* :error-output *standard-output*)
             (loop for file in (uiop:directory-files results "*.sexp")
                   append (read-records file)))
        (uiop:delete-directory-tree results :validate t)))))

(defun append-records (records file)
  "Add RECORDS, a heading and what follows it, to FILE, without the heading when it has one."
  (let ((headed (probe-file file)))
    (with-open-file (*results* (ensure-directories-exist file)
                               :direction :output :if-exists :append :if-does-not-exist :create)
      (dolist (record (if headed (rest records) records))
        (write-record record)))))

(defun time-in-turn (work sides folder)
  "Time WORK once for each of SIDES, a list of conses of a name and the folders of its libraries,
and add the results to the file of that name in FOLDER."
  (loop for (name . folders) in sides
        do (format t "~&~%~A, ~(~A~)~%" work name)
           (finish-output)
           (let ((records (time-once work folders)))
             (when records
               (append-records records (merge-pathnames (format nil "~(~A~).sexp" name) folder))))))

(defun work-name (workload)
  "The name and the task of WORKLOAD, a string such as GHZ/SAMPLE."
  (format nil "~A/~A" (workload-name workload) (workload-task workload)))

(defun run-pair (older &key (works (remove-duplicates (mapcar #'work-name (workloads))
                                                      :test #'string= :from-end t))
                         (results (results-folder)))
  "Time each of WORKS with the libraries in the folders OLDER, a list with a checkout of an earlier
version of open-blackfire and of what it needed, and with this one, in turn. What came out slower is
timed in turn once more. Returns the folder of the pair, in the folder pairs/ of RESULTS."
  (let* ((old (library-folders older))
         (new (library-folders '()))
         (folder (merge-pathnames (format nil "pairs/~A/" (remove #\: (timestamp))) results)))
    (dolist (work works)
      (time-in-turn work (list (cons :old old) (cons :new new) (cons :again new)) folder))
    (let* ((pair (read-pair folder))
           (band (band (getf pair :new) (getf pair :again)))
           (slower (slower (getf pair :old) (getf pair :new) band)))
      (dolist (work (remove-duplicates (loop for (quantum-circuit task) in slower
                                             collect (format nil "~A/~A" quantum-circuit task))
                                       :test #'string= :from-end t))
        (time-in-turn work (list (cons :old-2 old) (cons :new-2 new)) folder))
      (format t "~&~%Unchanged code moved by up to ~,2F. Slower by more than that, both times:~%~:[none~;~:*~{~{~A/~A on ~D qubits, ~,2F times as long~}~^~%~}~]~%"
              band (pair-slowdowns (read-pair folder))))
    folder))
