;;;; tests/wrong-systems.lisp

;;;; Copyright (c) 2027, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:open-blackfire-test)

;;; Systems that are wrong on purpose, and which of the questions of tests/quantum-statistics.lisp refuse them. A question that refuses none would tell nothing. Some of these are good quantum systems that do another thing
;;; than they say, so that only a question with a reference can find it. The others break a law of quantum mechanics.
;;;
;;; Each is a source, as LIBRARY-SOURCE returns one. They draw from the chances that they have, by a generator of their own. The rule for seeds is the same as there: a seed is written down before its result is seen, and stays.

(defvar *wrong-draws* (make-prng 0)
  "The generator of the sources here. Each test starts it from a seed of its own.")

(defun next-share ()
  "A drawn double-float from 0 and below 1."
  (/ (draw (integers 0 (1- (expt 2 52))) *wrong-draws*) (float (expt 2 52) 1d0)))

(defun drawn-count (runs chance)
  "How many of RUNS runs find what has the CHANCE, drawn with the chances of the binomial distribution. The numbers are gone through from the likeliest one outwards, so few steps are needed."
  (let ((chance (min 1d0 (max 0d0 chance)))
        (middle (floor (* runs (min 1 (max 0 chance)))))
        (left (next-share)))
    (if (or (<= chance 0) (>= chance 1))
        middle
        (let* ((odds (/ chance (- 1 chance)))
               (up (count-chance middle runs chance))
               (down up))
          (decf left up)
          (loop for high from (1+ middle)
                for low downfrom (1- middle)
                while (and (plusp left) (or (<= high runs) (>= low 0)) (> (max up down) 1d-25))
                do (when (<= high runs)
                     (setf up (if (> up 1d-200) (/ (* up (- runs high -1) odds) high) 0d0))
                     (decf left up)
                     (when (minusp left) (return-from drawn-count high)))
                   (when (>= low 0)
                     (setf down (if (> down 1d-200) (/ (* down (1+ low)) (* (- runs low) odds)) 0d0))
                     (decf left down)
                     (when (minusp left) (return-from drawn-count low))))
          middle))))

(defun drawn-counts (chances runs)
  "How often each place of the vector CHANCES came up in RUNS runs."
  (let ((rest (reduce #'+ chances))
        (left runs))
    (map 'vector (lambda (chance)
                   (let ((count (if (and (plusp left) (plusp rest)) (drawn-count left (/ chance rest)) 0)))
                     (decf left count)
                     (setf rest (max 0d0 (- rest chance)))
                     count))
         ;; The last place gets what is left, since its share of the rest is 1.
         chances)))

(defun source-of-means (function)
  "The source that draws from the chances that belong to the means which FUNCTION returns for a program, a number of operations and axes."
  (let ((known (make-hash-table :test 'equal)))
    (lambda (program step axes runs)
      (let ((key (list program step axes)))
        (drawn-counts (or (gethash key known)
                          (setf (gethash key known) (chances-of (funcall function program step axes))))
                      runs)))))

(defun reference-source (count &key (change #'identity) (between #'identity))
  "The reference as a source on COUNT qubits, for the program that CHANGE makes of the one that is asked for. BETWEEN is done to the density matrix after each operation."
  (let ((known (make-hash-table :test 'equal)))
    (source-of-means (lambda (program step axes)
                       (let ((states (or (gethash program known)
                                         (setf (gethash program known)
                                               (let ((state (first-state count)))
                                                 (coerce (cons state (loop for operation in (funcall change program)
                                                                           do (setf state (funcall between (changed-by (textbook-maps operation count) state)))
                                                                           collect state))
                                                         'vector))))))
                         (parity-means (aref states step) axes))))))

(defun changed-means-source (count function)
  "A source whose means are what FUNCTION makes of those of the reference on COUNT qubits, for a number of operations and axes."
  (let ((references (make-hash-table :test 'equal)))
    (source-of-means (lambda (program step axes)
                       (funcall function
                                (funcall (or (gethash program references)
                                             (setf (gethash program references) (reference-means program count)))
                                         step axes)
                                step axes)))))

(defun with-replaced (old function)
  "A function that returns a program with what FUNCTION makes of its first operation named OLD in place of this."
  (lambda (program)
    (let ((place (position old program :key #'first)))
      (append (subseq program 0 place) (list (funcall function (nth place program))) (nthcdr (1+ place) program)))))

(defun without-coherence (state)
  "STATE without what is beside its diagonal."
  (table (array-dimension state 0) (array-dimension state 0) (lambda (i j) (if (= i j) (aref state i j) 0))))

(defun with-noise-on-all (count name chance)
  "What a density matrix of COUNT qubits becomes when each has the noise NAME with CHANCE."
  (let ((maps (loop for qubit below count collect (textbook-maps (list name qubit chance) count))))
    (lambda (state) (reduce (lambda (state maps) (changed-by maps state)) maps :initial-value state))))

(defun means-apart (means step axes)
  "MEANS as if each qubit had the right ones, and none knew of another."
  (declare (ignore step))
  (let ((count (length axes)))
    (coerce (loop for mask below (length means)
                  collect (loop with product = 1d0
                                for qubit below count
                                when (= 1 (bit-at mask qubit count)) do (setf product (* product (aref means (ash 1 (- count 1 qubit)))))
                                finally (return product)))
            'vector)))

(defun stronger-means (factor)
  "A function that makes means FACTOR times as large, or as large as they can be without a chance below 0."
  (lambda (means step axes)
    (declare (ignore step axes))
    (let* ((even (/ (length means)))
           (factor (loop for chance across (chances-of means)
                         when (< chance even) minimize (/ even (- even chance)) into most
                         finally (return (if most (min factor most) factor)))))
      (coerce (loop for mask from 0 for mean across means collect (if (zerop mask) mean (* factor mean))) 'vector))))

(defun powered-means (exponent)
  "A function that makes means those of chances that go with the sizes of the amplitudes to the EXPONENT in place of 2."
  (lambda (means step axes)
    (declare (ignore step axes))
    (let* ((powers (map 'vector (lambda (chance) (if (< chance 1d-12) 0d0 (expt chance (/ exponent 2d0)))) (chances-of means)))
           (sum (reduce #'+ powers)))
      (signed-sums (map 'vector (lambda (power) (/ power sum)) powers)))))

(defun knowing-means (chance)
  "A function that changes the means as if the bit of the last qubit were exchanged with CHANCE in the runs where qubit 0 is measured along x."
  (lambda (means step axes)
    (declare (ignore step))
    (if (eq :x (first axes))
        (coerce (loop for mask from 0 for mean across means collect (if (oddp mask) (* (- 1 (* 2 chance)) mean) mean)) 'vector)
        means)))

(defun mirrored-means (means step axes)
  "MEANS as if the last qubit's result along y were the other one from the third operation on. For one qubit alone this takes states to states."
  (if (and (>= step 3) (eq :y (first (last axes))))
      (coerce (loop for mask from 0 for mean across means collect (if (oddp mask) (- mean) mean)) 'vector)
      means))

(defun settled-source (count)
  "Results that are settled beforehand for the Bell pair: each pair of qubits brings a number 1 or -1 for x, for y and for z, the same for both but the opposite for y. Along another axis the sign of their sum decides, each
times its number in the axis, and a coin when that is 0."
  (declare (ignore count))
  (source-of-means
   (lambda (program step axes)
     (declare (ignore program step))
     (flet ((mean (card axis)
              (signum (loop for number in (case axis (:x '(1 0 0)) (:y '(0 1 0)) (:z '(0 0 1)) (t axis))
                            for value in card sum (* number value)))))
       (let ((means (vector 1d0 0d0 0d0 0d0)))
         (dolist (x '(1 -1) means)
           (dolist (y '(1 -1))
             (dolist (z '(1 -1))
               (let ((first (mean (list x y z) (first axes)))
                     (second (mean (list x (- y) z) (second axes))))
                 (incf (aref means 1) (/ second 8d0))
                 (incf (aref means 2) (/ first 8d0))
                 (incf (aref means 3) (/ (* first second) 8d0)))))))))))

(defun box-source (count share)
  "The reference, but for the settings of Bell's test: there in the SHARE of the runs the results agree, or disagree for the last setting, every time."
  (changed-means-source count
                        (lambda (means step axes)
                          (declare (ignore step))
                          (let ((place (position axes *slanted-axes* :test #'equal)))
                            (if place
                                (vector 1d0 (* (- 1 share) (aref means 1)) (* (- 1 share) (aref means 2))
                                        (+ (* (- 1 share) (aref means 3)) (* share (if (= 3 place) -1 1))))
                                means)))))

(defun even-source (count)
  "No chance at all: the counts are the whole numbers nearest to what is expected, and add up to the number of runs."
  (let ((references (make-hash-table :test 'equal)))
    (lambda (program step axes runs)
      (let* ((chances (chances-of (funcall (or (gethash program references)
                                               (setf (gethash program references) (reference-means program count)))
                                           step axes)))
             (counts (map 'vector (lambda (chance) (floor (+ (* runs chance) 1d-6))) chances)))
        (loop for k = 0 then (mod (1+ k) (length counts))
              while (< (reduce #'+ counts) runs)
              do (when (> (aref chances k) 1d-9) (incf (aref counts k))))
        counts))))

(defun repeated-source (count times)
  "The reference, which writes down each result TIMES times."
  (let ((reference (reference-source count)))
    (lambda (program step axes runs)
      (map 'vector (lambda (number) (* times number)) (funcall reference program step axes (floor runs times))))))

;;; ------------------------------------------------------------------
;;; What refuses them

(defun refusing (doubts)
  "The questions in the property list DOUBTS that refuse a system."
  (loop for (question doubt) on doubts by #'cddr when (refused-p doubt) collect question))

(defun wrong-systems (count means)
  "A list of lists (NAME SOURCE QUESTIONS) for systems of COUNT qubits that QUESTIONS, and maybe more, have to refuse when the program is the second of *PROGRAMS*. MEANS is its reference."
  (list (list "T done as S" (reference-source count :change (with-replaced :t (lambda (operation) (cons :s (rest operation))))) '(:each-count))
        (list "CNOT turned around" (reference-source count :change (with-replaced :cnot (lambda (operation) (cons :cnot (reverse (rest operation)))))) '(:each-count))
        (list "errors of 1/200" (reference-source count :between (with-noise-on-all count :depolarize 1/200)) '(:each-count))
        (list "no coherence" (reference-source count :between #'without-coherence) '(:each-count))
        (list "qubits apart" (changed-means-source count #'means-apart) '(:each-count))
        (list "a qubit that knows an axis" (changed-means-source count (knowing-means 1/20)) '(:each-count :signal :state))
        (list "means 1.2 times too large" (changed-means-source count (stronger-means 1.2d0)) '(:each-count :state))
        (list "exponent 3" (changed-means-source count (powered-means 3)) '(:each-count :signal :state))
        (list "one of a pair mirrored" (changed-means-source count #'mirrored-means) '(:each-count :state))))

(deftest sources-draw-what-they-should
    (:suite statistics-checks
     :claim "DRAWN-COUNT has the mean and the variance of the binomial distribution over 2,000 draws for 4 chances, to 5 standard deviations, and the reference as a source is not refused")
  (setf *wrong-draws* (make-prng 20270201))
  (loop for (runs chance) in '((10 0.3d0) (1000 0.5d0) (1000 0.001d0) (20000 0.9d0))
        for counts = (loop repeat 2000 collect (drawn-count runs chance))
        for mean = (/ (reduce #'+ counts) 2000d0)
        for variance = (* runs chance (- 1 chance))
        do (expect (< (abs (- mean (* runs chance))) (* 5 (sqrt (/ variance 2000)))) (format nil "the mean ~F" mean))
           ;; The variance of the squared deviation is about 2 VARIANCE^2 + VARIANCE.
           (expect (< (abs (- variance (/ (loop for count in counts sum (expt (- count (* runs chance)) 2)) 2000)))
                      (* 5 (sqrt (/ (+ variance (* 2 variance variance)) 2000))))))
  (expect-equal 0 (drawn-count 100 0))
  (expect-equal 100 (drawn-count 100 1))
  (loop for (count program) in *programs*
        do (expect-equal '() (refusing (verdicts-on (reference-source count) count program :runs 20000)))))

(deftest wrong-systems-are-refused
    (:suite statistics-checks
     :claim "With 20,000 runs for each setting after each operation, quantum systems of 2 qubits that do another thing than they say are refused by each count alone: T done as S, a CNOT that is turned around, an error of 1 in 200 that nobody told. A system without coherence and one whose qubits know nothing of each other are refused by it too. Three laws that need no reference refuse what breaks them: a qubit that knows the axis of another, means that are too large, chances with another exponent, and half of a pair that is mirrored along y")
  (setf *wrong-draws* (make-prng 20270202))
  (destructuring-bind (count program) (second *programs*)
    (loop with means = (reference-means program count)
          for (name source questions) in (wrong-systems count means)
          for refusing = (refusing (verdicts-on source count program :runs 20000 :means means))
          do (expect (subsetp questions refusing) (format nil "~A: refused by ~S" name refusing))
             ;; A law can't refuse what is a quantum system.
             (when (equal '(:each-count) questions)
               (expect (not (intersection '(:signal :state) refusing)) (format nil "~A: refused by ~S" name refusing))))))

(deftest a-lack-of-chance-is-refused
    (:suite statistics-checks
     :claim "Counts that are exactly as expected pass every question but the one on the spread of chance, which refuses them, and so it does when each result is written down 4 times")
  (setf *wrong-draws* (make-prng 20270203))
  (destructuring-bind (count program) (second *programs*)
    (loop for source in (list (even-source count) (repeated-source count 4))
          for refusing = (refusing (verdicts-on source count program :runs 1000 :batches 10))
          do (expect (member :spread refusing) (format nil "~S" refusing)))
    (expect-equal '(:spread) (refusing (verdicts-on (even-source count) count program :runs 1000 :batches 10)))))

(deftest what-only-slanted-axes-show
    (:suite statistics-checks
     :claim "Results that are settled beforehand give a Bell pair the right counts along all settings of x, y and z, so nothing refuses them there. Along slanted axes each count does, and the sum of Bell's test stays at 2. A box that agrees more than quantum mechanics allows, in 1 of 10 runs, goes above 2 root 2 and is refused")
  (setf *wrong-draws* (make-prng 20270204))
  (destructuring-bind (count program) (second *programs*)
    (let* ((pair (subseq program 0 2))
           (means (reference-means pair count))
           (runs 100000))
      (flet ((along (settings source) (record-of source pair settings runs :steps '(2)))
             (sum-of (record) (bell-sum record 3)))
        (let ((settled (settled-source count))
              (box (box-source count 1/10)))
          (expect (not (refused-p (each-count-doubt (along (all-axes count) settled) means))))
          (expect (not (refused-p (signal-doubt (along (all-axes count) settled)))))
          (expect (not (refused-p (state-doubt (along (all-axes count) settled) (along (all-axes count) settled)))))
          (let ((slanted (along *slanted-axes* settled)))
            (expect (refused-p (each-count-doubt slanted means)))
            (expect (not (refused-p (above-doubt (sum-of slanted) 2 runs 4)))))
          (expect (not (refused-p (each-count-doubt (along (all-axes count) box) means))))
          (let ((slanted (along *slanted-axes* box)))
            (expect (refused-p (above-doubt (sum-of slanted) (* 2 (sqrt 2d0)) runs 4)) (format nil "~,3F" (sum-of slanted)))
            (expect (refused-p (each-count-doubt slanted means)))))))))

(deftest wrong-measurements-are-refused
    (:suite statistics-checks
     :claim "4,000 runs each are enough to refuse a qubit whose state a measurement leaves as it was, looked at four times or used to bring a state to another qubit, and one without coherence when it brings a state to another")
  (setf *wrong-draws* (make-prng 20270205))
  (flet ((counts (chances)
           (loop for (bits) in chances
                 for number across (drawn-counts (map 'vector #'cdr chances) 4000)
                 when (plusp number) collect (cons bits number))))
    (loop for (program count options) in (list (list *looks* 1 '(:looking-changes-p nil)) (list *teleportation* 3 '(:looking-changes-p nil))
                                               (list *teleportation* 3 (list :between #'without-coherence)))
          for right = (in-time-chances program count)
          do (expect (not (refused-p (in-time-doubt (counts right) right))))
             (expect (refused-p (in-time-doubt (counts (apply #'in-time-chances program count options)) right)) (format nil "~S" options)))))
