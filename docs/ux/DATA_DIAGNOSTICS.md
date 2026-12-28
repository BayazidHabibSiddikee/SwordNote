# Descriptive statistics and residual analysis

Open an existing or new paired-observation analysis, edit data if needed,
then select **Explore statistics and residuals**. It opens a read-only snapshot
of the current analysis draft. It calculates counts, mean, median, min/max,
range, sample variance (sum of squared centered deviations divided by n−1),
and sample standard deviation independently for each axis. Duplicates count
as observations and original input order is retained in the data table.

The existing linear least-squares fit uses centered coordinates and compensated
sums. Pearson r is signed; R² is r². If all X values are identical there is no
fit, fitted values or residuals. If all Y values are identical but X varies,
the horizontal line has zero residuals while r and R² are undefined. The
residual is observed Y minus fitted Y at its observed X, calculated in centered
coordinates before rounding the absolute fitted value. RMSE is sqrt(SSE/n),
MAE is mean absolute residual, and the largest absolute residual is shown.
They describe in-sample agreement, not future accuracy, an uncertainty interval,
a significance test, or a causal conclusion. A residual plot uses a symmetric
vertical scale and explicit zero line. No extrapolation is performed.

Preview analysis CSV shows fixed neutral column headings and the original
observed pairs in row order, plus separately identified calculated fitted Y and
residual. Calculated fields are blank when the fit is undefined. User-supplied
axis labels are shown in the preview rather than executable spreadsheet
headers. The copy action requires an explicit additional button; nothing is
sent off-device. The copied residual may differ slightly from subtraction of
the rounded absolute Y values, especially at large offsets.

The underlying data stays unchanged. Saved notebook studies, backup recovery,
comparison and study report recompute statistics from the validated saved
pairs; no calculated outputs are persisted or trusted. No paid API, APK or
network service.
