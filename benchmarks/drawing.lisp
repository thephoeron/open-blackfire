;;;; benchmarks/drawing.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Charts are drawn as SVG, by the functions here, on no background of their own. Every color has
;;;; nearly the same contrast on white and on #0d1117, GitHub's dark page: 4.30 to 4.40 to 1, where
;;;; 4.35 on both is the most that is possible. Coordinates are whole numbers, so every Lisp writes
;;;; the same drawing.

(in-package #:blackfire/benchmarks)

(defparameter *ink* "#797979"
  "The gray of text, axes and grids.")

(defparameter *models*
  '(("open-blackfire" "#0578e7" nil)
    ("cl-photonic" "#0578e7" nil)
    ("SliQSim" "#cd5400" "9 4")
    ("FeynmanDD" "#e11f97" "2 4")
    ("DDSIM" "#038d25" "8 3 2 3"))
  "The color of each model that has one of its own, and the dashes of its line. The dashes tell
apart what a reader may see as one color.")

(defparameter *other-models* '("#795ffe" "14 4")
  "The color and the dashes of all other models, whose names stand beside their lines.")

(defparameter *drawing* (make-broadcast-stream)
  "The stream that a drawing is written to.")

(defparameter *interactive* nil
  "True while a drawing for the interactive page is made. Its marks then say more when they are
pointed at.")

(defparameter *detail-line* 0
  "Where the text of a mark that is pointed at stands, in the present drawing.")

(defun model-look (model)
  "A list of the color and the dashes of MODEL. DDSIM's stochastic simulator looks like DDSIM."
  (or (rest (find-if (lambda (entry) (uiop:string-prefix-p (first entry) model)) *models*))
      *other-models*))

(defun model-class (model)
  "The CSS class of what belongs to MODEL: a word of its letters and digits in lower case. Our two
libraries share one."
  (format nil "m-~A" (if (string= "cl-photonic" model)
                         "openblackfire"
                         (remove-if-not #'alphanumericp (string-downcase model)))))

(defun escaped (text)
  "TEXT with &, <, > and quotes as character references."
  (with-output-to-string (stream)
    (loop for character across text
          do (case character
               (#\& (write-string "&amp;" stream))
               (#\< (write-string "&lt;" stream))
               (#\> (write-string "&gt;" stream))
               (#\" (write-string "&quot;" stream))
               (t (write-char character stream))))))

(defun text-width (text)
  "About how wide TEXT is at the size of 12 pixels, a little more rather than less."
  (loop for character across text
        sum (cond ((upper-case-p character) 9) ((find character " .,:iljtf1-") 5) (t 7))))

(defun draw-text (x y text &key (size 12) (anchor "start") bold class)
  "Write TEXT at X and Y. ANCHOR is start, middle or end, the part of it that stands at X."
  (format *drawing* "<text~@[ class=\"~A\"~] x=\"~D\" y=\"~D\" font-size=\"~D\" text-anchor=\"~A\"~:[~; font-weight=\"700\"~] fill=\"~A\">~A</text>~%"
          class x y size anchor bold *ink* (escaped text)))

(defun draw-line (points &key (color *ink*) (width 1) dashes faint)
  "Draw a line through POINTS, a list of lists of two coordinates."
  (format *drawing* "<polyline points=\"~{~{~D,~D~}~^ ~}\" fill=\"none\" stroke=\"~A\" stroke-width=\"~D\" stroke-linejoin=\"round\"~@[ stroke-dasharray=\"~A\"~]~:[~; stroke-opacity=\"0.4\"~]/>~%"
          points color width dashes faint))

(defun draw-shape (x y color shape)
  "Draw a mark with its middle at X and Y: a :DOT, a :RING, for :OVER a triangle
that points up, or for :BEYOND one that points to the left."
  (ecase shape
    (:dot (format *drawing* "<circle cx=\"~D\" cy=\"~D\" r=\"5\" fill=\"~A\"/>~%" x y color))
    (:ring (format *drawing* "<circle cx=\"~D\" cy=\"~D\" r=\"4\" fill=\"none\" stroke=\"~A\" stroke-width=\"2\"/>~%"
                   x y color))
    (:beyond (format *drawing* "<polygon points=\"~D,~D ~D,~D ~D,~D\" fill=\"~A\"/>~%"
                     (- x 6) y (+ x 5) (- y 6) (+ x 5) (+ y 6) color))
    (:over (format *drawing* "<polygon points=\"~D,~D ~D,~D ~D,~D\" fill=\"~A\"/>~%"
                   x (- y 6) (+ x 6) (+ y 5) (- x 6) (+ y 5) color))))

(defun draw-mark (x y model shape detail &optional line)
  "Draw a mark of MODEL. On the interactive page it can be pointed at and reached with the Tab key,
and then shows DETAIL, at the right end of the text at the height LINE, or else below the chart."
  (let ((color (first (model-look model))))
    (cond (*interactive*
           (format *drawing* "<g class=\"mark\" tabindex=\"0\"><circle cx=\"~D\" cy=\"~D\" r=\"11\" fill=\"transparent\"/>~%"
                   x y)
           (draw-shape x y color shape)
           (if line
               (draw-text 492 line detail :class "detail" :anchor "end")
               (draw-text 8 *detail-line* detail :class "detail" :bold t))
           (format *drawing* "</g>~%"))
          (t (draw-shape x y color shape)))))

(defun call-with-model (model function)
  "Draw what FUNCTION draws as a group that belongs to MODEL."
  (format *drawing* "<g class=\"~A\">~%" (model-class model))
  (funcall function)
  (format *drawing* "</g>~%"))

(defun drawing (title width height function &optional rows)
  "The SVG that FUNCTION draws, a string. TITLE is for readers who can't see it. The interactive page
gets a line more at the bottom for what the marks say, unless they say it in ROWS."
  (let ((*detail-line* (+ height 14))
        (height (if (and *interactive* (not rows)) (+ height 22) height)))
    (with-output-to-string (*drawing*)
      (format *drawing* "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"~D\" height=\"~D\" viewBox=\"0 0 ~D ~D\" role=\"~:[img~;group~]\" font-family=\"Noto Sans, Helvetica, Arial, sans-serif\">~%<title>~A</title>~%"
              width height width height *interactive* (escaped title))
      (funcall function)
      (format *drawing* "</svg>~%"))))

;;; Scales

(defun log-scale (from to start end)
  "The function that takes a positive number to a coordinate, 10^FROM to START and 10^TO to END, in
equal steps for equal factors."
  (lambda (number)
    ;; Lisps differ in the last bits of LOG, so a coordinate halfway between two whole numbers is
    ;; moved a little to be the greater one in all of them.
    (floor (+ start 500001d-6
              (* (- end start) (/ (- (log (float number 1d0) 10d0) from) (- to from)))))))

(defun power-below (number)
  "The exponent of the largest power of ten that is not above the positive NUMBER."
  (let ((exact (rational number)))
    (if (>= exact 1)
        (loop for power from 0 while (<= (expt 10 (1+ power)) exact) finally (return power))
        (loop for power downfrom -1 while (> (expt 10 power) exact) finally (return power)))))

(defun decades (numbers)
  "The exponents of the powers of ten just below and above the positive NUMBERS, at least one
apart, as two values."
  (let* ((low (power-below (reduce #'min numbers)))
         (most (reduce #'max numbers))
         (high (power-below most)))
    (values low (if (and (= (rational most) (expt 10 high)) (> high low)) high (1+ high)))))

(defun seconds-label (seconds)
  "SECONDS in a unit that keeps the number short."
  (cond ((>= seconds 995/10) (format nil "~:D s" (parse-integer (two-digits seconds))))
        ((>= seconds 995/10000) (format nil "~A s" (two-digits seconds)))
        ((>= seconds 995/10000000) (format nil "~A ms" (two-digits (* 1000 (rational seconds)))))
        (t (format nil "~A us" (two-digits (* 1000000 (rational seconds)))))))

(defun power-label (power)
  "10^POWER seconds in words."
  (cond ((>= power 0) (format nil "~:D s" (expt 10 power)))
        ((= power -1) "0.1 s")
        ((>= power -4) (elt '("10 ms" "1 ms" "0.1 ms") (- -2 power)))
        (t (elt '("10 us" "1 us" "0.1 us") (min 2 (- -5 power))))))
