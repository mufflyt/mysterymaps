# Geocoding quality report

Checks a geocoded table for the failures that otherwise vanish quietly
downstream: unmatched rows, coordinates outside the study bounding box,
swapped or sign-dropped latitude/longitude, many distinct addresses
sharing one coordinate (a ZIP or city centroid fallback), and low match
scores. Nothing is dropped; every failing row is listed in the ledger.

## Usage

``` r
mysterymaps_geocode_qc(
  geocoded,
  id_col,
  lat_col = "lat",
  lon_col = "long",
  score_col = NULL,
  state_col = NULL,
  min_score = NULL,
  bbox = "us",
  max_shared = 5L
)
```

## Arguments

- geocoded:

  `data.frame` of geocoded rows.

- id_col:

  `character(1)`: column identifying each address (e.g. the address
  string or a record id).

- lat_col, lon_col:

  `character(1)`: numeric latitude / longitude columns.

- score_col:

  `character(1)` or `NULL`: numeric match-score column.

- state_col:

  `character(1)` or `NULL`: column to break the match rate down by.

- min_score:

  `numeric(1)` or `NULL`: scores below this are flagged. Required when
  `score_col` is given.

- bbox:

  `"us"` (default: the 50 states, DC, Puerto Rico, the US Virgin
  Islands, Guam, the Northern Marianas and American Samoa) or a numeric
  `c(xmin, ymin, xmax, ymax)`.

- max_shared:

  `integer(1)`: a coordinate shared by more than this many distinct
  `id_col` values is flagged as a probable centroid fallback. Default
  `5`.

## Value

A list with

- `summary`:

  `data.frame`, one row for `"ALL"` then one per state (when `state_col`
  is given): `n`, `n_matched`, `match_rate`, `n_missing`, `n_swapped`,
  `n_outside_bbox`, `n_shared`, `n_low_score`.

- `ledger`:

  `data.frame`, one row per failing row and reason: `row`, `id`,
  `reason`, `lat`, `lon`. Reasons are `"missing_coordinates"`,
  `"swapped_lat_long"`, `"outside_bbox"`, `"shared_coordinates"` and
  `"low_score"`.

## See also

Other geospatial helpers:
[`mysterymaps_calculate_overlap()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_calculate_overlap.md),
[`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md),
[`mysterymaps_hrr()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr.md)

## Examples

``` r
g <- data.frame(id = c("a", "b", "c"), lat = c(39.7, NA, -104.9),
                long = c(-104.9, NA, 39.7))
mysterymaps_geocode_qc(g, "id")$ledger
#>   row id              reason    lat  lon
#> 1   2  b missing_coordinates     NA   NA
#> 2   3  c    swapped_lat_long -104.9 39.7
```
