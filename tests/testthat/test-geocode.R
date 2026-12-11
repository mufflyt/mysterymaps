# Geocoding calls either the Census Bureau's free batch geocoder (the
# default) or the Google Maps API (opt-in via provider = "google"), so
# nothing here touches the network except one skip_if_offline() live test. What is tested is the file reading, the
# retry-and-give-up behaviour, and the row-alignment guard -- which is the
# one that matters, because a geocoder that returns the wrong NUMBER of rows
# silently attaches each coordinate to the wrong address.

write_addresses <- function(dir, ext = "csv", addresses = c("1 A St", "2 B Ave")) {
  path <- file.path(dir, paste0("addr.", ext))
  df <- data.frame(address = addresses, id = seq_along(addresses))
  switch(ext,
         csv  = utils::write.csv(df, path, row.names = FALSE),
         rds  = saveRDS(df, path),
         txt  = writeLines("nope", path))
  path
}

mock_ggmap <- function(geocode) {
  skip_if_not_installed("ggmap")
  local_mocked_bindings(
    geocode = geocode,
    register_google = function(...) invisible(NULL),
    .package = "ggmap",
    .env = parent.frame())
}

# The Census path delegates to mysterycall::mysterycall_geocode_address(),
# imported into the mysterymaps namespace, so it is mocked there. The fake
# mimics mysterycall's contract: the input rows plus geo_lat / geo_long.
mock_census <- function(lat = NULL, lon = NULL, capture = NULL) {
  local_mocked_bindings(
    mysterycall_geocode_address = function(data, ...) {
      if (is.environment(capture)) capture$args <- list(data = data, ...)
      n <- nrow(data)
      data$geo_lat  <- if (is.null(lat)) 40 + seq_len(n) else lat
      data$geo_long <- if (is.null(lon)) -100 - seq_len(n) else lon
      data
    },
    .env = parent.frame())
}

test_that("a missing input file is refused before anything else", {
  expect_error(mysterymaps_geocode(tempfile()), "Input file not found")
})

test_that("an unknown provider is rejected", {
  dir <- withr::local_tempdir()
  expect_error(mysterymaps_geocode(write_addresses(dir), provider = "bing"),
               "'arg' should be")
})

test_that("an unsupported extension is named in the error", {
  dir <- withr::local_tempdir()
  expect_error(mysterymaps_geocode(write_addresses(dir, "txt")),
               "Unsupported file type: txt")
})

test_that("a file with no address column is refused", {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "x.csv")
  utils::write.csv(data.frame(street = "1 A St"), path, row.names = FALSE)
  expect_error(mysterymaps_geocode(path),
               "must have a column named 'address'")
})

test_that("provider = 'google' without a key is refused", {
  skip_if_not_installed("ggmap")
  dir <- withr::local_tempdir()
  expect_error(mysterymaps_geocode(write_addresses(dir), provider = "google"),
               "google_maps_api_key is required")
})

# --- Census provider (the default) --------------------------------------

test_that("census is the default provider and needs no API key", {
  dir <- withr::local_tempdir()
  mock_census()

  out <- suppressMessages(mysterymaps_geocode(write_addresses(dir)))
  expect_true(all(c("latitude", "longitude") %in% names(out)))
  expect_equal(nrow(out), 2L)
  expect_false(anyNA(out$latitude))
})

test_that("mysterycall's geo_lat/geo_long map to latitude/longitude in order", {
  dir <- withr::local_tempdir()
  mock_census(lat = c(39.7, 40.1), lon = c(-104.9, -105.2))

  out <- suppressMessages(mysterymaps_geocode(write_addresses(dir)))
  expect_equal(out$latitude[out$address == "1 A St"], 39.7)
  expect_equal(out$longitude[out$address == "1 A St"], -104.9)
  expect_equal(out$latitude[out$address == "2 B Ave"], 40.1)
  expect_equal(out$longitude[out$address == "2 B Ave"], -105.2)
  expect_false(any(c("geo_lat", "geo_long", "street") %in% names(out)))
})

test_that("the address, benchmark and matching vintage reach mysterycall", {
  dir <- withr::local_tempdir()
  cap <- new.env()
  mock_census(capture = cap)

  suppressMessages(mysterymaps_geocode(write_addresses(dir),
                                       census_benchmark = "Public_AR_Census2020",
                                       quiet = TRUE))
  expect_equal(cap$args$data$street, c("1 A St", "2 B Ave"))
  expect_equal(cap$args$benchmark, "Public_AR_Census2020")
  expect_equal(cap$args$vintage, "Census2020_Census2020")
  expect_false(cap$args$verbose)
})

test_that("unmatched census rows yield NA coordinates without erroring", {
  dir <- withr::local_tempdir()
  mock_census(lat = c(41, NA), lon = c(-101, NA))

  expect_warning(
    out <- suppressMessages(mysterymaps_geocode(write_addresses(dir, addresses = c("1 A St", "nowhere")))),
    "min_match_rate")
  expect_equal(nrow(out), 2L)
  expect_false(is.na(out$latitude[out$address == "1 A St"]))
  expect_true(is.na(out$latitude[out$address == "nowhere"]))
})

test_that("an error from mysterycall triggers the retry-then-fail path", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(
    mysterycall_geocode_address = function(...) stop("HTTP 500"))
  local_mocked_bindings(Sys.sleep = function(...) invisible(NULL), .package = "base")

  expect_error(
    suppressMessages(mysterymaps_geocode(write_addresses(dir))),
    "failed after 3 attempts")
})

test_that("live: a real address geocodes through mysterycall", {
  skip_on_cran()
  skip_if_offline("geocoding.geo.census.gov")
  dir <- withr::local_tempdir()
  out <- suppressMessages(mysterymaps_geocode(
    write_addresses(dir, addresses = "1600 Pennsylvania Ave NW, Washington, DC 20500"),
    quiet = TRUE))
  expect_lt(abs(out$latitude - 38.898), 0.01)
})

# --- Google provider (opt-in) --------------------------------------------

test_that("CSV and RDS inputs both reach the google geocoder", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = c(40, 41), lon = c(-100, -101)))
  dir <- withr::local_tempdir()

  for (ext in c("csv", "rds")) {
    out <- suppressMessages(
      mysterymaps_geocode(write_addresses(dir, ext), "key", provider = "google"))
    expect_true(all(c("latitude", "longitude") %in% names(out)))
    expect_equal(nrow(out), 2L)
  }
})

test_that("coordinates are joined back to every original row, by address", {
  # The unique-address optimisation is where a mis-join would show up: three
  # rows sharing one address must all receive that address's coordinate.
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = 40, lon = -100))
  dir <- withr::local_tempdir()
  path <- file.path(dir, "dupes.csv")
  utils::write.csv(data.frame(address = rep("1 A St", 3), id = 1:3), path,
                   row.names = FALSE)

  out <- suppressMessages(mysterymaps_geocode(path, "key", provider = "google"))
  expect_equal(nrow(out), 3L)
  expect_true(all(out$latitude == 40))
})

test_that("a non-data-frame API response is rejected", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) "surprise")
  dir <- withr::local_tempdir()
  expect_error(suppressMessages(mysterymaps_geocode(write_addresses(dir), "key", provider = "google")),
               "unexpected data type")
})

test_that("a response missing lat or lon names the columns it did get", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(latitude = 40, longitude = -100))
  dir <- withr::local_tempdir()
  expect_error(suppressMessages(mysterymaps_geocode(write_addresses(dir), "key", provider = "google")),
               "got: latitude, longitude")
})

test_that("REGRESSION: a short response blanks ALL coordinates rather than misaligning", {
  # Returning 1 row for 2 addresses and recycling would give address 2 the
  # coordinate of address 1 -- a wrong answer that looks entirely normal.
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = 40, lon = -100))
  dir <- withr::local_tempdir()

  expect_warning(out <- suppressMessages(
    mysterymaps_geocode(write_addresses(dir, addresses = c("1 A St", "2 B Ave")),
                        "key", provider = "google")), "0/2")
  expect_true(all(is.na(out$latitude)))
  expect_true(all(is.na(out$longitude)))
})

test_that("the retry gives up after three attempts and reports why", {
  skip_if_not_installed("ggmap")
  attempts <- 0L
  mock_ggmap(function(x, ...) {
    attempts <<- attempts + 1L
    stop("HTTP 503 service unavailable")
  })
  # The backoff sleeps 1s then 2s; make it instant.
  local_mocked_bindings(Sys.sleep = function(...) invisible(NULL),
                        .package = "base")
  dir <- withr::local_tempdir()

  expect_error(
    suppressMessages(mysterymaps_geocode(write_addresses(dir), "key", provider = "google")),
    "failed after 3 attempts")
  expect_equal(attempts, 3L)
})

test_that("a transient failure followed by success is not fatal", {
  skip_if_not_installed("ggmap")
  n <- 0L
  mock_ggmap(function(x, ...) {
    n <<- n + 1L
    if (n == 1L) stop("HTTP 500") else data.frame(lat = c(40, 41), lon = c(-100, -101))
  })
  local_mocked_bindings(Sys.sleep = function(...) invisible(NULL),
                        .package = "base")
  dir <- withr::local_tempdir()

  out <- suppressMessages(mysterymaps_geocode(write_addresses(dir), "key", provider = "google"))
  expect_equal(nrow(out), 2L)
  expect_false(anyNA(out$latitude))
})

test_that("failed addresses are written to failed_output_path", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = c(40, NA), lon = c(-100, NA)))
  dir <- withr::local_tempdir()
  failed <- file.path(dir, "failed.csv")

  expect_warning(suppressMessages(
    mysterymaps_geocode(write_addresses(dir), "key", provider = "google",
                        failed_output_path = failed)), "min_match_rate")

  expect_true(file.exists(failed))
  expect_equal(nrow(utils::read.csv(failed)), 1L)
})

test_that("a total API failure still writes the failure list when asked", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) stop("HTTP 401 unauthorised"))
  local_mocked_bindings(Sys.sleep = function(...) invisible(NULL),
                        .package = "base")
  dir <- withr::local_tempdir()
  failed <- file.path(dir, "failed.csv")

  expect_error(
    suppressMessages(
      mysterymaps_geocode(write_addresses(dir), "key", provider = "google",
                          failed_output_path = failed)))
  expect_true(file.exists(failed))
  expect_true("reason" %in% names(utils::read.csv(failed)))
})

test_that("output_file_path receives the enriched table", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = c(40, 41), lon = c(-100, -101)))
  dir <- withr::local_tempdir()
  out_path <- file.path(dir, "geocoded.csv")

  suppressMessages(
    mysterymaps_geocode(write_addresses(dir), "key", provider = "google",
                        output_file_path = out_path))

  written <- utils::read.csv(out_path)
  expect_true(all(c("address", "latitude", "longitude") %in% names(written)))
  expect_equal(nrow(written), 2L)
})

test_that("quiet = TRUE suppresses the progress chatter", {
  skip_if_not_installed("ggmap")
  mock_ggmap(function(x, ...) data.frame(lat = c(40, 41), lon = c(-100, -101)))
  dir <- withr::local_tempdir()
  path <- write_addresses(dir)

  expect_silent(mysterymaps_geocode(path, "key", provider = "google", quiet = TRUE))
  expect_message(mysterymaps_geocode(path, "key", provider = "google", quiet = FALSE), "Geocoding")
})

test_that("ggmap is named in the error when it is not installed", {
  dir <- withr::local_tempdir()
  path <- write_addresses(dir)
  local_mocked_bindings(
    requireNamespace = function(package, ...) !identical(package, "ggmap"),
    .package = "base")
  expect_error(mysterymaps_geocode(path, "key", provider = "google"), "'ggmap' is required")
})
