;;;; benchmarks/timing.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

;;;; Timing a function, within limits of time and memory.

(in-package #:blackfire/benchmarks)

(defparameter *memory-limit* 2000000000
  "The largest heap, in bytes, that a quantum circuit may go on with.")

(defparameter *call-limit* 20
  "The longest that one call may take, in seconds. Each workload binds it to its own.")

(defparameter *deadline* nil
  "The internal real time at which the present call is given up, or NIL.")

(defparameter *next-heap-check* 0
  "The internal real time before which the heap is not looked at again, since looking may be
slow.")

(define-condition out-of-bounds (error)
  ((reason :initarg :reason :reader out-of-bounds-reason
           :documentation "What ran out: :TIME or :MEMORY."))
  (:documentation "Signaled between two parts of a quantum circuit when a call is over a limit.")
  (:report (lambda (condition stream)
             (format stream "out of ~(~A~)" (out-of-bounds-reason condition)))))

(defun collect-garbage ()
  "Collect all the garbage, where this Lisp has a way to ask for it."
  #+sbcl (sb-ext:gc :full t)
  #+lispworks (hcl:gc-generation t)
  #-(or sbcl lispworks) nil)

(defun heap-size ()
  "The bytes in use, garbage included, or 0 where this Lisp has no way to tell."
  #+sbcl (sb-kernel:dynamic-usage)
  #+lispworks (getf (system:room-values) :total-allocated)
  #-(or sbcl lispworks) 0)

(defun seconds-since (start)
  "The seconds from the internal real time START to now, a double-float."
  (/ (float (- (get-internal-real-time) start) 1d0) internal-time-units-per-second))

(defun check-limits ()
  "Signal OUT-OF-BOUNDS when the present call has had its time, or, once a second, when the
heap has grown past its limit and collecting the garbage does not help."
  (let ((now (get-internal-real-time)))
    (when (and *deadline* (> now *deadline*))
      (error 'out-of-bounds :reason :time))
    (when (> now *next-heap-check*)
      (setf *next-heap-check* (+ now internal-time-units-per-second))
      (when (> (heap-size) *memory-limit*)
        (collect-garbage)
        (when (> (heap-size) *memory-limit*)
          (error 'out-of-bounds :reason :memory))))))

(defun call-time (function calls)
  "The mean seconds of a call of FUNCTION over CALLS calls in a row, and the last result."
  (let ((result nil) (start (get-internal-real-time)))
    (loop repeat calls
          do (let ((*deadline* (+ (get-internal-real-time)
                                  (* *call-limit* internal-time-units-per-second))))
               (setf result (funcall function))))
    (values (/ (seconds-since start) calls) result)))

(defun round-size (function)
  "The number of calls of FUNCTION that fill a round, a power of 2 whose calls take a fifth of
a second or more, and as further values the mean seconds of these calls and the last
result. It starts from one call, since a clock may tick only every few milliseconds."
  (loop for calls = 1 then (* 2 calls)
        do (multiple-value-bind (seconds result) (call-time function calls)
             (when (>= (* calls seconds) 0.2d0)
               (return (values calls seconds result))))))

(defun round-times (function calls)
  "The mean seconds of a call of FUNCTION in each of up to five rounds of CALLS calls. No
round is started after three seconds."
  (loop with start = (get-internal-real-time)
        repeat 5
        collect (call-time function calls)
        while (< (seconds-since start) 3)))

(defun time-trial (function)
  "A property list with the median, least and greatest seconds of a call of FUNCTION, over
the rounds of ROUND-TIMES, and as a second value the result of a call. The calls that find
the size of a round are not counted, unless one call takes more than three seconds: that
one is then the only one."
  (collect-garbage)
  (multiple-value-bind (calls seconds result) (round-size function)
    (let ((sorted (sort (if (> seconds 3)
                            (list seconds)
                            (round-times function calls))
                        #'<)))
      (values (list :median (elt sorted (floor (length sorted) 2))
                    :least (first sorted)
                    :greatest (first (last sorted))
                    :rounds (length sorted)
                    :calls-per-round calls)
              result))))
