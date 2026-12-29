# Curriculum-informed example bank (Stage 67)

SwordNote's supported model catalog and its example bank have distinct jobs.
The catalog lists working calculation and visualization models. The example
bank organizes **original practice questions** by approximate grade (1–12
and introductory college) and subject. It is not a copy of any textbook,
not an official national syllabus or a claim that one grade mapping fits all
countries. Teachers can choose an earlier or later level for a concept.

## Curriculum reference map

The following official curricula and open-textbook subject outlines were
consulted for the broad progression, not copied as exercises:

- [England mathematics programmes of study](https://www.gov.uk/government/publications/national-curriculum-in-england-mathematics-programmes-of-study/national-curriculum-in-england-mathematics-programmes-of-study): number sense, arithmetic, measurement, geometry, algebra and statistics through school.
- [England science programmes of study](https://www.gov.uk/government/publications/national-curriculum-in-england-science-programmes-of-study/national-curriculum-in-england-science-programmes-of-study): observation, materials, living systems, forces, energy and the sciences at secondary level.
- [US Common Core mathematics](https://www.thecorestandards.org/Math/) and [NGSS topic arrangements](https://www.nextgenscience.org/overview-topics): early numeracy, mathematical modeling, physical/life/earth sciences, and scientific evidence across grade bands.
- [Singapore Ministry of Education primary mathematics syllabus](https://www.moe.gov.sg/-/media/files/primary/2021-primary-mathematics-syllabus-p1-to-p6-updated-october-2025.pdf) and [secondary mathematics syllabuses](https://www.moe.gov.sg/-/media/files/secondary/fsbb/syllabus/2020-g2-and-g3-mathematics-syllabuses.pdf): number, fractions, measurement, algebra and applied problem solving.
- [India NCERT curriculum and syllabus](https://ncert.nic.in/syllabus.php?class=4&ln=en) and [NCERT teachers' handbook for classes 1 and 2](https://ncert.nic.in/pdf/publication/otherpublications/Teachers_Handbook_Class_1_and_2.pdf): early numbers, operations, shapes, measurement, data and patterns, progressing to separate sciences and mathematics. NCERT is transitioning curricula, so exact textbook-year mappings are not asserted.
- [Australian Curriculum v9 mathematics](https://www.australiancurriculum.edu.au/curriculum-information/understand-this-learning-area/mathematics/) and [science](https://www.australiancurriculum.edu.au/curriculum-information/understand-this-learning-area/science/): number, algebra, measurement, space, statistics, and science understanding/inquiry.
- [OpenStax math](https://openstax.org/new-subjects/math-books) and [science](https://openstax.org/new-subjects/science-books): introductory college algebra, calculus, statistics, physics, general chemistry and biology scope. Open textbooks are referenced by topic, not reproduced here.

The current bank contains 389 original worked examples across grades 1–12
and introductory college. Every level has at least ten examples. Eleven subject
categories cover mathematics, general science, physics, chemistry, biology,
earth/space, measurement/data, computing, engineering, humanities/language and
economics. Chemistry includes 49 examples and biology includes 30. Chemistry
topics range from mixtures and ion formulas
through school stoichiometry, calorimetry, acid equilibria, thermodynamics,
spectroscopy and Beer–Lambert calculations. Introductory college examples also
cover momentum, electrostatics, population genetics, ecology and engineering
stress; RC and formula-composition examples open existing interactive
worksheets. Worked solutions state key assumptions and show short calculation
steps. 281 examples have explicit model requests with instructions for a
currently available worksheet or visualization. The other 108 are worked-only
and never present a fake visualizer.
Examples are deliberately short and original, with invented teaching data
labelled as such. Grade mapping and country-specific book editions (including
Bangladesh NCTB and regional syllabi) still require localized review; this
is the initial international topic bank rather than exhaustive coverage.

## Student workflow

Open **Practice examples** from Home to browse the catalog. From Text to
visualize, choose **Find worked examples & practice** to search using the
current temporary input; original notebook ink and source remain unchanged.
Filter by approximate learning level, subject or model link.
Deterministic English keywords and exact known formula/arithmetic strings
rank related exercises. Normalized full-question matches also find worked-only
prompts, and validated fraction requests match the same operation and original
operands with or without the worksheet prefix (for example `1/3 + 1/4`).
Different operations or isolated numbers do not count as exact matches.
Unmatched text explicitly returns no results; it
is not a general semantic solver, translation system or OCR model. Each
example has a private, temporary attempt field so a student can work before
revealing and comparing with the worked solution. The app does not grade
free-text attempts. **Practice questions** shuffles the current results into a
round of up to five; after revealing each solution, the student marks it as
recalled or needing another look, then can retry marked questions. Review marks
are saved locally on the device; written attempts stay in the current session
and are not saved.
An available linked model has an explicit request and any student-entered
values/steps needed for the matching exercise. Choosing Load
model input shows the existing replacement confirmation when the composer
already holds text. A worked-only question cannot silently launch an unrelated
model.

## Expansion order

1. Expand early-grade interactive number lines, arithmetic and fraction models
   before claiming broad elementary visualization support.
2. Extend geometry, mental-math and equation-solving models; add validated
   lesson examples and answer-checking for each.
3. Add more science and engineering models, conceptual diagrams, and
   cross-subject worked prompts with localized aliases and regional review.
4. Build a smart interpretation layer to match free-form text/handwriting to
   the supported example/model registry with confidence and explicit review.
   It must not invent a match or claim to understand all textbook questions.

No new API, online lookup at runtime, textbook download, OCR training, APK,
deployment or main merge is required for the example bank.
