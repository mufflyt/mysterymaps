# Geocoding clinic addresses with mysterymaps_geocode()

## The problem

Every map of mystery-caller results needs coordinates for the clinics
that were called, and the roster usually has only a street address.
Geocoding thousands of addresses is slow, rate-limited and fails in ways
that are easy to miss: a geocoder that returns one row too few shifts
every later coordinate onto the wrong clinic.

[`mysterymaps_geocode()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geocode.md)
reads a CSV, RDS or XLSX file with an `address` column, geocodes each
**unique** address once, and joins `latitude` and `longitude` back onto
every row. By default it uses the free US Census batch geocoder through
[`mysterycall::mysterycall_geocode_address()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_geocode_address.html),
which retries unmatched addresses against OpenStreetMap Nominatim and
then ArcGIS. `provider = "google"` uses Google instead (needs `ggmap`
and a key).

## An offline example

A real run calls the Census API:

``` r

geocoded <- mysterymaps_geocode("clinics.csv")
```

So that this vignette builds without the network, the chunk below swaps
in a stand-in for
[`mysterycall_geocode_address()`](https://mufflyt.github.io/mysterycall/reference/mysterycall_geocode_address.html)
that knows three addresses. The stand-in follows mysterycall’s contract:
it returns its input with `geo_lat` and `geo_long` added.

``` r

library(mysterymaps)
known <- list(
  "12631 E 17th Ave, Aurora, CO 80045" = c(39.7436, -104.8378),
  "777 Bannock St, Denver, CO 80204"   = c(39.7277, -104.9910)
)
fake_census <- function(data, ...) {
  hit <- lapply(data$street, function(a) {
    if (a %in% names(known)) known[[a]] else c(NA, NA)
  })
  data$geo_lat  <- vapply(hit, `[`, numeric(1), 1)
  data$geo_long <- vapply(hit, `[`, numeric(1), 2)
  data
}

clinics <- data.frame(
  clinic  = c("A", "B", "C", "D"),
  address = c("12631 E 17th Ave, Aurora, CO 80045",
              "777 Bannock St, Denver, CO 80204",
              "12631 E 17th Ave, Aurora, CO 80045",
              "1 Nowhere Rd, Atlantis, ZZ 00000")
)
path <- tempfile(fileext = ".rds")
saveRDS(clinics, path)

geocoded <- testthat::with_mocked_bindings(
  mysterymaps_geocode(path, quiet = TRUE),
  mysterycall_geocode_address = fake_census,
  .package = "mysterymaps"
)
#> Warning: mysterymaps_geocode(): only 2/3 unique addresses geocoded (66.7%),
#> below min_match_rate = 90.0%. Unmatched rows are kept with NA coordinates; see
#> attr(x, "geocode_qc")$ledger.
geocoded
#>   clinic                            address latitude longitude
#> 1      A 12631 E 17th Ave, Aurora, CO 80045  39.7436 -104.8378
#> 2      B   777 Bannock St, Denver, CO 80204  39.7277 -104.9910
#> 3      C 12631 E 17th Ave, Aurora, CO 80045  39.7436 -104.8378
#> 4      D   1 Nowhere Rd, Atlantis, ZZ 00000       NA        NA
```

## How to read the output

- Every input row comes back, in the original order, with the original
  columns, plus numeric `latitude` and `longitude` (WGS 84).
- Clinics A and C share an address, so the address was geocoded once and
  both rows carry the same coordinates.
- Clinic D could not be matched by any service, so its coordinates are
  `NA`. Pass `failed_output_path = "failed.csv"` to get those rows in a
  file to fix by hand.

## Pitfalls

- **Network failures are not errors on the Census path.** A Census HTTP
  failure leaves that batch to the per-address fallback; anything still
  unmatched is `NA`. Check `sum(is.na(geocoded$latitude))` after every
  run.
- **The fallback is slow.** Nominatim allows about one request per
  second, so a few thousand unmatched addresses take most of an hour.
- **US only.** The Census geocoder covers US addresses; use
  `provider = "google"` for others.
- **`census_benchmark`.** The matching vintage is chosen for you
  (`Census2020_<suffix>` for `Public_AR_<suffix>`).
