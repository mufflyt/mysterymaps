testthat::local_edition(3)

# Synthetic coordinates only; no addresses or network.
qc_fixture <- function() {
  data.frame(
    id = c("a1", "a2", "a3", "a4", "a5", "a6", "a7", "a8"),
    state = c("CO", "CO", "AK", "HI", "GU", "CO", "PR", NA),
    lat = c(39.74, NA, 61.22, 21.31, 13.47, 39.74, 18.47, 51.5),
    long = c(-104.99, NA, -149.90, -157.86, 144.75, 104.99, -66.11, -0.12),
    stringsAsFactors = FALSE)
}
reasons <- function(qc, id) qc$ledger$reason[qc$ledger$id == id]

test_that("AK, HI, Guam and Puerto Rico are inside the US box", {
  qc <- mysterymaps_geocode_qc(qc_fixture(), "id")
  for (i in c("a1", "a3", "a4", "a5", "a7")) expect_length(reasons(qc, i), 0L)
})

test_that("each failure gets the right reason", {
  qc <- mysterymaps_geocode_qc(qc_fixture(), "id")
  expect_identical(reasons(qc, "a2"), "missing_coordinates")
  expect_identical(reasons(qc, "a6"), "swapped_lat_long")  # dropped minus sign
  expect_identical(reasons(qc, "a8"), "outside_bbox")       # London
})

test_that("lat/long columns swapped wholesale are flagged as swapped", {
  g <- data.frame(id = c("x", "y"), lat = c(-104.99, 61.22), long = c(39.74, -149.9))
  qc <- mysterymaps_geocode_qc(g, "id")
  expect_identical(reasons(qc, "x"), "swapped_lat_long")
  g2 <- data.frame(id = "z", lat = 21.31, long = -157.86)
  g2[c("lat", "long")] <- g2[c("long", "lat")]
  expect_identical(reasons(mysterymaps_geocode_qc(g2, "id"), "z"), "swapped_lat_long")
})

test_that("Aleutian points east of 180 are US, not swapped", {
  g <- data.frame(id = "attu", lat = 52.9, long = 173.1)
  expect_identical(nrow(mysterymaps_geocode_qc(g, "id")$ledger), 0L)
})

test_that("match rate is reported overall and by state, missing state kept", {
  qc <- mysterymaps_geocode_qc(qc_fixture(), "id", state_col = "state")
  s <- qc$summary
  expect_identical(s$group[1], "ALL")
  expect_equal(s$match_rate[1], 7 / 8)
  expect_equal(s$match_rate[s$group == "CO"], 2 / 3)
  expect_identical(s$n[s$group == "(missing state)"], 1L)
  expect_identical(sum(s$n[-1]), 8L)
})

test_that("a coordinate shared by many distinct ids is a centroid fallback", {
  g <- data.frame(id = c(paste0("c", 1:6), "solo"),
                  lat = c(rep(39.5, 6), 40.1), long = c(rep(-105, 6), -104.5))
  qc <- mysterymaps_geocode_qc(g, "id", max_shared = 5L)
  expect_setequal(qc$ledger$id[qc$ledger$reason == "shared_coordinates"],
                  paste0("c", 1:6))
  # Repeats of one id are one address, not many.
  g2 <- data.frame(id = rep("same", 9), lat = 39.5, long = -105)
  expect_identical(nrow(mysterymaps_geocode_qc(g2, "id")$ledger), 0L)
  expect_identical(
    nrow(mysterymaps_geocode_qc(g, "id", max_shared = 6L)$ledger), 0L)
})

test_that("low scores are flagged only when a score column is given", {
  g <- data.frame(id = c("p", "q", "r"), lat = 39.7, long = -104.9,
                  score = c(95, 60, NA))
  qc <- mysterymaps_geocode_qc(g, "id", score_col = "score", min_score = 80)
  expect_identical(qc$ledger$id[qc$ledger$reason == "low_score"], "q")
  expect_identical(qc$summary$n_low_score, 1L)
  expect_error(mysterymaps_geocode_qc(g, "id", score_col = "score"), "min_score")
})

test_that("bad inputs are refused", {
  g <- qc_fixture()
  expect_error(mysterymaps_geocode_qc(g, "nope"))
  g$lat <- as.character(g$lat)
  expect_error(mysterymaps_geocode_qc(g, "id"), "lat")
  expect_error(mysterymaps_geocode_qc(qc_fixture(), "id", bbox = c(1, 2, 0, 3)),
               "xmin < xmax")
  expect_error(mysterymaps_geocode_qc(qc_fixture(), "id", bbox = "conus"))
})

test_that("a custom bbox replaces the US boxes", {
  qc <- mysterymaps_geocode_qc(qc_fixture(), "id", bbox = c(-110, 35, -100, 42))
  expect_true("outside_bbox" %in% reasons(qc, "a3"))
  expect_length(reasons(qc, "a1"), 0L)
})

test_that("an all-clean or empty table gives an empty ledger, not an error", {
  qc <- mysterymaps_geocode_qc(qc_fixture()[1, ], "id")
  expect_identical(nrow(qc$ledger), 0L)
  qc0 <- mysterymaps_geocode_qc(qc_fixture()[0, ], "id")
  expect_identical(qc0$summary$n, 0L)
  expect_true(is.na(qc0$summary$match_rate))
})

# mysterymaps_geocode() integration, mocked at the mysterycall import.
geocode_with <- function(lat, lon, ...) {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "addr.csv")
  utils::write.csv(data.frame(address = paste("addr", seq_along(lat))), path,
                   row.names = FALSE)
  local_mocked_bindings(
    mysterycall_geocode_address = function(data, ...) {
      data$geo_lat <- lat
      data$geo_long <- lon
      data
    })
  mysterymaps_geocode(path, notify = FALSE, quiet = TRUE, ...)
}

test_that("geocode attaches the QC report and keeps unmatched rows", {
  out <- geocode_with(c(39.7, NA, 40.1), c(-104.9, NA, -105.2), min_match_rate = 0.5)
  expect_identical(nrow(out), 3L)
  qc <- attr(out, "geocode_qc")
  expect_equal(qc$summary$match_rate, 2 / 3)
  expect_identical(qc$ledger$id, "addr 2")
})

test_that("geocode warns below min_match_rate even when quiet", {
  expect_warning(geocode_with(c(39.7, NA, NA), c(-104.9, NA, NA)),
                 "1/3 unique addresses geocoded")
  expect_no_warning(geocode_with(c(39.7, 39.8), c(-104.9, -104.8)))
  expect_error(geocode_with(39.7, -104.9, min_match_rate = 2))
})
