# Choropleth map of appointment acceptance rates by US state

Draws a choropleth map of appointment acceptance rates using base-R map
data (no external spatial packages required for state-level maps).

## Usage

``` r
mysterymaps_map_acceptance_rate(
  data,
  region_col,
  rate_col,
  n_col,
  min_n = 20,
  suppressed_color = "#9e9e9e",
  region_type = c("state", "hrr"),
  palette = "viridis",
  title = "Appointment Acceptance Rate (%)",
  legend_title = "Acceptance\nRate (%)",
  limits = NULL,
  na_color = "grey80",
  save_path = NULL,
  width = 10,
  height = 7,
  dpi = 300L,
  zero_aware = FALSE,
  k = 6L,
  digits = 0L,
  zero_color = "#e0e0e0"
)
```

## Arguments

- data:

  A data frame with at least three columns: `region_col`, `rate_col`,
  and `n_col`.

- region_col:

  Character scalar. Name of the column that identifies regions. For
  `region_type = "state"` this can be full state names (e.g.
  `"Colorado"`) or standard two-letter abbreviations (e.g. `"CO"`),
  normalised with
  [`mufflyaccess::standardize_state_name()`](https://mufflyt.github.io/mufflyaccess/reference/standardize_state_name.html).
  DC is mapped; Puerto Rico, other territories, Alaska and Hawaii are
  not on the state basemap and are dropped with a warning; non-state
  values are an error. Each state may appear in only one row (`"CO"` and
  `"Colorado"` count as the same state); duplicates are an error. Rows
  with a missing region are ignored.

- rate_col:

  Character scalar. Name of a numeric column with acceptance rates
  between 0 and 1 (a character or factor column is an error). Values are
  multiplied by 100 for display.

- n_col:

  Character scalar, required. Name of a numeric column giving the
  denominator behind each rate (e.g. the number of calls placed in that
  state). A rate without its n cannot be judged for reliability, so a
  missing `n_col` is an error. A state with `n` of 0 or `NA` has an
  undefined rate and is drawn as no data.

- min_n:

  Numeric scalar. States with `0 < n < min_n` are suppressed: their rate
  is excluded from the colour scale (so it cannot stretch the gradient
  or the Jenks breaks) and they are drawn in `suppressed_color` under a
  "Suppressed (n \< min_n)" legend entry. Default `20`: at n = 20 the
  95% confidence interval of a proportion near 50% is about +/- 22
  percentage points, already wider than most between-state differences.
  `0` disables suppression. If every mapped state is suppressed or
  undefined, the function errors rather than drawing an empty map.

- suppressed_color:

  Character scalar. Fill colour for suppressed states. Default
  `"#9e9e9e"`.

- region_type:

  Character scalar. Either `"state"` (default) or `"hrr"`. `"hrr"`
  immediately raises an error with instructions to use the sf-based
  workflow.

- palette:

  Character scalar. Viridis color-scale option passed to
  [`ggplot2::scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html).
  Default `"viridis"`.

- title:

  Character scalar. Plot title. Default
  `"Appointment Acceptance Rate (%)"`.

- legend_title:

  Character scalar. Legend title. Default `"Acceptance\\nRate (%)"`.

- limits:

  Numeric vector of length 2 or `NULL`. Explicit limits for the fill
  scale. `NULL` (default) lets ggplot2 choose.

- na_color:

  Character scalar. Fill color for states with no data. Default
  `"grey80"`.

- save_path:

  Character scalar or `NULL`. When not `NULL`, the plot is written to
  this path via
  [`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html).

- width:

  Numeric. Width in inches passed to
  [`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html).
  Default `10`.

- height:

  Numeric. Height in inches passed to
  [`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html).
  Default `7`.

- dpi:

  Integer. Resolution passed to
  [`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html).
  Default `300L`.

- zero_aware:

  Logical scalar. Default `FALSE`, which keeps this function's existing
  continuous
  [`scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html)
  behaviour unchanged. Pass `TRUE` to classify the percentage with
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
  instead, so a state with a measured 0% acceptance rate gets
  `zero_color` rather than the same dark end of the gradient as a merely
  low rate – the same fix already applied to
  [`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md).
  `limits` is ignored in this mode.

- k:

  Integer scalar. Target number of Jenks classes for the positive rates
  when `zero_aware = TRUE`. Default `6`.

- digits:

  Integer scalar or `NULL`. Decimal places in the legend's percentage
  labels when `zero_aware = TRUE`. Default `0` (whole percentage
  points).

- zero_color:

  Character scalar. Fill color for a measured-0% rate when
  `zero_aware = TRUE`. Default matches
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)'s
  own.

## Value

A `ggplot` object of class `c("gg", "ggplot")`, returned invisibly. When
`save_path` is not `NULL`, also writes the plot to disk via
[`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html).

## See also

[`mysterycall_save_plot()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_save_plot.html)
to write the result to disk;
[`mysterymaps_hrr_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr_maps.md)
for HRR-level choropleth maps.

Other mapping:
[`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md),
[`mysterymaps_access_choropleth_map_multi()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map_multi.md),
[`mysterymaps_accessibility_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_accessibility_map.md),
[`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md),
[`mysterymaps_bivariate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_bivariate_choropleth_map.md),
[`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md),
[`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md),
[`mysterymaps_choropleth_point_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_choropleth_point_map.md),
[`mysterymaps_clear_isochrone_cache()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_clear_isochrone_cache.md),
[`mysterymaps_count_points_in_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_count_points_in_polygons.md),
[`mysterymaps_create_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_create_isochrones.md),
[`mysterymaps_distance_label()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_distance_label.md),
[`mysterymaps_flow_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_flow_map.md),
[`mysterymaps_hrr_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr_maps.md),
[`mysterymaps_isochrones_for_df()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_isochrones_for_df.md),
[`mysterymaps_jitter_points()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jitter_points.md),
[`mysterymaps_map_acog_districts()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acog_districts.md),
[`mysterymaps_map_base()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_base.md),
[`mysterymaps_map_block_group()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_block_group.md),
[`mysterymaps_map_leaflet()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_leaflet.md),
[`mysterymaps_map_physicians()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_physicians.md),
[`mysterymaps_pathway_small_multiples_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_pathway_small_multiples_map.md),
[`mysterymaps_plot_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_plot_isochrones.md),
[`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md),
[`mysterymaps_scale_bar()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_scale_bar.md)

## Examples

``` r
set.seed(7)
df <- data.frame(
  state = c("Colorado", "California", "Texas", "New York", "Florida"),
  rate  = c(0.55, 0.72, 0.48, 0.63, 0.81),
  n     = c(40, 60, 12, 50, 45)
)
# Texas (n = 12) is drawn as suppressed rather than shaded.
mysterymaps_map_acceptance_rate(df, region_col = "state", rate_col = "rate",
                                n_col = "n")

# zero_aware = TRUE: a measured-0% state gets its own colour, not the dark
# end of the same gradient as a merely low rate.
zero_df <- data.frame(state = c("Colorado", "California", "Texas"),
                      rate = c(0, 0.72, 0.48), n = c(30, 30, 30))
mysterymaps_map_acceptance_rate(zero_df, region_col = "state", rate_col = "rate",
                                n_col = "n", zero_aware = TRUE)
#> Warning: n same as number of different finite values\neach different finite value is a separate class
```
