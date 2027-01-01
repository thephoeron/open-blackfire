;;;; tests/tools/quantum-statistics.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Asks the questions of tests/quantum-statistics.lisp again, with new seeds and as many runs as wanted, and prints the tables of
;;;; docs/quantum-statistics.md. From the repository root, on SBCL:
;;;;
;;;;   sbcl --non-interactive --no-userinit --load tests/tools/quantum-statistics.lisp
;;;;
;;;; The environment can have ROUNDS, how often everything is asked (10 if not given), RUNS, for each setting (20000), and SEED, an integer. Without SEED one is drawn. It is
;;;; printed, so that a result can be had again. This is what a failed test is repeated with. It exits with 1 when a right system was refused.

(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))
(push (uiop:getcwd) asdf:*central-registry*)
(handler-bind ((warning #'muffle-warning))
  (funcall (find-symbol "QUICKLOAD" "QL") "open-blackfire/test" :silent t))

(in-package #:open-blackfire-test)

(defun asked-integer (name default)
  "The integer in the environment variable NAME, or DEFAULT."
  (let ((text (uiop:getenv name)))
    (if (and text (string/= "" text)) (parse-integer text) default)))

(defparameter *rounds* (asked-integer "ROUNDS" 10)
  "How often each question is asked.")

(defparameter *runs* (asked-integer "RUNS" 20000)
  "How many runs each setting gets.")

(defparameter *seed* (asked-integer "SEED" (random (expt 2 40) (make-random-state t)))
  "What all seeds are drawn from.")

(defparameter *seeds* (make-prng *seed*)
  "The generator of the seeds.")

(defun new-seed ()
  "A seed that was not used before, but for a chance of about 1 in 2^40."
  (draw (integers 0 (1- (expt 2 40))) *seeds*))

(defparameter *questions* '(:each-count :spread :signal :state :quantum)
  "The questions, in the order of the tables. What is asked about results in time is a question about each count.")

;;; ------------------------------------------------------------------
;;; Right systems

(defun right-verdicts ()
  "A list of property lists: the doubts about virtual quantum systems, each with a new seed."
  (append
   (loop for (count program) in *programs*
         collect (verdicts-on (library-source count (new-seed)) count program :runs *runs*))
   (destructuring-bind (count program) (draw-program (new-seed))
     (list (verdicts-on (library-source count (new-seed)) count program :runs *runs*)))
   (destructuring-bind (count program) (second *programs*)
     (let ((record (record-of (library-source count (new-seed)) program *slanted-axes* *runs* :steps '(2))))
       (multiple-value-bind (sum runs) (bell-sum record 3)
         (list (list :quantum (above-doubt sum (* 2 (sqrt 2d0)) runs 4))))))
   (loop for (program count) in (list (list *looks* 1) (list *teleportation* 3))
         collect (list :each-count (in-time-doubt (library-in-time program count (min *runs* 4000) (new-seed)) (in-time-chances program count))))))

(defun print-right-systems ()
  "Ask about right systems, print how the doubts are spread, and return how many verdicts refused one."
  (let* ((verdicts (loop repeat *rounds* append (right-verdicts)))
         (wrong 0))
    (format t "~2%Right systems, ~D round~:P, ~D runs for each setting~%~%| Question | Verdicts | Doubt 1/2 or less | 1/10 or less | Smallest | Refused |~%| --- | ---: | ---: | ---: | ---: | ---: |~%" *rounds* *runs*)
    (dolist (question *questions* wrong)
      (let* ((doubts (loop for verdict in verdicts for doubt = (getf verdict question) when doubt collect doubt))
             (refused (count-if #'refused-p doubts)))
        (incf wrong refused)
        (format t "| ~(~A~) | ~D | ~,2F | ~,2F | ~,1,,,,,'eE | ~D |~%" question (length doubts)
                (/ (count-if (lambda (doubt) (<= doubt 1/2)) doubts) (length doubts))
                (/ (count-if (lambda (doubt) (<= doubt 1/10)) doubts) (length doubts))
                (float (reduce #'min doubts) 1d0) refused)))))

;;; ------------------------------------------------------------------
;;; Wrong systems

(defun print-wrong-systems ()
  "Print how many rounds out of *ROUNDS* each question refuses each of the WRONG-SYSTEMS in."
  (setf *wrong-draws* (make-prng (new-seed)))
  (format t "~2%Wrong systems of 2 qubits, refused in so many of ~D round~:P, ~D runs for each setting~%~%| System | each count | spread | signal | state |~%| --- | ---: | ---: | ---: | ---: |~%" *rounds* *runs*)
  (destructuring-bind (count program) (second *programs*)
    (let ((means (reference-means program count)))
      ;; The last two need many groups of runs for the question about spread, so theirs come in 10 groups.
      (loop for (name source nil batches) in (append (wrong-systems count means)
                                                     (list (list "no chance at all, in 10 groups" (even-source count) nil 10)
                                                           (list "each result written down 4 times, in 10 groups" (repeated-source count 4) nil 10)))
            for groups = (or batches 1)
            for refusing = (loop repeat *rounds* append (refusing (verdicts-on source count program :runs (floor *runs* groups) :batches groups :means means)))
            do (format t "| ~A |~{ ~D |~}~%" name (loop for question in '(:each-count :spread :signal :state) collect (count question refusing)))))))

;;; ------------------------------------------------------------------
;;; The smallest faults

(defun least-refused-count (runs chance questions)
  "The smallest count above what is expected that refuses a system, when it is one of QUESTIONS."
  (loop with low = (ceiling (* runs chance)) and high = (1+ runs)
        while (< low high)
        do (let ((middle (floor (+ low high) 2)))
             (if (refused-p (* questions (count-doubt middle runs chance)))
                 (setf high middle)
                 (setf low (1+ middle))))
        finally (return low)))

(defun chance-from (count runs chance)
  "The chance of COUNT or more of RUNS."
  (side-sum (count-chance count runs chance) count runs (lambda (j) (/ (* (- runs j -1) chance) (* j (- 1 chance))))))

(defun smallest-fault (runs chance questions)
  "How far the true chance has to be above CHANCE so that the count is refused 999 times in 1,000."
  (let ((count (least-refused-count runs chance questions)))
    (loop with low = (float chance 1d0) and high = (- 1 1d-9)
          repeat 50
          do (let* ((middle (/ (+ low high) 2))
                    ;; Far above COUNT the sum of the other side is the one that is exact.
                    (found (if (> (* runs middle) count)
                               (- 1 (chance-from (- runs count -1) runs (- 1 middle)))
                               (chance-from count runs middle))))
               (if (< found 999/1000) (setf low middle) (setf high middle)))
          finally (return (- high chance)))))

(defun print-smallest-faults ()
  "Print SMALLEST-FAULT for a program of 8 operations on 2 qubits, which has 504 questions at each group of runs."
  (format t "~2%The smallest faults of one count that are found 999 times in 1,000~%~%| Runs for each setting | Expected 1/2 | Expected 1/10 | Expected 0 |~%| ---: | ---: | ---: | ---: |~%")
  (dolist (runs '(1000 10000 100000))
    (format t "| ~:D |~{ ~,5F |~}~%" runs (loop for chance in '(1/2 1/10 0) collect (smallest-fault runs chance 504)))))

(format t "~%Seed ~D~%" *seed*)
(print-smallest-faults)
(print-wrong-systems)
(let ((refused (print-right-systems)))
  (format t "~2%~:[~D verdict~:P refused a right system. Explain it before anything else.~;No right system was refused.~]~%" (zerop refused) refused)
  (uiop:quit (if (zerop refused) 0 1)))
