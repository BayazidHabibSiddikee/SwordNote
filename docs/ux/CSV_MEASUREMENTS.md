# Reviewed CSV measurement input

In the visualization composer, select **Paste CSV measurements**. In a data
analysis, **Paste CSV as a new study** lets students load a separate dataset
without changing their existing draft. Paste two comma-separated columns
(for example `Time (s),Distance (m)` followed by numeric rows). Explicitly
select whether row 1 contains labels, then review the parsed rows and choose
Analyze. No header, units, measurements or missing values are inferred.

The parser supports LF/CRLF, an initial UTF-8 BOM, one-line quoted cells,
quoted commas and doubled quotes, decimal/scientific numeric notation, and
one final record terminator. It rejects missing/extra columns, invalid quotes,
embedded newlines, blank rows, unsupported units/non-numeric data, spreadsheet
formulas, underflow, out-of-range values, and any input over 4096 characters
or 80 data rows (minimum 2). Invalid rows block the entire import, with the
row number where relevant. Editing raw input or toggling the header invalidates
the review. Pasting over the limit does not silently truncate the input.

The reviewed raw CSV and explicit header flag are stored separately from the
editable normalized pairs. Numeric tokens convert to a shortest round-trip
representation without changing their represented numeric value; rows remain
in input order, including duplicates. Header labels become editable axis labels;
unlabelled imports leave them blank (the plot displays generic x/y). The existing
scatter plot and centered linear fit use the entered observations; no prediction,
causality or measured accuracy is inferred. Reset returns to the original data
and labels. Saving is explicit and creates a new pin with exact source and
edited pairs; your source note and prior saved studies remain unchanged.

Legacy `Data: (x,y), ...` snapshots remain readable with their original strict
source shape. CSV snapshots validate the raw input/header separately, allow the
larger bounded source, and reject invalid archive payloads. Owner-scoped local
storage, search, comparison, reports and backup/reopen are supported. Native
file picking, arbitrary spreadsheets, semicolon/locale-specific delimiters and
multi-column selection are not part of this paste-only workflow. No network,
paid API, APK or release.
