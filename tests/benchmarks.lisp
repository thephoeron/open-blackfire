;;;; tests/benchmarks.lisp

;;;; Copyright (c) 2026, Claude (Anthropic), author, and "the Phoeron" Colin J.E. Lupton, maintainer.
;;;; Released under the MIT License. See open-blackfire/LICENSE for more information.

(in-package #:cl-user)

(defpackage #:open-blackfire-benchmarks-test
  (:use #:cl #:cl-falsify #:blackfire/benchmarks)
  (:import-from #:blackfire/quantum-register
                #:make-quantum-register
                #:quantum-register-error-bound
                #:quantum-register-hyperlattice
                #:run-quantum-circuit)
  (:import-from #:hyperlattices
                #:density-matrix
                #:exact-float)
  (:export #:all))

(in-package #:open-blackfire-benchmarks-test)

;;; The cl-falsify suite for OPEN-BLACKFIRE/BENCHMARKS. It judges no time that it measures,
;;; since times differ from machine to machine. It checks that the quantum circuits are the ones
;;; that the page names, that they leave the right states, that a run stays within its limits and
;;; can be read back, and that the page says what the data say.

(defsuite all :documentation "Every test of the benchmark and of the comparison.")
(defsuite quantum-circuits :parent all :documentation "The quantum circuits and their states.")
(defsuite runs :parent all :documentation "Runs of the benchmark, and their limits.")
(defsuite pages :parent all :documentation "The published figures and the page.")

;;; A state vector of its own, exact: whole numbers and complex whole numbers, with a common
;;; factor kept apart. Qubit 0 is the leftmost in |01...>.

(defun gate-numbers (name)
  "The entries a, b, c and d of [[a, b], [c, d]], a multiple of the textbook matrix of the
gate NAME, and as a second value the sum |a|^2 + |c|^2. A turn is by the angle whose half has
the cosine 2/sqrt(5) and the sine 1/sqrt(5)."
  (ecase name
    (:h (values '(1 1 1 -1) 2))
    (:x (values '(0 1 1 0) 1))
    (:s (values '(1 0 0 #C(0 1)) 1))
    (:z (values '(1 0 0 -1) 1))
    (:rx (values '(2 #C(0 -1) #C(0 -1) 2) 5))
    (:ry (values '(2 -1 1 2) 5))
    (:rz (values '(#C(2 -1) 0 0 #C(2 1)) 5))))

(defun turn-pairs (vector place numbers)
  "Apply the gate of NUMBERS to the qubit of weight 2^PLACE, in place in VECTOR."
  (destructuring-bind (a b c d) numbers
    (dotimes (index (length vector) vector)
      (unless (logbitp place index)
        (let* ((other (logior index (ash 1 place)))
               (zero (aref vector index))
               (one (aref vector other)))
          (setf (aref vector index) (+ (* a zero) (* b one))
                (aref vector other) (+ (* c zero) (* d one))))))))

(defun vector-after (count quantum-circuit)
  "The state vector of COUNT qubits after QUANTUM-CIRCUIT, and as a second value the square of its
length."
  (let ((vector (make-array (expt 2 count) :initial-element 0)) (square 1))
    (setf (aref vector 0) 1)
    (loop for (name first second) in quantum-circuit
          for place = (and (integerp first) (- count 1 first))
          do (case name
               ;; (:CONTROLLED (A B) (:Z C)) takes the sign of |...1...1...1...>.
               (:controlled (let ((mask (loop for qubit in (append first (rest second))
                                              sum (ash 1 (- count 1 qubit)))))
                              (dotimes (index (length vector))
                                (when (= mask (logand mask index))
                                  (setf (aref vector index) (- (aref vector index)))))))
               (:cz (dotimes (index (length vector))
                      (when (and (logbitp place index) (logbitp (- count 1 second) index))
                        (setf (aref vector index) (- (aref vector index))))))
               (:cnot (dotimes (index (length vector))
                        (when (and (logbitp place index) (not (logbitp (- count 1 second) index)))
                          (rotatef (aref vector index)
                                   (aref vector (logior index (ash 1 (- count 1 second))))))))
               (t (multiple-value-bind (numbers factor) (gate-numbers name)
                    (setf square (* square factor))
                    (turn-pairs vector place numbers)))))
    (values vector square)))

(defun square-of (number)
  "The square of the absolute value of NUMBER, exactly."
  (+ (* (realpart number) (realpart number)) (* (imagpart number) (imagpart number))))

(defun chance-along (count quantum-circuit zero one)
  "The exact chance that after QUANTUM-CIRCUIT each of COUNT qubits is found along ZERO|0> +
ONE|1>."
  (multiple-value-bind (vector square) (vector-after count quantum-circuit)
    (/ (square-of (loop for index below (length vector)
                        sum (* (aref vector index)
                               (expt one (logcount index))
                               (expt zero (- count (logcount index))))))
       square
       (expt (+ (* zero zero) (* one one)) count))))

(defun quantum-register-after (count quantum-circuit)
  "The hyperlattice that holds the state after QUANTUM-CIRCUIT, by the benchmark's own function."
  (quantum-register-hyperlattice (blackfire/benchmarks::run-within-limits count quantum-circuit)))

(defun quantum-circuit-maker (kind)
  "The function from a number of qubits and a seed to a quantum circuit of KIND."
  (ecase kind
    (:ghz (lambda (count seed) (declare (ignore seed)) (ghz count)))
    (:ghz-chain (lambda (count seed) (declare (ignore seed)) (ghz-chain count)))
    (:bernstein-vazirani (lambda (count seed) (declare (ignore seed)) (bernstein-vazirani count)))
    (:clifford (lambda (count seed) (drawn-quantum-circuit #'clifford-gate count (* 6 count) seed)))
    (:turns (lambda (count seed) (drawn-quantum-circuit #'turn-gate count (* 6 count) seed)))))

(defun drawn-quantum-circuit (gate count length seed)
  "A quantum circuit of LENGTH gates on COUNT qubits, drawn by GATE from SEED."
  (let ((draw (make-draw seed)))
    (loop repeat length collect (funcall gate count draw))))

(deftest quantum-circuits-leave-the-right-state
    (:suite quantum-circuits :trials 150 :evidence (:max-failure-rate 1/40)
     :claim "After every kind of quantum circuit in the benchmark, the quantum register gives the exact chances of a state vector computed apart from it, along |0...0> and along 2|0> + |1> on every qubit")
  (with-factors ((kind (one-of '(:ghz :ghz-chain :bernstein-vazirani :clifford :turns)))
                 (count (integers 2 6))
                 (seed (integers 0 4294967295)))
    (let* ((quantum-circuit (funcall (quantum-circuit-maker kind) count seed))
           (space (quantum-register-after count quantum-circuit)))
      (expect-equal (chance-along count quantum-circuit 1 0)
                    (blackfire/benchmarks::product-probability space count '(1 0)))
      (expect-equal (chance-along count quantum-circuit 2 1)
                    (blackfire/benchmarks::product-probability space count '(2 1))))))

(deftest published-quantum-circuits-are-the-published-ones
    (:suite quantum-circuits
     :claim "GHZ and BERNSTEIN-VAZIRANI have the gates of FeynmanDD's files exp/GHZ/100.qasm and exp/BV/bv100.qasm, copied here in short or for fewer qubits, and as many gates as Tables 4 and 5 give")
  (expect-equal '((:h 0) (:cnot 0 1) (:cnot 0 2) (:cnot 0 3)) (subseq (ghz 100) 0 4))
  (expect-equal '((:cnot 0 98) (:cnot 0 99)) (last (ghz 100) 2))
  (expect-equal '((:h 0) (:h 1) (:h 2) (:x 3) (:h 3)
                  (:cnot 0 3) (:cnot 1 3) (:cnot 2 3)
                  (:h 0) (:h 1) (:h 2))
                (bernstein-vazirani 4))
  (loop for (count gates) in '((100 299) (500 1499) (1000 2999) (5000 14999))
        do (expect-equal gates (length (bernstein-vazirani count)))
           (expect-equal count (length (ghz count)))))

(deftest fourier-transforms-are-those-of-their-basis-states
    (:suite quantum-circuits :trials 60
     :claim "FOURIER has COUNT (COUNT + 1) / 2 gates after the X gates that set its basis state X, and leaves e^(2 pi i X K / 2^COUNT) / 2^(COUNT/2) at the basis state K read backwards, to within the bound of the quantum register")
  (with-factors ((count (integers 1 7)) (seed (integers 0 4294967295)))
    (let* ((quantum-circuit (fourier count (make-draw seed)))
           (ones (loop for (name qubit) in quantum-circuit while (eq :x name) collect qubit))
           (size (expt 2 count))
           (start (loop for qubit in ones sum (expt 2 (- count 1 qubit))))
           (quantum-register (run-quantum-circuit (make-quantum-register count) quantum-circuit))
           (matrix (density-matrix (quantum-register-hyperlattice quantum-register)))
           (state (make-array size)))
      (expect-equal (/ (* count (1+ count)) 2) (- (length quantum-circuit) (length ones)))
      (dotimes (index size)
        (let ((backwards (loop for qubit below count
                               sum (ash (ldb (byte 1 (- count 1 qubit)) index) qubit))))
          (setf (aref state index)
                (cis (/ (* 2 (float pi 1d0) (mod (* start backwards) size)) size)))))
      ;; The weight of the true state in the one of the quantum register.
      (let ((weight (loop for i below size
                          sum (loop for j below size
                                    sum (realpart (* (conjugate (aref state i))
                                                     (exact-float (aref matrix i j))
                                                     (aref state j)))))))
        (expect (<= (abs (- 1 (/ weight size)))
                    (+ (quantum-register-error-bound quantum-register) 1d-12)))))))

(defun drawn-terms (count length seed)
  "LENGTH terms on COUNT qubits, lists of one to three different ones, drawn from SEED."
  (let ((draw (make-draw seed)))
    (loop repeat length
          collect (loop with term = '()
                        repeat (1+ (funcall draw 3))
                        do (pushnew (funcall draw count) term)
                        finally (return term)))))

(deftest linear-networks-leave-the-right-state
    (:suite quantum-circuits :trials 60 :evidence (:max-failure-rate 1/15)
     :claim "The quantum circuit of any list of terms of Z, CZ and CCZ gives the exact chances of a state vector computed apart from it")
  (with-factors ((count (integers 3 6)) (length (integers 1 12)) (seed (integers 0 4294967295)))
    (let* ((quantum-circuit (blackfire/benchmarks::linear-network-quantum-circuit
                             (list :qubits count :terms (drawn-terms count length seed))))
           (space (quantum-register-after count quantum-circuit)))
      (expect-equal (chance-along count quantum-circuit 1 0)
                    (blackfire/benchmarks::product-probability space count '(1 0)))
      (expect-equal (chance-along count quantum-circuit 2 1)
                    (blackfire/benchmarks::product-probability space count '(2 1))))))

(deftest linear-networks-are-the-published-ones
    (:suite quantum-circuits
     :claim "A linear network is H on every qubit, Z, CZ and CCZ on its terms, and H on every qubit again, and there are ten on 20, 30 and 40 qubits each, with as many gates on average as FeynmanDD's Table 6 gives: 163, 321.1 and 531.7")
  (expect-equal '((:h 0) (:h 1) (:h 2)
                  (:z 2) (:cz 0 1) (:controlled (0 1) (:z 2))
                  (:h 0) (:h 1) (:h 2))
                (blackfire/benchmarks::linear-network-quantum-circuit
                 '(:qubits 3 :terms ((2) (0 1) (0 1 2)))))
  (loop for (count tenfold) in '((20 1630) (30 3211) (40 5317))
        for quantum-circuits = (linear-networks count)
        do (expect-equal 10 (length quantum-circuits))
           (expect-equal tenfold (reduce #'+ (mapcar #'length quantum-circuits)))))

;;; Google's quantum circuits, from files made up here

(defparameter *root-of-half* (sqrt 0.5d0)
  "1/sqrt(2), a float.")

(defparameter *google-matrices*
  (let ((r *root-of-half*))
    (list (cons "h" (list r r r (- r)))
          (cons "t" (list 1 0 0 (complex r r)))
          (cons "x_1_2" (list r (complex 0 (- r)) (complex 0 (- r)) r))
          (cons "y_1_2" (list r (- r) r r))))
  "The gates on one qubit of Google's files, as their README says what they are, in floats: Hadamard,
T, and the turns by pi/2 about x and about y, each as [[a, b], [c, d]] in the order a, b, c, d.")

(defun drawn-google-gates (count cycles seed)
  "Gates as Google's files have them, drawn from SEED: lists of a cycle from 0 to CYCLES, a gate and
its qubits below COUNT."
  (let ((draw (make-draw seed)))
    (loop for cycle from 0 to cycles
          append (loop repeat (funcall draw 6)
                       collect (let ((name (elt '("h" "t" "x_1_2" "y_1_2" "cz") (funcall draw 5))))
                                 (list* cycle name
                                        (if (string= "cz" name)
                                            (blackfire/benchmarks::pair count draw)
                                            (list (funcall draw count)))))))))

(defun google-text (count gates line-end)
  "The text of a file of Google's with GATES on COUNT qubits, each line with LINE-END, and with an
empty line after the first."
  ;; In CLISP, FORMAT puts a string with a newline in it on a line of its own, so this writes them.
  (with-output-to-string (stream)
    (format stream "~D" count)
    (write-string line-end stream)
    (write-string line-end stream)
    (dolist (gate gates)
      (format stream "~{~A~^ ~}" gate)
      (write-string line-end stream))))

(defun google-chance (count gates zero one)
  "The chance that after GATES each of COUNT qubits is found along ZERO|0> + ONE|1>, in floats."
  (let ((vector (make-array (expt 2 count) :initial-element 0d0)))
    (setf (aref vector 0) 1d0)
    (loop for (nil name first second) in gates
          for place = (- count 1 first)
          do (if second
                 (dotimes (index (length vector))
                   (when (and (logbitp place index) (logbitp (- count 1 second) index))
                     (setf (aref vector index) (- (aref vector index)))))
                 (turn-pairs vector place
                             (rest (assoc name *google-matrices* :test #'string=)))))
    (/ (square-of (loop for index below (length vector)
                        sum (* (aref vector index)
                               (expt one (logcount index))
                               (expt zero (- count (logcount index))))))
       (expt (+ (* zero zero) (* one one)) count))))

(deftest gates-that-google-has-not-are-refused
    (:suite quantum-circuits :trials 1
     :claim "A file with a gate that the quantum circuits cz_v2 do not have signals an error")
  (expect-signals error
    (with-input-from-string (stream (google-text 2 '((0 "is" 0 1)) (string #\Newline)))
      (blackfire/benchmarks::read-google-quantum-circuit stream 0))))

(deftest google-quantum-circuits-leave-the-right-state
    (:suite quantum-circuits :trials 100 :evidence (:max-failure-rate 1/30)
     :claim "A file in the form of Google's, with an empty line and with lines that end in LF or in CR LF, is read as the gates of its cycles up to the one asked for, and they give the chances that a state vector in floats gives, to 1e-12")
  (with-factors ((count (integers 2 5)) (cycles (integers 0 6)) (asked (integers 0 6))
                 (seed (integers 0 4294967295))
                 (carriage-return (one-of '(nil t))))
    (let* ((gates (drawn-google-gates count cycles seed))
           (text (google-text count gates
                              (coerce (if carriage-return
                                          '(#\Return #\Newline)
                                          '(#\Newline))
                                      'string)))
           (kept (remove-if (lambda (gate) (> (first gate) asked)) gates)))
      (multiple-value-bind (quantum-circuit qubits)
          (with-input-from-string (stream text)
            (blackfire/benchmarks::read-google-quantum-circuit stream asked))
        (expect-equal count qubits)
        (expect-equal (length kept) (length quantum-circuit))
        (let ((space (quantum-register-after count quantum-circuit)))
          (loop for (zero one) in '((1 0) (2 1))
                for chance = (exact-float
                              (blackfire/benchmarks::product-probability space count
                                                                         (list zero one)))
                do (expect (< (abs (- chance (google-chance count kept zero one))) 1d-12)
                           (format nil "along ~D|0> + ~D|1>" zero one))))))))

;;; A density matrix of its own, for the noise as the paper defines it

(defun kron-place (count qubit matrix)
  "The function of a row and a column that gives the entry of MATRIX on QUBIT of COUNT, and of
the identity on the others."
  (let ((place (- count 1 qubit)))
    (lambda (i j)
      (if (= (logandc2 i (ash 1 place)) (logandc2 j (ash 1 place)))
          (aref matrix (ldb (byte 1 place) i) (ldb (byte 1 place) j))
          0))))

(defun conjugated (entry density)
  "K D K*, for the real matrix K with the entries that the function ENTRY gives, and D = DENSITY."
  (let* ((side (array-dimension density 0))
         (new (make-array (list side side) :initial-element 0)))
    (dotimes (i side new)
      (dotimes (j side)
        (setf (aref new i j)
              (loop for a below side
                    unless (eql 0 (funcall entry i a))
                      sum (loop for b below side
                                sum (* (funcall entry i a) (aref density a b)
                                       (funcall entry j b)))))))))

(defun mixed (count qubit weighted-matrices density)
  "The sum of W K D K* over WEIGHTED-MATRICES, a list of lists (W K), on QUBIT of COUNT."
  (let ((sum (make-array (array-dimensions density) :initial-element 0)))
    (loop for (weight matrix) in weighted-matrices
          for term = (conjugated (kron-place count qubit matrix) density)
          do (dotimes (k (array-total-size sum))
               (incf (row-major-aref sum k) (* weight (row-major-aref term k)))))
    sum))

(defparameter *paper-noise*
  (let ((one #2A((1 0) (0 1))) (x #2A((0 1) (1 0))) (z #2A((1 0) (0 -1)))
        ;; Y is i times this real matrix, and the i falls out of Y D Y*.
        (y #2A((0 -1) (1 0))))
    (list `((999/1000 ,one) (1/4000 ,one) (1/4000 ,x) (1/4000 ,y) (1/4000 ,z))
          `((1 #2A((1 0) (0 999/1000))) (1999/1000000 #2A((0 1) (0 0))))
          `((999/1000 ,one) (1/1000 ,z))))
  "Section II-B and Section V of the paper: depolarizing with 0.1 %, which puts I, X, Y or Z
on the qubit, then damping, then a phase flip with 0.1 %.")

(defun noisy-ghz-density (count)
  "The density matrix of GHZ on COUNT qubits with *PAPER-NOISE* on each qubit of each gate."
  (let ((density (make-array (list (expt 2 count) (expt 2 count)) :initial-element 0)))
    (dolist (i (list 0 (ash 1 (1- count))))
      (dolist (j (list 0 (ash 1 (1- count))))
        (setf (aref density i j) 1/2)))
    (flet ((spoil (qubit)
             (dolist (noise *paper-noise*)
               (setf density (mixed count qubit noise density)))))
      (spoil 0)
      (loop for target from 1 below count
            for bit = (ash 1 (- count 1 target))
            do (setf density
                     (conjugated (lambda (i j)
                                   (if (= i (if (logbitp (1- count) j) (logxor j bit) j)) 1 0))
                                 density))
               (spoil 0)
               (spoil target)))
    density))

(deftest noise-is-the-noise-of-the-paper
    (:suite quantum-circuits
     :claim "The mean of the GHZ quantum circuit WITH-NOISE is, entry for entry, a density matrix that is computed apart from it with the noise as the paper defines it, on 1, 2 and 3 qubits")
  (loop for count from 1 to 3
        for quantum-register = (run-quantum-circuit (make-quantum-register count) (with-noise (ghz count)))
        do (expect (equalp (noisy-ghz-density count)
                           (density-matrix (quantum-register-hyperlattice quantum-register)))
                   (format nil "they agree on ~D qubits" count))
           (expect-equal (+ count (* 3 (1- (* 2 count)))) (length (with-noise (ghz count))))))

(deftest runs-draw-what-the-quantum-circuit-gives
    (:suite quantum-circuits :trials 100 :evidence (:max-failure-rate 1/30)
     :claim "A run of GHZ finds all bits equal, a run of BERNSTEIN-VAZIRANI finds the hidden string of 1s, and the same seed finds the same bits again")
  (with-factors ((count (integers 2 12))
                 (seed (integers 0 4294967295)))
    (flet ((bits (quantum-circuit)
             (blackfire/benchmarks::drawn-run count (funcall quantum-circuit count) seed)))
      (let ((bits (bits #'ghz)))
        (expect (= 1 (length (remove-duplicates bits))) "the bits of GHZ are equal")
        (expect-equal bits (bits #'ghz)))
      (expect (every #'plusp (subseq (bits #'bernstein-vazirani) 0 (1- count)))
              "the hidden string is found"))))

(deftest draws-are-jenkins-numbers
    (:suite quantum-circuits
     :claim "With the seed 0, the draws of MAKE-DRAW are Jenkins' numbers for ISAAC-32: his rand() hands out each block of 256 words from its end, and randvect.txt starts with the second block, so its first three words are the draws 512, 511 and 510")
  (let ((draw (make-draw 0)))
    (expect-equal '(#xF650E4C8 #xE448E96D #x98DB2FB4)
                  (reverse (last (loop repeat 512 collect (funcall draw 4294967296)) 3)))))

(deftest draws-stay-in-range
    (:suite quantum-circuits :trials 200 :evidence (:max-failure-rate 1/60)
     :claim "MAKE-DRAW returns integers from 0 below N, and the same ones from the same seed")
  (with-factors ((seed (integers 0 4294967295))
                 (n (integers 1 5000)))
    (let ((first (make-draw seed)) (second (make-draw seed)))
      (loop repeat 20
            for drawn = (funcall first n)
            do (expect (typep drawn `(integer 0 (,n))) "it is in range")
               (expect-equal drawn (funcall second n))))))

;;; Runs

(defclass endless-workload (workload)
  ()
  (:documentation "Work that never ends by itself, and looks at the limits as it goes."))

(defmethod trials ((workload endless-workload) size)
  "One, that goes on until a limit is passed."
  (declare (ignore size))
  (list (lambda () (loop (blackfire/benchmarks::check-limits)))))

(defun small-run (workloads)
  "The records of a run of WORKLOADS, read back from the file it wrote in a folder of its own,
so that tests that run at the same time stay apart."
  (uiop:with-temporary-file (:pathname name)
    (let ((folder (merge-pathnames
                   (make-pathname :directory (list :relative (pathname-name name))
                                  :name nil :type nil)
                   (uiop:pathname-directory-pathname name))))
      (unwind-protect
           (let ((*standard-output* (make-broadcast-stream)))
             (read-records (run-benchmark :workloads workloads :folder folder)))
        (dolist (file (uiop:directory-files folder))
          (delete-file file))
        (uiop:delete-empty-directory folder)))))

(deftest parts-make-the-whole
    (:suite runs :trials 60
     :claim "A quantum circuit given in parts is given whole and in order, in parts of the length that was asked for while they are fast enough, and one by one after the first that is not")
  (with-factors ((length (integers 0 30)) (part-length (integers 1 12)))
    (let ((quantum-circuit (loop for k below length collect k)))
      ;; Every part is faster than 1000 seconds, and none than -1.
      (loop for patience in '(1000 -1)
            for later-length in (list part-length 1)
            do (let ((parts '()))
                 (blackfire/benchmarks::call-in-parts (lambda (part) (push part parts))
                                                      quantum-circuit part-length patience)
                 (expect-equal quantum-circuit (reduce #'append (reverse parts)))
                 (loop for (part . more) on (reverse parts)
                       for asked = part-length then later-length
                       do (expect (if more
                                      (= asked (length part))
                                      (<= 1 (length part) asked)))))))))

(deftest a-run-can-be-read-back
    (:suite runs
     :claim "The file of a run holds a heading and then a record for each quantum circuit, with positive times in order and the quantum circuit's state")
  (destructuring-bind (heading &rest records)
      (small-run (list (make-instance 'quantum-register-workload
                                      :name :ghz :task :amplitude :sizes '(2 3)
                                      :quantum-circuits (lambda (count) (list (ghz count))))))
    (expect-equal *benchmark-number* (getf heading :benchmark))
    (expect (assoc "open-blackfire" (getf heading :libraries) :test #'equal)
            "the heading names the library")
    (expect-equal '((:ghz :amplitude 2 2) (:ghz :amplitude 3 2))
                  (loop for record in records
                        collect (list (getf record :workload) (getf record :task)
                                      (getf record :qubits) (getf record :largest-cut))))
    (dolist (record records)
      (expect (< 0 (getf record :least)) "the time is positive")
      (expect (<= (getf record :least) (getf record :median) (getf record :greatest))
              "the times are in order"))))

(defun put-line (folder name line)
  "Write LINE to the file NAME, a path in the way of Unix, in FOLDER."
  (let ((path (merge-pathnames (uiop:parse-unix-namestring name) folder)))
    (ensure-directories-exist path)
    (with-open-file (stream path :direction :output :if-exists :supersede)
      (write-line line stream))))

(deftest commits-are-found-in-worktrees
    (:suite runs
     :claim "COMMIT finds what is checked out in a clone and in a linked worktree of it, on a branch in a file of its own, on a packed one and on none, and NIL elsewhere")
  (uiop:with-temporary-file (:pathname name)
    (let* ((folder (uiop:ensure-directory-pathname
                    (merge-pathnames (concatenate 'string (pathname-name name) "-git") name)))
           (clone (merge-pathnames "clone/" folder))
           (tree (merge-pathnames "tree/" folder))
           (commits (loop for digit across "abc"
                          collect (make-string 40 :initial-element digit))))
      (flet ((expect-commit (commit folder)
               (expect-equal commit (blackfire/benchmarks::commit folder)))
             (check-out (line)
               (put-line clone ".git/worktrees/tree/HEAD" line)))
        (unwind-protect
             (destructuring-bind (loose packed alone) commits
               (put-line clone ".git/HEAD" "ref: refs/heads/main")
               (put-line clone ".git/refs/heads/main" loose)
               (put-line clone ".git/packed-refs" (format nil "~A refs/heads/some/branch" packed))
               (put-line tree ".git" "gitdir: ../clone/.git/worktrees/tree")
               (put-line clone ".git/worktrees/tree/commondir" "../..")
               (expect-commit loose clone)
               (check-out "ref: refs/heads/some/branch")
               (expect-commit packed tree)
               (check-out "ref: refs/heads/main")
               (expect-commit loose tree)
               (check-out alone)
               (expect-commit alone tree)
               (expect-commit nil folder))
          (uiop:delete-directory-tree folder :validate t :if-does-not-exist :ignore))))))

(deftest every-workload-works
    (:suite runs
     :claim "Every kind of work in the benchmark, those of the photonic back end included, can be done on 3 qubits or photons and gives findings to write down")
  (let ((workloads (remove-if (lambda (workload)
                                ;; Their files are there or not. They have tests of their own.
                                (member (workload-name workload) '(:google-5 :google-10)))
                              (workloads))))
    (expect-equal 21 (length workloads))
    (dolist (workload workloads)
      ;; There are linear networks for the published sizes alone.
      (let ((size (if (eq :linear-network (workload-name workload)) 20 3)))
        (dolist (trial (trials workload size))
          (expect (listp (findings workload size (funcall trial)))
                  (format nil "~A, ~A" (workload-name workload) (workload-task workload))))))))

(deftest a-run-says-what-happens-along-a-quantum-circuit
    (:suite runs
     :claim "After the times, a run records the slowest trial on the most qubits in ten parts, with the cut and the size of the state after each, and the size after the last is that of the whole quantum circuit")
  (let* ((records (rest (small-run (list (make-instance
                                          'quantum-register-workload
                                          :name :ghz-chain :sizes '(20 30)
                                          :quantum-circuits (lambda (count) (list (ghz-chain count))))))))
         (course (first (last records))))
    (expect-equal 3 (length records))
    (expect-equal '(:ghz-chain 30 1)
                  (list (getf course :course) (getf course :qubits) (getf course :trial)))
    (expect-equal 10 (length (getf course :tenths)))
    (expect-equal '(2) (remove-duplicates (mapcar #'second (getf course :tenths))))
    (expect-equal (getf (second records) :octets) (third (first (last (getf course :tenths)))))))

(deftest parts-of-a-quantum-circuit-are-even
    (:suite runs :trials 100
     :claim "The ten parts of a quantum circuit are the quantum circuit in order, and their lengths differ by at most one")
  (with-factors ((length (integers 0 200)))
    (let* ((quantum-circuit (loop for k below length collect k))
           (parts (blackfire/benchmarks::tenths quantum-circuit))
           (lengths (mapcar #'length parts)))
      (expect-equal 10 (length parts))
      (expect-equal quantum-circuit (reduce #'append parts))
      (expect (<= (- (reduce #'max lengths) (reduce #'min lengths)) 1)))))

(deftest profiles-are-read
    (:suite runs
     :claim "The name and the share of a function are read from a line of SBCL's flat report, and nothing from its headings, rules and total")
  (flet ((read-line-of (line)
           (multiple-value-list (blackfire/benchmarks::profile-line line))))
    (expect-equal '("BLACKFIRE/QUANTUM-REGISTER::RUN-GATE" 253/10)
                  (read-line-of "  1    123  25.3    200  41.1    123  25.3        -  BLACKFIRE/QUANTUM-REGISTER::RUN-GATE"))
    (expect-equal '("(FLET SB-IMPL::MAIN :IN SORT)" 4)
                  (read-line-of " 12     20   4      20   4      400  90.0        -  (FLET SB-IMPL::MAIN :IN SORT)"))
    (dolist (line '("" "           Self        Total        Cumul"
                    "  Nr  Count     %  Count     %  Count     %    Calls  Function"
                    "------------------------------------------------------------------------"
                    "         12   0.4                                     elsewhere"))
      (expect-equal nil (first (read-line-of line)) :description line))))

(deftest runs-are-counted
    (:suite runs
     :claim "The record of runs that are timed together says how many there were, and how many bits were 1")
  (destructuring-bind (record)
      (rest (small-run (list (make-instance 'runs-workload
                                            :name :ones :sizes '(3) :runs 4
                                            :quantum-circuits (lambda (count)
                                                                (list (loop for qubit below count
                                                                            collect (list :x qubit))))))))
    (expect-equal 4 (getf record :runs))
    (expect-equal '(12 4095) (getf record :fingerprint))))

(deftest runs-together-find-what-single-runs-find
    (:suite runs
     :claim "Without noise, 1000 runs in one call find the bits that each single run finds, as many as there are runs, and a record says that they were together")
  (flet ((flips (count)
           (list (loop for qubit below count collect (list :x qubit)))))
    (destructuring-bind (record)
        (rest (small-run (list (make-instance 'runs-together-workload
                                              :name :ones :sizes '(3) :runs 1000
                                              :quantum-circuits #'flips))))
      (expect-equal 1000 (getf record :runs))
      (expect-equal t (getf record :together))
      (expect-equal (list 3000 (+ (* 65536 7) 1000)) (getf record :fingerprint)))))

(deftest a-call-is-given-up-at-its-limit
    (:suite runs
     :claim "Work that never ends is stopped after its limit, the record says so, and no larger size is started")
  (let* ((start (get-internal-real-time))
         (records (rest (small-run (list (make-instance 'endless-workload
                                                        :name :endless :sizes '(1 2) :limit 1)))))
         (seconds (/ (- (get-internal-real-time) start) internal-time-units-per-second)))
    (expect (< seconds 5) "it stops soon after the limit of 1 second")
    (expect-equal 1 (length records))
    (expect-equal :time (getf (first records) :stopped))
    (expect-equal 1 (getf (first records) :limit))))

;;; The published figures and the page

(defun checkout-file (name)
  "The file NAME in the folder benchmarks/ of the checkout."
  (asdf:system-relative-pathname "open-blackfire" (concatenate 'string "benchmarks/" name)))

(deftest published-figures-are-well-formed
    (:suite pages
     :claim "Every published time in published.sexp is positive or a remark, stands at increasing numbers of qubits, and names a source that the file describes with an address and what was read")
  (let* ((records (read-records (checkout-file "published.sexp")))
         (sources (remove-if-not (lambda (record) (getf record :source)) records))
         (series (remove-if-not (lambda (record) (getf record :simulator)) records)))
    (expect-equal (length records) (+ (length sources) (length series)))
    (dolist (source sources)
      (dolist (key '(:title :authors :url :read :published :note))
        (expect (stringp (getf source key))
                (format nil "~S has ~S" (getf source :source) key))))
    (dolist (one series)
      (expect (find (getf one :from) sources :key (lambda (source) (getf source :source)))
              (format nil "~A has a source" (getf one :simulator)))
      (expect (apply #'< (mapcar #'first (getf one :times))) "the sizes increase")
      (dolist (time (mapcar #'second (getf one :times)))
        (expect (or (stringp time) (and (realp time) (plusp time)))
                (format nil "~S is a time or a remark" time))))))

(defun made-up-run (date version lisp &rest records)
  "A run of DATE on VERSION in LISP, on a made-up machine, with RECORDS."
  (cons (list :benchmark *benchmark-number* :date date :lisp (list lisp "1.0")
              :libraries (list (list "open-blackfire" version nil)) :processor "Abacus")
        records))

(defun made-up-record (qubits median)
  "A record of the quantum circuit :GHZ with QUBITS qubits that took MEDIAN seconds, or was stopped
after 5 for :TIME."
  (list* :workload :ghz :task :state :qubits qubits
         (if (eq :time median)
             (list :stopped :time :limit 5)
             (list :median median))))

(deftest means-stand-beside-means
    (:suite pages
     :claim "The time of a linear network and of Google's quantum circuits is the mean over them, as the published one is, and that of any other quantum circuit is the median")
  (flet ((time-of (quantum-circuit)
           (blackfire/benchmarks::run-time
            (cons '() (loop for median in '(1 2 9)
                            collect (list :workload quantum-circuit :task :sample :qubits 20
                                          :median median)))
            quantum-circuit :sample 20)))
    (expect-equal 4 (time-of :linear-network))
    (expect-equal 4 (time-of :google-5))
    (expect-equal 2 (time-of :ghz))))

(deftest changed-quantum-circuits-are-left-out
    (:suite pages
     :claim "A record of a quantum circuit that changed after its run is left out, and one of a quantum circuit that did not stays")
  (let ((blackfire/benchmarks::*last-changes* '((:clifford . 3))))
    (expect-equal '((:benchmark 2) (:workload :ghz))
                  (blackfire/benchmarks::comparable-run
                   '((:benchmark 2) (:workload :ghz) (:workload :clifford))))
    (expect-equal '((:benchmark 3) (:workload :clifford))
                  (blackfire/benchmarks::comparable-run '((:benchmark 3) (:workload :clifford))))))

;;; Two versions in turn

(deftest slowdowns-are-found
    (:suite pages
     :claim "The band is the widest factor between two runs of one version, and a time counts as slower only when it is so by more than the band both times")
  (flet ((run (&rest times)
           (cons (list :date "2026-01-01T00:00:00Z")
                 (loop for time in times for qubits from 1
                       collect (made-up-record qubits time)))))
    (let* ((old (run 1 1 1 1 :time)) (new (run 5/8 2 2 11/10 1)) (again (run 1/2 2 2 12/10 1))
           (pair (list :old old :new new :again again
                       :old-2 (run 1 1 1) :new-2 (run 1 3 1)))
           (band (band new again)))
      (expect-equal 5/4 band)
      (expect-equal '((:ghz :state 1 5/8) (:ghz :state 2 2) (:ghz :state 3 2) (:ghz :state 4 11/10))
                    (changes old new) :description "a size that was not finished is left out")
      (expect-equal '((:ghz :state 2 2) (:ghz :state 3 2)) (slower old new band))
      (expect-equal '((:ghz :state 2 2)) (blackfire/benchmarks::pair-slowdowns pair)))))

(defparameter *made-up-figures*
  '((:source :paper :title "On Beads" :authors "A. Bead" :url "https://example.org/beads"
     :read "today" :published "never" :processor nil :threads nil :note "Made up.")
    (:quantum-circuit :ghz :task :state :simulator "Beads" :numbers :exact :threads 1
     :from :paper :place "Table 9" :times ((3 0.25) (1000 "lost"))))
  "One made-up source with one made-up simulator.")

(deftest the-page-shows-the-data
    (:suite pages
     :claim "For made-up runs and figures the page has one row for each size, our last run at each place beside the published figures, the median of three trials, a stopped trial as more than its limit, and every version in its own column")
  (let ((lines (comparison *made-up-figures*
                           (list (made-up-run "2026-01-01T00:00:00Z" "0.1.0" "SBCL"
                                              (made-up-record 3 9d0))
                                 (made-up-run "2026-02-01T00:00:00Z" "0.2.0" "SBCL"
                                              (made-up-record 3 0.0123d0)
                                              (made-up-record 3 4d0)
                                              (made-up-record 3 0.5d0)
                                              (made-up-record 1000 :time))))))
    (dolist (line '("| Qubits | **open-blackfire 0.2.0**, exact, SBCL, run 2 | Beads, exact |"
                    "| 3 | 0.50 | 0.25 |"
                    "| 1,000 | >5 | lost |"
                    "- Beads: Table 9 of [paper](#paper)."
                    "| Qubits | Quantum circuit | Task | 0.1.0, run 1 | 0.2.0, run 2 |"
                    "| 3 | GHZ states, every CNOT from the first qubit | the final state | 9.0 | 0.50 |"
                    "| 1,000 | GHZ states, every CNOT from the first qubit | the final state |  | >5 |"
                    "2. 2026-02-01T00:00:00Z: SBCL 1.0, Abacus; open-blackfire 0.2.0."))
      (expect-equal 1 (count line lines :test #'string=)
                    :description (format nil "the page has the line ~A once" line)))))

(deftest runs-are-scaled
    (:suite pages
     :claim "100 timed noisy runs stand beside a published time of 30,000 as 300 times as long, 30,000 in one call as they are, and the page says so of each version, and that the order of our gates is our own")
  (let ((lines (comparison
                (list (first *made-up-figures*)
                      '(:quantum-circuit :ghz-unknown-order :task :noisy-runs :simulator "Beads"
                        :numbers :exact :threads nil :from :paper :place "Table 8"
                        :times ((21 7.5))))
                (list (made-up-run "2026-01-01T00:00:00Z" "0.4.0" "SBCL"
                                   '(:workload :ghz :task :noisy-runs :qubits 21 :median 0.5d0
                                     :runs 100))
                      (made-up-run "2026-01-02T00:00:00Z" "0.5.0" "CLISP"
                                   '(:workload :ghz :task :noisy-runs :qubits 21 :median 0.5d0
                                     :runs 30000 :together t))))))
    (dolist (line '("| 21 | 150 | 0.50 | 7.5 |"
                    "- open-blackfire ran the quantum circuit with every CNOT from the first qubit."
                    "- open-blackfire 0.4.0's time is that of 100 runs, times 300. Each run starts from a new quantum register, measures every qubit and uses one thread."
                    "- open-blackfire 0.5.0's time is that of all 30,000 runs in one call, on one thread. Runs in the same state share the work, and every qubit is measured at the end."))
      (expect-equal 1 (count line lines :test #'string=)
                    :description (format nil "the page has the line ~A once" line)))))

(deftest arithmetic-is-named
    (:suite pages
     :claim "The heading of our column says exact for the quantum register, and floating point for what cl-photonic does in double-floats, alone or in the photonic back end")
  (loop for (quantum-circuit numbers) in '((:ghz "exact") (:turns-deep-amplitudes "exact")
                                           (:fourier "turns to 1e-10")
                                           (:boson-sampling "floating point")
                                           (:photon-sample "floating point")
                                           (:photon-exact "floating point"))
        do (expect-equal numbers (blackfire/benchmarks::our-numbers quantum-circuit)
                         :description (string quantum-circuit)))
  (let ((run '((:lisp ("SBCL" "1.0")
                :libraries (("open-blackfire" "0.2.0" nil) ("cl-photonic" "0.5.0" nil))))))
    (expect-equal "**open-blackfire 0.2.0**, exact, SBCL, run 1"
                  (blackfire/benchmarks::run-heading run :ghz 1))
    (expect-equal "**cl-photonic 0.5.0**, floating point, SBCL, run 1"
                  (blackfire/benchmarks::run-heading run :boson-sampling 1))))

(deftest samples-are-told-apart-from-runs
    (:suite pages
     :claim "The remark on a million samples says how many were taken in one call, by what the time is multiplied, and that the state was there before the clock started")
  (flet ((remarks (runs)
           (blackfire/benchmarks::remarks
            :fourier :million-samples
            (list (list '(:libraries (("open-blackfire" "0.9.0" nil)))
                        (list :workload :fourier :task :million-samples :qubits 16 :runs runs
                              :median 2))))))
    (loop for (runs words) in '((1000000 "that of 1,000,000 samples in one call, on one thread")
                                (1000 "that of 1,000 samples in one call, times 1,000, on one thread"))
          do (expect (search words (first (last (remarks runs)))) words)))
  (expect-equal 2000 (blackfire/benchmarks::scaled-time
                      '(:task :million-samples :runs 1000 :median 2))))

(deftest times-have-two-digits
    (:suite pages
     :claim "Times on the page are rounded to two significant digits, on either side of each power of ten")
  (loop for (seconds shown) in '((95/1000000 "0.000095") (0.0123d0 "0.012") (997/1000 "1.0")
                                 (9.9d0 "9.9") (997/100 "10") (96 "96") (997/10 "100")
                                 (1234 "1200"))
        do (expect-equal shown (blackfire/benchmarks::two-digits seconds))))

(deftest two-digits-are-near-the-time
    (:suite pages :trials 300 :evidence (:max-failure-rate 1/90)
     :claim "A time on the page is within 5 % of the time measured, for times from a microsecond to a day")
  (with-factors ((digits (integers 1 99999))
                 (power (integers -11 0)))
    (let* ((seconds (* digits (expt 10 power)))
           (shown (blackfire/benchmarks::two-digits seconds))
           (dot (position #\. shown))
           (value (if dot
                      (/ (parse-integer (remove #\. shown)) (expt 10 (- (length shown) dot 1)))
                      (parse-integer shown))))
      (expect (<= (abs (- value seconds)) (* 1/20 seconds))
              (format nil "~A is shown for ~F" shown seconds)))))

(defun text-lines (file)
  "The lines of FILE, whether they end in CR LF or in LF."
  (with-open-file (stream file)
    (loop for line = (read-line stream nil)
          while line
          collect (string-right-trim '(#\Return) line))))

(defun made-up-runs ()
  "Runs of two versions on 1,000 and 5,000 qubits."
  (list (made-up-run "2026-01-01T00:00:00Z" "0.9.0" "SBCL"
                     (made-up-record 1000 10d0) (made-up-record 5000 :time))
        (made-up-run "2026-01-02T00:00:00Z" "0.9.0" "LispWorks" (made-up-record 1000 77d0))
        (made-up-run "2026-02-01T00:00:00Z" "0.10.0" "SBCL"
                     (made-up-record 1000 0.1d0) (made-up-record 5000 1d0))
        (made-up-run "2026-02-02T00:00:00Z" "0.10.0" "LispWorks" (made-up-record 1000 77d0))))

(defparameter *beads*
  '((:quantum-circuit :ghz :task :state :simulator "Beads" :numbers :exact :threads 1 :from :paper
     :place "Table 9" :times ((1000 1) (5000 ">3600"))))
  "The times of one made-up simulator for the sizes of MADE-UP-RUNS.")

(defun marks-in (svg shape)
  "The coordinates of the marks of SHAPE, such as <circle, in the lines of SVG, a string: lists of
the middle of each in x and y."
  (with-input-from-string (stream svg)
    (loop for line = (read-line stream nil)
          while line
          when (and (uiop:string-prefix-p shape line) (search "cx=" line))
            collect (flet ((number-after (mark)
                             (parse-integer line :start (+ (length mark) (search mark line))
                                                 :junk-allowed t)))
                      (list (number-after "cx=\"") (number-after "cy=\""))))))

(deftest runs-on-the-newest-machine-come-first
    (:suite pages
     :claim "A chart has the last run of each version on the machine of the newest run, or else its last run anywhere, the oldest version first, and the list of runs stays as it was")
  (flet ((run (date version processor)
           (list (list :date date :lisp '("SBCL" "1.0") :processor processor
                       :libraries (list (list "open-blackfire" version nil))))))
    (let ((runs (list (run "1" "0.1.0" "Abacus") (run "2" "0.2.0" "Beads")
                      (run "3" "0.2.0" "Abacus") (run "4" "0.3.0" "Beads"))))
      (expect-equal '("1" "2" "4")
                    (mapcar (lambda (run) (getf (first run) :date))
                            (blackfire/benchmarks::charted-runs runs))))
    ;; Here the oldest version was timed last, and nothing is left out.
    (let* ((runs (list (run "1" "0.3.0" "Beads") (run "2" "0.2.0" "Beads")
                       (run "3" "0.1.0" "Beads")))
           (before (copy-list runs)))
      (expect-equal '("3" "2" "1")
                    (mapcar (lambda (run) (getf (first run) :date))
                            (blackfire/benchmarks::charted-runs runs)))
      (expect-equal before runs))))

(deftest charts-put-times-where-they-belong
    (:suite pages
     :claim "On a chart of progress from 0.1 to 10 seconds the oldest version comes first, 0.9.0 before 0.10.0, its 10 seconds stand at the top line and the newer 0.1 seconds at the bottom line, and no run but those in SBCL is there")
  (let* ((runs (blackfire/benchmarks::charted-runs (made-up-runs)))
         (svg (chart-svg (progress-chart :ghz :state *beads* runs)))
         (marks (marks-in svg "<circle")))
    (expect-equal '("0.9.0" "0.10.0") (mapcar #'blackfire/benchmarks::run-version runs))
    (expect-equal "SBCL" (blackfire/benchmarks::run-lisp (first runs)))
    (expect-equal 2 (length marks))
    (expect (< (first (first marks)) (first (second marks))) "the older version is on the left")
    (expect-equal '(12 180) (mapcar #'second marks))
    (expect (search "points=\"68,96 330,96\" fill=\"none\" stroke=\"#795ffe\"" svg)
            "the published 1 second is a line halfway")
    (expect (search ">10 s</text>" svg) "the first time is written beside its mark")))

(deftest scales-are-of-factors
    (:suite pages :trials 100
     :claim "On a scale equal factors are equal steps, and the ends of a chart are powers of ten that hold every time between them")
  (with-factors ((digits (integers 1 9999)) (power (integers -6 3)))
    (let ((time (* digits (expt 10 power)))
          (scale (blackfire/benchmarks::log-scale -7 8 0 15000)))
      (multiple-value-bind (low high) (blackfire/benchmarks::decades (list time))
        (expect (<= (expt 10 low) time (expt 10 high)))
        (expect-equal 1 (- high low)))
      (expect (<= (abs (- (funcall scale (* 10 time)) (funcall scale time) 1000)) 1)))))

(deftest labels-stay-off-lines
    (:suite pages :trials 200 :evidence (:max-failure-rate 1/60)
     :claim "A line crosses a box exactly when one of 200 points along it is inside, or it only grazes the box")
  (with-factors ((x1 (integers 0 40)) (y1 (integers 0 40)) (x2 (integers 0 40)) (y2 (integers 0 40)))
    (flet ((inside-p (margin)
             ;; Whether a point of the line is in the box from 10 to 30 each way, MARGIN wider.
             (loop for k to 200
                   for x = (+ x1 (* (- x2 x1) (/ k 200))) for y = (+ y1 (* (- y2 y1) (/ k 200)))
                     thereis (and (<= (- 10 margin) x (+ 30 margin))
                                  (<= (- 10 margin) y (+ 30 margin))))))
      (let ((crossed (blackfire/benchmarks::crossed-p `((,x1 ,y1) (,x2 ,y2)) 10 10 30 30)))
        (expect (or crossed (not (inside-p 0))) "a line with a point inside crosses")
        (expect (or (not crossed) (inside-p 1/2)) "a line that crosses has a point inside")))))

(deftest names-stand-side-by-side
    (:suite pages :trials 100
     :claim "Names in a row don't touch each other and end inside the chart whenever they fit")
  (with-factors ((seed (integers 0 4294967295)) (count (integers 1 5)))
    (let* ((draw (make-draw seed))
           (widths (loop repeat count collect (+ 30 (funcall draw 60))))
           (middles (sort (loop repeat count collect (funcall draw 500)) #'<))
           (starts (blackfire/benchmarks::side-by-side middles widths 8 500)))
      (loop for (start next) on starts for width in widths
            do (expect (<= 8 start (- 500 width)))
               (when next (expect (< (+ start width) next)))))))

(deftest strengths-keep-every-simulator
    (:suite pages
     :claim "The chart of strengths names every simulator with a number once and draws a mark for each, the best at 1")
  ;; The one that failed stands before others, which must not lose their marks when it is left out.
  (let* ((published (append '((:quantum-circuit :ghz :task :state :simulator "Lost" :numbers :exact
                               :threads 1 :from :paper :place "Table 9" :times ((1000 "lost"))))
                            *beads*
                            '((:quantum-circuit :ghz :task :state :simulator "Abacus" :numbers :exact
                               :threads 1 :from :paper :place "Table 9" :times ((1000 1/100))))))
         (svg (chart-svg (strengths-chart published (third (made-up-runs))))))
    (loop for (name count) in '(("Beads" 1) ("Abacus" 1) ("open-blackfire" 1) ("Lost" 0))
          do (expect-equal count (loop with mark = (format nil ">~A</text>" name)
                                       for start = (search mark svg)
                                         then (search mark svg :start2 (1+ start))
                                       while start count t)
                           :description name))
    ;; Each has a mark, and a small dot before its name, all in different places.
    (expect-equal 6 (length (remove-duplicates (marks-in svg "<circle") :test #'equal)))))

(deftest texts-become-html
    (:suite pages
     :claim "Links, bold words and code become HTML, a page in docs/ gets its address on the site, and characters that mean something in HTML are escaped")
  (loop for (text html)
          in '(("[The quantum register](quantum-register.md)" "<a href=\"quantum-register.html\">The quantum register</a>")
               ("[one](https://example.org/a.md)" "<a href=\"https://example.org/a.md\">one</a>")
               ("**bold** `a<b` & [" "<strong>bold</strong> <code>a&lt;b</code> &amp; [")
               ("2 * 3" "2 * 3"))
        do (expect-equal html (blackfire/benchmarks::html-text text))))

(deftest headings-name-the-task
    (:suite pages
     :claim "The heading of a chart names its quantum circuit and its task, and the number of qubits or photons when it is given")
  (let ((ghz "GHZ states, every CNOT from the first qubit")
        (bosons "Boson sampling, one photon in each mode")
        (sample "one sample of every qubit or photon"))
    (loop for (quantum-circuit task qubits heading)
            in `((:ghz :state nil ,(format nil "~A: the final state" ghz))
                 (:ghz :sample nil ,(format nil "~A: ~A" ghz sample))
                 (:ghz :sample 1000 ,(format nil "~A, 1,000 qubits: ~A" ghz sample))
                 (:boson-sampling :sample nil ,(format nil "~A: ~A" bosons sample))
                 (:boson-sampling :sample 20 ,(format nil "~A, 20 photons: ~A" bosons sample)))
          do (expect-equal heading (blackfire/benchmarks::chart-heading quantum-circuit task qubits)))))

(defun mark-shapes (svg model)
  "The shapes of the marks of MODEL, the name of a CSS class, in the string SVG: a list of :DOT,
:RING and :TRIANGLE. The small dot before a name is none of them."
  (let ((start (format nil "<g class=\"~A\">" model)) (inside nil))
    (with-input-from-string (stream svg)
      (loop for line = (read-line stream nil)
            while line
            do (cond ((string= start line) (setf inside t))
                     ((string= "</g>" line) (setf inside nil)))
            when (and inside (uiop:string-prefix-p "<polygon" line))
              collect :triangle
            when (and inside (search " r=\"5\"" line))
              collect :dot
            when (and inside (search " r=\"4\" fill=\"none\"" line))
              collect :ring))))

(deftest marks-follow-the-legend
    (:suite pages
     :claim "On the chart of strengths and on that of growth a measured time and one of an exact simulator is a dot, an estimated one of ours and one of a simulator that rounds or may round is a ring, and a passed limit is a triangle")
  (let* ((published (loop for (name numbers time) in '(("Exact" :exact 1) ("Rounded" :floating-point 2)
                                                       ("Unsure" :unknown 3)
                                                       ("Slow" :floating-point ">3600"))
                          collect (list :quantum-circuit :ghz :task :noisy-runs :simulator name
                                        :numbers numbers :threads 1 :from :paper :place "Table 9"
                                        :times `((21 ,time) (64 ,time)))))
         (runs (loop for (version count) in '(("0.1.0" 100) ("0.2.0" 30000))
                     collect (apply #'made-up-run "2026-01-01T00:00:00Z" version "SBCL"
                                    (loop for qubits in '(21 64)
                                          collect (list :workload :ghz :task :noisy-runs
                                                        :qubits qubits :median 1/2 :runs count)))))
         (expected '(("m-exact" :dot) ("m-rounded" :ring) ("m-unsure" :ring)
                     ("m-slow" :triangle))))
    (loop for run in runs for ours in '(:ring :dot)
          for svg = (chart-svg (strengths-chart published run))
          do (loop for (model shape) in (list* (list "m-openblackfire" ours) expected)
                   do (expect-equal (list shape) (mark-shapes svg model) :description model)))
    (let ((svg (chart-svg (growth-chart :ghz :noisy-runs published runs))))
      (loop for (model shape) in expected
            do (expect-equal (list shape shape) (mark-shapes svg model) :description model))
      (expect-equal '(:dot :dot :ring :ring) (mark-shapes svg "m-openblackfire")))))

(defun column-headings (lines)
  "The cells of the first row of each table in LINES of Markdown, a list of lists of strings."
  (loop for (line next) on lines
        when (and next (uiop:string-prefix-p "| ---" next))
          collect (mapcar (lambda (cell) (string-trim " " cell))
                          (rest (butlast (uiop:split-string line :separator "|"))))))

(deftest nothing-is-named-twice
    (:suite pages
     :claim "No two headings of a page and no two titles of images are the same, and no table repeats the heading of a column")
  (let ((files (blackfire/benchmarks::checkout-pages)))
    (flet ((lines (name) (cdr (assoc name files :test #'string=)))
           (repeated (texts)
             (remove-duplicates (loop for (text . others) on texts
                                      when (member text others :test #'string=) collect text)
                                :test #'string=)))
      (loop for name in '("benchmarks/comparison.md" "docs/benchmarks.md")
            for headings = (remove-if-not (lambda (line) (uiop:string-prefix-p "#" line))
                                          (lines name))
            for tables = (column-headings (lines name))
            do (expect (rest headings) name)
               (expect (rest tables) name)
               (expect-equal '() (repeated headings) :description name)
               (dolist (columns tables)
                 (expect-equal '() (repeated columns) :description name)))
      (loop for start in '("<title>" "<details class=\"quantum-circuit\"")
            for found = (remove-if-not (lambda (line) (uiop:string-prefix-p start line))
                                       (lines "docs/benchmarks-interactive.html"))
            do (expect (rest found) start)
               (expect-equal '() (repeated found) :description start)))))

(defun counted (text lines)
  "How often TEXT occurs in LINES."
  (loop for line in lines
        sum (loop for start = (search text line) then (search text line :start2 (1+ start))
                  while start count t)))

(deftest pages-hold-together
    (:suite pages
     :claim "Every image on the page of images is written, both pages have the same charts, every mark of the interactive page has a text of at most 75 letters, which fit the chart, and can be reached with the Tab key, every element that opens is closed, and nothing in it means something to Jekyll")
  (let* ((files (blackfire/benchmarks::checkout-pages))
         (images (cdr (assoc "docs/benchmarks.md" files :test #'string=)))
         (page (cdr (assoc "docs/benchmarks-interactive.html" files :test #'string=)))
         (drawings (remove-if-not (lambda (name) (search ".svg" name)) (mapcar #'first files))))
    (expect (plusp (length drawings)))
    (expect-equal (length drawings) (length (remove-duplicates drawings :test #'string=)))
    (dolist (name drawings)
      (expect-equal 1 (counted (format nil "](~A)" (subseq name (length "docs/"))) images)
                    :description name))
    (expect-equal (length drawings) (counted "<svg " page))
    (expect-equal (counted "<g class=\"mark\" tabindex=\"0\">" page)
                  (counted "<text class=\"detail\"" page))
    (dolist (line page)
      (when (search "<text class=\"detail\"" line)
        (let ((start (1+ (position #\> line))))
          (expect (<= (- (position #\< line :start start) start) 75) line))))
    (dolist (element '("g" "svg" "details" "summary" "div" "table" "ul" "p" "style" "label"))
      (expect-equal (counted (format nil "</~A>" element) page)
                    (+ (counted (format nil "<~A>" element) page)
                       (counted (format nil "<~A " element) page))
                    :description element))
    (dolist (mark '("{{" "{%"))
      (expect-equal 0 (counted mark page) :description mark))))

(deftest the-pages-are-up-to-date
    (:suite pages
     :claim "comparison.md, both pages in docs/ and every image are what compare.lisp would write now")
  (loop for (name . lines) in (blackfire/benchmarks::checkout-pages)
        for file = (asdf:system-relative-pathname "open-blackfire" name)
        do (expect-equal lines (and (probe-file file) (text-lines file)) :description name)))
