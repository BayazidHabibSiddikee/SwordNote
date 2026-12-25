# Category counts (Stage 73)

School chart exercises should open their actual data, not a partial arithmetic
calculation or an artificial x/y scatter plot.

- `Counts: Apples=3, Bananas=5` gives 8 recorded responses, Bananas largest
  (5), and a difference of 2.
- `Counts: Swimmers=12, Runners=8, Cyclists=5` displays all three categories,
  gives 25 responses, and a largest–smallest difference of 7.
- The same input format accepts 1–12 labeled nonnegative integer counts up to
  1,000,000. Use comma separators between rows, no thousands separators inside
  counts. Labels may use supported Unicode text, but must be short, unique
  (case and whitespace insensitive), and free of separator/control characters.

The editor shows a shared zero-baseline bar chart and complete counts table.
Small datasets (at most 50 total and 20 per category) also show a picture chart
with one dot per response. Ties and all-zero data are explicit; a zero-total
chart doesn't invent a winner or divide by zero. Values are exact integers,
while bar widths are proportional visual representations.

Save/reopen preserves the original source and the edited label/count pairs.
Comparison aligns the same explicit labels independently of row order and
rejects mismatched label sets. Reports identify counts as recorded responses,
not necessarily distinct people or a statistically representative sample.
There is no regression, hidden inference or remote service.

Written chart requests with identical labels and counts can retrieve the same
curriculum example even if the order differs. Related-example search is not
semantic question solving.

Two existing curriculum cards now open a real categorical visual study
instead of partial arithmetic. This improves the bank's actual lesson coverage
without inflating the count of model-linked cards. No new OCR training or
arbitrary free-text question understanding is implied.
