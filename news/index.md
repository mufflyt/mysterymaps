# Changelog

## mysterymaps (development version)

### Breaking: small-denominator suppression in rate maps

- [`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
  now **requires** `n_col`, the denominator behind each rate (e.g. calls
  placed). Calls without it error. States with `0 < n < min_n` (new
  argument, default `20`) are left off the colour scale and drawn in
  `suppressed_color` under a “Suppressed (n \< 20)” legend key, in both
  the continuous and `zero_aware = TRUE` modes. `n` of 0 or `NA` is
  drawn as no data.
- [`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md)
  gains `min_denominator` (default `1000`, for population denominators)
  and `suppressed_color`. Polygons with a positive denominator below the
  floor are excluded before the Jenks breaks are computed, so a few
  tiny-population polygons with extreme rates no longer set the top
  classes, and get their own legend entry.
- [`mysterymaps_hex_bin_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_rate.md)’s
  `min_denominator` default changes from `0` to `1000`, and the output
  gains a logical `suppressed` column so a suppressed `NA` rate can be
  told apart from a zero-denominator one. Pass `min_denominator = 0` for
  the old behaviour.
- If every polygon or state is suppressed or undefined, the map
  functions error with a message naming the floor rather than drawing an
  empty map.

### New: geocoding quality report

- [`mysterymaps_geocode_qc()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode_qc.md)
  reports the match rate (overall and by state) and returns a ledger of
  every failing row: missing coordinates, swapped or sign-dropped
  latitude/longitude, points outside the US bounding box (the 50 states,
  DC, Puerto Rico, the US Virgin Islands, Guam, the Northern Marianas
  and American Samoa, not just the contiguous states), one coordinate
  shared by many distinct addresses (a centroid fallback), and scores
  below `min_score`.
- [`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md)
  attaches that report as `attr(x, "geocode_qc")` and now **warns** when
  fewer than `min_match_rate` (new argument, default `0.9`) of unique
  addresses geocode. Previously a low rate was only a message, silenced
  by `quiet = TRUE`. Unmatched rows are still kept with `NA`
  coordinates.

### New: distance-method labelling

- [`mysterymaps_distance_label()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_distance_label.md)
  turns `attr(x, "distance_method")` (`"straight_line"`, `"drive_time"`
  or `"drive_distance"`) into a legend title such as
  `"Straight-line distance (miles)"`.
- [`mysterymaps_flow_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_flow_map.md)
  and
  [`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md)
  read that attribute from their time column: when present the legend
  title comes from
  [`mysterymaps_distance_label()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_distance_label.md),
  and a column tagged `"straight_line"` (or `"drive_distance"`) where
  the map labels drive time is an error. The straight-distance column of
  the cartogram must likewise not be tagged as drive time. Columns
  without the attribute behave as before.

### Changed: Census geocoding now delegates to `mysterycall`

- `mysterymaps_geocode(provider = "census")` (the default) now calls
  [`mysterycall::mysterycall_geocode_address()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_geocode_address.html)
  instead of its own copy of the Census batch client. The signature and
  the returned `latitude` / `longitude` columns are unchanged.
  Differences you may see:
  - Addresses the Census batch cannot match are retried one at a time
    against OpenStreetMap Nominatim and then ArcGIS, so fewer rows come
    back `NA`, and a large unmatched set is slow (about one request per
    second).
  - A Census HTTP failure (for example a 500) is no longer retried three
    times and then raised as an error. mysterycall treats it as “no
    match”, so the batch falls through to the per-address fallback and
    anything still unmatched is `NA`.
  - A dropped row in the Census response no longer errors (“missing
    id”); mysterycall matches results back by id, so only the dropped
    address is `NA` and no coordinate is misassigned.
  - The request uses the `geographies` endpoint with vintage
    `Census2020_<suffix>` derived from `census_benchmark`.
  - `httr2` and `curl` are no longer needed for Census geocoding
    (mysterycall uses `httr`).
- If mysterycall ever returns no `geo_lat` / `geo_long` columns,
  [`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md)
  now errors naming the columns it got.

### Bug fixes: state choropleths

- [`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
  now refuses two rows for the same state (including `"CO"` plus
  `"Colorado"`). Both rows used to be merged onto the polygon, doubling
  its vertices with conflicting fills.
- [`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
  now errors on zero-row input (it drew an empty map), on a character /
  factor / logical `rate_col` (a cryptic “non-numeric argument” error,
  or a silent all-`NA` map for factors), and on a non-string
  `region_col` / `rate_col`.
- `mysterymaps_geographic_map(include_alaska_hawaii = FALSE)` now
  filters Alaska and Hawaii by their standardised abbreviation, so
  `" AK "` is dropped like `"AK"` instead of reaching the basemap
  warning.
- Documentation for both functions now describes the mufflyaccess-based
  state handling: DC is mapped; Puerto Rico and other territories are
  recognised but dropped with a warning because the `maps` basemap
  cannot draw them.

### Tests and documentation

- New adversarial suites for
  [`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md),
  [`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
  and the Census path of
  [`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md),
  including a DC regression test.
- New vignettes, one per function: “State acceptance-rate maps”,
  “Pre-computed state rates” and “Geocoding clinic addresses”. All build
  offline.

### Bug fixes: 4 more silent-corruption and cryptic-error bugs found by adversarial testing

A further round of at least 10 deliberately malformed and boundary-case
inputs, this time against
[`mysterymaps_format_credentials()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_format_credentials.md),
[`mysterymaps_place_title_case()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_place_title_case.md),
[`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md)
and
[`mysterymaps_add_coverage_surfaces()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_add_coverage_surfaces.md):

- **[`mysterymaps_format_credentials()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_format_credentials.md):
  `max_n` had no bounds check.** `utils::head(x, n)` with a *negative*
  `n` means “all but the last `|n|` elements,” not “none” – `max_n = -1`
  silently dropped a provider’s one real credential entirely (returning
  `""` rather than keeping it or erroring), and `max_n = 0` or `NA` did
  the same. Now validated with
  `checkmate::assert_int(max_n, lower = 1L)`.
- **[`mysterymaps_place_title_case()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_place_title_case.md)
  mangled a dotted initialism.** `"D.C."` became `"D.c."` and `"U.S."`
  became `"U.s."` – the blanket “lowercase everything after the first
  character” rule, applied to a run of single letters each followed by a
  period, is exactly the mangling this function’s own docs say it exists
  to avoid.
- **[`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md)
  had no `geo$mm_id` uniqueness guard.** `mm_id` is used verbatim as the
  time layer’s layerId and as the suffix of the supply layer’s
  (`"S_<mm_id>"`), both sharing leaflet’s one layer registry for the map
  – a duplicate can silently cross-wire which geography’s providers
  light up on click. The multi-geography sibling,
  [`mysterymaps_access_choropleth_map_multi()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map_multi.md),
  already guards this; the single-geography function now does too.
- **[`mysterymaps_add_coverage_surfaces()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_add_coverage_surfaces.md):
  a duplicate surface name.** Both polygons draw fine, but
  [`jsonlite::toJSON()`](https://rdrr.io/pkg/jsonlite/man/fromJSON.html)
  silently collapses a duplicate name to its last value when serialising
  the legend registry for
  [`mysterymaps_base_legend_switcher()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_base_legend_switcher.md)’s
  JS – one surface’s legend mapping vanished rather than erroring. Now
  rejected upfront.

Also probed and confirmed already-safe:
`mysterymaps_pluralize(Inf, ...)`,
[`mysterymaps_place_title_case()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_place_title_case.md)
applied twice (idempotent), and
[`validate_sf_inputs()`](https://mufflyt.github.io/mysterymaps/reference/validate_sf_inputs.md)
on non-overlapping bounding boxes (already errors clearly).

### Bug fixes: 6 more silent-corruption and cryptic-error bugs found by adversarial testing

A further round of at least 10 deliberately malformed and boundary-case
inputs, this time against
[`mysterymaps_map_physicians()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_physicians.md),
[`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md),
[`mysterymaps_create_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_create_isochrones.md),
[`mysterymaps_isochrones_for_df()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_isochrones_for_df.md),
[`mysterymaps_plot_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_plot_isochrones.md),
[`mysterymaps_guard_water_masks()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_guard_water_masks.md)
and
[`mysterymaps_name_search()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_name_search.md):

- **[`mysterymaps_map_physicians()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_physicians.md)’s
  coordinate jitter only ever added a positive offset**, so every
  physician’s dot was silently shifted northeast by up to `jitter_range`
  instead of scattering around its true location. `runif(n(), -1, 1)`
  now centres the offset on zero.
- **The row count returned by the Census Bureau batch geocoder was not
  checked against the submitted addresses.** If the API ever dropped a
  row (e.g. a malformed address breaking its CSV parsing),
  `lat[idx] <- chunk$lat` recycled the short result vector – silently
  giving every LATER address in that batch the coordinates of an EARLIER
  one, rather than leaving the dropped address’s own coordinates `NA`.
  Now the row count is checked before assignment and the mismatch errors
  by id.
- **[`mysterymaps_create_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_create_isochrones.md)
  and
  [`mysterymaps_isochrones_for_df()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_isochrones_for_df.md):
  `api_key = NULL`** crashed with the unrelated “missing value where
  TRUE/FALSE needed” (`is.na(NULL)` is `logical(0)`), naming neither the
  argument nor `NULL` as the cause. Both now share one
  `mm_require_api_key()` check with the existing actionable message.
- **[`mysterymaps_plot_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_plot_isochrones.md):
  a `drive_times` value with no matching `isochrones$drive_time` rows**
  produced a 0-row filter, whose
  [`sf::st_union()`](https://r-spatial.github.io/sf/reference/geos_combine.html)
  is an empty `GEOMETRYCOLLECTION` rather than an empty polygon –
  [`leaflet::addPolygons()`](https://rstudio.github.io/leaflet/reference/map-layers.html)
  then failed several steps later with “Don’t know how to get polygon
  data from object of class … sfg”. Now validated upfront, naming the
  unmatched value(s).
- **[`mysterymaps_guard_water_masks()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_guard_water_masks.md):
  a duplicate state name in `masks`** silently dropped one of the two
  same-named masks from the result entirely – `masks[[st]]` and
  `masks[setdiff(names(masks), bad)]` both resolve a duplicate name to
  its first match. Now rejected upfront.
- **[`mysterymaps_name_search()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_name_search.md):
  an explicit `group = character(0)`** bypassed the existing “no marker
  groups found” auto-detect guard (it is not `NULL`) and silently
  attached a search control with nothing to search. Now warns and
  returns the map unchanged, matching the auto-detect path’s existing
  behaviour.

Also probed and confirmed already-safe: a zero-address input file to
[`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md)
(returns a clean 0-row result, no error).

### Bug fixes: 7 further silent-corruption and cryptic-error bugs found by adversarial testing

A further round of at least 10 deliberately malformed and boundary-case
inputs, this time against
[`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md),
[`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md),
[`mysterymaps_map_block_group()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_block_group.md),
[`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md),
[`mysterymaps_add_coverage_surfaces()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_add_coverage_surfaces.md)
and
[`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md):

- **[`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md):
  a negative `time_var` or `straight_distance_var`** was silently
  clipped to `scale_clip[1]` – the identical warp given to the single
  fastest/closest *legitimate* row on the map, with nothing
  distinguishing a data error from a genuinely fast or close row. Now
  rejected with a clear error.
- **[`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md):
  `hub_lon_var`/`hub_lat_var` outside valid WGS84 range** (e.g. the two
  columns swapped) used to fail deep inside the geometry engine with an
  error naming neither this function nor a likely swap. Now validated
  upfront with a message that names the likely cause.
- **[`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md):
  `grid_spacing_miles = Inf`** silently produced a grid with no sample
  points, surfacing several steps later as
  [`stats::aggregate()`](https://rdrr.io/r/stats/aggregate.html)’s
  unrelated “no rows to aggregate.” Now rejected with `finite = TRUE`,
  the same idiom already used for
  [`mysterymaps_jitter_points()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jitter_points.md)’s
  `miles`/`seed`.
- **[`mysterymaps_map_block_group()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_block_group.md):
  an `isochrones_data$drive_time` value outside the hardcoded
  `{30, 60, 120, 180}` set** matched no entry in the palette/draw-order
  loop and was silently never added to the map as an overlay layer – the
  function still returned and saved normally, with no error or warning
  that a whole band of isochrones was dropped. Now rejected upfront.
- **[`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md):
  a duplicate `target_poly$id`** made two physically distinct target
  regions indistinguishable once the result is joined back onto
  `target_poly` – both would receive the identical summed value. Mirrors
  the duplicate-`id` guard this function already had for
  `source_poly$id`.
- **[`mysterymaps_add_coverage_surfaces()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_add_coverage_surfaces.md):
  an empty `colors` (or `legend_labels`/`legend_titles`) vector**
  silently survived [`rep_len()`](https://rdrr.io/r/base/rep.html)
  recycling as another empty vector, then failed several lines later
  with an unrelated “subscript out of bounds.” Now rejected with a clear
  error.
- **[`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md):
  `per = 0`** silently scaled every polygon’s rate to `0`, flattening
  every real distinction on the map with no error or warning that `per`
  was almost certainly meant to be nonzero (e.g. `100000` for “per
  100,000”). Now rejected.

Also probed and confirmed already-safe: `grid_spacing_miles = 0`
(already clearly rejected by the existing `lower = 0.01` bound) and
`mysterymaps_jenks_zero_scale(digits = Inf)` (clamped to a
large-but-finite value with a warning, not silently wrong).

### Bug fixes: 7 more silent-corruption and cryptic-error bugs found by adversarial testing

A further three rounds of deliberately malformed and boundary-case
inputs, this time against
[`mysterymaps_hex_access_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_access_maps.md),
the shared
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
colour scale nearly every choropleth function in this package depends
on, and several other previously-untested functions:

- **`origins` already carrying a column named `hex_id`** silently
  collided with
  [`mysterymaps_hex_access_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_access_maps.md)’s
  own internal grid-id column –
  [`sf::st_join()`](https://r-spatial.github.io/sf/reference/st_join.html)
  renamed both copies (`hex_id.x`/`hex_id.y`) rather than erroring, and
  the failure only surfaced several steps later as a confusing,
  unrelated `dplyr` error. Now named and rejected immediately.
- **A zero-row (or all-empty-geometry) `boundary`** had no bounding box
  and
  [`sf::st_make_grid()`](https://r-spatial.github.io/sf/reference/st_make_grid.html)
  failed inside [`base::seq()`](https://rdrr.io/r/base/seq.html) with
  `"'from' must be a finite number"`, naming neither the boundary nor
  the real cause.
- **The biggest one:
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md),
  trained on all-zero or empty data, silently coloured any later
  positive value identically to zero.** The function’s own docs
  explicitly support building a scale from one vector and colouring a
  different one (e.g. a state’s own subset, then the full national
  vector); a state with zero providers everywhere would render a county
  with 9,999 providers in the exact same grey as a county with 0 –
  precisely the conflation this scale’s extensive docstring says it
  exists to prevent. This reverses a pre-existing, deliberately-tested
  expectation (`color(c(0,1))` used to return two identical
  zero-colours); `color()` now errors instead.
- **[`mysterymaps_jitter_points()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jitter_points.md):
  `miles = Inf` (or `seed = Inf`) silently replaced every point’s
  geometry with `NaN`** coordinates, with only a non-fatal
  [`stats::runif()`](https://rdrr.io/r/stats/Uniform.html) warning –
  easy to miss in a batch script. Both arguments now require
  `finite = TRUE`.
- **`mysterymaps_bivariate_choropleth_map(zero_aware = TRUE)`: a
  negative value bypassed the zero/positive split entirely**, classed
  into the same tercile as the lowest real positive value. Fixed by
  reusing
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)’s
  own `mm_reject_negative()` guard.
- **[`mysterymaps_hex_bin_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_rate.md)
  and
  [`mysterymaps_hex_bin_counts()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_counts.md):
  `cellsize = 0`** crashed both with the identical cryptic
  `"invalid '(to - from)/by'"` from deep inside
  [`sf::st_make_grid()`](https://r-spatial.github.io/sf/reference/st_make_grid.html).

Several other adversarial probes against `mm_coverage_outside()`,
[`mm_area_in()`](https://mufflyt.github.io/mysterymaps/reference/mm_area_in.md),
[`mysterymaps_zoom_gated_labels()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_zoom_gated_labels.md),
and
[`mysterymaps_base_legend_switcher()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_base_legend_switcher.md)
found correct, already-safe behaviour and are recorded as such rather
than silently assumed.

### Bug fix: `mysterymaps_access_choropleth_map()`/`..._multi()` now reproject to WGS84

Neither function reprojected `geo`/`geos`/`providers` to WGS84 before
handing coordinates to leaflet, which always expects lon/lat degrees. A
provider in a projected CRS (e.g. Web Mercator metres – a common
real-world case, not an exotic one) rendered at raw, nonsensical
coordinates like `(4865942, -11020630)`, nowhere near the real location,
with only an sf-level warning (“sf layer is not long-lat data”) and
never a mysterymaps error – easy to miss in a batch pipeline that
doesn’t surface warnings.
[`mysterymaps_count_points_in_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_count_points_in_polygons.md)
already reprojects its `points` argument for the same reason; both
access-choropleth functions now match that convention. Found via another
round of adversarial testing; 3 new regression tests pin the fix on both
variants plus confirm already-WGS84 inputs are unaffected.

### Breaking: basemaps move from CARTO to Esri

CARTO basemaps began rendering an “API KEY REQUIRED” watermark across
every tile for keyless use (September 2026). Every map this package
builds inherited the watermark silently on its next rebuild — the map
still rendered, so nothing errored.

- [`mysterymaps_county_access_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_county_access_map.md)
  now draws on `Esri.WorldGrayCanvas` instead of
  `CartoDB.PositronNoLabels`. The Positron labels-above-polygons layer
  has no keyless Esri equivalent, so place labels now sit under the
  choropleth rather than over it.
- [`mysterymaps_map_base()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_base.md)
  and
  [`mysterymaps_map_leaflet()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_leaflet.md)
  replace `CartoDB.Voyager` with `Esri.WorldStreetMap`. The
  layers-control base group is renamed “CartoDB Voyager” -\> “Street
  Map”; callers that
  [`showGroup()`](https://rstudio.github.io/leaflet/reference/showGroup.html)/[`hideGroup()`](https://rstudio.github.io/leaflet/reference/showGroup.html)
  by that name must update.
- `Stadia.StamenTonerLite` (“Toner Lite”) is unchanged but is the same
  class of risk: Stadia serves keyless tiles on localhost only.

### Bug fixes: 7 silent-corruption and cryptic-error bugs found by adversarial testing

Deliberately malformed and boundary-case inputs fed to the five leaflet
map builders
([`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md),
`..._multi()`,
[`mysterymaps_choropleth_point_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_choropleth_point_map.md),
[`mysterymaps_count_points_in_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_count_points_in_polygons.md),
[`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md)),
looking for silent wrong answers rather than crashes:

- **Duplicate `mm_id` cross-wired click-to-highlight**, both across
  geographies in
  [`mysterymaps_access_choropleth_map_multi()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map_multi.md)’s
  `geos` list and in `providers$mm_id` on both access-choropleth
  functions – `mm_id` is used verbatim as a leaflet layerId, and a
  collision silently makes clicking one feature light up a different,
  unrelated one. All three now error naming the duplicate value(s)
  instead.
- **Duplicate polygon `id` silently double-counted** in
  [`mysterymaps_count_points_in_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_count_points_in_polygons.md)
  (2 points became 4) and
  [`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md)
  (15 became 25) – both already documented `id` as required-unique but
  never enforced it. Both now error instead of fanning out the
  join/match.
- **A zero-row layer leaked a raw `classInt` internals error**
  (`invalid 'type' (list) of argument`) in
  [`mysterymaps_choropleth_point_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_choropleth_point_map.md).
  Now names the empty layer.
- **Every area having access (zero “deserts”) crashed**
  [`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md)
  – an entirely normal, good outcome. Its multi-geography sibling
  already had a documented guard for this exact failure; the singular
  function never got it. Fixed to match.
- **A malformed ZIP (e.g. ZIP+4, `"80202-1234"`) became a lookup key
  literally named `"NA"`** in `..._multi()`’s zoom-to-ZIP box, instead
  of being dropped.
- **`mm_fill_coverage` without a matching
  `coverage_pal`/`coverage_values`** failed inside
  [`leaflet::addLegend()`](https://rstudio.github.io/leaflet/reference/addLegend.html)
  with “argument is of length zero”, naming neither the geography nor
  the real problem. Now named explicitly.

The shared duplicate-id and coverage-pal validation extracted into a new
internal file, `R/access_choropleth_map_guards.R`, which also
deduplicated near-identical guard code that had drifted between the two
access-choropleth functions. 25 new regression tests, plus 70 new
cross-cutting invariant tests (`test-leaflet-map-invariants.R`) covering
properties – legend colour/label length matching, unique layerIds, every
fill colour being valid, every input point becoming exactly one marker –
that must hold for any input to any of the five builders, not just the
examples in each function’s own tests.

### New: county/CD access-map template and spatial helpers, moved from `isochrones`

Five generic, column-driven leaflet-mapping functions moved out of the
`isochrones` project’s `R/mysterymaps_urogyn.R` – which had explicitly
flagged itself “destined for the {mysterymaps} package” – and into this
package, renamed to the house `mysterymaps_*` convention:

- [`mysterymaps_count_points_in_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_count_points_in_polygons.md),
  [`mysterymaps_aggregate_values_to_polygons()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_aggregate_values_to_polygons.md):
  small spatial helpers (point-in-polygon counts; rolling values from
  one polygon layer up to a different one, e.g. counties to Hospital
  Referral Regions).
- [`mysterymaps_choropleth_point_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_choropleth_point_map.md):
  a multi-layer choropleth + point leaflet map with switchable base
  layers and per-layer legends.
- [`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md)
  /
  [`mysterymaps_access_choropleth_map_multi()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map_multi.md):
  the template behind the national county + congressional-district
  closest-urogynecologist access map – single- or multi-geography, each
  shaded two ways (drive time vs. supply) as a toggle, with
  click-to-highlight nearest providers, name search, and (the `_multi`
  variant) a full control panel with zoom-to-ZIP, worst-access list, and
  URL deep-linking. A sibling of
  [`mysterymaps_county_access_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_county_access_map.md),
  not a replacement – see that function’s doc for how the two differ.

Two things were fixed, not just relocated.
[`mysterymaps_access_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map.md)
had a known bug where its drive-time and supply legends – both *base*
groups – rendered simultaneously, because `leaflet::addLegend(group=)`
only ever follows *overlay* groups; it now uses
[`mysterymaps_base_legend_switcher()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_base_legend_switcher.md)
to show only the active one. And several strings that used to be
hardcoded in the moved code (`"urogynecologist"`, `"women 65+"`) are now
optional parameters (`provider_noun`, `coverage_metric_label`,
`centroid_label`, `aria_label`, `desert_tooltip`) on
[`mysterymaps_access_choropleth_map_multi()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_access_choropleth_map_multi.md),
with generic defaults – a package function should not carry one study’s
wording baked in.

### New: `zero_aware` on `mysterymaps_bivariate_choropleth_map()`

Extends this package’s “zero is a category, not the bottom of a
gradient” rule
([`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md))
to the bivariate map. Default `FALSE` (unchanged legacy behaviour: an
exact `0` is just whatever quantile tier it falls into, same as any
other value). When `TRUE`, each axis gets its own zero tier separate
from the quantile classing of its positive values – a value of `0` on
only one axis still carries the other axis’s own class (e.g. `"0-3"`),
so classing one axis as zero never collapses the other axis’s
information. The default `(n_classes + 1) x (n_classes + 1)` palette is
auto-generated the same way a non-default `n_classes` already was
(bilinear interpolation of the same four corners); a supplied `palette`
of the wrong length errors naming the zero tier explicitly. Most useful
for areally-interpolated denominators like
[`mysterymaps_hex_bin_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_rate.md)’s
output, where a large share of cells are often a measured zero rather
than a low-but-nonzero rate.

### New: `basemap_fill`, `basemap_color`, `basemap_linewidth` on `mysterymaps_physician_dot_map()`

Every point aesthetic (`point_color`, `point_outline_color`,
`point_size`, `point_alpha`) was already a parameter; the basemap drawn
beneath the points was not, hard-coded to `fill = "#f8f9fa"`,
`color = "gray40"`, `linewidth = 0.25`. Those are now the defaults of
three new, optional arguments, so a caller can match the basemap styling
to a figure’s palette without hard-coding it.

### New: `n_classes` on `mysterymaps_bivariate_choropleth_map()`

The bivariate map was hard-coded to terciles – a 3x3 grid. `n_classes`
(default `3`, unchanged) takes any value `>= 2`; `palette`
auto-generates as an `n x n` bilinear interpolation of the same four
corner colours when not supplied, so existing 3x3 callers get the
identical hand-tuned `MYSTERYMAPS_BIVARIATE_PALETTE` they always did,
byte-for-byte. A 5x5 preview of a real national dataset was visibly
*harder* to read – the teal shades blur together – confirming 3x3 as the
right default rather than an arbitrary one. A supplied `palette` of the
wrong length for `n_classes` errors naming both.

### Bug fixes: `mysterymaps_bivariate_choropleth_map()` classification and legend

Two defects found building a real nationwide hex map (4,104 cells, most
with zero physicians):

- **Tied values split across classes by row order, not by value.** The
  duplicate-breaks fallback used `rank(x, ties.method = "first")`, which
  breaks ties by each value’s *position* in the data. With 86% of cells
  sharing the value `0`, and
  [`sf::st_make_grid()`](https://r-spatial.github.io/sf/reference/st_make_grid.html)
  constructing cells in geographic sweep order, this scattered every
  zero-count cell across all three classes by longitude alone – three
  near-perfect vertical bands at mean longitudes -113.9/-97.5/-81.7, all
  actually tied at zero, reported (correctly) as “that can’t be
  correct.” Fixed by classing *distinct values* and looking each
  observation up by its value, so every occurrence of a repeated value
  lands in the same class. Generalizes to any `n_classes`. The fallback
  also now also triggers on `classInt` returning fewer unique breaks
  than requested (duplicate quantile breaks on skewed, zero-heavy data),
  not only on too few distinct values.
- **The legend inset could overlap the map.** It lived in the data set’s
  own bounding-box corner, which is not reliably empty space on an
  irregular coastline – it clipped into Florida. Moved to a reserved
  margin strip outside `xlim`/`ylim` entirely, controlled by
  `legend_size` (default `0.16`).

### Bug fix: a split hexagon fanned its count out to every fragment

[`mysterymaps_hex_bin_counts()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_counts.md)
and
[`mysterymaps_hex_bin_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_rate.md)
both joined counts back onto the grid by `grid_id`, an attribute
assigned by
[`sf::st_make_grid()`](https://r-spatial.github.io/sf/reference/st_make_grid.html)
*before*
[`sf::st_intersection()`](https://r-spatial.github.io/sf/reference/geos_binary_ops.html)
with the study boundary. An irregular coastline can split one hexagon
into several polygon fragments that all keep the same `grid_id`, so the
attribute join fanned that hexagon’s count across every fragment sharing
the id – confirmed on the real CONUS boundary, where this inflated the
nonzero-cell count from the correct 609 to 757. Fixed in both functions
by joining spatially
([`sf::st_join()`](https://r-spatial.github.io/sf/reference/st_join.html))
instead of by the shared attribute.

### New: `include_zero_cells` on `mysterymaps_hex_bin_counts()`

Previously the function always dropped empty hexagons.
`include_zero_cells` (default `FALSE`, unchanged) returns the full grid
with explicit `0`s instead – needed to feed a national density map
through
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md),
which has to tell “measured zero” apart from “not on the grid at all.”

### New: `mysterymaps_hex_bin_rate()`

Hex-bins a *rate* – a point count over an areal-interpolated denominator
– productizing what building a Virginia urogynecologist-access map
required hand-rolling with
[`sf::st_interpolate_aw()`](https://r-spatial.github.io/sf/reference/interpolate_aw.html)
outside the package.
[`mysterymaps_hex_bin_counts()`](#new-mysterymaps_hex_bin_counts) was
deliberately left without this: a raw point count has no denominator to
divide by, and getting a second, spatially-different data source
(e.g. tract population) onto the same grid as the first is areal
interpolation, not point-counting.

Returns the full grid, including zero-count and zero-denominator cells,
built to feed
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
directly: a cell with real population and zero points counted is a
measured zero (`rate = 0`); a cell with no interpolated population
returns `rate = NA` – 0/0 is undefined, not “below a reporting floor” –
even when `min_denominator` is left at its default `0`.

### Compatible fix: `zero_aware` on `mysterymaps_geographic_map()` and `mysterymaps_map_acceptance_rate()`

Both functions shaded a per-state rate with a plain continuous
[`scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html),
which puts a state measured at zero at the same dark end of the gradient
as a merely-low rate – the mistake
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
exists to prevent, present in this package’s two *original* static-map
functions, not only its new ones.

[`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md)
has a confirmed real downstream caller (`mufflyt/midwifery`‘s
`manuscript/midwife_persistence.qmd`, replayed by the
downstream-consumer nightly CI below), so the default could not simply
change: both functions gain an opt-in `zero_aware` argument, default
`FALSE`, which keeps every existing call byte-for-byte unchanged
(verified by running the actual downstream smoke-test scenarios against
the modified package, not just this package’s own suite). Pass
`zero_aware = TRUE` for a state measured at zero to get `zero_color`
instead of the gradient’s dark end; `labels`
([`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md))
and `limits`
([`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md))
are ignored in that mode and warn if passed explicitly. The shared
validation for `zero_aware`/`k`/`digits`/`zero_color` moved to an
internal, unexported `mm_validate_zero_aware_args()` so the two
functions’ error messages cannot drift the way this ecosystem’s
duplicated functions have drifted before.

### New: `mysterymaps_accessibility_map()`

One-call map for a `twostep::compute_e2sfca()` result: joins its
`$access` tibble onto tract geometry and keeps the three states that
tibble already distinguishes – a measured zero (reached, weighted supply
nil), outside every modelled catchment (a real finding an access study
usually exists to report, not missing data), and genuinely missing –
instead of a plain continuous scale that collapses them into two. Fixes
a real edge case found while building it: a `tracts_sf` polygon whose
`GEOID` matches nothing in `$access` produces `coverage_status = NA`
from the join, which
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
correctly refuses to guess at; such a polygon is recoded to route
through the ordinary missing-value path instead of being silently
dropped from the map. Does not depend on the `twostep` package – only
consumes the list shape its documentation describes returning.

### Bug fix: a zero rate or zero redundancy coloured as “low”, not as zero

[`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md)
and
[`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md)
shipped (below) with a plain continuous
[`scale_fill_viridis_c()`](https://ggplot2.tidyverse.org/reference/scale_viridis.html)
– `log_scale`-transformed for the rate map, with a hand-written
integer-breaks helper for the redundancy map – the same mistake
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
was built to prevent, reintroduced in two brand-new functions rather
than an old one. A county with zero providers per capita, or zero
overlapping catchments – “no option at all”, the finding a redundancy
map exists to surface – rendered at the dark end of the same gradient as
a merely-low rate or a single-provider catchment.

Both now classify with
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
instead.
[`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md)
gains `k`, `digits`, `zero_color` and `na_color`, and loses `log_scale`:
natural-breaks classification already handles the right-skew a log
transform was compensating for, so the two no longer need to coexist.
[`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md)
gains `k`, `zero_color` and `na_color` and drops its hand-written
`integer_breaks()` helper in favour of the scale’s own whole-number
labelling (`digits = NULL`).

### Documentation

- 11 exported functions and constants – the six new map-template
  functions below,
  [`mysterymaps_hex_bin_counts()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_counts.md),
  [`mysterymaps_scale_bar()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_scale_bar.md),
  [`mysterymaps_jitter_points()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jitter_points.md),
  and two constants (`MYSTERYMAPS_BIVARIATE_PALETTE`,
  `MYSTERYMAPS_ISOCHRONE_BANDS_MINUTES`) – were documented but absent
  from `_pkgdown.yml`’s reference index, invisible on the package
  website. All added;
  [`mysterymaps_hex_bin_counts()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_counts.md)
  (and now
  [`mysterymaps_hex_bin_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hex_bin_rate.md))
  get a new “Geospatial aggregation” section, since they fit no existing
  one honestly.
- 14 public functions had zero `@examples`. Added
  `@examplesIf interactive()` to each and executed all 14 against the
  built package – not just read the code – to confirm none are silently
  broken.
- The static-map and isochrones/overlap tables in the README were
  updated to mention all of the above.

### New: bivariate, cartogram, catchment-redundancy, flow, rate-choropleth, and pathway small-multiples maps; scale-bar and jitter helpers

Rounds out the map-construction toolkit beyond the
county/HRR/physician-dot templates:

- [`mysterymaps_bivariate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_bivariate_choropleth_map.md)
  – joint tercile class of two variables (e.g. population need
  vs. provider scarcity) in one map, with a 3x3 legend grid rendered as
  an inset.
- [`mysterymaps_cartogram_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_cartogram_map.md)
  – polygons warped radially around a hub by drive time instead of true
  area; deliberately not a true-area map.
- [`mysterymaps_catchment_redundancy_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_catchment_redundancy_map.md)
  – how many providers’ drive-time catchments overlap each area, not
  just whether one does; the complement of a simple access map.
- [`mysterymaps_flow_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_flow_map.md)
  – pre-routed drive-time paths coloured by travel time, drawn over a
  basemap. Renders only; does not call a routing API.
- [`mysterymaps_rate_choropleth_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_rate_choropleth_map.md)
  – a numerator/denominator rate choropleth, rather than a raw count
  that makes larger-population areas simply look darker.
- [`mysterymaps_pathway_small_multiples_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_pathway_small_multiples_map.md)
  – facets a physician dot map by certification/training pathway, one
  panel each, plus an optional combined panel.
- [`mysterymaps_scale_bar()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_scale_bar.md)
  /
  [`mysterymaps_jitter_points()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jitter_points.md)
  – an imperial-unit scale bar
  ([`ggspatial::annotation_scale()`](https://paleolimbot.github.io/ggspatial/reference/annotation_scale.html)
  defaults to kilometers, silently, through `...`-forwarding with no
  error either way) and deterministic, real-ground-distance point
  jitter. Both are shared furniture:
  [`mysterymaps_physician_dot_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_physician_dot_map.md)
  gains `jitter_miles`, `jitter_seed` and `outline` parameters built on
  the jitter helper so physicians stacked on the same building separate
  visually without run-to-run instability, and the small-multiples map
  above uses the same helper so a physician’s dot sits at the same
  jittered position in every panel it appears in.

### New: `mysterymaps_hex_bin_counts()`

Exports the honeycomb-counting logic inside
[`mysterymaps_hrr_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr_maps.md)
as a standalone function usable on any boundary and any point dataset,
not just the HRR/physician workforce case – the “bin points into
hexagons, shade by count” map. Defaults differ deliberately from the
internal
[`mm_honeycomb_counts()`](https://mufflyt.github.io/mysterymaps/reference/mm_honeycomb_counts.md)
it wraps: `min_count = 1` (no suppression) and `southern_limit = -90`
(no clipping), since those HRR-specific defaults would silently drop
single points or most of the Southern Hemisphere on a boundary that is
not the continental United States.

### New: downstream-consumer nightly CI

R-CMD-check, coverage, and Scientific Nightly all test this package
against itself; none of them could have caught
[`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md)
shipping for months without the `labels` argument documented above,
because every existing test used the default percent formatter. A new
nightly workflow (`.github/workflows/downstream-consumer.yml`) installs
the package fresh from the commit under test and replays real call
patterns lifted from actual consumer code
(`.github/scripts/downstream-smoke.R`), starting with the two
[`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md)
calls from `mufflyt/midwifery`’s `manuscript/midwife_persistence.qmd`.
Verified against the pre-`labels` commit: fails with the original
“unused argument” error; passes clean against the fix.

### New: `labels` parameter on `mysterymaps_geographic_map()`

The fill legend always used
[`scales::percent_format()`](https://scales.r-lib.org/reference/percent_format.html),
correct only when `outcome_col` is a proportion on `[0, 1]` – an
acceptance *rate*, which is what the function was built for. A caller
mapping a rate *per* something (midwives per 1,000 births, cases per
100,000) got a legend that rendered 10.79 as `"1 000%"`. `labels` now
takes a formatter function, passed straight through to
`ggplot2::scale_fill_viridis_c(labels = )`, defaulting to the previous
`scales::percent_format(accuracy = 1)` so existing callers are
unaffected.

### Bug fixes: `mysterymaps_jenks_zero_scale()`

Three defects found by adversarial tests, all reachable from ordinary
county data:

- **A single county with a nonzero rate aborted the map.** `classInt`
  errors with “single unique value” rather than returning one class, so
  a study area where exactly one county has providers — an ordinary
  rural result — failed instead of rendering. It now returns a single
  positive class.
- **Rates without `digits` aborted the map.** The count-label branch
  used `sprintf("%d")`, which errors on a fractional double, so passing
  rates and omitting `digits` errored out of the whole map rather than
  mislabelling one class. Labels now format according to the value.
- **Legends could claim impossible values.** When the class count
  reached the number of distinct values — which the function induced on
  itself — jenks returned breaks extrapolated past both ends of the
  data, producing a first class labelled `-1.6–2.2` for a rate with a
  floor of zero. The outer breaks are clamped to the observed range; no
  value changes class.

`NA` is also dropped before classification rather than being passed
through and omitted by `classInt`, which removes a spurious warning per
map.

### Breaking: zero and `NA` are no longer the same colour

A county measured at zero has no providers; a county never measured is
unknown. Both used to render in `zero_col`, so the map could not tell
them apart — the same conflation this scale exists to prevent at the
other end of the ramp.

`NA` and `NaN` now take a new `na_col`, default white, with a `No data`
legend entry added **only when the data actually contains `NA`**, so
complete maps keep a two-part legend. `NaN` counts as unknown: it
reaches a rate through a zero denominator, which is unmeasurable rather
than zero.

Two consequences for existing code:

- Published maps that contain `NA` geographies will change appearance.
  Pass `na_col = zero_col` to
  [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
  to restore the old rendering.
- A hand-written `legend_labels` vector sized for the old legend is now
  one entry short whenever the data holds `NA`.
  [`mysterymaps_county_access_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_county_access_map.md)
  already errors with both counts rather than shifting every label.

### Fixed

- [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
  no longer shades `Inf` as the top class. A rate reaches `Inf` by
  division by a zero denominator – a county with no births, no
  population – so it is the emptiest place on the map, not the fullest.
  Non-finite values now take `na_col` and gain the “No data” legend
  entry, alongside `NA` and `NaN`. `Inf` was already excluded from the
  Jenks breaks; only the colour was wrong.

### New: outside the modelled catchment is its own map class

`twostep::compute_e2sfca()` now distinguishes a tract inside a catchment
whose supply works out to zero from a tract no isochrone reaches, and
emits a `coverage_status` column saying which.
[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
and
[`mysterymaps_county_access_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_county_access_map.md)
can now consume it.

Three states arrive at the scale and all three are different:

- **measured zero** — inside a catchment, supply reaching it is zero.
  Takes `zero_col`, labelled `0`.
- **outside every catchment** — the model ran and no provider is
  reachable within the modelled drive time. Also a measurement, and
  usually the finding the map exists to report. Takes the new
  `outside_col`, labelled *No provider within the modelled drive time*.
- **missing** — the value is unknown: a suppressed denominator, a failed
  join. Takes `na_col`, labelled *No data*.

Pass `coverage` to the scale, or `coverage_col` to the template, as
either the character `coverage_status` or the logical `reached`. Without
it the second and third states collapse, because both arrive as `NA` —
better than the older behaviour, where the second arrived as `0` and was
indistinguishable from the first, but it still files a finding under
“unknown”.

On the Colorado subspecialty surface that second state is **190 of 1,447
tracts, 13% of the state**, and every one of them used to be shaded in
the zero class under a legend reading `0`.

Coverage cannot be inferred from the value — an outside geography and an
unmeasured one are both `NA` — so it has to travel as its own column.
The scale refuses to guess: an unrecognised status errors, a length
mismatch errors, and `color()` on a differently-sized vector errors
rather than silently dropping the class.

Nothing changes for callers who pass no coverage.

#### Measured, on the frozen Colorado surface

Removing the 190 false zeros did **not** move the Jenks breaks: the six
positive classes are byte-identical and all 1,257 reached tracts keep
exactly the fills they had. The scale already excluded zeros from
classification, so the false zeros never entered the break computation —
they only occupied the zero class. Class membership changed; class
boundaries did not.

One visible consequence: the legend still leads with a `0` entry that
now describes no tract at all, because the zero class is unconditional
while the no-data class is added only when needed. Left as-is here
rather than widened into an unrelated legend change.

### Breaking: a negative count or rate is refused

[`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
used to absorb a negative value into the zero class, so a county whose
supply arrived as -3 rendered identically to a county measured at zero
and the legend labelled it `0`. That is the conflation the scale exists
to prevent, with an arithmetic error concealed inside it — and it is the
direction that inflates the apparent desert. No class on this scale
represents a negative supply honestly, so the map is no longer built.
The error names the count, the minimum and the first few positions.

Both the constructor and the `color()` it returns check, because they
can be handed different vectors: a scale built from every county and
applied to one state’s subset would classify the national data cleanly
and then colour a negative on the second call, which is the harder half
to notice.

`-Inf` now errors for the same reason rather than shading as no data. It
is unmeasurable *and* negative, and the negative complaint is the more
specific.

If you are mapping a change between two periods, this scale was always
the wrong one — zero here is a distinguished floor category, not a
midpoint — and the error says so. Use a diverging scale.

### Fixed: the honeycomb map deleted Honolulu

[`mysterymaps_hrr_maps()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr_maps.md)
filtered its provider counts with `dplyr::filter(grid_id > 9546L)`,
commented `# Filter out Palmyra Atoll`. `grid_id` is
[`dplyr::row_number()`](https://dplyr.tidyverse.org/reference/row_number.html)
over
[`sf::st_make_grid()`](https://r-spatial.github.io/sf/reference/st_make_grid.html),
whose cells run in **longitude** order across the bounding box — so the
cut removed the 9,546 **westernmost** cells, whatever happened to be in
them, and moved whenever Natural Earth shipped a polygon with a
different extent.

Measured against the current polygon (bbox 171.8°W–67.0°W,
18.9°N–71.4°N), the cut removed **1,223 cells containing US land** —
1,214 in western Alaska, 9 in Hawaii — among them **Honolulu, Kauai and
Nome**. Palmyra Atoll is at 5.9°N, outside that bounding box altogether,
so the filter never once removed the thing it named.

What it removed was every physician in Honolulu, from a function that
calls `mysterymaps_hrr(remove_HI_AK = FALSE)` two lines earlier to keep
Hawaii deliberately, and that draws a Hawaii inset. The inset rendered
empty and read as a workforce finding.

The exclusion is now geographic (`southern_limit`, default 15°N — below
Ka Lae at 18.9°N and above Palmyra), so it cannot drift with a data
release. The counting step is split into
[`mm_honeycomb_counts()`](https://mufflyt.github.io/mysterymaps/reference/mm_honeycomb_counts.md),
because the figure is a `gtable`: a cell losing every provider it holds
was invisible to any assertion about the output, which is how this
survived. It also forces spherical geometry off for its own work and
restores it — clipping hexagons to a coastline leaves slivers that s2
rejects, so the count previously worked only because its one caller had
switched s2 off a few lines earlier.

`min_count` is now a named argument rather than a bare `> 1`. The
behaviour is unchanged: a cell holding one provider is dropped and drawn
exactly like a cell holding none, which is a small-cell suppression
decision and now says so.

### Fixed: areas were measured in whatever CRS the caller happened to use

[`mysterymaps_guard_water_masks()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_guard_water_masks.md)
and the coverage-surface popups computed area as `sf::st_area(x) / 1e6`,
which is square kilometres only when the geometry’s CRS is in metres.
Two independent failures followed, both producing a plausible number:

- **The unit.** Several US state plane systems are in US survey feet. In
  EPSG:2232 (NAD83 / Colorado Central) a polygon of 147,582 km² measures
  1,588,550 — a factor of 10.76, with no warning, because the arithmetic
  is valid and only the unit is wrong.
- **The projection.** A conformal CRS preserves shape, not area. In
  EPSG:3857 — the default of every slippy map — the same polygon
  measures roughly 1.8× its true size, in metres, from a metre-declaring
  CRS. No unit conversion can detect that.

In the water-mask guard either one inverts the verdict. The guard
divides a mask’s area by the state’s census water area and excludes
anything above `max_ratio`; inflate the numerator and Michigan’s
legitimate Great Lakes mask crosses the threshold, is excluded, the
water clip never runs, and the coverage surface spreads across the lakes
— the failure the guard exists to prevent, produced by the guard.

Both now measure geodesically on EPSG:4326 rather than in the caller’s
CRS, so the answer is the same from lon/lat, Albers, Web Mercator, UTM
and survey feet, and is valid outside CONUS (the guard is handed Alaska
and Hawaii). Spherical geometry is forced on for the measurement and
restored afterwards: with it off, `sf` routes geodetic area through
`lwgeom`, a Suggests absent on a bare runner, so the measurement would
have errored on exactly the machines with nothing installed. Geometry
carrying no CRS is refused by name instead of being assumed to be in
metres.

No user-facing behaviour changes for masks already supplied in lon/lat
or in an equal-area CRS in metres, which is every documented path.

## mysterymaps 0.2.0 (2026-08-09)

### New: the county access map template

- [`mysterymaps_county_access_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_county_access_map.md)
  assembles the map this ecosystem kept rebuilding — a supply
  choropleth, drive-time coverage surfaces as mutually exclusive base
  layers, a legend that follows the active layer, CONUS framing. Two
  studies had hand-built it separately, and the differences were bugs.
- [`mysterymaps_notes_panel()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_notes_panel.md)
  renders the collapsible caveat panel with a data vintage list, once,
  rather than repeating caveats in every popup.

### New: layers and controls

- [`mysterymaps_add_coverage_surfaces()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_add_coverage_surfaces.md)
  adds any named list of polygon layers as base groups with their own
  legends. Coverage surfaces have no per-geography value, so the
  choropleth builders could not express them.
- [`mysterymaps_base_legend_switcher()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_base_legend_switcher.md)
  and
  [`mysterymaps_register_base_legend()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_register_base_legend.md)
  show only the active base layer’s legend. **This fixes a real
  defect:** `leaflet::addLegend(group=)` follows *overlay* groups only
  and silently does nothing for `baseGroups`, so a map with four base
  layers rendered all four legends at once.
- [`mysterymaps_zoom_gated_labels()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_zoom_gated_labels.md)
  opens point tooltips only where they are legible — in view, above a
  zoom threshold, up to a cap. The alternative, marker clustering,
  replaces the data with a count.
- [`mysterymaps_name_search()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_name_search.md)
  now bundles the Leaflet-search plugin through `leaflet.extras` instead
  of loading it from a CDN. A saved self-contained widget previously had
  a search box that silently did nothing offline.
- [`mysterymaps_gate_provider_coverage()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_gate_provider_coverage.md)
  fails loudly when providers fall outside a coverage surface.

### New: scales and labels

- [`mysterymaps_jenks_zero_scale()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_jenks_zero_scale.md)
  moved here from the isochrones staging file and is now exported. Zero
  gets its own colour class; positive values get Jenks natural breaks,
  which suits right-skewed provider rates. An equal-interval bottom bin
  had rendered 1,619 of 3,109 counties as “low” when the truth was
  “none”.
- [`mysterymaps_pluralize()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_pluralize.md),
  [`mysterymaps_format_credentials()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_format_credentials.md)
  and
  [`mysterymaps_place_title_case()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_place_title_case.md)
  for map labels. The credential helper formats and deliberately does
  not classify.

### Documentation

- First README, with figures generated by
  `data-raw/make_readme_figures.R` from the North Carolina counties
  shipped inside `sf` — no API key, no network, no private data. The
  leaflet figure is a screenshot of a real widget.
- [`vignette("canonical-functions")`](https://mufflyt.github.io/mysterymaps/articles/canonical-functions.md)
  maps hand-rolled code to the canonical call that already exists across
  `mufflyaccess`, `twostep`, `mysterymaps` and `cliff`.
- `CITATION.cff`, `CITATION.bib` and `inst/CITATION` added so
  [`citation()`](https://rdrr.io/r/utils/citation.html), GitHub and
  reference managers agree.

### Fixes

- Removed five duplicate function definitions created when two sessions
  wrote the same helpers in parallel. Which one ran depended on the
  alphabetical order R sources `R/` in.
- Repaired `NAMESPACE`, which had silently stopped being roxygen-managed
  after a stray blank line displaced the generated-by marker from line
  1.

## mysterymaps 0.1.0

- Initial release: isochrone generation via the HERE Routing API, state
  and HRR choropleths, ACOG district overlays, leaflet base maps,
  physician dot maps, and census block-group overlap.
