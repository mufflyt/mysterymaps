# Create population-weighted hexagonal accessibility maps

Creates three publication-oriented maps from precomputed origin-level
travel times. Does not request routes or infer physician locations.

## Usage

``` r
mysterymaps_hex_access_maps(
  origins,
  boundary,
  year_col = "year",
  origin_col = "origin_id",
  pop_col = "population",
  time_col = "travel_minutes",
  years = c(2013L, 2023L),
  hex_km = 10,
  crs = 5070,
  min_coverage = 1
)
```

## Arguments

- origins:

  An sf POINT object with one row per origin and year.

- boundary:

  An sf polygon defining the mapped region.

- year_col, origin_col, pop_col, time_col:

  Column names.

- years:

  Two comparison years, strictly ascending (`years[1]` earlier,
  `years[2]` later – `change_minutes` is `years[2]` minus `years[1]`).
  Default 2013 and 2023.

- hex_km:

  Hexagon grid spacing in kilometers.

- crs:

  Equal-area projected CRS in meters.

- min_coverage:

  Minimum fraction of expected population with valid travel times for
  each hexagon-year.

## Value

A list containing hexagons, summaries, and three ggplot objects.
