;;;; benchmarks/pages.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; The pages that are written from the runs and the published figures:
;;;;
;;;;   benchmarks/comparison.md            every number, in tables
;;;;   docs/benchmarks.md                  the charts as images, for GitHub and for the site
;;;;   docs/benchmarks-interactive.html    the same charts, whose marks say more when pointed at
;;;;   docs/assets/images/benchmarks/      the images
;;;;
;;;; Both pages in docs/ are written from one list of parts. A part is a list of a keyword and what
;;;; goes with it: (:heading LEVEL TEXT), (:text TEXT), (:items TEXT...), (:table HEADINGS ROWS) or
;;;; (:chart CHART). A text can have links and bold words as Markdown writes them.

(in-package #:blackfire/benchmarks)

(defparameter *image-folder* "assets/images/benchmarks/"
  "Where the images are, seen from docs/.")

(defparameter *kinds-of-state*
  '(("open-blackfire" "a tensor train: one matrix of exact numbers for each qubit"
     "the largest cut between left and right qubits, and the digits of the numbers"
     "[The quantum register](quantum-register.md)")
    ("open-blackfire, every amplitude" "the exact amplitude of every basis state"
     "the number of qubits: twice as many for each" "[The quantum register](quantum-register.md)")
    ("SliQSim" "the bits of whole numbers that stand for the amplitudes, as binary decision diagrams"
     "the nodes of the diagrams, and the bits of the numbers"
     "[SliQSim's paper](https://arxiv.org/abs/2007.09304)")
    ("FeynmanDD" "a sum over paths as one decision diagram, made anew for each question"
     "the nodes of the diagram, which depend on the quantum circuit and on the question"
     "[FeynmanDD's paper](https://arxiv.org/abs/2509.08276)")
    ("DDSIM" "a decision diagram with rounded complex numbers on its edges"
     "the nodes of the diagram" "[its paper on noise](https://arxiv.org/abs/2012.05620)"))
  "What each kind of simulator keeps, what makes that large, and where it says so.")

;;; The parts

(defun legend-parts ()
  "The parts that say how the charts are read."
  '((:text "Every chart has a scale on which equal steps are equal factors. Only runs in SBCL are drawn, so anyone can repeat them with free software. Even on one kind of machine the same code moved by up to a factor of 2 between runs, so read only larger steps between versions as progress. The charts of what changed time two versions in turn, and find smaller ones. The published times are from other machines, and a factor below 4 between one of them and ours says little.")
    (:items "**A dot** is a time that was measured, or an exact simulator's published time."
     "**A ring** is one of our times that is estimated from fewer runs, or a published time of a simulator that rounds its numbers, or of one where that was not checked."
     "**A triangle** is a limit that was passed: the time is more than that.")))

(defun quantum-circuit-parts (quantum-circuit task published runs)
  "The parts on TASK on QUANTUM-CIRCUIT: how our time went down, and how it grows."
  (let ((charts (remove nil (list (progress-chart quantum-circuit task published runs)
                                  (growth-chart quantum-circuit task published runs))))
        (stand-in (find-if (lambda (series) (not (eq quantum-circuit (getf series :quantum-circuit))))
                           (published-for quantum-circuit task published))))
    (when charts
      (append (list (list :heading 3 (chart-heading quantum-circuit task)))
              (when stand-in
                (list (list :text "The papers don't say in which order the gates of their quantum circuit come. Ours has every CNOT from the first qubit.")))
              (mapcar (lambda (chart) (list :chart chart)) charts)))))

(defun change-parts (pair)
  "The parts on what changed between the two versions of PAIR."
  (let ((chart (change-chart pair))
        (band (band (getf pair :new) (getf pair :again)))
        (slowdowns (pair-slowdowns pair)))
    (when chart
      (list (list :heading 3 (format nil "From ~A to ~A" (run-version (getf pair :old))
                                     (run-version (getf pair :new))))
            (list :text
                  (format nil "Both versions were timed in turn, and the newer one twice. The newer one's own times differed by up to a factor of ~A, the gray band. A triangle at the left edge is more than 1,000 times as fast. ~:[Nothing got slower by more than that both times that it was timed.~;~:*Slower than that, both times that it was timed: ~{~A~^; ~}.~]"
                          (two-digits band)
                          (loop for (quantum-circuit task qubits ratio) in slowdowns
                                collect (format nil "~A, ~A" (chart-heading quantum-circuit task qubits)
                                                (factor-words ratio)))))
            (list :chart chart)))))

(defun latest-courses (runs)
  "The records on the course of a quantum circuit in the last of RUNS that has any, one for each
quantum circuit."
  (let ((run (find-if (lambda (run) (find-if (lambda (record) (getf record :course)) (rest run)))
                      runs :from-end t)))
    (remove-duplicates (remove-if-not (lambda (record) (getf record :course)) (rest run))
                       :key (lambda (record) (getf record :course)) :from-end t)))

(defun chart-parts (heading text charts)
  "A HEADING, a TEXT and then CHARTS, or nothing when there are none."
  (let ((charts (remove nil charts)))
    (when charts
      (append (list (list :heading 2 heading) (list :text text))
              (loop for chart in charts
                    append (list (list :heading 3 (chart-title chart)) (list :chart chart)))))))

(defun page-parts (published runs pairs profiles)
  "The parts of the pages in docs/, from the figures PUBLISHED, the RUNS, the oldest first, the
PAIRS and the PROFILES."
  (let* ((charted (charted-runs runs))
         (newest (first (last charted)))
         (strengths (and newest (strengths-chart published newest))))
    (append
     (legend-parts)
     (when strengths
       (list '(:heading 2 "Strengths and weaknesses")
             '(:text "How many times the best time each simulator takes for the same work. The best one of each row stands at the left. A simulator that failed is in the table under the chart alone. Only quantum circuits with published times are here, and most of those leave little entanglement, which suits a tensor train. For its weakness see the drawn quantum circuits below: they leave large cuts, and their time grows with the cut. There are no published times beside them yet.")
             (list :chart strengths)
             '(:text "What a simulator keeps decides which quantum circuits are easy for it:")
             (list :table '("Simulator" "It keeps" "What makes that large" "Source")
                   *kinds-of-state*)))
     '((:heading 2 "Progress and growth")
       (:text "For each quantum circuit, our time in every version, and then the time against the number of qubits. The dashed lines are published times."))
     (loop for (quantum-circuit task) in (and newest (run-tasks newest))
           append (quantum-circuit-parts quantum-circuit task published charted))
     (let ((changes (loop for pair in (reverse pairs) append (change-parts pair))))
       (when changes
         (cons '(:heading 2 "What changed from version to version") changes)))
     (chart-parts "Where in a quantum circuit the time goes"
                  "The largest quantum circuit of each kind that was finished, in ten parts. A state that grows and numbers that get longer both show in its size. The size doesn't depend on the machine. A tenth that is too short for the clock is drawn at the shortest time that was seen."
                  (mapcar #'course-chart (latest-courses charted)))
     (chart-parts "Where in the library the time goes"
                  "The share of the time that was spent in each function itself, by SBCL's profiler, for the same quantum circuits."
                  (mapcar #'profile-chart (rest (first (last profiles)))))
     (list '(:heading 2 "The runs")
           (cons :items (loop for run in charted
                              for line = (run-line 0 run)
                              ;; RUN-LINE puts a number and a full stop first.
                              collect (subseq line 3)))))))

;;; Markdown

(defun markdown-table (headings rows)
  "The lines of a Markdown table."
  (list* (row headings)
         (row (loop for heading in headings
                    collect (if (member heading '("Seconds" "Bytes" "Qubits" "Photons" "Tenth"
                                                  "Largest cut" "Before" "After" "Times the best")
                                        :test #'string=)
                                "---:"
                                "---")))
         (mapcar #'row rows)))

(defun markdown-part (part)
  "The lines of PART in Markdown. A chart is an image, with its table folded away."
  (ecase (first part)
    (:heading (list (format nil "~A ~A" (make-string (second part) :initial-element #\#)
                            (third part))
                    ""))
    (:text (list (second part) ""))
    (:items (append (mapcar (lambda (item) (format nil "- ~A" item)) (rest part)) (list "")))
    (:table (append (markdown-table (second part) (third part)) (list "")))
    (:chart (let ((chart (second part)))
              (append (list (format nil "![~A](~A~A.svg)" (chart-title chart) *image-folder*
                                    (chart-name chart))
                            ""
                            "<details markdown=\"1\"><summary>The numbers</summary>" "")
                      (markdown-table (chart-headings chart) (chart-rows chart))
                      (list "" "</details>" ""))))))

(defun markdown-page (parts)
  "The lines of docs/benchmarks.md."
  (append (list "# Benchmarks" ""
                "Written by `benchmarks/compare.lisp`, so change the data and not this page."
                "[The interactive page](benchmarks-interactive.html) has the same charts with a value for every mark."
                "[Every number](https://github.com/thephoeron/open-blackfire/blob/main/benchmarks/comparison.md) and"
                "[how to run the benchmark](https://github.com/thephoeron/open-blackfire/tree/main/benchmarks#readme)"
                "are in the folder `benchmarks/`."
                "")
          (loop for part in parts append (markdown-part part))
          (list "---" "" "Back to [Documentation](index.md)")))

;;; HTML

(defun html-text (text)
  "TEXT with its Markdown links, bold words and code as HTML. A link to a page in docs/ gets the
address that the page has on the site."
  (with-output-to-string (stream)
    (loop with start = 0
          for place = (position-if (lambda (character) (find character "[*`")) text :start start)
          while place
          do (write-string (escaped (subseq text start place)) stream)
             (multiple-value-bind (html end) (html-span text place)
               (write-string html stream)
               (setf start end))
          finally (write-string (escaped (subseq text start)) stream))))

(defun html-span (text start)
  "The HTML of the link, the bold words or the code that begins at START in TEXT, and where it ends.
A character that begins none of them stands for itself."
  (flet ((until (mark from) (search mark text :start2 from)))
    (let ((bold (and (eql start (search "**" text :start2 start)) (until "**" (+ 2 start))))
          (code (and (char= #\` (char text start)) (until "`" (1+ start))))
          (middle (and (char= #\[ (char text start)) (until "](" start))))
      (cond (bold (values (format nil "<strong>~A</strong>" (escaped (subseq text (+ 2 start) bold)))
                          (+ 2 bold)))
            (code (values (format nil "<code>~A</code>" (escaped (subseq text (1+ start) code)))
                          (1+ code)))
            (middle (let* ((end (until ")" middle))
                           (address (subseq text (+ 2 middle) end))
                           (page (and (not (search "://" address)) (search ".md" address))))
                      (values (format nil "<a href=\"~A\">~A</a>"
                                      (escaped (if page
                                                   (concatenate 'string (subseq address 0 page) ".html")
                                                   address))
                                      (escaped (subseq text (1+ start) middle)))
                              (1+ end))))
            (t (values (escaped (string (char text start))) (1+ start)))))))

(defun html-table (headings rows)
  "The lines of an HTML table in a box that scrolls when it is too wide."
  (flet ((cells (tag texts)
           (format nil "<tr>~{~A~}</tr>"
                   (mapcar (lambda (text) (format nil "<~A>~A</~A>" tag (html-text text) tag))
                           texts))))
    (append (list "<div class=\"wide\"><table>" (cells "th" headings))
            (mapcar (lambda (row) (cells "td" row)) rows)
            (list "</table></div>"))))

(defun html-part (part)
  "The lines of PART in HTML. A chart is drawn in the page."
  (ecase (first part)
    (:heading (list (format nil "<h~D>~A</h~D>" (second part) (html-text (third part))
                            (second part))))
    (:text (list (format nil "<p>~A</p>" (html-text (second part)))))
    (:items (append (list "<ul>")
                    (mapcar (lambda (item) (format nil "<li>~A</li>" (html-text item))) (rest part))
                    (list "</ul>")))
    (:table (html-table (second part) (third part)))
    (:chart (let ((chart (second part)))
              (append (list "<div class=\"chart\">")
                      (let ((*interactive* t)) (text-lines (chart-svg chart)))
                      (list "</div>"
                            "<details><summary>The numbers</summary>")
                      (html-table (chart-headings chart) (chart-rows chart))
                      (list "</details>"))))))

(defun fold-quantum-circuits (parts)
  "The lines of PARTS in HTML, with what follows each heading of the third level folded under it.
The first one of each heading above it is open."
  (let ((open nil) (first t))
    (append
     (loop for part in parts
           for heading = (eq :heading (first part))
           when (and heading open)
             collect "</details>" and do (setf open nil)
           if (and heading (= 3 (second part)))
             collect (format nil "<details class=\"quantum-circuit\"~:[~; open~]><summary>~A</summary>"
                             (shiftf first nil) (html-text (third part)))
             and do (setf open t)
           else append (html-part part)
                and do (when heading (setf first t)))
     (when open (list "</details>")))))

(defparameter *style*
  '(".benchmarks svg { max-width: 100%; height: auto; }"
    ".benchmarks .wide { overflow-x: auto; }"
    ".benchmarks summary { cursor: pointer; margin: 0 0 10px; }"
    ".benchmarks .quantum-circuit > summary { font-weight: 700; }"
    ".benchmarks .models label { display: inline-block; margin: 0 10px 2px 0; white-space: nowrap; }"
    ".mark { cursor: pointer; outline: none; -webkit-tap-highlight-color: transparent; }"
    ".mark .detail { display: none; }"
    ".mark:hover .detail, .mark:focus .detail { display: inline; }"
    ".chart:hover .mark:focus:not(:hover) .detail { display: none; }"
    ".mark:hover > circle:first-child, .mark:focus > circle:first-child { fill: #797979; fill-opacity: 0.4; }")
  "The style of the interactive page.")

(defun shown-models (published)
  "The models that a reader can turn on and off: ours and every simulator in PUBLISHED, once for each
class."
  (remove-duplicates (cons "open-blackfire"
                           (mapcar (lambda (series) (getf series :simulator)) (series published)))
                     :test #'string= :key #'model-class :from-end t))

(defun interactive-page (parts published)
  "The lines of docs/benchmarks-interactive.html. It has HTML and CSS alone, and no script: a box at
the top hides what is of its class with CSS. Two braces side by side would mean something to
Jekyll, so there are none."
  (let ((models (shown-models published)))
    (append
     (list "---" "layout: default" "title: Benchmarks" "---" "<style>")
     *style*
     (loop for class in (mapcar #'model-class models)
           collect (format nil ".benchmarks:has(#show-~A:not(:checked)) .~A { display: none; }" class class))
     (list "</style>"
           "<div class=\"benchmarks\">"
           "<h1>Benchmarks</h1>"
           "<p>Point at a mark, tap it, or reach it with the Tab key, and its value shows in its row or below the chart. <a href=\"benchmarks.html\">The page of images</a> has the same charts.</p>"
           "<p class=\"models\">Show:")
     (loop for model in models
           collect (format nil "<label><input type=\"checkbox\" id=\"show-~A\" checked> ~A</label>"
                           (model-class model) (escaped model)))
     (list "</p>")
     (fold-quantum-circuits parts)
     (list "<p>Back to <a href=\"index.html\">Documentation</a></p>"
           "</div>"))))

;;; Files

(defun part-charts (parts)
  "The charts in PARTS."
  (loop for part in parts when (eq :chart (first part)) collect (second part)))

(defun text-lines (text)
  "The lines of the string TEXT."
  (with-input-from-string (stream text)
    (loop for line = (read-line stream nil) while line collect line)))

(defun page-files (published runs &key pairs profiles)
  "Every page and image that is written from the figures PUBLISHED, the RUNS, the PAIRS and the
PROFILES: a list of conses of a file, named from the top of the checkout, and its lines."
  (let ((parts (page-parts published runs pairs profiles)))
    (list* (cons "benchmarks/comparison.md" (comparison published runs))
           (cons "docs/benchmarks.md" (markdown-page parts))
           (cons "docs/benchmarks-interactive.html" (interactive-page parts published))
           (loop for chart in (part-charts parts)
                 collect (cons (format nil "docs/~A~A.svg" *image-folder* (chart-name chart))
                               (text-lines (chart-svg chart)))))))

(defun read-profiles (folder)
  "The profiles in the folder profiles/ of FOLDER, the oldest first."
  (sort (mapcar #'read-records (directory (merge-pathnames "profiles/*.sexp" folder)))
        #'string< :key (lambda (profile) (getf (first profile) :date))))

(defun checkout-pages ()
  "The PAGE-FILES of the runs and figures in this checkout."
  (page-files (read-records (benchmarks-file "published.sexp"))
              (read-runs (results-folder))
              :pairs (read-pairs (results-folder))
              :profiles (read-profiles (results-folder))))

(defun write-pages (&key (files (checkout-pages))
                         (folder (asdf:system-source-directory "open-blackfire")))
  "Write FILES, as PAGE-FILES returns them, under FOLDER. Returns their names. Images of charts that
are not made any more are left where they are."
  (loop for (name . lines) in files
        for file = (merge-pathnames name folder)
        do (with-open-file (stream (ensure-directories-exist file)
                                   :direction :output :if-exists :supersede)
             (dolist (line lines) (write-line line stream)))
        collect name))
