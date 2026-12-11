# Adversarial tests for the Census path of mysterymaps_geocode(), which
# delegates to mysterycall_geocode_address(). The mock looks coordinates up BY
# ADDRESS, so any positional slip in the column mapping shows up as a wrong
# value on a specific address.

geo_file <- function(addresses, ext = "rds", extra = NULL) {
  path <- withr::local_tempfile(fileext = paste0(".", ext), .local_envir = parent.frame())
  df <- data.frame(address = addresses, id = seq_along(addresses),
                   stringsAsFactors = FALSE)
  if (!is.null(extra)) df <- cbind(df, extra)
  if (ext == "rds") saveRDS(df, path) else utils::write.csv(df, path, row.names = FALSE)
  path
}

# `table`: named list address -> c(lat, lon); unknown addresses get NA.
mock_lookup <- function(table, calls = NULL, env = parent.frame()) {
  local_mocked_bindings(
    mysterycall_geocode_address = function(data, ...) {
      if (is.environment(calls)) {
        calls$n <- (if (is.null(calls$n)) 0L else calls$n) + 1L
        calls$street <- data$street
      }
      hit <- lapply(as.character(data$street), function(a) {
        if (!is.na(a) && a %in% names(table)) table[[a]] else c(NA_real_, NA_real_)
      })
      data$geo_lat  <- vapply(hit, `[[`, numeric(1), 1L)
      data$geo_long <- vapply(hit, `[[`, numeric(1), 2L)
      data$geo_source <- ifelse(is.na(data$geo_lat), NA, "census")
      data
    },
    .env = env)
}

denver  <- c(39.7392, -104.9903)
aurora  <- c(39.7294, -104.8319)
boulder <- c(40.0150, -105.2705)
tbl <- list("Denver" = denver, "Aurora" = aurora, "Boulder" = boulder)

geo <- function(path, ...) suppressMessages(mysterymaps_geocode(path, quiet = TRUE, ...))

test_that("each address receives its own latitude and longitude, not a neighbour's", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Boulder", "Denver", "Aurora")))
  expect_equal(out$latitude,  c(boulder[1], denver[1], aurora[1]))
  expect_equal(out$longitude, c(boulder[2], denver[2], aurora[2]))
})

test_that("latitude is never swapped with longitude", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Denver", "Aurora")))
  expect_true(all(out$latitude > 0))
  expect_true(all(out$longitude < 0))
})

test_that("partial results: only the unmatched addresses are NA", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Denver", "Atlantis", "Aurora", "Nowhere")))
  expect_equal(out$latitude[c(1, 3)], c(denver[1], aurora[1]))
  expect_equal(out$longitude[c(1, 3)], c(denver[2], aurora[2]))
  expect_true(all(is.na(out$latitude[c(2, 4)])))
  expect_true(all(is.na(out$longitude[c(2, 4)])))
})

test_that("all-NA coordinates give all-NA output and a full failure file", {
  mock_lookup(list())
  failed <- withr::local_tempfile(fileext = ".csv")
  out <- geo(geo_file(c("A", "B", "C")), failed_output_path = failed)
  expect_equal(nrow(out), 3L)
  expect_true(all(is.na(out$latitude)))
  expect_true(all(is.na(out$longitude)))
  expect_setequal(utils::read.csv(failed)$address, c("A", "B", "C"))
})

test_that("an empty result from mysterycall blanks every coordinate rather than misaligning", {
  local_mocked_bindings(mysterycall_geocode_address = function(data, ...) {
    data <- data[0, , drop = FALSE]
    data$geo_lat <- numeric(0); data$geo_long <- numeric(0); data
  })
  expect_message(
    out <- mysterymaps_geocode(geo_file(c("Denver", "Aurora")), quiet = TRUE),
    "setting all coordinates to NA")
  expect_true(all(is.na(out$latitude)))
  expect_true(all(is.na(out$longitude)))
  expect_equal(out$address, c("Denver", "Aurora"))
})

test_that("a result with an extra row blanks every coordinate", {
  local_mocked_bindings(mysterycall_geocode_address = function(data, ...) {
    data <- rbind(data, data[1, , drop = FALSE])
    data$geo_lat <- 1; data$geo_long <- 2; data
  })
  out <- suppressMessages(mysterymaps_geocode(geo_file(c("Denver", "Aurora")), quiet = TRUE))
  expect_true(all(is.na(out$latitude)))
})

test_that("a result missing geo_lat/geo_long errors, naming what came back", {
  local_mocked_bindings(mysterycall_geocode_address = function(data, ...) {
    data$lat <- 1; data
  })
  local_mocked_bindings(Sys.sleep = function(...) invisible(NULL), .package = "base")
  err <- tryCatch(geo(geo_file("Denver")), error = conditionMessage)
  expect_match(err, "no geo_lat/geo_long columns")
  expect_match(err, "got: street, city, state, zip, lat")
})

test_that("character coordinates from mysterycall are coerced to numeric", {
  local_mocked_bindings(mysterycall_geocode_address = function(data, ...) {
    data$geo_lat <- "39.5"; data$geo_long <- "-105.5"; data
  })
  out <- geo(geo_file("Denver"))
  expect_type(out$latitude, "double")
  expect_equal(out$latitude, 39.5)
  expect_equal(out$longitude, -105.5)
})

test_that("duplicated addresses are geocoded once and every copy gets the coordinate", {
  calls <- new.env()
  mock_lookup(tbl, calls)
  out <- geo(geo_file(c("Denver", "Aurora", "Denver", "Denver", "Aurora")))
  expect_equal(calls$n, 1L)
  expect_equal(calls$street, c("Denver", "Aurora"))
  expect_equal(out$latitude, c(denver[1], aurora[1], denver[1], denver[1], aurora[1]))
  expect_equal(out$id, 1:5)
})

test_that("NA and blank addresses come back NA without disturbing neighbours", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Denver", NA, "", "Aurora")))
  expect_equal(nrow(out), 4L)
  expect_equal(out$latitude[c(1, 4)], c(denver[1], aurora[1]))
  expect_true(all(is.na(out$latitude[2:3])))
})

test_that("a factor address column reaches mysterycall as the same strings", {
  calls <- new.env()
  mock_lookup(tbl, calls)
  path <- withr::local_tempfile(fileext = ".rds")
  saveRDS(data.frame(address = factor(c("Aurora", "Denver"))), path)
  out <- geo(path)
  expect_equal(as.character(calls$street), c("Aurora", "Denver"))
  expect_equal(out$latitude, c(aurora[1], denver[1]))
})

test_that("a zero-row file returns zero rows with the coordinate columns and no call", {
  calls <- new.env()
  mock_lookup(tbl, calls)
  path <- withr::local_tempfile(fileext = ".rds")
  saveRDS(data.frame(address = character(0)), path)
  out <- geo(path)
  expect_equal(nrow(out), 0L)
  expect_true(all(c("latitude", "longitude") %in% names(out)))
  expect_null(calls$n)
})

test_that("original columns survive in order and no geo_* columns leak", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Denver", "Aurora"),
                      extra = data.frame(npi = c("1", "2"), state = c("CO", "CO"))))
  expect_equal(names(out), c("address", "id", "npi", "state", "latitude", "longitude"))
  expect_equal(out$npi, c("1", "2"))
  expect_equal(out$state, c("CO", "CO"))
})

test_that("CSV input maps identically to RDS input", {
  mock_lookup(tbl)
  out <- geo(geo_file(c("Aurora", "Boulder"), ext = "csv"))
  expect_equal(out$latitude, c(aurora[1], boulder[1]))
  expect_equal(out$longitude, c(aurora[2], boulder[2]))
})

test_that("default benchmark pairs with the Census2020_Current vintage; quiet maps to verbose", {
  cap <- new.env()
  local_mocked_bindings(mysterycall_geocode_address = function(data, ...) {
    cap$args <- list(...)
    data$geo_lat <- 1; data$geo_long <- 2; data
  })
  suppressMessages(mysterymaps_geocode(geo_file("Denver"), quiet = FALSE))
  expect_equal(cap$args$benchmark, "Public_AR_Current")
  expect_equal(cap$args$vintage, "Census2020_Current")
  expect_true(cap$args$verbose)
})

test_that("missing address column and missing file are refused before any call", {
  calls <- new.env()
  mock_lookup(tbl, calls)
  path <- withr::local_tempfile(fileext = ".rds")
  saveRDS(data.frame(addr = "Denver"), path)
  expect_error(geo(path), "must have a column named 'address'")
  expect_error(geo(tempfile(fileext = ".rds")), "Input file not found")
  expect_null(calls$n)
})
