# The statistics of quantum mechanics

Does a virtual quantum system find what quantum mechanics says, while a program runs? This page is about the tests that ask it: what they ask, why each question is sound, and what an answer means. They are in the test system `open-blackfire/test`, in `tests/quantum-statistics.lisp` and
`tests/wrong-systems.lisp`. The library itself exports none of it yet.

**What a pass means.** *A pass limits how large a fault can still be. It never proves that there is none, and so it never proves that a system conforms to quantum mechanics.* Samples can refute, and that is all they can do. So each question comes with two numbers:
how seldom it refuses a system that is right, and [how small a fault it finds](#how-small-a-fault-is-found).

**What the evidence is.** All samples are simulated, by virtual quantum systems and by the simulated photonic back end. None came from a machine.

- [What is looked at](#what-is-looked-at)
- [The six questions](#the-six-questions)
- [Why each is sound](#why-each-is-sound)
- [What the library is compared with](#what-the-library-is-compared-with)
- [One false alarm in a million](#one-false-alarm-in-a-million)
- [The rule for seeds](#the-rule-for-seeds)
- [Systems that have to be refused](#systems-that-have-to-be-refused)
- [How small a fault is found](#how-small-a-fault-is-found)
- [What the questions can't say](#what-the-questions-cant-say)
- [Ask again](#ask-again)
- [Sources](#sources)

## What is looked at

Looking at a state changes it. So there are two ways to follow a program, and both are used:

- **Stop after each step.** The program is cut off after *k* operations, all qubits are measured along chosen axes, and that is done for each *k*. This shows the state at every step. It works with any source of samples, the photonic back end included. *What it leaves out:* the library joins the gates of a program into fewer maps, so a program that is cut off isn't
  the same calculation as the first part of a whole one. The last step of each program is the whole.
- **Measure on the way, and go on.** One run then has results from several times, and the chances are for the whole list. This shows that a measurement changes the state as it should, and that what follows can depend on its result, as when a state is brought from one qubit to another by two measurements.

What the first way gives is a *record*: a list of steps, axes and counts. The questions see the record alone, and never the system. So they can be asked of any source.

## The six questions

| | Question | Does it need to know what should come out? |
| --- | --- | --- |
| 1 | **Each count.** Is each list of bits, and each parity of some of the qubits, as frequent as it should be, at each step and along each setting? | yes |
| 2 | **Spread.** Do the counts scatter as much as chance makes them, neither more nor less? | yes |
| 3 | **No signals.** Do the results of some qubits depend on the axes along which the others were measured? | no |
| 4 | **Some state.** Is there any quantum state, pure or mixed, that gives the counts of all settings at a step? | no |
| 5 | **Bell's test.** Is the sum above 2, which no results settled beforehand can give? Is it above 2√2, which quantum mechanics can't give? | no |
| 6 | **In time.** Are the lists of results of one run, from several times, as frequent as they should be? | yes |

**Both kinds are needed.** A T gate that is done as an S is perfectly good quantum mechanics, and only a question that knows what should come out finds it. But such a question refuses all noise that it wasn't told of. The laws alone also judge a system whose noise nobody knows.

**Known noise is no fault.** When a program has noise by name or [measured noise](measured-noise.md), the reference has the same. A Bell pair that waits in a noisy system is tested so, with both kinds of noise.

**Not above 2 refutes nothing.** It says that this pair shows no more than a classical one could, and with enough noise that is the normal end.

## Why each is sound

1. *Each count.* For N runs and the chance *p* a count has the binomial distribution. Its *doubt* is twice the smaller tail, added up exactly. So for a right system the doubt is *a* or less with the chance *a* at most. For *m* counts the smallest doubt is multiplied by *m*. Chances add up at most, so that holds however the counts depend on each other. ∎
2. *Spread.* In each group of runs one parity is chosen beforehand, and it is asked whether its count lies within 0.6745 standard deviations of what is expected. About half of all counts do, and the exact chance is worked out for each. How many do is a sum of independent coins with known chances, so its distribution is known exactly too. ∎
3. *No signals.* What is done to one part of a system leaves the reduced state of the rest as it is. ∎ So the counts of two settings that agree on some qubits come from one chance for these, whatever it is, and Fisher's exact test compares them.
4. *Some state.* Half of the runs give a matrix with exactly the means that were seen, and its most negative direction *v*. The other half is asked for the mean of |*v*⟩⟨*v*|, which is 0 or more in every state. It is a sum of means, so by Hoeffding's inequality it comes out at −*x* or below with the chance exp(−2*x*²/Σ(*w*²/N)) at most, where *w* is the range of what one run of a setting
   adds. ∎ Since *v* comes from other runs, there is one question for each step.
5. *Bell's test.* Settled results *a*, *a*′, *b*, *b*′ are 1 or −1, and then *a*(*b* + *b*′) + *a*′(*b* − *b*′) is 2 or −2. In quantum mechanics the square of this operator is 4 − [A, A′][B, B′], which is 8 at most. ∎ The axes are z and x for one qubit, and (±3/5, 0, 4/5) for the other, for which a Bell pair gives exactly 14/5. Such axes are exact here. By Hoeffding's
   inequality a sum that is *t* too large has the doubt exp(−N*t*²/8).
6. *In time.* The lists are judged as in 1. Beside that, let C₁₂, C₂₃ and C₁₃ be the means of the products of two results, for a qubit that is measured at two of three times. A value that looking only shows gives C₁₂ + C₂₃ − C₁₃ ≤ 1. In quantum mechanics each C is the real part of the inner product of two of three unit vectors *u*, *v*, *w*, and |*u* − *v* + *w*|² ≥ 0 makes the sum 3/2 at most. ∎

**x, y and z aren't enough for the fifth.** Results that are all settled beforehand can give a Bell pair exactly the right counts along all nine settings of x, y and z. Such a system is one of those [below](#systems-that-have-to-be-refused), and along those axes nothing refuses it.

## What the library is compared with

The reference multiplies whole matrices in double-floats. Each gate is as a textbook has it, noise is its textbook sum, and a measurement along an axis is the projection on it, with no gate that turns the axis first. Nothing in it calls OPEN-BLACKFIRE or HYPERLATTICES. The library works with tensor trains of exact numbers, and turns axes by gates.

*Three things are still shared:* the convention that qubit 0 comes first and the names of the gates, the author of both, and the generator of random numbers, which draws for the library and for the wrong systems. The questions 3, 4 and 5 need no reference, so the first two can't mislead them.

## One false alarm in a million

All questions of one run of the suites together refuse a right system with the chance 1/1,000,000 at most. There are 47 verdicts on right systems, and each has a fiftieth of that. The suite of the photonic back end asks the first four questions too, and its verdicts are among them.

One verdict rests on a bound that can be wrong itself: that on a state which was found from samples and then handed over. Its doubt says something only when the bound of the estimate holds. So the two share what the verdict has, which is 2/100,000,000. The estimate has the chance 1/100,000,000 of a wrong bound, and the system is refused at a doubt of 1/100,000,000 or less. That makes the bound larger, and a smaller fault doesn't show.

The older tests ask about single counts, some 5,000 of them in one run of the suites, with new seeds each time. Each of those refuses a right count 1 time in 1,000,000,000 at most.

## The rule for seeds

**Every seed was written down before anyone had looked at what it gives, and none is ever exchanged for another to make a test pass.** Otherwise a pass would only say that somebody had looked long enough. One commit gives one result, the same on every Lisp.

When a test fails, it is [repeated with fresh seeds](#ask-again), and the failure is explained in the pull request.

## Systems that have to be refused

A question that refuses nothing tells nothing. So the tests have systems that are wrong on purpose. These are the numbers of refusals in 20 rounds, for 2 qubits and 20,000 runs for each setting after each of 8 operations:

| System | 1. Each count | 2. Spread | 3. No signals | 4. Some state |
| --- | ---: | ---: | ---: | ---: |
| *Quantum mechanics, but another system than it says* | | | | |
| T is done as S | 20 | 0 | 0 | 0 |
| CNOT is turned around | 20 | 0 | 0 | 0 |
| Errors of 1/200 on each qubit that nobody told | 20 | 0 | 0 | 0 |
| No coherence | 20 | 0 | 0 | 0 |
| Each qubit is right, and none knows of another | 20 | 0 | 0 | 0 |
| *Not quantum mechanics* | | | | |
| One qubit knows the axis of the other, in 1 of 20 runs | 20 | 0 | 20 | 20 |
| All means are 1.2 times too large | 20 | 0 | 20 | 20 |
| Chances go with the amplitude to the power 3, in place of 2 | 20 | 0 | 20 | 20 |
| One half of a pair is mirrored along y | 20 | 0 | 0 | 20 |
| No chance at all: each count as expected, in 10 groups | 0 | 20 | 0 | 0 |
| Each result is written down 4 times, in 10 groups | 17 | 20 | 10 | 0 |

And these, in the tests:

- *Results that are settled beforehand,* for a Bell pair. The questions 1, 3 and 4 find nothing along x, y and z. Along the slanted axes the first refuses it, and the sum of Bell's test stays at 2.
- *A box that agrees more than quantum mechanics allows,* in 1 of 10 runs. Along x, y and z the first question finds nothing. Its sum is above 2√2, and is refused.
- *A measurement that leaves the state as it was,* and *no coherence* when a state is brought to another qubit. The sixth question refuses both with 4,000 runs.

The library itself is broken on purpose too, in six ways, such as a group of runs that is counted twice, or a measurement of the next qubit. Each time the tests notice.

## How small a fault is found

The smallest deviation of one count that is found 999 times in 1,000, for a program of 8 operations on 2 qubits, where 504 counts and parities are asked at once. These are exact sums of binomial terms:

| Runs for each setting | The chance should be 1/2 | 1/10 | 0 |
| ---: | ---: | ---: | ---: |
| 1,000 | 0.151 | 0.107 | 0.0069 |
| 10,000 | 0.048 | 0.031 | 0.0009 |
| 100,000 | 0.015 | 0.0094 | 0.0001 |

- **Anything smaller can still be there after a pass.** The tests in CI have 1,000 to 20,000 runs in a group.
- **What should never happen is found best.** A result with the chance 0 that comes up now and then shows with few runs.
- **More runs help with the root:** 100 times as many for a tenth of the deviation.
- **Small errors are for the exact tests.** The library's states are exact, and most of its tests compare them exactly with whole matrices. Samples add what those can't see: the drawing itself.

## What the questions can't say

- *That a system is quantum mechanical.* See the top of this page.
- *Anything about more than a few qubits.* All settings are 3ⁿ, and the programs here have 1 to 3 qubits and 5 to 13 operations. Nothing here judges 64 qubits at once.
- *Anything about runs that got lost.* They are left out. For the photonic back end that is right when every state loses the same share, and its CNOT succeeds in 1 run of 9. With so many lost, settled results could pass Bell's test among the runs that are left, as Gisin and Gisin showed. So these samples can't exclude them, and no Bell test is made there.
- *That a machine is wrong, when its errors drift.* Then its runs aren't all alike, and the second question refuses it, though it is quantum mechanical. For a machine that is an answer about how steady it is.
- *That two systems are one.* A state that was found from samples of one system and handed to another comes with [a bound](samples.md#estimate-a-state), and the first question then allows each chance to be off by that. A smaller fault doesn't show. Two systems that only send each other bits are never entangled, and Bell's test across the two is what tells them from one.

## Ask again

```
sbcl --non-interactive --no-userinit --load tests/tools/quantum-statistics.lisp
```

asks about right and wrong systems again, with seeds that are drawn anew, and prints the tables of this page. `ROUNDS`, `RUNS` and `SEED` in the environment say how often, with how many runs for each setting, and from which seed, so that a result can be had again. The tables above have `ROUNDS=20 SEED=20270301`, which was chosen before it was run.

In those 20 rounds there were 356 verdicts on right systems, and none refused one. If the questions are sound, a doubt of 1/2 or less comes in half of the verdicts at most, and one of 1/10 or less in a tenth, but for chance. This is how often they came:

| Question | Verdicts | 1/2 or less | 1/10 or less | Smallest |
| --- | ---: | ---: | ---: | ---: |
| Each count, in time too | 120 | 0.25 | 0.08 | 0.007 |
| Spread | 80 | 0.29 | 0.06 | 0.013 |
| No signals | 56 | 0.30 | 0.07 | 0.008 |
| Some state | 80 | 0.00 | 0.00 | 1 |
| Not above 2√2 | 20 | 0.00 | 0.00 | 1 |

*To ask about a source of your own,* load the system `open-blackfire/test`. In the package `open-blackfire-test`, `verdicts-on` takes a function of a program, a number of its operations, axes and a number of runs, which returns the counts. The suite of the photonic back end does that. These names may still change.

## Sources

Read as arXiv texts, in the parts that are named, and compared with no journal's version.

- Y. Huang and M. Martonosi, Statistical assertions for validating patterns and finding bugs in quantum programs, [arXiv 1905.09721v1](https://arxiv.org/abs/1905.09721): programs that are stopped at breakpoints, and tests of their counts. ISCA 2019.
- C. Budroni, T. Moroder, M. Kleinmann and O. Gühne, Bounding temporal quantum correlations, [arXiv 1302.6223v2](https://arxiv.org/abs/1302.6223), the example of three times: the limit 3/2. *Phys. Rev. Lett.* 111, 020403 (2013).
- N. Gisin and B. Gisin, A local hidden variable model of quantum correlation exploiting the detection loophole, [arXiv quant-ph/9905018v1](https://arxiv.org/abs/quant-ph/9905018), section 2: settled results with lost runs. *Phys. Lett. A* 260, 323 (1999).

The limits of Bell's test are those of Clauser, Horne, Shimony and Holt, and of Tsirelson. Their papers were not read for this, and the proofs are above. Fisher's exact test and Hoeffding's inequality are standard.
