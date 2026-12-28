# Stage 150 — writing-first UI and tiny math-glyph OCR

Editable [Canva design review board](https://www.canva.com/d/Bnh5aQezUYE7lyF)
(illustrative screens, not live app or computed graphs). Figma Starter
editing/search quota prevented creating usable frames; no subscription change.

The real Flutter changes preserve source features while reducing the normal
writing path:
- Home: the newest real notebook, full-width New Note and Text to visualize,
  recent notes before other tools; advanced study routes in one disclosure.
- Notebook: a single slim row for pen, eraser, undo, redo, pan and writing
  settings. All six brushes, colors, width, opacity, paper/grid and clear
  remain available on demand. Study tray starts collapsed with quick Scan
  ink, cards, saved visualizations and review; a short transcript appears
  after native recognition. Opening study or writing settings gives the
  corresponding options, and collapsing returns page space.
- Selected ink: choose built-in Math OCR for short baseline expressions,
  text recognition for other handwriting, or manual entry. The original
  ink and selection are preserved; no OCR result is auto-applied.
- Visualization: shorter heading/help, simpler input, primary Visualize
  action, optional practice/example buttons and compact library/import
  section. Monospaced entry helps avoid confusing similar symbols.
- Settings: distinguishes the built-in math model from the downloadable
  text language model; includes the model dataset license notice.

No account, paid API, download or installation is required for the
bundled maths glyph model. Model scope and held-out image accuracy are
documented separately in [math-symbol-model](../recognition/math-symbol-model.md).
The model is not a full two-dimensional equation recognizer. Continue
collecting opt-in, reviewed teacher/student strokes privately; evaluate
on genuinely different writers before claiming classroom accuracy.

Manual phone test: upgrade the diagnostic APK, open a notebook, write
**x=2+3** with separated glyphs, tap Scan ink, select whole strokes,
choose Math OCR, review before visualizing. Check fallback for a
complex equation, ink retention, offline recognition, and more tools.
