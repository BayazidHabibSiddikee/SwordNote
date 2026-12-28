# Reviewed written math problems

SwordNote recognizes a bounded set of complete English question templates with
Latin or Bangla digits. It does not solve arbitrary prose and uses no cloud
model. In the text-to-visualize composer, a separate review card displays the
mapped operation and operands. Only **Accept and open worksheet** opens the
real arithmetic, fraction or numeracy workbench. Editing the draft recomputes
the preview; it never replaces notebook text or ink.

Supported examples include Add 19 and 6; Subtract 4 from 13; Multiply 7 by 8;
Divide 36 by 4 (exact whole quotient only); Add 1/3 and 1/6; Subtract 1/4 from
3/4; simple single-category count addition/removal questions; What is 12.5%
of 80?; What is the percentage change from 40 to 60?; price rises/falls with
an explicit percentage increase/decrease question; and Divide 35 in the ratio
3:2 (divisible, unitless quantity). The existing workbench bounds apply.

No extra clause, unit, mixed category, ambiguous integer division, reverse
percentage, percentage-points question, discrete-object ratio split, or
unsupported wording is silently transformed. Ratio units and whole-object
constraints need a separate model, not a rounded answer.

The saved experiment keeps the exact question as source and the learner's
editable worksheet inputs separately. Decode revalidates the original question
and kind with the same parser; reports and reopening use the actual stored
inputs. Existing explicit equation routes and curriculum match labels remain
unchanged. No OCR training or measured recognition accuracy is implied.
