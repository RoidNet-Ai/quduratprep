# Test rules

These exist because each one was learned by shipping a test that looked green and
checked nothing.

1. **Prove the guard bites before you trust it.** Add the defect, or delete the
   fix, and watch the test go red on that control and nothing else. A test you
   have never seen fail is a test you do not know the shape of.

2. **Never use a symmetric fixture for an order assertion.** The first version of
   the results test answered sections right, wrong, right, wrong, right. Reversing
   the section list in the app still passed, because that pattern reads the same
   backwards. A test that cannot tell an order from its reverse is not testing
   order. Use a deliberately asymmetric pattern.

3. **Assert the subject exists before asserting about it.** A test that finds no
   rows, no route or no question and then checks "none of them have Latin digits"
   passes over nothing. Assert the anchor first, or fail with the route or screen
   named.

4. **Scroll lazy screens.** A `ListView` builds only what is visible, so a check
   at the top says nothing about the rest. Drag to the bottom and assert again,
   and fail if the bottom never arrives.

5. **Enumerate from the app, not from a list.** The route sweep reads routes from
   the router, so a new screen cannot be forgotten. A hand-written list of screens
   goes stale the moment someone adds one.

6. **Check strings as the student reads them.** Asset text, bank text and any
   number substituted into a string go through the formatter; assert on the
   formatted output, not on the source.

7. **Run `tool/check.sh` before every push.** It is the same analyze and test CI
   runs, under `pipefail`, because piping analyze through `tail` hides its exit
   code and turns a red build into a green local run.

8. **A list that pairs two things must prove the pairing.** The mistakes list
   after a mock pairs a question with the answer given and with its explanation.
   A card that shows a neighbour's explanation, or a right answer that is
   actually the one the student picked, still reads as a plausible card. Assert
   the pairing card by card, against the answers fed in, not just the count.
