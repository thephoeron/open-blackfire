#!/usr/bin/env bash
# Run the tests with run-tests.lisp, in as many processes at once as the first
# argument says, 1 without it. Each process takes its part of the tests, and all
# tests run. With a second and a third argument, only every so many-th part runs here:
# "8 1 2" runs the parts 1, 3, 5 and 7 of 8, and "8 2 2" on another runner the rest.
# In one process Clasp takes more than 25 minutes for them, and CLISP up to 18, and a
# runner has four processors. Write everything to test.log, and print
# OPEN-BLACKFIRE-TESTS-PASSED only when each of them passed.
set -uo pipefail

parts="${1:-1}"
own=$(seq "${2:-1}" "${3:-1}" "$parts")
script=.github/ci/run-tests.lisp

if [ "$parts" -eq 1 ]; then
  run-lisp "$script" 2>&1 | tee test.log
  exit 0
fi

# Clasp has the Boehm garbage collector. By itself it marks with a thread for each processor, so four
# processes get in each other's way, and it collects often, as its heap starts small. So each process
# marks with one thread, and starts with 2 GB of the 16 that a runner has. Other Lisps ignore this.
export GC_MARKERS=1 GC_INITIAL_HEAP_SIZE=2G GC_FREE_SPACE_DIVISOR=1

# Part 0 only loads, so that each file is compiled once, before all others need it.
TEST_PART="0/$parts" run-lisp "$script" 2>&1 | tee part-0.log
for part in $own; do
  TEST_PART="$part/$parts" run-lisp "$script" 2>&1 | tee "part-$part.log" | sed -u "s/^/[$part] /" &
done
wait

cat part-*.log > test.log
passed=0
for part in $own; do
  if grep -qx "OPEN-BLACKFIRE-PART-PASSED $part/$parts" "part-$part.log"; then
    passed=$((passed + 1))
  else
    echo "Part $part of $parts did not pass."
  fi
done
# The counts of each suite in all parts that ran here: the first cl-falsify line of every part is that of the first suite, and so on.
for part in $own; do grep '^cl-falsify: ' "part-$part.log" | cat -n; done \
  | awk '{ tests[$1] += $3; trials[$1] += $5; skipped[$1] += $15 }
         END { for (k = 1; k in tests; k++) printf "Suite %d: %d tests, %d trials, %d skipped\n", k, tests[k], trials[k], skipped[k] }' \
  | tee -a test.log
if [ "$passed" -eq "$(wc -w <<< "$own")" ]; then
  echo OPEN-BLACKFIRE-TESTS-PASSED | tee -a test.log
fi
