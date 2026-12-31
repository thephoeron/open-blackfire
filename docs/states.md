# Examples of quantum states

Package: `blackfire/quantum-register`, in the system `open-blackfire`, and `hyperlattices`.

There are many ways to write a quantum state down: a vector, a density matrix, a Bloch vector, a Wigner
function, a stabilizer tableau, a decision diagram, or the hyperlattice of a quantum register. This
page has 19 examples, pure and mixed, and says for each which form suits it. A quantum circuit makes
every state. The small functions that work out the other forms are part of the examples: copy what you
need.

**No form suits every state.** The vector is exact and holds them all, but it has 2ⁿ numbers for *n*
qubits. The quantum circuit that made a state is short, but the answers are still to be worked out. No
form is known that is short for every quantum circuit and also gives its answers quickly. One that did
would let ordinary computers do efficiently all that quantum computers do, such as taking large numbers
apart by Shor's algorithm, and whether that is possible is an open question ([Bernstein and
Vazirani](#sources)). So each form is good enough for some states, and these examples show for which.

- [At a glance](#at-a-glance)
- [Quick start](#quick-start)
- [One qubit](#one-qubit)
- [Two qubits](#two-qubits)
- [Three qubits](#three-qubits)
- [Many qubits](#many-qubits)
- [Experiments](#experiments)
- [Sources](#sources)

## At a glance

| Example | What suits it | Why |
| --- | --- | --- |
| [Two states and their mixture](#a-phase-in-one-number) | D of the hyperlattice | One number tells apart what the counts along z and x don't |
| [Any qubit](#four-forms-of-one-qubit) | Bloch vector | It says in three numbers all that the others say |
| [Marks of a quantum state](#two-marks-of-a-quantum-state) | D and a Wigner function | They mark different states as not classical |
| [Two ways to one mixture](#two-ways-to-one-mixture) | any | No form here keeps how a mixture was made |
| [Directions of a qubit](#directions-that-are-exact) | hyperlattice, floats | Some directions are exact in the hyperlattice, and the others need an error bound |
| [Sure of two directions](#sure-of-two-directions) | any quantum form | It can't be written down, as it should be. On a finite lattice it can |
| [A Bell state and a mixture](#a-bell-state-and-a-mixture) | hyperlattice, density matrix | D and the least certain event tell them apart, and counts don't |
| [Two Bell states](#two-bell-states) | vector, or D | The hyperjoin doesn't tell them apart |
| [Noise on a Bell state](#noise-on-a-bell-state) | density matrix | Order and join say nothing about it |
| [The test of Clauser, Horne, Shimony and Holt](#more-than-a-plan-can-do) | exact numbers with √2 | 2√2 comes out as it is |
| [Eighteen rays](#eighteen-rays) | hyperlattice | All fit in one structure, where no yes-or-no assignment fits them |
| [Two qubits of W](#two-qubits-of-w-and-of-ghz) | hyperlattice | Their events alone show that they are entangled |
| [Two qubits of GHZ](#two-qubits-of-w-and-of-ghz) | any | A plain mixture in every form |
| [64 qubits](#64-qubits) | tensor train, decision diagram | 2,147 octets, where a vector has 2⁶⁴ numbers |
| [Cluster states](#cluster-states) | stabilizer tableau | It is far smaller on a grid. Many other states have none |
| [A sum of two products](#a-sum-of-two-products) | tensor train | A decision diagram grows as fast as the vector |
| [Pairs far apart](#pairs-far-apart) | decision diagram | It is smaller than the train, until the qubits are put in order |
| [No structure](#no-structure) | vector of floats | It is far smaller, and faster |
| [Noise on every qubit](#noise-on-every-qubit) | single runs | The mean needs 2ⁿ⁻¹ vectors here |

## Quick start

```lisp
(ql:quickload "open-blackfire")

(defpackage #:my-states
  (:use #:cl #:blackfire/quantum-register #:hyperlattices))

(in-package #:my-states)
```

Two functions are used all the time. One gives the state after a quantum circuit, and the other the
event that some qubits are in a pure state, whose vector need not have the length 1:

```lisp
(defun state-after (count quantum-circuit)
  "The hyperlattice with the state of COUNT qubits after QUANTUM-CIRCUIT."
  (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register count) quantum-circuit)))

(defun event (&rest vector)
  "The event that qubits are in the pure state VECTOR."
  (projection-onto (make-projection-hyperlattice
                    (make-list (1- (integer-length (length vector))) :initial-element 2))
                   (list vector)))

(probability (state-after 1 '((:h 0))) (event 1 0))           ; => 1/2
(probability (state-after 2 '((:h 0) (:cnot 0 1))) (event 1 0 0 1))  ; => 1
```

*D* is short for
[`decoherence`](https://github.com/thephoeron/hyperlattices/blob/main/docs/projection-hyperlattice.md#states):
D(*x*, *y*) = tr(*x* R *y*) for the events *x* and *y* and the density matrix R. The *least certain
event* is `state-support`, the least event that has the probability 1.

## One qubit

### A phase in one number

|+i⟩, |−i⟩ and the even mixture of the two give 0 and 1 equally often along z, and |+⟩ and |−⟩ equally
often along x. D between an event of z and one of x is a different number for each:

```lisp
(defparameter *plus-i* '((:h 0) (:s 0)))
(defparameter *minus-i* '((:h 0) (:sdg 0)))
(defparameter *mixed-i* '((:h 0) (:s 0) (:phase-flip 0 1/2)))

(loop for quantum-circuit in (list *plus-i* *minus-i* *mixed-i*)
      for state = (state-after 1 quantum-circuit)
      collect (list (probability state (event 1 0))
                    (probability state (event 1 1))
                    (decoherence state (event 1 0) (event 1 1))))
;; => ((1/2 1/2 #C(1/4 -1/4)) (1/2 1/2 #C(1/4 1/4)) (1/2 1/2 1/4))
```

This D is the Kirkwood–Dirac quasiprobability of finding |0⟩ and |+⟩. Its imaginary part goes with the
direction along y, which neither of the two measurements sees.

### Four forms of one qubit

For one qubit the density matrix, the Bloch vector, a discrete Wigner function and D hold the same, so
the shortest suits it best. That is the Bloch vector, the means along x, y and z:

```lisp
(defun bloch-vector (state)
  "The means of the qubit STATE along x, y and z, each from -1 to 1."
  (loop for direction in '((1 1) (1 #C(0 1)) (1 0))
        collect (exact-difference
                 (exact-product 2 (probability state (apply #'event direction)))
                 1)))

(defun exact-total (numbers)
  "The sum of the exact NUMBERS."
  (reduce #'exact-sum numbers :initial-value 0))

(defun wigner-function (state)
  "The four values of a discrete Wigner function of the qubit STATE. Two of them add up to the
probability of |0> or |1>, two others to that of |+> or |->, and so on."
  (destructuring-bind (x y z) (bloch-vector state)
    (loop for a in '(1 -1)
          nconc (loop for b in '(1 -1)
                      collect (exact-quotient (exact-total (list 1 (exact-product a z)
                                                                 (exact-product b x)
                                                                 (exact-product (* a b) y)))
                                              4)))))

(defparameter *turned* (state-after 1 '((:ry 0 (:half-tangent 1/2)))))
(density-matrix *turned*)          ; => #2A((4/5 2/5) (2/5 1/5))
(bloch-vector *turned*)            ; => (4/5 0 3/5)
(wigner-function *turned*)         ; => (3/5 1/5 3/10 -1/10)
```

The way back from D to the density matrix R in the basis of |0⟩ and |1⟩ is short: D(0, +) + D(0, −) is
the entry of R at 0, 0 and D(0, +) − D(0, −) the one at 0, 1:

```lisp
(let ((plus (decoherence *turned* (event 1 0) (event 1 1)))
      (minus (decoherence *turned* (event 1 0) (event 1 -1))))
  (list (+ plus minus) (- plus minus)))
;; => (4/5 2/5)
```

### Two marks of a quantum state

A value of D that is no probability, and a negative value of a Wigner function, are both signs that a
state is not classical. They mark different states:

```lisp
(defun quasiprobabilities (state)
  "D of the qubit STATE between |0> and |1> on one side and |+> and |-> on the other."
  (loop for z in '((1 0) (0 1))
        nconc (loop for x in '((1 1) (1 -1))
                    collect (decoherence state (apply #'event z) (apply #'event x)))))

(quasiprobabilities (state-after 1 *plus-i*))  ; => (#C(1/4 -1/4) #C(1/4 1/4) #C(1/4 1/4) #C(1/4 -1/4))
(wigner-function (state-after 1 *plus-i*))     ; => (1/2 0 0 1/2)

(quasiprobabilities *turned*)      ; => (3/5 1/5 3/10 -1/10)

(defparameter *t-state* (state-after 1 '((:h 0) (:t 0))))
(quasiprobabilities *t-state*)     ; => (#<1/4+#C(1/8 -1/8)*sqrt(2)> #<1/4+#C(-1/8 1/8)*sqrt(2)> #<1/4+#C(1/8 1/8)*sqrt(2)> #<1/4+#C(-1/8 -1/8)*sqrt(2)>)
(wigner-function *t-state*)        ; => (#<1/4+1/4*sqrt(2)> #<1/4-1/4*sqrt(2)> 1/4 1/4)
```

The first state has a complex D, and its Wigner function is never negative. For the turned qubit above
both go below 0. The last state has a complex D, and the lowest value of its Wigner function is 1/4 −
√2/4.

*What the Wigner function marks.* The six stabilizer states of a qubit are the ends of the three axes,
so for each of them |x| + |y| + |z| = 1, and for a mixture of them it is 1 at most. Each value of the
Wigner function is at least (1 − |x| − |y| − |z|)/4. So a state with a negative value is no such
mixture. ∎ So Clifford gates can't make T|+⟩ from |0⟩.

*What the hyperlattice can't say about T|+⟩.* Its events have complex rational numbers, and T|+⟩ needs
√2. So no event is this state alone, and the least certain event is everything. The probabilities and D
are exact all the same.

```lisp
(projection-rank (state-support *t-state*))  ; => 2
```

![Hasse diagram of the events of a qubit along its three axes with their probabilities after H and T: 1/2 and 1/2 along z, 1/2 + 1/4 root 2 and 1/2 - 1/4 root 2 along x and along y](assets/images/hasse/t-state.svg)

### Two ways to one mixture

Flip a qubit half of the time, or turn it to |+⟩ and flip its phase half of the time. No measurement
tells the results apart, and no form here does:

```lisp
(defparameter *half-0-half-1* (state-after 1 '((:bit-flip 0 1/2))))
(defparameter *half-plus-half-minus* (state-after 1 '((:h 0) (:phase-flip 0 1/2))))
(equal-states-p *half-0-half-1* *half-plus-half-minus*)  ; => T
(list (bloch-vector *half-0-half-1*) (purity *half-0-half-1*))  ; => ((0 0 0) 1/2)
```

What was done is in the quantum circuit, and
[`operation-outcomes`](noise.md#operation-outcomes-quantum-register-operation) gives the parts of a mixture
before they are mixed.

### Directions that are exact

A qubit in the direction (1, 0, 1)/√2 needs √2, which a quantum register has. The direction at 60
degrees to the z axis needs √3, which it doesn't have. There the angle gets a tolerance, and the
quantum register says how far off a probability can be:

```lisp
(bloch-vector (state-after 1 '((:ry 0 (:pi 1/4)))))
;; => (#<1/2*sqrt(2)> 0 #<1/2*sqrt(2)>)

(defparameter *sixty* (run-quantum-circuit (make-quantum-register 1) '((:ry 0 (:pi 1/3 1/1000000)))))
(bloch-vector (quantum-register-hyperlattice *sixty*))  ; => (564719/652081 0 326040/652081)
(float (quantum-register-error-bound *sixty*) 1d0)      ; => 4.4269817145448087d-7
```

A vector of floats writes both down in the same way, and neither exactly.

### Sure of two directions

A qubit can't be sure of |0⟩ and of |+⟩. The axioms of a state on a lattice of events don't forbid it,
and a finite
[`quantum-lattice`](https://github.com/thephoeron/hyperlattices/blob/main/docs/quantum-lattice.md) with
the four events accepts it. On the projection hyperlattice of a quantum register, what is sure of
|0⟩ is |0⟩:

```lisp
(defparameter *finite*
  (make-quantum-lattice (horizontal-lattice 2)
                        '((:bottom . 0) (1 . 1) (-1 . 0) (2 . 1) (-2 . 0) (:top . 1)))
  "The events 1 and -1 for |0> and |1>, and 2 and -2 for |+> and |->.")
(list (probability *finite* 1) (probability *finite* 2))  ; => (1 1)

(let ((state (state-after 1 '())))
  (list (probability state (event 1 0)) (probability state (event 1 1))))
;; => (1 1/2)
```

## Two qubits

### A Bell state and a mixture

The Bell state |00⟩ + |11⟩ and an even mixture of |00⟩ and |11⟩ give the same counts along z. D between
|00⟩ and the Bell event Φ⁺ differs, and so does the least certain event: a ray for one, and a plane for the
other.

```lisp
(defparameter *bell* '((:h 0) (:cnot 0 1)))
(defparameter *correlated* (append *bell* '((:phase-flip 0 1/2))))
(defparameter *phi+* (event 1 0 0 1))

(loop for quantum-circuit in (list *bell* *correlated*)
      for state = (state-after 2 quantum-circuit)
      collect (list (probability state (event 1 0 0 0))
                    (probability state (event 0 0 0 1))
                    (decoherence state (event 1 0 0 0) *phi+*)
                    (projection-rank (state-support state))))
;; => ((1/2 1/2 1/2 1) (1/2 1/2 1/4 2))
```

![Hasse diagram of the events from nothing to the plane E of 00 and 11: the rays 00, 11, P+ and P- in between, each with its probability in the Bell state and in the mixture: 1/2 and 1/2 for 00 and for 11, 1 and 1/2 for P+, 0 and 1/2 for P-, and 1 and 1 for the plane](assets/images/hasse/bell-or-mixture.svg)

Here P+ and P− are |00⟩ + |11⟩ and |00⟩ − |11⟩, and E is the plane. The first number is for the Bell state
and the second for the mixture. In the Bell state the certain events start at P+, and in the mixture at E.

### Two Bell states

The hyperjoin of |00⟩ and |11⟩ has every superposition of the two in it. So it says that a state is one,
and not which. Change the sign and it says the same:

```lisp
(loop for quantum-circuit in (list *bell* (append *bell* '((:z 0))))
      for state = (state-after 2 quantum-circuit)
      collect (list (in-join-p state (state-support state) (event 1 0 0 0) (event 0 0 0 1))
                    (decoherence state (event 1 0 0 0) *phi+*)))
;; => ((T 1/2) (T 0))
```

D tells them apart again, and so does a vector.

### Noise on a Bell state

Let one of the 15 pairs of errors strike a Bell pair with the chance *p*, evenly. The result is a Werner
state. It is entangled as long as *p* is below 5/8. The least certain event says nothing about that: it
is everything as soon as there is noise. What shows it is a matrix, the density matrix with one qubit
transposed:

```lisp
(defun noisy-bell (p)
  "The quantum circuit of a Bell pair that is struck by noise with the chance P."
  (append *bell* `((:depolarize 0 1 ,p))))

(defun transposed (matrix)
  "The two-qubit MATRIX with its second qubit transposed."
  (let ((new (make-array '(4 4))))
    (dotimes (i 4 new)
      (dotimes (j 4)
        (setf (aref new i j)
              (aref matrix
                    (logior (logand i 2) (logand j 1))
                    (logior (logand j 2) (logand i 1))))))))

(defun mean-in (matrix vector)
  "<VECTOR|MATRIX|VECTOR> for a list of rational numbers VECTOR."
  (loop for a in vector
        for i from 0
        sum (loop for b in vector
                  for j from 0
                  sum (* a b (aref matrix i j)))))

(loop for p in '(0 1/4 1/2 5/8 3/4)
      for state = (state-after 2 (noisy-bell p))
      collect (list p
                    (projection-rank (state-support state))
                    (/ (mean-in (transposed (density-matrix state)) '(0 1 -1 0)) 2)))
;; => ((0 1 -1/2) (1/4 4 -3/10) (1/2 4 -1/10) (5/8 4 0) (3/4 4 1/10))
```

*Why a negative number shows it.* A product state stays a state when one qubit is transposed, and so
does a mixture of products. A state has no negative probability. So a pair whose transposed matrix has
one is no mixture of products. ∎

*Why 5/8 is the limit.* There the state is an even mixture of six products. With more noise it is a
mixture of this one and of noise alone, so again of products. ∎ The six are |00⟩, |11⟩, |++⟩ and |−−⟩,
and two more with |+i⟩ on one side and |−i⟩ on the other:

```lisp
(equal-states-p (state-after 2 (noisy-bell 5/8))
                (make-projection-quantum-hyperlattice
                 (make-projection-hyperlattice '(2 2))
                 '((1/6 1 0 0 0) (1/6 0 0 0 1)
                   (1/6 1 1 1 1) (1/6 1 -1 -1 1)
                   (1/6 1 #C(0 -1) #C(0 1) 1) (1/6 1 #C(0 1) #C(0 -1) 1))))
;; => T
```

### More than a plan can do

This is the test of Clauser, Horne, Shimony and Holt. Two people measure one qubit each, and each picks
one of two directions. Let E(a, b) be the mean of the product of their results, +1 or −1, along a and b.
When the results are settled for all directions beforehand, E(a, b) + E(a, b′) + E(a′, b) − E(a′, b′) is
2 at most, since it is so for each way to settle them:

```lisp
(loop for bits below 16
      maximize (destructuring-bind (a a2 b b2)
                   (loop for k below 4 collect (if (logbitp k bits) 1 -1))
                 (- (+ (* a b) (* a b2) (* a2 b)) (* a2 b2))))
;; => 2
```

A Bell pair gets to 2√2. One person measures along z and x, and the other half way between them. The
quantum register measures along z alone, so each qubit is turned first:

```lisp
(defun mean-product (quantum-circuit first second)
  "The mean of the product of the results of two qubits after QUANTUM-CIRCUIT, each measured along the
direction that is FIRST or SECOND times pi away from z, towards x."
  (let ((matrix (density-matrix
                 (state-after 2 (append quantum-circuit `((:ry 0 (:pi ,(- first)))
                                                          (:ry 1 (:pi ,(- second)))))))))
    (exact-difference (exact-sum (aref matrix 0 0) (aref matrix 3 3))
                      (exact-sum (aref matrix 1 1) (aref matrix 2 2)))))

(defun four-means (quantum-circuit)
  "E(a, b) + E(a, b') + E(a', b) - E(a', b') for two qubits after QUANTUM-CIRCUIT."
  (exact-difference (exact-total (list (mean-product quantum-circuit 0 1/4)
                                       (mean-product quantum-circuit 0 -1/4)
                                       (mean-product quantum-circuit 1/2 1/4)))
                    (mean-product quantum-circuit 1/2 -1/4)))

(four-means *bell*)                ; => #<2*sqrt(2)>
(four-means *correlated*)          ; => #<1*sqrt(2)>
```

With noise this is lost before the entanglement is. At 3/10 the pair is entangled, by the numbers above,
and these four directions show nothing:

```lisp
(loop for p in '(1/10 1/4 3/10) collect (exact-float (four-means (noisy-bell p)) 1f0))
;; => (2.5267282 2.07418 1.9233304)
```

### Eighteen rays

Cabello, Estebaranz and García-Alcaine found 18 states of two qubits, in nine bases of four, that can't
all have an answer beforehand:

```lisp
(defparameter *bases*
  '(((0 0 0 1) (0 0 1 0) (1 1 0 0) (1 -1 0 0))   ((0 0 0 1) (0 1 0 0) (1 0 1 0) (1 0 -1 0))
    ((1 -1 1 -1) (1 -1 -1 1) (1 1 0 0) (0 0 1 1)) ((1 -1 1 -1) (1 1 1 1) (1 0 -1 0) (0 1 0 -1))
    ((0 0 1 0) (0 1 0 0) (1 0 0 1) (1 0 0 -1))   ((1 -1 -1 1) (1 1 1 1) (1 0 0 -1) (0 1 -1 0))
    ((1 1 -1 1) (1 1 1 -1) (1 -1 0 0) (0 0 1 1)) ((1 1 -1 1) (-1 1 1 1) (1 0 1 0) (0 1 0 -1))
    ((1 1 1 -1) (-1 1 1 1) (1 0 0 1) (0 1 -1 0)))
  "Nine bases for the states of two qubits.")

(defparameter *index* (make-projection-index (make-projection-hyperlattice '(2 2)))
  "Which events of *BASES* are the same.")

(defparameter *places*
  (loop for basis in *bases*
        collect (loop for vector in basis
                      collect (values (store-element *index* (apply #'event vector)))))
  "The bases of *BASES* again, with the place in *INDEX* for each event.")

(cardinality *index*)              ; => 18
(loop for place below 18
      collect (count place (reduce #'append *places*)))
;; => (2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2 2)
```

*Why no answers fit.* In each basis one answer is yes and three are no, so nine answers are yes when
they are counted basis by basis. Each event is in two bases, so that count is even. But 9 is odd. ∎

Probabilities do fit, whatever the state is:

```lisp
(let ((state (state-after 2 '((:h 0) (:t 0) (:cnot 0 1) (:ry 1 (:half-tangent 1/3))))))
  (loop for basis in *bases*
        collect (exact-total (loop for vector in basis
                                   collect (probability state (apply #'event vector))))))
;; => (1 1 1 1 1 1 1 1 1)
```

## Three qubits

### Two qubits of W and of GHZ

A GHZ state is |000⟩ + |111⟩, and a W state |001⟩ + |010⟩ + |100⟩. The quantum circuit for W starts
with a turn that leaves a third of the probability on one side, and that takes √2:

```lisp
(defparameter *ghz* '((:h 0) (:cnot 0 1) (:cnot 1 2)))
(defparameter *w* `((:ry 0 (:half-tangent ,(make-root-two-number 0 1)))
                    (:ch 0 1) (:cnot 1 2) (:cnot 0 1) (:x 0)))

(probability (state-after 3 *w*) (event 0 1 1 0 1 0 0 0))  ; => 1
```

Look at the first two qubits alone. For W, the least certain event is a plane:

```lisp
(defparameter *two-of-w* (reduced-state (state-after 3 *w*) '(0 1)))
(projection-basis (state-support *two-of-w*))  ; => ((1 0 0 0) (0 1 1 0))
```

*Why this shows that they are entangled.* A vector *a*|00⟩ + *b*(|01⟩ + |10⟩) of this plane is a product
only when *b* = 0. A mixture of products has all of them in its least certain event, and they span it.
One product can't span a plane. ∎ The order of events is enough here, without a single probability.

For GHZ the plane has two products in it, and the state is the mixture of these:

```lisp
(defparameter *two-of-ghz* (reduced-state (state-after 3 *ghz*) '(0 1)))
(projection-basis (state-support *two-of-ghz*))  ; => ((1 0 0 0) (0 0 0 1))
(equal-states-p *two-of-ghz* (state-after 2 *correlated*))  ; => T
```

## Many qubits

A quantum register keeps a state as a [tensor
train](https://github.com/thephoeron/hyperlattices/blob/main/docs/tensor-train.md). Its size goes by the
*cuts*: the Schmidt rank between the first *k* qubits and the others, for each *k*. This function counts
the octets that the state takes in a stream:

```lisp
(defun octets (state)
  "How many octets the least certain event of STATE takes in a stream."
  (let ((count 0))
    (write-element state (state-support state)
                   (lambda (octet) (declare (ignore octet)) (incf count)))
    count))

(defun size-of (state)
  "The largest cut of the pure STATE, and how many octets it takes."
  (list (reduce #'max (schmidt-ranks state)) (octets state)))
```

A decision diagram keeps a state as a graph. A node stands for a part of the vector, the numbers that
are left once the first *k* bits are given, and parts that are multiples of each other share a node.
This function counts them, for a state without √2:

```lisp
(defun diagram-nodes (vector)
  "How many nodes the decision diagram of VECTOR has for each qubit."
  (flet ((normal (part)
           (let ((lead (find-if-not #'zerop part)))
             (when lead
               (mapcar (lambda (number) (/ number lead)) part)))))
    (loop for parts = (list (normal vector))
            then (remove-duplicates
                  (remove nil (loop for part in parts
                                    for half = (/ (length part) 2)
                                    collect (normal (subseq part 0 half))
                                    collect (normal (subseq part half))))
                  :test #'equal)
          while (rest (first parts))
          collect (length parts))))

(defun diagram-size (state)
  "How many nodes the decision diagram of the pure STATE has, without its end."
  (reduce #'+ (diagram-nodes (first (projection-basis (state-support state))))))
```

*A cut is never above the number of nodes at the same place.* The parts of the vector that are left
there are multiples of the nodes, and the cut is the dimension of what these parts span. ∎ But a cut of
32 on both sides of a qubit can take 32 by 32 numbers for each of its values, where 32 nodes take two
each. So either form can be the smaller one, as the next examples show.

### 64 qubits

GHZ, W and the line cluster state have cuts of 2 on any number of qubits. A vector of 64 qubits has 2⁶⁴
numbers:

```lisp
(defun ghz (count)
  "The quantum circuit of a GHZ state on COUNT qubits."
  (cons '(:h 0) (loop for q from 1 below count collect (list :cnot (1- q) q))))

(defun share (low high)
  "Operations that spread the 1 of the qubit LOW over all qubits from LOW to below HIGH, a power of 2 in
number."
  (let ((middle (floor (+ low high) 2)))
    (when (< low middle)
      (append (list (list :ch low middle) (list :cnot middle low))
              (share low middle)
              (share middle high)))))

(defun w (count)
  "The quantum circuit of a W state on COUNT qubits, a power of 2."
  (cons '(:x 0) (share 0 count)))

(defun line-cluster (count)
  "The quantum circuit of a cluster state on COUNT qubits in a line."
  (append (loop for q below count collect (list :h q))
          (loop for q from 1 below count collect (list :cz (1- q) q))))

(loop for quantum-circuit in (list (ghz 64) (w 64) (line-cluster 64))
      collect (size-of (state-after 64 quantum-circuit)))
;; => ((2 2147) (2 2147) (2 2147))
```

They are small as decision diagrams too:

```lisp
(loop for quantum-circuit in (list (ghz 8) (w 8) (line-cluster 8))
      collect (diagram-size (state-after 8 quantum-circuit)))
;; => (15 15 15)
```

### Cluster states

On a grid the cuts of a cluster state grow with its width. A stabilizer tableau has 2*n*² + *n* bits for
*n* qubits, whatever stabilizer state it is for, so it is far smaller for the grid:

```lisp
(defun grid-cluster (rows columns)
  "The quantum circuit of a cluster state on ROWS by COLUMNS qubits."
  (append (loop for q below (* rows columns) collect (list :h q))
          (loop for q below (* rows columns)
                unless (= (1- columns) (mod q columns)) collect (list :cz q (1+ q))
                when (< q (* (1- rows) columns)) collect (list :cz q (+ q columns)))))

(defun tableau-bits (count)
  "The bits of a stabilizer tableau for COUNT qubits."
  (+ (* 2 count count) count))

(size-of (state-after 12 (grid-cluster 3 4)))  ; => (16 10939)
(tableau-bits 12)                  ; => 300
```

But only stabilizer states have a tableau. W states have none, and neither has what a gate on three
qubits makes:

```lisp
(defparameter *three-by-three*
  (append (loop for q below 9 collect (list :h q))
          (loop for q below 9 by 3 collect `(:controlled (,q ,(1+ q)) (:z ,(+ q 2)))))
  "The gate CCZ on qubits 0 to 2, 3 to 5 and 6 to 8.")

(size-of (state-after 9 *three-by-three*))  ; => (2 213)
```

### A sum of two products

Take two product states, no qubit alike in both, and add them. The cuts are 2, since there are two
terms. In a decision diagram every part of the vector is another mixture of the two, so no two parts
share a node, and there are as many nodes as there can be. The first qubit makes the sum here: it is 0
with the sum and 1 with the difference.

```lisp
(defun two-products (count)
  "The quantum circuit of |0>(a + b) + |1>(a - b), for two product states a and b of COUNT - 1 qubits, 9 at most."
  (append '((:h 0))
          (loop for q from 1 below count
                for tangent in '(1/2 1/3 2/3 1/4 3/4 1/5 2/5 3/5 4/5)
                collect `(:ry ,q (:half-tangent ,tangent))
                ;; Twice that angle, which takes a control.
                collect `(:controlled (0)
                          (:ry ,q (:half-tangent ,(/ (* 2 tangent) (- 1 (expt tangent 2)))))))
          '((:h 0))))

(loop for count in '(4 6 8 10)
      for state = (state-after count (two-products count))
      collect (append (size-of state) (list (diagram-size state))))
;; => ((2 118 15) (2 197 63) (2 298 255) (2 396 1023))
```

The last number in each list is the nodes, 2ⁿ − 1. Vinkhuijzen, Coopmans and Laarman prove, with another
state, that trains can be exponentially smaller than decision diagrams. They also prove that a newer
kind, whose nodes share parts that differ by a gate on each qubit, can be exponentially smaller than
trains.

### Pairs far apart

Five Bell pairs, with the partners half the quantum register apart: each cut in the middle goes
through all pairs. The diagram has as many nodes there, but it needs only two numbers for each, and
not 32:

```lisp
(defun pairs (count)
  "The quantum circuit of COUNT Bell pairs with the partners COUNT qubits apart."
  (loop for q below count
        collect (list :h q)
        collect (list :cnot q (+ q count))))

(let ((state (state-after 10 (pairs 5))))
  (append (size-of state) (list (diagram-size state))))
;; => (32 10935 93)
```

The order of the qubits is at fault, and [`suggest-order`](quantum-register.md#the-order-of-the-qubits) finds a
better one. It helps both forms:

```lisp
(let* ((order (suggest-order (pairs 5) 10))
       (state (quantum-register-hyperlattice (run-quantum-circuit (make-quantum-register 10 :order order) (pairs 5)))))
  (append (size-of state) (list (diagram-size state))))
;; => (2 183 15)
```

### No structure

Layers of turns and CZs, as many as there are qubits, leave nothing to share. The cuts are as large as
they can be, and exact numbers get longer with every turn. A vector of 256 amplitudes in double floats
takes 4,096 octets, and rounds:

```lisp
(defun layers (count depth)
  "The quantum circuit of DEPTH layers of turns by many angles, and of CZs, on COUNT qubits."
  (loop for layer below depth
        nconc (loop for q below count
                    for number = (+ (* layer count) q)
                    collect `(:ry ,q (:half-tangent ,(/ (1+ (mod number 5)) (+ 2 (mod number 7)))))
                    collect `(:rz ,q (:half-tangent ,(/ (1+ (mod number 3)) (+ 2 (mod number 11))))))
        nconc (loop for q from 1 below count collect (list :cz (1- q) q))))

(loop for count in '(4 6 8) collect (size-of (state-after count (layers count count))))
;; => ((4 1510) (8 25527) (16 346289))
```

For such quantum circuits [a flat state](quantum-register.md#a-flat-state-for-deep-quantum-circuits)
suits the quantum register better. It is much faster to work with, and here it takes about a tenth
of the octets. That is still nine times as many as the floats, since every digit is kept:

```lisp
(octets (quantum-register-hyperlattice
         (run-quantum-circuit (make-quantum-register 8 :encoding 'flat-basis) (layers 8 8))))
;; => 36390
```

### Noise on every qubit

The quantum register keeps a mixed state as a basis of its least certain event. When noise strikes
every qubit of a GHZ state, that event grows with every qubit, and so do time and space:

```lisp
(defun noisy-ghz (count)
  "The quantum circuit of a GHZ state on COUNT qubits, with a bit flip on each with the chance 1/10."
  (append (ghz count) (loop for q below count collect (list :bit-flip q 1/10))))

(loop for count in '(2 4 6 8)
      collect (projection-rank (state-support (state-after count (noisy-ghz count)))))
;; => (2 8 32 128)
```

That is 2ⁿ⁻¹. *Why:* a flip of all qubits changes nothing, so the 2ⁿ sets of flips give 2ⁿ⁻¹ different
states, all orthogonal. ∎ A train of matrices would keep this state small, and the library has none.

Single runs don't have the problem, since each of them stays pure. A thousand on 64 qubits:

```lisp
(defparameter *runs*
  (sample-runs (make-quantum-register 64 :seed 1) (noisy-ghz 64) (loop for q below 64 collect q) 1000))
(reduce #'+ *runs* :key #'cdr)     ; => 1000
(float (/ (loop for (bits . times) in *runs* sum (* times (min (count 0 bits) (count 1 bits)))) 1000))
;; => 6.4
```

The last number is how many of the 64 qubits differ from the others in a run, on average. A tenth of 64
was to be expected, and these runs come out at just that.

## Experiments

Things to try at the REPL, with no particular goal.

**Turn the directions.** `four-means` has its four directions built in. Bind
[`*angle-tolerance*`](quantum-register.md#angle-tolerance) to 1/1000000 and put 1/3 or 1/6 in the place of 1/4.
Which sums stay above 2?

**Break a cluster.** Measure a qubit in the middle of a line cluster state, and the line falls into two:

```lisp
(defparameter *line* (run-quantum-circuit (make-quantum-register 7 :seed 3) (line-cluster 7)))
(schmidt-ranks (quantum-register-hyperlattice *line*))  ; => (2 2 2 2 2 2)
(measure-qubits *line* '(3))       ; => #*1, 1/2
(schmidt-ranks (quantum-register-hyperlattice *line*))  ; => (2 2 1 1 2 2)
```

What is left when the qubit is measured along x, with `(:h 3)` first?

**Lose six qubits.** Keep two qubits of a W state on eight, and two of a GHZ state. The least certain
events are those of three qubits again:

```lisp
(loop for quantum-circuit in (list (w 8) (ghz 8))
      collect (projection-basis
               (state-support (reduced-state (state-after 8 quantum-circuit) '(0 1)))))
;; => (((1 0 0 0) (0 1 1 0)) ((1 0 0 0) (0 0 0 1)))
```

**Bring the nodes down.** `two-products` has as many nodes in every order of the qubits that was tried
for this page. Which products *a* and *b* need fewer?

## Sources

Everything that this page claims is worked out on it, by the code or by a short proof, except where a
source is named in the text. How far the sources were read is said here, so that nobody relies on more.

- E. Bernstein and U. Vazirani, *SIAM J. Comput.* 26 (1997) 1411,
  [doi 10.1137/S0097539796300921](https://doi.org/10.1137/S0097539796300921). What quantum computers can do,
  beside ordinary ones. Read in part, in the authors' own copy.
- J. F. Clauser, M. A. Horne, A. Shimony and R. A. Holt, *Phys. Rev. Lett.* 23 (1969) 880. The test. Not
  read for this page.
- A. Cabello, J. M. Estebaranz and G. García-Alcaine, *Phys. Lett. A* 212 (1996) 183. The 18 rays, taken from the
  preprint [arXiv quant-ph/9706009v1](https://arxiv.org/abs/quant-ph/9706009v1), which was posted a year after the
  paper. The two were not compared.
- L. Vinkhuijzen, T. Coopmans and A. Laarman, *Proc. AAAI* 40 (2026) 19406,
  [doi 10.1609/aaai.v40i23.39018](https://doi.org/10.1609/aaai.v40i23.39018). Trains and decision diagrams. Only
  the preprint of 2024 was read, [arXiv 2401.01322v1](https://arxiv.org/abs/2401.01322v1), with the claims in
  Theorem 1 and Lemmas 3 and 6, and that in part. It was not compared with the paper.
- E. F. Galvão, *Phys. Rev. A* 71 (2005) 042302. Discrete Wigner functions and stabilizer states.
  [arXiv quant-ph/0405070v2](https://arxiv.org/abs/quant-ph/0405070v2) calls itself the published version. Only its abstract was read.
- S. Bravyi and A. Kitaev, *Phys. Rev. A* 71 (2005) 022316. Mixtures of a qubit's stabilizer states, and what the other states
  are good for. Preprint [arXiv quant-ph/0403025v2](https://arxiv.org/abs/quant-ph/0403025v2). Not read for this page.
- S. Aaronson and D. Gottesman, *Phys. Rev. A* 70 (2004) 052328, preprint
  [arXiv quant-ph/0406196v5](https://arxiv.org/abs/quant-ph/0406196v5), which calls itself the final version, with
  corrections later than the paper. The bits of a stabilizer state, *n*(2*n* + 1). Read in part.
- A. Peres, *Phys. Rev. Lett.* 77 (1996) 1413, preprint
  [arXiv quant-ph/9604005v2](https://arxiv.org/abs/quant-ph/9604005v2). The transposed matrix. Not read for this page.
- W. Dür, G. Vidal and J. I. Cirac, *Phys. Rev. A* 62 (2000) 062314, preprint
  [arXiv quant-ph/0005115v2](https://arxiv.org/abs/quant-ph/0005115v2). W and GHZ. Not read for this page.

---

Written by Claude (Anthropic), orchestrated by "the Phoeron" Colin J.E. Lupton, who maintains the
library.

Back to the [documentation index](index.md).
