# Geocode unique addresses from a file

Reads an input dataset containing an `address` column, geocodes the
unique addresses, and returns the data with additional `latitude` and
`longitude` columns. Optionally writes the result to `output_file_path`.

## Usage

``` r
mysterymaps_geocode(
  file_path,
  google_maps_api_key = NULL,
  provider = c("census", "google"),
  census_benchmark = "Public_AR_Current",
  output_file_path = NULL,
  failed_output_path = NULL,
  notify = TRUE,
  quiet = getOption("mysterycall.quiet", FALSE),
  min_match_rate = 0.9,
  tracker = NULL,
  tracker_step = "Geocoding"
)
```

## Arguments

- file_path:

  Path to a CSV, RDS or XLSX file containing an `address` column.

- google_maps_api_key:

  A valid Google Maps API key. Only required when `provider = "google"`.

- provider:

  Which geocoding service to use: `"census"` (default, free, no key, US
  addresses only) or `"google"` (requires `google_maps_api_key`, works
  worldwide).

- census_benchmark:

  Character. The Census Bureau benchmark dataset used when
  `provider = "census"`. Defaults to `"Public_AR_Current"`, the current
  public address range benchmark. See
  <https://geocoding.geo.census.gov/geocoder/benchmarks> for other
  values.

- output_file_path:

  Optional path to save the geocoded dataset as CSV.

- failed_output_path:

  Optional path that captures rows that failed to geocode after all
  retries. When supplied, a timestamped backup is created before
  overwriting existing results.

- notify:

  Logical. If `TRUE`, play a notification sound when geocoding finishes
  (requires the optional `beepr` package). Defaults to `TRUE`.

- quiet:

  Logical flag controlling log verbosity. Defaults to the package
  quiet-mode option.

- min_match_rate:

  `numeric(1)` in `[0, 1]`: a warning is raised when the share of unique
  addresses that geocoded falls below this. Default `0.9`.

- tracker:

  Optional progress tracker created with
  [`mysterycall_progress_tracker()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_progress_tracker.html).
  When supplied, the step named by `tracker_step` is automatically
  started and marked as complete or failed with an appropriate quality
  tier.

- tracker_step:

  Character string describing the step name used when updating
  `tracker`.

## Value

A data frame with all original columns from the input file plus two new
numeric columns:

- `latitude`:

  Numeric. Geographic latitude in decimal degrees (WGS 84). `NA` for
  addresses that failed geocoding after all retries.

- `longitude`:

  Numeric. Geographic longitude in decimal degrees (WGS 84). `NA` for
  addresses that failed geocoding after all retries.

The result carries `attr(x, "geocode_qc")`, the
[`mysterymaps_geocode_qc()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode_qc.md)
report on `latitude` / `longitude` keyed by `address`, so unmatched,
out-of-range and centroid-fallback rows stay visible. Side effects: when
`output_file_path` is non-`NULL`, the enriched data frame is written as
CSV; when `failed_output_path` is non-`NULL`, rows that could not be
geocoded are written separately (with a timestamped backup if the file
already exists).

## Details

By default, addresses are geocoded with the free, keyless **US Census
Bureau Geocoding Services API** (`provider = "census"`), via
[`mysterycall::mysterycall_geocode_address()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_geocode_address.html),
which retries addresses the Census batch cannot match against
OpenStreetMap Nominatim (then ArcGIS). Pass `provider = "google"` and a
`google_maps_api_key` to geocode with
[`ggmap::geocode()`](https://rdrr.io/pkg/ggmap/man/geocode.html) instead
(useful for non-US addresses, which the Census API cannot handle).

## Requirements

**`provider = "census"` (default):** Delegates to
[`mysterycall::mysterycall_geocode_address()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_geocode_address.html)
(`mysterycall` is in `Imports`). No API key is needed. Rows the Census
batch cannot match are retried one at a time against Nominatim/ArcGIS;
rows no service matches are returned with `NA` coordinates. A Census
HTTP failure is not an error: the affected batch falls through to the
per-address fallback.

**`provider = "google"`:** Requires the `ggmap` package (listed in
`Suggests`, not `Imports`) and a Google Maps Platform API key with the
**Geocoding API** enabled. Steps to obtain a key:

1.  Create a project at <https://console.cloud.google.com/>.

2.  Enable the **Geocoding API** under APIs & Services \> Library.

3.  Create a key under APIs & Services \> Credentials.

4.  Enable **billing** on the project (required even for free-tier
    usage; Google provides a \$200/month credit that covers ~40,000
    geocodes).

Common errors and remedies:

|                       |                                           |
|-----------------------|-------------------------------------------|
| **Error message**     | **Cause / fix**                           |
| `"ggmap is required"` | Run `install.packages("ggmap")`.          |
| `"REQUEST_DENIED"`    | Geocoding API not enabled for the key.    |
| `"OVER_QUERY_LIMIT"`  | Daily free quota (40,000 calls) exceeded. |
| `"INVALID_REQUEST"`   | Malformed address string in the data.     |

An invalid or expired Google key is only detected at the first geocoding
request, not at function entry. Run
[`mysterycall_preflight_check()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_preflight_check.html)
with `check_apis = TRUE` before a long workflow to catch key problems
early.

## See also

[`mysterycall_preflight_check()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_preflight_check.html)
to validate API keys before a long workflow;
[`mysterymaps_create_isochrones()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_create_isochrones.md)
to compute drive-time polygons from geocoded coordinates.

Other geospatial helpers:
[`mysterymaps_calculate_overlap()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_calculate_overlap.md),
[`mysterymaps_geocode_qc()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode_qc.md),
[`mysterymaps_hrr()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_hrr.md)

## Examples

``` r
if (FALSE) { # interactive()
# Default: free Census Bureau geocoder, no API key required.
result <- mysterymaps_geocode("addresses.csv")

# Opt into Google's geocoder (e.g. for non-US addresses).
result <- mysterymaps_geocode("addresses.csv",
                               google_maps_api_key = "my_api_key",
                               provider = "google")
}
```
