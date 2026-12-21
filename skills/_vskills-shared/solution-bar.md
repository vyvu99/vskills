# Solution bar

Read this before you choose how to build, fix or tune something that has more than one reasonable way. Skip it for a change with one obvious way.

A working answer is not enough. A smart one has these three properties, and smart never means more code:

1. **It adapts.** A number that depends on the situation (threshold, delay, retry count, batch size) comes from what the program can observe while it runs, not from a constant or a new setting the person has to tune. If it has to be fixed, say what it was measured on.
2. **It serves the purpose, not the letter.** Name what the person is trying to get, and handle the case where the literal mechanism misses it.
3. **One mechanism covers the cases**, so the next change of the same kind is made in one place.

Before you present it, answer these, with a number wherever one can be measured:

- How much better is it than doing nothing?
- In which case does it lose, and how often does that case happen on real data or in the smallest experiment you can run?
- Were its numbers picked on the same data they are judged on? If yes, say so.

If the first idea fails one of these, try a different mechanism, not another value of the same number. For a technical choice, present one recommendation; a trade-off only the user can settle keeps its options, with one marked as recommended. Say plainly what you did not measure.
