# State-Level Choropleth Map of Acceptance Rates

Draws a CONUS (or full US) choropleth of per-state appointment
acceptance rates using ggplot2, maps, and viridis. Binary 0/1 outcome
columns are aggregated to per-state means automatically; columns already
containing rates (0-1) are used directly.

## Usage

``` r
mysterymaps_geographic_map(
  data,
  state_col = "state",
  outcome_col = "offered",
  fill_label = "Acceptance rate",
  title = NULL,
  subtitle = NULL,
  palette = c("viridis", "magma", "plasma", "inferno", "cividis"),
  direction = 1L,
  low_states_warn = 5L,
  na_color = "grey80",
  include_alaska_hawaii = FALSE,
  labels = scales::percent_format(accuracy = 1),
  zero_aware = FALSE,
  k = 6L,
  digits = NULL,
  zero_color = "#e0e0e0"
)
```

## Arguments

- data:

  data.frame. Must contain at least `state_col` and `outcome_col`.

- state_col:

  Character. Column containing state abbreviations (e.g. `"CO"`, `"CA"`)
  or full state names (e.g. `"Colorado"`). Default `"state"`.

- outcome_col:

  Character. Column containing either binary 0/1 outcomes or
  per-observation acceptance rates (0-1 numeric). Default `"offered"`.

- fill_label:

  Character. Legend title shown on the fill scale. Default
  `"Acceptance rate"`.

- title:

  Character or `NULL`. Plot title. Default `NULL`.

- subtitle:

  Character or `NULL`. Plot subtitle. Default `NULL`.

- palette:

  Character. Viridis color palette. One of `"viridis"`, `"magma"`,
  `"plasma"`, `"inferno"`, or `"cividis"`. Default `"viridis"`.

- direction:

  Integer. Viridis scale direction: `1` (low color = low value; default)
  or `-1` (reversed).

- low_states_warn:

  Integer. Issue a
  [`base::warning()`](https://rdrr.io/r/base/warning.html) for any state
  with fewer than this many non-missing observations. Default `5L`.

- na_color:

  Character. Fill color for states not present in `data`. Default
  `"grey80"`.

- include_alaska_hawaii:

  Logical. When `FALSE` (default), Alaska (`AK`) and Hawaii (`HI`) are
  dropped before aggregation and mapping, producing a standard CONUS
  choropleth.

- labels:

  `function(1)`. Formatter applied to the fill legend's break labels,
  passed straight through to
  [`ggplot2::scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html)`(labels = )`.
  Default
  [`scales::percent_format()`](https://scales.r-lib.org/reference/percent_format.html)`(accuracy = 1)`,
  correct only when `outcome_col` is a proportion on `[0, 1]` – an
  acceptance *rate*, which is what this function was built for. A column
  that is already a rate *per* something (midwives per 1,000 births,
  cases per 100,000) is not a proportion, and the percent formatter
  renders it as nonsense: 10.79 becomes "1 000%". Pass a formatter that
  matches the column instead, e.g. `function(x) sprintf("%.0f", x)`.
  Ignored when `zero_aware = TRUE`.

- zero_aware:

  `logical(1)`. Default `FALSE`, which keeps this function's
  long-standing continuous
  [`scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html)
  behaviour byte-for-byte – `mysterymaps_geographic_map()` has a
  confirmed real downstream caller (`mufflyt/midwifery`'s
  `manuscript/midwife_persistence.qmd`, replayed by this package's
  downstream-consumer nightly CI), so the default cannot change out from
  under it. Pass `TRUE` to classify `rate` with
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
  instead: a state whose aggregated rate is a measured `0` gets
  `zero_color` rather than the same dark end of the gradient as a merely
  low rate – the same fix already applied to
  [`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md)
  and
  [`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md).
  `labels` is ignored in this mode; use `digits` instead.

- k:

  `integer(1)`: target number of Jenks classes for the positive rates
  when `zero_aware = TRUE`. Default `6`.

- digits:

  `integer(1)` or `NULL`: decimal places in the legend's rate labels
  when `zero_aware = TRUE`. Default `NULL` (whole-number labels when the
  values are whole numbers, else significant-digit formatting – see
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)).

- zero_color:

  Fill colour for a measured-zero rate when `zero_aware = TRUE`. Default
  matches
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)'s
  own.

## Value

A `ggplot` object of class `c("gg", "ggplot")`, returned invisibly.
Print or assign the return value to display the map.

## State identifier format

Each row is normalised independently through
[`mufflyaccess::standardize_state_name()`](https://mufflyt.github.io/mufflyaccess/reference/standardize_state_name.html),
so abbreviations (any case), full names and mixed columns all work. The
District of Columbia (`"DC"` or `"District of Columbia"`) is a mapped
region. Puerto Rico and other territories are recognised but the `maps`
state basemap cannot draw them, so they are dropped with a warning
naming them; Alaska and Hawaii are handled by `include_alaska_hawaii`.
Values that are not a US state at all are an error.

## Outcome aggregation

When every non-missing value in `outcome_col` is exactly 0 or 1, the
column is treated as binary and aggregated to a per-state acceptance
rate via [`base::tapply()`](https://rdrr.io/r/base/tapply.html)
(`mean(x, na.rm = TRUE)`). Any other numeric column is also averaged per
state, so passing a pre-computed rate works as expected.

## See also

[`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
for a simpler one-call choropleth;
[`mysterycall_forest_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_forest_plot.html)
for model-level visualization.

## Examples

``` r
if (FALSE) { # \dontrun{
# --- Binary outcome example (0/1 call outcomes per row) --------------------
set.seed(42)
n <- 300
df <- data.frame(
  state   = sample(c("CO", "CA", "TX", "NY", "FL", "WA", "OR"), n,
                   replace = TRUE),
  offered = rbinom(n, 1, 0.60),
  stringsAsFactors = FALSE
)
p <- mysterymaps_geographic_map(
  df,
  title    = "Appointment Acceptance Rate by State",
  subtitle = "Mystery-caller study, n = 300 calls"
)
print(p)

# --- Pre-aggregated rates (one row per state) ------------------------------
rate_df <- data.frame(
  state = c("CO", "CA", "TX", "NY", "FL"),
  rate  = c(0.55, 0.72, 0.48, 0.63, 0.81),
  stringsAsFactors = FALSE
)
mysterymaps_geographic_map(
  rate_df,
  outcome_col = "rate",
  palette     = "plasma",
  direction   = -1L,
  fill_label  = "Acceptance\nrate"
)

# --- zero_aware = TRUE: a measured-zero state gets its own colour ----------
zero_df <- data.frame(
  state = c("CO", "CA", "TX", "NY"),
  rate  = c(0, 0.72, 0.48, 0.63)
)
mysterymaps_geographic_map(
  zero_df,
  outcome_col = "rate",
  zero_aware  = TRUE,
  digits      = 2,
  fill_label  = "Acceptance\nrate"
)
} # }
```
