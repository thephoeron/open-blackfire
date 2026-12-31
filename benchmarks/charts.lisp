;;;; benchmarks/charts.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The charts: which times they show, and how. Each chart is an instance of CHART with a table of
;;;; the same numbers, so that nothing can be read from a color or a height alone.

(in-package #:blackfire/benchmarks)

(defclass chart ()
  ((name :initarg :name :reader chart-name
         :documentation "The name of its file without the type, a string.")
   (title :initarg :title :reader chart-title
          :documentation "What it shows, a string.")
   (height :initarg :height :reader chart-height
           :documentation "Its height in pixels.")
   (draw :initarg :draw :reader chart-draw
         :documentation "A function of no arguments that draws it.")
   (rows-speak :initarg :rows-speak :initform nil :reader chart-rows-speak
               :documentation "True when a mark says its text in its row and not below the chart.")
   (headings :initarg :headings :reader chart-headings
             :documentation "The headings of its table, a list of strings.")
   (rows :initarg :rows :reader chart-rows
         :documentation "The rows of its table, lists of strings."))
  (:documentation "A chart and the table of its numbers."))

(defparameter *chart-width* 500
  "The width of every chart in pixels, that of the text on the site.")

(defun chart-svg (chart)
  "The SVG of CHART, a string."
  (drawing (chart-title chart) *chart-width* (chart-height chart) (chart-draw chart)
           (chart-rows-speak chart)))

;;; Which runs and which published times

(defun charted-runs (runs)
  "One run for each version in RUNS, the oldest version first: the last one in SBCL, and of those the
last one on the machine of the newest run in SBCL when there is one. SBCL is free, so anyone can
repeat them."
  (let* ((ours (remove "SBCL" runs :key #'run-lisp :test-not #'string=))
         (place (and ours (run-place (first (last ours)))))
         (here (runs-at place ours)))
    ;; The last of equal versions stays, so the runs here come after the others. The result of
    ;; REMOVE-DUPLICATES can share its end with RUNS, which SORT must not change.
    (sort (copy-list (remove-duplicates
                      (append (remove-if (lambda (run) (member run here)) ours) here)
                      :key #'run-version :test #'string=))
          #'uiop:version< :key #'run-version)))

(defun published-for (quantum-circuit task published)
  "The series in PUBLISHED of TASK on QUANTUM-CIRCUIT, or on a quantum circuit that ours stands in
for."
  (remove-if-not (lambda (series)
                   (and (eq task (getf series :task))
                        (or (eq quantum-circuit (getf series :quantum-circuit))
                            (eq quantum-circuit (cdr (assoc (getf series :quantum-circuit) *stand-ins*))))))
                 (series published)))

(defun plain-number (time)
  "The number that TIME, a cell of a published or of our own table, gives, and as a second value true
when the time is more than that. A string is a number with a remark, such as >3600 or 1065.42 with
the number of quantum circuits that failed. Without a number the value is NIL."
  (cond ((realp time) (values time nil))
        ((null time) nil)
        (t (let* ((start (if (uiop:string-prefix-p ">" time) 1 0))
                  (end (or (position-if-not (lambda (character)
                                              (or (digit-char-p character) (char= #\. character)))
                                            time :start start)
                           (length time)))
                  (dot (position #\. time :start start :end end)))
             (when (and (> end start) (digit-char-p (char time start)))
               (values (if dot
                           (+ (parse-integer time :start start :end dot)
                              (/ (parse-integer time :start (1+ dot) :end end)
                                 (expt 10 (- end dot 1))))
                           (parse-integer time :start start :end end))
                       t))))))

(defun estimated-p (run task qubits)
  "True when the time that RUN gives to TASK on QUBITS qubits is that of fewer runs, multiplied."
  (let ((record (find-if (lambda (record)
                           (and (eq task (getf record :task)) (eql qubits (getf record :qubits))))
                         (rest run)))
        (all (cdr (assoc task *run-counts*))))
    (and all record (/= all (getf record :runs all)))))

(defun our-name (quantum-circuit)
  "The library that a time on QUANTUM-CIRCUIT is of."
  (if (eq :boson-sampling quantum-circuit) "cl-photonic" "open-blackfire"))

(defun our-version (run quantum-circuit)
  "The version in RUN of the library that a time on QUANTUM-CIRCUIT is of."
  (library-version run (our-name quantum-circuit)))

(defun our-commit (run quantum-circuit)
  "The first seven digits of the commit in RUN of the library that a time on QUANTUM-CIRCUIT is of,
or NIL."
  (let ((commit (third (assoc (our-name quantum-circuit) (getf (first run) :libraries) :test #'string=))))
    (and commit (subseq commit 0 7))))

(defun time-shape (time estimated)
  "The mark for TIME: :OVER for a limit that was passed, :RING for an ESTIMATED time, else :DOT."
  (cond ((nth-value 1 (plain-number time)) :over)
        (estimated :ring)
        (t :dot)))

(defun published-shape (time series)
  "The mark for TIME of the published SERIES: as TIME-SHAPE has it, with a ring for a simulator that
isn't known to be exact."
  (time-shape time (not (eq :exact (getf series :numbers)))))

(defun time-words (time)
  "TIME, a number or a remark, in words."
  (multiple-value-bind (number over) (plain-number time)
    (cond ((null number) (or time "not timed"))
          (over (format nil "over ~A" (seconds-label number)))
          (t (seconds-label number)))))

;;; Labels that keep off the lines

(defun crossed-p (line left top right bottom)
  "True when LINE, a list of two points, passes through the box between LEFT, TOP, RIGHT and BOTTOM."
  (destructuring-bind ((from-x from-y) (to-x to-y)) line
    (let ((start 0) (end 1))
      ;; Of the line's parameter, keep the part that is inside the box, one direction at a time.
      (loop for (from to low high) in (list (list from-x to-x left right)
                                            (list from-y to-y top bottom))
            for length = (- to from)
            do (cond ((not (zerop length))
                      (let ((one (/ (- low from) length)) (other (/ (- high from) length)))
                        (setf start (max start (min one other))
                              end (min end (max one other)))))
                     ((not (<= low from high)) (return-from crossed-p nil))))
      (<= start end))))

(defun steps-of (points)
  "The lines from each of POINTS to the next."
  (loop for (from to) on points while to collect (list from to)))

(defun draw-label (x y text lines)
  "Write TEXT in bold near the mark at X and Y: at the first place, of those below, above and beside
the mark, that is on none of LINES, or on the fewest."
  (let ((width (ceiling (* 6/5 (text-width text)))) (best nil) (fewest nil))
    (loop for (middle baseline)
            in (let ((right (+ x 10 (floor width 2))) (left (- x 10 (floor width 2))))
                 (append (list (list x (- y 11)) (list x (+ y 20)))
                         (list (list right (+ y 5)) (list left (+ y 5))
                               (list right (- y 7)) (list left (- y 7))
                               (list right (+ y 17)) (list left (+ y 17)))
                         (loop for away from 1 to 12
                               collect (list x (- y 11 away)) collect (list x (+ y 20 away)))))
          for hits = (count-if (lambda (line)
                                 (crossed-p line (- middle (floor width 2)) (- baseline 11)
                                            (+ middle (ceiling width 2)) (+ baseline 3)))
                               lines)
          when (or (null fewest) (< hits fewest))
            do (setf fewest hits best (list middle baseline)))
    (draw-text (first best) (second best) text :size 13 :anchor "middle" :bold t)))

(defun spread (places gap)
  "PLACES, increasing numbers, moved down where they are nearer to the one before than GAP."
  (loop for place in places
        for free = place then (max place (+ free gap))
        collect free))

(defun draw-time-axis (scale low high left right)
  "Draw a line for each power of ten seconds from LOW to HIGH, at the height that SCALE gives, from
LEFT to RIGHT, with a name at every one of them, or at every other when there are more than five.
Returns the heights."
  (loop for power from low to high by (if (> (- high low) 5) 2 1)
        for y = (funcall scale (expt 10 power))
        do (draw-line `((,left ,y) (,right ,y)) :faint t)
           (draw-text (- left 8) (+ y 4) (power-label power) :anchor "end")
        collect y))

;;; Progress: our time on one quantum circuit in each version, beside the published times

(defparameter *charted-sizes*
  '((:ghz . 1000) (:bernstein-vazirani . 1000) (:ghz-chain . 1000) (:clifford . 20)
    (:turns-shallow . 20) (:turns-deep . 7) (:turns-deep-amplitudes . 16)
    (:linear-network . 40) (:fourier . 64) (:google-5 . 36) (:google-10 . 20) (:boson-sampling . 20))
  "The number of qubits or photons at which progress is charted. It is one that the first version
finished, where it can be.")

(defun charted-size (quantum-circuit task runs)
  "The size at which progress of TASK on QUANTUM-CIRCUIT is charted: that of *CHARTED-SIZES*, or the
largest that the last of RUNS timed when it did not time that."
  (let ((sizes (sizes-of quantum-circuit task '() (last runs)))
        (size (cdr (assoc quantum-circuit *charted-sizes*))))
    (if (member size sizes) size (first (last sizes)))))

(defun draw-rivals (rivals scale left right)
  "Draw a level line for each of RIVALS, lists of a name, a number and the words for it, with both
at its right end. Returns the lines, and three through each text, as lists of two points."
  (let* ((sorted (sort (copy-list rivals) #'> :key #'second))
         (heights (mapcar (lambda (rival) (funcall scale (second rival))) sorted)))
    (loop for (name nil words) in sorted
          for y in heights
          for place in (spread heights 16)
          for (color dashes) = (model-look name)
          do (call-with-model
              name
              (lambda ()
                (draw-line `((,left ,y) (,right ,y)) :color color :width 2 :dashes dashes)
                (draw-line `((,right ,y) (,(+ right 10) ,place)) :color color :width 2)
                (draw-text (+ right 14) (+ place 4) (format nil "~A ~A" name words)))))
    (loop for y in heights for place in (spread heights 16)
          collect `((,left ,y) (,right ,y))
          append (loop for line in (list (- place 5) place (+ place 4))
                       collect `((,(+ right 14) ,line) (,*chart-width* ,line))))))

(defun draw-progress (points rivals names)
  "Draw POINTS, lists of a column, a time, a shape and a detail, for the versions NAMES, beside
RIVALS as DRAW-RIVALS takes them."
  (multiple-value-bind (low high)
      (decades (append (mapcar (lambda (point) (plain-number (second point))) points)
                       (mapcar #'second rivals)))
    (let* ((left 68) (right 330) (top 12) (bottom 180)
           (scale (log-scale low high bottom top))
           (step (/ (- right left 48) (max 1 (1- (length names)))))
           ;; Beside the lines of the axis, no text above the chart or among the names below it.
           (axis (loop for y in (list* 0 (+ bottom 10)
                                       (draw-time-axis scale low high left right))
                       collect `((0 ,y) (,right ,y))))
           (rival-lines (draw-rivals rivals scale left right))
           (places (loop for (column time) in points
                         collect (list (round (+ left 24 (* column step)))
                                       (funcall scale (plain-number time))))))
      (loop for name in names for column from 0
            do (draw-text (round (+ left 24 (* column step))) (+ bottom 20) name :anchor "middle"))
      (call-with-model
       "open-blackfire"
       (lambda ()
         (when (rest places)
           (draw-line places :color (first (model-look "open-blackfire")) :width 2))
         (loop for (x y) in places
               for (nil nil shape detail) in points
               do (draw-mark x y "open-blackfire" shape detail))
         (let ((lines (append axis rival-lines (steps-of places))))
           (loop for ((x y)) in (remove-duplicates (list places (last places)) :test #'equal)
                 for (nil time) in (list (first points) (first (last points)))
                 do (draw-label x y (time-words time) lines))))))))

(defun numbers-words (series)
  "How the simulator of SERIES keeps numbers, in words."
  (ecase (getf series :numbers)
    (:exact "exact")
    (:floating-point "floating point")
    (:unknown "not checked")))

(defun version-runs (runs quantum-circuit)
  "The last of RUNS, the oldest first, with each version of the library that a time on
QUANTUM-CIRCUIT is of."
  (remove-duplicates runs :key (lambda (run) (our-version run quantum-circuit)) :test #'equal))

(defun version-point (run column quantum-circuit task qubits)
  "The point of RUN in COLUMN on a chart of progress, or NIL when it has no time."
  (let ((time (run-time run quantum-circuit task qubits)))
    (when (plain-number time)
      (let ((estimated (estimated-p run task qubits)))
        (list column time (time-shape time estimated)
              (format nil "~A ~A: ~A~:[~;, estimated~], ~A~@[, commit ~A~]"
                      (our-name quantum-circuit) (our-version run quantum-circuit) (time-words time) estimated
                      (subseq (getf (first run) :date) 0 10)
                      (our-commit run quantum-circuit)))))))

(defun file-name (&rest words)
  "WORDS, symbols, strings and numbers, as the name of a file."
  (format nil "~(~{~A~^-~}~)" words))

(defun chart-heading (quantum-circuit task &optional qubits)
  "What a chart of TASK on QUANTUM-CIRCUIT is about, with the number of qubits when it is given."
  (format nil "~A~@[, ~A~]: ~A" (title-of quantum-circuit *titles*)
          (and qubits
               (format nil "~:D ~:[qubits~;photons~]" qubits (eq :boson-sampling quantum-circuit)))
          (title-of task *tasks*)))

(defun progress-chart (quantum-circuit task published runs)
  "The chart of our time for TASK on QUANTUM-CIRCUIT in each version of RUNS, beside the PUBLISHED
times, or NIL when no run has any."
  (let* ((qubits (charted-size quantum-circuit task runs))
         (runs (version-runs runs quantum-circuit))
         (names (mapcar (lambda (run) (our-version run quantum-circuit)) runs))
         (points (loop for run in runs for column from 0
                       for point = (version-point run column quantum-circuit task qubits)
                       when point collect point))
         (rivals (loop for series in (published-for quantum-circuit task published)
                       for time = (second (assoc qubits (getf series :times)))
                       when time collect (cons time series))))
    (when points
      (make-instance
       'chart
       :name (file-name "progress" quantum-circuit task qubits)
       :title (format nil "Progress. ~A" (chart-heading quantum-circuit task qubits))
       :height 206
       :draw (lambda ()
               (draw-progress points
                              (loop for (time . series) in rivals
                                    for number = (plain-number time)
                                    when number
                                      collect (list (getf series :simulator) number
                                                    (time-words time)))
                              names))
       :headings '("Simulator" "Seconds" "Numbers" "From")
       :rows (append
              (loop for run in runs
                    for time = (run-time run quantum-circuit task qubits)
                    when time
                      collect (list (format nil "**~A ~A**" (our-name quantum-circuit)
                                            (our-version run quantum-circuit))
                                    (format nil "~A~:[~;, estimated~]" (cell time #'two-digits)
                                            (estimated-p run task qubits))
                                    (our-numbers quantum-circuit)
                                    (subseq (getf (first run) :date) 0 10)))
              (loop for (time . series) in rivals
                    collect (list (getf series :simulator) (cell time #'published-digits)
                                  (numbers-words series)
                                  (format nil "~A, ~(~A~)" (getf series :place)
                                          (getf series :from)))))))))

;;; Growth: the time against the number of qubits

(defun growth-curves (quantum-circuit task published runs)
  "What a chart of growth of TASK on QUANTUM-CIRCUIT shows: a list of lists of a model, the name at
the end of its line, its points, lists of a number of qubits, a time and a shape, and the width of
the line. The first are the newest and the oldest of RUNS with more than one size, and then come the
PUBLISHED series."
  (flet ((points (sizes time-at shape-at)
           (loop for size in sizes
                 for time = (funcall time-at size)
                 when (plain-number time)
                   collect (list size time (funcall shape-at size time)))))
    (append
     (loop for run in (remove-duplicates (append (last runs)
                                                 (list (find-if (lambda (run)
                                                                  (rest (sizes-of quantum-circuit task '()
                                                                                  (list run))))
                                                                runs)))
                                         :from-end t)
           for curve = (and run
                            (points (sizes-of quantum-circuit task '() (list run))
                                    (lambda (size) (run-time run quantum-circuit task size))
                                    (lambda (size time)
                                      (time-shape time (estimated-p run task size)))))
           when curve
             collect (list "open-blackfire"
                           (if (eq run (first (last runs)))
                               (format nil "~A ~A" (our-name quantum-circuit) (our-version run quantum-circuit))
                               (format nil "ours, ~A" (our-version run quantum-circuit)))
                           curve
                           (if (eq run (first (last runs))) 2 1)))
     (loop for series in (published-for quantum-circuit task published)
           for curve = (points (mapcar #'first (getf series :times))
                               (lambda (size) (second (assoc size (getf series :times))))
                               (lambda (size time)
                                 (declare (ignore size))
                                 (published-shape time series)))
           when curve
             collect (list (getf series :simulator) (getf series :simulator) curve 2)))))

(defun size-marks (sizes)
  "At most five of SIZES, increasing numbers, the first and the last among them, that stand well
apart on a scale of equal factors."
  (let* ((least (log (float (first sizes) 1d0)))
         (gap (/ (- (log (float (first (last sizes)) 1d0)) least) 6))
         (kept '()))
    (dolist (size sizes)
      (when (or (null kept)
                (> (- (log (float size 1d0)) (log (float (first kept) 1d0))) gap))
        (push size kept)))
    (unless (eql (first kept) (first (last sizes)))
      (setf kept (cons (first (last sizes)) (if (rest kept) (rest kept) kept))))
    (reverse kept)))

(defun draw-growth (curves unit)
  "Draw CURVES as GROWTH-CURVES gives them. UNIT is what the sizes count."
  (let* ((points (reduce #'append (mapcar #'third curves)))
         (sizes (sort (remove-duplicates (mapcar #'first points)) #'<))
         (left 68) (right 330) (top 12) (bottom 212))
    (multiple-value-bind (low high)
        (decades (mapcar (lambda (point) (plain-number (second point))) points))
      (let* ((up (log-scale low high bottom top))
             (from (log (float (first sizes) 1d0) 10d0))
             (to (log (float (first (last sizes)) 1d0) 10d0))
             (along (if (rest sizes)
                        (log-scale from to (+ left 14) (- right 14))
                        (constantly (round (+ left right) 2))))
             (ends (sort (loop for (model name curve nil) in curves
                               for (size time) = (first (last curve))
                               collect (list (funcall up (plain-number time)) (funcall along size)
                                             model name))
                         #'< :key #'first)))
        (draw-time-axis up low high left right)
        (dolist (size (size-marks sizes))
          (draw-text (funcall along size) (+ bottom 20) (format nil "~:D" size) :anchor "middle"))
        (draw-text (round (+ left right) 2) (+ bottom 38) unit :anchor "middle")
        (loop for (model name curve width) in curves
              for (color dashes) = (model-look model)
              do (call-with-model
                  model
                  (lambda ()
                    (when (rest curve)
                      (draw-line (loop for (size time) in curve
                                       collect (list (funcall along size)
                                                     (funcall up (plain-number time))))
                                 :color color :width width :dashes dashes))
                    (loop for (size time shape) in curve
                          do (draw-mark (funcall along size) (funcall up (plain-number time))
                                        model shape
                                        (format nil "~A, ~:D ~A: ~A" name size unit
                                                (time-words time)))))))
        (loop for (y x model name) in ends
              for place in (spread (mapcar #'first ends) 15)
              do (call-with-model
                  model
                  (lambda ()
                    (draw-line `((,(+ x 8) ,y) (,(+ right 4) ,place) (,(+ right 10) ,place))
                               :color (first (model-look model)) :faint t)
                    (draw-text (+ right 14) (+ place 4) name))))))))

(defun growth-chart (quantum-circuit task published runs)
  "The chart of the time for TASK on QUANTUM-CIRCUIT against the number of qubits, ours in the
oldest and the newest version of RUNS and the PUBLISHED ones, or NIL when there are not two sizes to
chart."
  (let* ((runs (version-runs runs quantum-circuit))
         (curves (growth-curves quantum-circuit task published runs))
         (columns (append (loop for run in runs
                                when (sizes-of quantum-circuit task '() (list run))
                                  collect (cons (format nil "~A ~A" (our-name quantum-circuit)
                                                        (our-version run quantum-circuit))
                                                (let ((run run))
                                                  (lambda (size)
                                                    (cell (run-time run quantum-circuit task size)
                                                          #'two-digits)))))
                          (loop for series in (published-for quantum-circuit task published)
                                collect (cons (getf series :simulator)
                                              (let ((times (getf series :times)))
                                                (lambda (size)
                                                  (cell (second (assoc size times))
                                                        #'published-digits)))))))
         (sizes (sizes-of quantum-circuit task (published-for quantum-circuit task published) runs))
         (unit (if (eq :boson-sampling quantum-circuit) "photons" "qubits")))
    (when (and curves (rest sizes))
      (make-instance 'chart
                     :name (file-name "growth" quantum-circuit task)
                     :title (format nil "Growth. ~A" (chart-heading quantum-circuit task))
                     :height 256
                     :draw (lambda () (draw-growth curves unit))
                     :headings (cons (string-capitalize unit) (mapcar #'car columns))
                     :rows (loop for size in sizes
                                 collect (cons (format nil "~:D" size)
                                               (loop for (nil . time) in columns
                                                     collect (funcall time size))))))))

;;; Change: the newer time over the older, for every quantum circuit and size

(defparameter *rows-of-change*
  '(("GHZ states, whole quantum circuit" (:ghz :state) (:ghz :amplitude) (:ghz :sample))
    ("Bernstein-Vazirani" (:bernstein-vazirani :state) (:bernstein-vazirani :amplitude)
     (:bernstein-vazirani :sample))
    ("Many runs in one call" (:ghz :thousand-samples) (:ghz :noisy-runs))
    ("Linear networks" (:linear-network :amplitude) (:linear-network :sample))
    ("Fourier transform" (:fourier :state) (:fourier :million-samples))
    ("Google's random quantum circuits" (:google-5 :state) (:google-10 :amplitude) (:google-10 :sample))
    ("GHZ, each CNOT from the qubit before" (:ghz-chain :state))
    ("Drawn Clifford quantum circuits" (:clifford :state))
    ("Drawn turns, 6 gates for each qubit" (:turns-shallow :state))
    ("Drawn turns, 20 gates for each qubit" (:turns-deep :state))
    ("The same, every amplitude kept" (:turns-deep-amplitudes :state))
    ("Photons" (:photon-sample :sample) (:photon-exact :distribution) (:boson-sampling :sample)))
  "The rows of a chart of change: a name, and the quantum circuits and tasks that stand in it.")

(defun ratio-label (power)
  "10^POWER as a factor of time."
  (cond ((zerop power) "1") ((plusp power) (format nil "~:D" (expt 10 power)))
        (t (format nil "1/~:D" (expt 10 (- power))))))

(defun factor-words (ratio)
  "The new time over the old, RATIO, in words."
  (if (< ratio 1)
      (format nil "~A times as fast" (two-digits (/ (rational ratio))))
      (format nil "~A times as long" (two-digits ratio))))

(defun change-place (change)
  "The row of *ROWS-OF-CHANGE* that CHANGE belongs in."
  (find-if (lambda (row) (member (subseq change 0 2) (rest row) :test #'equal)) *rows-of-change*))

(defparameter *most-change* -3
  "The exponent of the smallest factor on a chart of change. What got faster by more is drawn at the
edge, so that what got slower keeps room.")

(defun change-mark (x y change)
  "Draw the mark of CHANGE at X and Y."
  (destructuring-bind (quantum-circuit task qubits ratio) change
    (draw-mark x y "open-blackfire" (if (< ratio (expt 10 *most-change*)) :beyond :dot)
               (format nil "~A, ~A, ~:D: ~A"
                       (string-capitalize (substitute #\Space #\- (string quantum-circuit)) :end 1)
                       (substitute #\Space #\- (string-downcase task)) qubits
                       (factor-words ratio))
               (- y 16))))

(defun draw-change (changes band)
  "Draw CHANGES in rows, with a gray BAND in which nothing counts as changed."
  (let* ((rows (remove-if-not (lambda (row) (find row changes :key #'change-place))
                              *rows-of-change*))
         (left 30) (right 470) (top 8) (bottom (+ top (* 44 (length rows)))))
    (multiple-value-bind (low high)
        (decades (list* band (/ band)
                        (mapcar (lambda (change) (max (expt 10 *most-change*) (fourth change)))
                                changes)))
      (let ((along (log-scale low high left right)))
        (format *drawing* "<rect x=\"~D\" y=\"~D\" width=\"~D\" height=\"~D\" fill=\"~A\" fill-opacity=\"0.25\"/>~%"
                (funcall along (/ band)) top (max 1 (- (funcall along band) (funcall along (/ band))))
                (- bottom top) *ink*)
        (draw-line `((,(funcall along 1) ,top) (,(funcall along 1) ,bottom)))
        (loop for power from low to high by (if (> (- high low) 6) 2 1)
              for x = (funcall along (expt 10 power))
              do (draw-text x (+ bottom 18) (ratio-label power) :anchor "middle")
                 (loop for nil in rows for y from (+ top 32) by 44
                       do (draw-line `((,x ,(- y 7)) (,x ,(+ y 7))) :faint t)))
        (loop for row in rows for y from (+ top 32) by 44
              do (draw-text 8 (- y 16) (first row) :bold t)
                 (dolist (change changes)
                   (when (eq row (change-place change))
                     (change-mark (funcall along (max (expt 10 *most-change*) (fourth change)))
                                y change))))))))

(defun change-chart (pair)
  "The chart of what changed between the two versions of PAIR, as READ-PAIR returns it."
  (let* ((old (getf pair :old)) (new (getf pair :new))
         (changes (changes old new))
         (band (band new (getf pair :again)))
         (rows (remove-if-not (lambda (row) (find row changes :key #'change-place))
                              *rows-of-change*)))
    (when changes
      (make-instance
       'chart
       :rows-speak t
       :name (file-name "change" (run-version old) "to" (run-version new))
       :title (format nil "Change from ~A to ~A: the new time over the old"
                      (run-version old) (run-version new))
       :height (+ 34 (* 44 (length rows)))
       :draw (lambda () (draw-change changes band))
       :headings '("Qubits" "Quantum circuit" "Task" "Before" "After" "Change")
       :rows (loop for (quantum-circuit task qubits ratio) in changes
                   collect (list (format nil "~:D" qubits) (title-of quantum-circuit *titles*)
                                 (title-of task *tasks*)
                                 (two-digits (run-time old quantum-circuit task qubits))
                                 (two-digits (run-time new quantum-circuit task qubits))
                                 (if (<= (/ band) ratio band) "none" (factor-words ratio))))))))

;;; Inside: what happens along a quantum circuit

(defun octets-words (octets)
  "OCTETS in a unit that keeps the number short."
  (cond ((< octets 1000) (format nil "~D bytes" octets))
        ((< octets 1000000) (format nil "~A kB" (two-digits (/ octets 1000))))
        (t (format nil "~A MB" (two-digits (/ octets 1000000))))))

(defun draw-course-half (values words top bottom label)
  "Draw VALUES, one positive number for each tenth of a quantum circuit, between the heights TOP and
BOTTOM. WORDS is the function that says one of them, and LABEL what they are."
  (multiple-value-bind (low high) (decades values)
    (let ((up (log-scale low high bottom top)) (left 78) (right 488))
      (flet ((along (tenth) (round (+ left 20 (* (- tenth 1/2) (/ (- right left 40) 10))))))
        (draw-text 8 (- top 14) label :bold t)
        (loop for power from low to high by (max 1 (ceiling (- high low) 3))
              for y = (funcall up (expt 10 power))
              do (draw-line `((,left ,y) (,right ,y)) :faint t)
                 (draw-text (- left 8) (+ y 4) (funcall words (expt 10 power)) :anchor "end"))
        (draw-line (loop for value in values for tenth from 1
                         collect (list (along tenth) (funcall up value)))
                   :color (first (model-look "open-blackfire")) :width 2)
        (loop for value in values for tenth from 1
              do (draw-mark (along tenth) (funcall up value) "open-blackfire" :dot
                            (format nil "Tenth ~D: ~A" tenth (funcall words value))))))))

(defun course-chart (record)
  "The chart of RECORD, what COURSE-RECORD made: the time that each tenth of a quantum circuit
takes, and the size of the state after it."
  (destructuring-bind (&key ((:course quantum-circuit)) qubits trial tenths) record
    ;; A tenth can be too short for the clock. Its time is then drawn as the shortest one seen.
    (let* ((shortest (loop for (seconds) in tenths when (plusp seconds) minimize seconds))
           (seconds (mapcar (lambda (tenth) (max (first tenth) (or shortest 1d-6))) tenths))
           (cuts (mapcar #'second tenths)))
      (make-instance
       'chart
       :name (file-name "inside" quantum-circuit)
       :title (format nil "Along the quantum circuit. ~A, ~:D qubits, quantum circuit ~D"
                      (title-of quantum-circuit *titles*)
                      qubits trial)
       :height 268
       :draw (lambda ()
               (draw-course-half seconds
                                 (lambda (value) (if (rationalp value)
                                                     (power-label (power-below value))
                                                     (seconds-label value)))
                                 30 116 "Time of each tenth of the quantum circuit")
               (draw-course-half (mapcar #'third tenths) #'octets-words
                                 156 242 "Size of the state after it"))
       :headings (append '("Tenth" "Seconds") (and (first cuts) '("Largest cut")) '("Bytes"))
       :rows (loop for (seconds cut octets) in tenths for tenth from 1
                   collect (append (list (princ-to-string tenth)
                                         (if (plusp seconds) (two-digits seconds) "under the clock's tick"))
                                   (and cut (list (format nil "~:D" cut)))
                                   (list (format nil "~:D" octets))))))))

;;; Inside: which functions

(defun draw-profile (functions)
  "Draw a bar for each of FUNCTIONS, lists of a name and a percentage of the time."
  (loop with color = (first (model-look "open-blackfire"))
        with most = (reduce #'max (mapcar #'second functions))
        for (name share) in functions
        for y from 14 by 34
        for width = (max 2 (round (* 400 (/ share most))))
        do (draw-text 8 y name)
           (format *drawing* "<rect x=\"8\" y=\"~D\" width=\"~D\" height=\"10\" rx=\"2\" fill=\"~A\"/>~%"
                   (+ y 6) width color)
           (draw-text (+ 14 width) (+ y 15) (format nil "~A %" (two-digits share)) :bold t)))

(defun short-name (name)
  "NAME without the packages, and short enough for the width of a chart."
  (let ((plain (loop with result = name
                     for colon = (position #\: result)
                     while colon
                     do (let ((start (or (position-if (lambda (character) (find character " (\""))
                                                      result :end colon :from-end t)
                                         -1)))
                          (setf result (concatenate 'string (subseq result 0 (1+ start))
                                                    (string-left-trim ":" (subseq result colon)))))
                     finally (return result))))
    (setf plain (string-downcase plain))
    (if (> (length plain) 60) (concatenate 'string (subseq plain 0 57) "...") plain)))

(defun profile-chart (record)
  "The chart of RECORD, one that PROFILE-WORKLOADS wrote: the six costliest functions."
  (destructuring-bind (&key ((:profile quantum-circuit)) qubits trial functions &allow-other-keys) record
    (let ((shown (subseq functions 0 (min 6 (length functions)))))
      (when shown
        (make-instance
         'chart
         :name (file-name "functions" quantum-circuit)
         :title (format nil "The costliest functions. ~A, ~:D qubits, quantum circuit ~D"
                        (title-of quantum-circuit *titles*) qubits trial)
         :height (+ 4 (* 34 (length shown)))
         :draw (lambda ()
                 (draw-profile (loop for (name share) in shown
                                     collect (list (short-name name) share))))
         :headings '("Function" "Share of the time, %")
         :rows (loop for (name share) in functions
                     collect (list (format nil "`~(~A~)`" name) (two-digits share))))))))

;;; Strengths and weaknesses: how many times the best time each model takes

(defun standings (quantum-circuit task published run)
  "What each model takes for TASK on QUANTUM-CIRCUIT at the charted size: the number of qubits, and a
list of lists of a model, its time or remark, that over the best time, or NIL without a number, and
the shape of its mark."
  (let* ((qubits (charted-size quantum-circuit task (list run)))
         (ours (run-time run quantum-circuit task qubits))
         (times (cons (list (our-name quantum-circuit) ours
                            (time-shape ours (estimated-p run task qubits)))
                      (loop for series in (published-for quantum-circuit task published)
                            for time = (second (assoc qubits (getf series :times)))
                            when time
                              collect (list (getf series :simulator) time
                                            (published-shape time series)))))
         (plain (loop for (nil time) in times
                      for (number over) = (multiple-value-list (plain-number time))
                      when (and number (not over)) collect number)))
    (list qubits
          (loop for (model time shape) in times
                for number = (plain-number time)
                collect (list model time (and number plain (/ number (reduce #'min plain)))
                              shape)))))

(defun draw-standings (rows)
  "Draw ROWS, lists of a name and the lists that STANDINGS gives."
  (let* ((left 24) (right 476) (top 8) (bottom (+ top (* 58 (length rows)))))
    (multiple-value-bind (low high)
        (decades (loop for (nil standings) in rows
                       append (remove nil (mapcar #'third standings))))
      (declare (ignore low))
      (let ((along (log-scale 0 high left right)))
        (loop for power from 0 to high by (if (> high 5) 2 1)
              for x = (funcall along (expt 10 power))
              for label = (if (zerop power) "best" (ratio-label power))
              do (if (< (+ x (/ (text-width label) 2)) *chart-width*)
                     (draw-text x (+ bottom 16) label :anchor (if (zerop power) "start" "middle"))
                     (draw-text *chart-width* (+ bottom 16) label :anchor "end"))
                 (loop for nil in rows for y from (+ top 30) by 58
                       do (draw-line `((,x ,(- y 7)) (,x ,(+ y 7))) :faint t)))
        (loop for (name standings) in rows for y from (+ top 30) by 58
              do (draw-text 8 (- y 15) name :bold t)
                 (draw-names standings along (+ y 21))
                 (loop for (model time ratio shape) in standings
                       when ratio
                         do (let ((ratio ratio) (model model) (time time) (shape shape) (y y))
                              (call-with-model
                               model
                               (lambda ()
                                 (draw-mark (funcall along ratio) y model shape
                                            (format nil "~A: ~A, ~:[over ~;~]~A times best" model
                                                    (time-words time) (realp time) (two-digits ratio))
                                            (- y 15)))))))))))

(defun side-by-side (middles widths left right)
  "Where texts of WIDTHS start that stand near MIDDLES, increasing numbers, without touching each
other, between LEFT and RIGHT when they fit."
  (let* ((starts (loop with free = left
                       for middle in middles for width in widths
                       for start = (max free (- middle (floor width 2)))
                       collect start
                       do (setf free (+ start width 6))))
         (free right))
    ;; What went too far to the right goes back, the last one first.
    (nreverse (loop for start in (reverse starts) for width in (reverse widths)
                    do (setf start (min start (- free width))
                             free (- start 6))
                    collect start))))

(defun draw-names (standings along y)
  "Write the name of each model in STANDINGS, after a small dot in its color, at the height Y, near
its mark and beside the last one. ALONG is the scale."
  ;; STANDINGS is drawn from again later, so SORT gets a list of its own.
  (let* ((sorted (sort (remove nil (copy-list standings) :key #'third) #'< :key #'third))
         (models (mapcar #'first sorted)))
    (loop for model in models
          for x in (side-by-side (mapcar (lambda (standing) (funcall along (third standing))) sorted)
                                 (mapcar (lambda (model) (+ 10 (text-width model))) models)
                                 8 *chart-width*)
          do (let ((x x) (model model))
               (call-with-model
                model
                (lambda ()
                  (format *drawing* "<circle cx=\"~D\" cy=\"~D\" r=\"3\" fill=\"~A\"/>~%"
                          (+ x 3) (- y 4) (first (model-look model)))
                  (draw-text (+ x 10) y model)))))))

(defun strengths-chart (published run)
  "The chart of how far each model is from the best time, for each quantum circuit and task that has
PUBLISHED times at the charted size and that RUN timed."
  (let ((rows (loop for (quantum-circuit task) in (run-tasks run)
                    for (qubits standings) = (standings quantum-circuit task published run)
                    when (rest standings)
                      collect (list quantum-circuit task qubits standings))))
    (when rows
      (make-instance
       'chart
       :rows-speak t
       :name "strengths"
       :title "Strengths and weaknesses: how many times the best time each simulator takes"
       :height (+ 34 (* 58 (length rows)))
       :draw (lambda ()
               (draw-standings (loop for (quantum-circuit task qubits standings) in rows
                                     collect (list (short-heading quantum-circuit task qubits)
                                                   standings))))
       :headings '("Quantum circuit" "Simulator" "Seconds" "Times the best")
       :rows (loop for (quantum-circuit task qubits standings) in rows
                   append (loop for (model time ratio) in standings
                                collect (list (short-heading quantum-circuit task qubits) model
                                              (if (realp time) (two-digits time) time)
                                              (cond ((null ratio) "")
                                                    ((realp time) (two-digits ratio))
                                                    (t (format nil ">~A" (two-digits ratio)))))))))))

(defun run-tasks (run)
  "Each quantum circuit and task that RUN timed, once and in order, as lists."
  (remove-duplicates (mapcar (lambda (key) (subseq key 0 2)) (run-keys run))
                     :test #'equal :from-end t))

(defun short-heading (quantum-circuit task qubits)
  "TASK on QUANTUM-CIRCUIT with QUBITS qubits in few words, for a chart that has many of them."
  (format nil "~A, ~:D ~A, ~A"
          (ecase quantum-circuit
            (:ghz "GHZ") (:bernstein-vazirani "Bernstein-Vazirani")
            (:linear-network "Linear networks") (:fourier "Fourier transform") (:google-5 "Google, 5 cycles")
            (:google-10 "Google, 10 cycles") (:boson-sampling "Boson sampling"))
          qubits (if (eq :boson-sampling quantum-circuit) "photons" "qubits")
          (ecase task
            (:state "the state") (:amplitude "one amplitude") (:sample "one sample")
            (:thousand-samples "1,000 samples") (:million-samples "1,000,000 samples")
            (:noisy-runs "30,000 noisy runs"))))
