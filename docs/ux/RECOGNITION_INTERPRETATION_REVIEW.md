# Review the selected handwriting interpretation

The line picker is tied to the exact current recognition interpretation,
not the original best guess. Switching interpretations refreshes candidate
lines from that full transcript; an explicit action can restore the original.
Typing changes only the temporary input, not the selected transcript, the
notebook's stored recognition or ink.

Choosing a line directly from the unchanged full transcript is intentional.
Replacing a different nonempty draft prompts for a decision. Cancel preserves
the draft; accepting selects the exact line without automatically opening a
visualization. Oversize transcripts remain intact and can expose bounded
supported lines, but the full over-limit input is not submitted. Formula
parsing still validates actual input rather than automatically treating a
recognizer result as a correct equation.

Regression fixture: first hypothesis contains `F = ma`; alternate contains
`F = mg`. After selecting the alternate, its line is selected and the existing
weight worksheet computes 49.05 N. This checks the review flow with simulated
recognizer results, not native handwriting accuracy or model training.
