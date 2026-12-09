# Adversarial value tests for mysterymaps_map_acceptance_rate(). Assertions
# read the rate_pct that lands on each state's polygons.

mar <- function(region, rate, ...) {
  df <- data.frame(region = region, rate = rate, stringsAsFactors = FALSE)
  suppressWarnings(mysterymaps_map_acceptance_rate(df, "region", "rate", ...))
}
pct_of <- function(p, region) {
  r <- unique(p$data$rate_pct[p$data$region == region])
  expect_length(r, 1L)
  r
}

test_that("every spelling of DC maps to the DC polygon", {
  for (v in c("DC", "dc", " DC ", "D.C.", "District of Columbia",
              "DISTRICT OF COLUMBIA")) {
    p <- mar(c(v, "CO"), c(0.5, 0.2))
    expect_equal(pct_of(p, "district of columbia"), 50, info = v)
    expect_equal(pct_of(p, "colorado"), 20, info = v)
  }
})

test_that("rate is scaled by exactly 100, zero stays zero, unlisted stays NA", {
  p <- mar(c("CO", "NY", "TX"), c(0.123, 0, 1))
  expect_equal(pct_of(p, "colorado"), 12.3)
  expect_equal(pct_of(p, "new york"), 0)
  expect_equal(pct_of(p, "texas"), 100)
  expect_true(is.na(pct_of(p, "maine")))
  expect_true(is.na(pct_of(p, "district of columbia")))
})

test_that("mixed case and formats in one column each map correctly", {
  p <- mar(c("co", "Texas", "NEW YORK", "ca"), c(0.1, 0.2, 0.3, 0.4))
  expect_equal(pct_of(p, "colorado"), 10)
  expect_equal(pct_of(p, "texas"), 20)
  expect_equal(pct_of(p, "new york"), 30)
  expect_equal(pct_of(p, "california"), 40)
})

test_that("misspelled or non-state values error and name the offender", {
  for (bad in c("Colorad", "Nw York", "Washington DC", "ZZ", "11")) {
    err <- tryCatch(mar(c("CO", bad), c(0.1, 0.2)), error = conditionMessage)
    expect_match(err, "not recognisable US states", info = bad)
    expect_match(err, bad, fixed = TRUE, info = bad)
  }
})

test_that("Puerto Rico, territories, Alaska and Hawaii warn by name", {
  expected <- c(PR = "puerto rico", GU = "guam", VI = "u.s. virgin islands",
                AS = "american samoa", MP = "northern mariana islands",
                AK = "alaska", HI = "hawaii")
  for (ab in names(expected)) {
    df <- data.frame(region = c(ab, "CO"), rate = c(0.9, 0.3))
    expect_warning(mysterymaps_map_acceptance_rate(df, "region", "rate"),
                   expected[[ab]], fixed = TRUE)
    p <- mar(c(ab, "CO"), c(0.9, 0.3))
    expect_equal(pct_of(p, "colorado"), 30, info = ab)
  }
})

test_that("duplicate states are refused, including cross-format duplicates", {
  expect_error(mar(c("CO", "CO"), c(0.1, 0.2)), "more than one row")
  expect_error(mar(c("CO", "Colorado"), c(0.1, 0.2)), "colorado")
  expect_error(mar(c("dc", "District of Columbia", "NY"), c(0.1, 0.2, 0.3)),
               "district of columbia")
  err <- tryCatch(mar(c("CO", "co", "TX", "Texas", "NY"), rep(0.1, 5)),
                  error = conditionMessage)
  expect_match(err, "^2 state")
  expect_match(err, "colorado")
  expect_match(err, "texas")
  expect_false(grepl("new york", err))
})

test_that("the polygon table keeps its exact size (no vertex duplication)", {
  n <- nrow(ggplot2::map_data("state"))
  expect_equal(nrow(mar(c("CO", "DC", "TX"), c(0.1, 0.2, 0.3))$data), n)
  expect_equal(nrow(mar("CO", 0.5)$data), n)
})

test_that("NA regions are ignored; NA rates leave that state unfilled", {
  p <- mar(c(NA, "CO", "NY"), c(0.9, 0.4, NA))
  expect_equal(pct_of(p, "colorado"), 40)
  expect_true(is.na(pct_of(p, "new york")))
  p2 <- mar(c("", "CO"), c(0.9, 0.4))
  expect_equal(pct_of(p2, "colorado"), 40)
})

test_that("zero-row input is refused instead of drawing an empty map", {
  expect_error(mar(character(0), numeric(0)), "no rows")
})

test_that("a factor region column behaves like character", {
  df <- data.frame(region = factor(c("dc", "CO")), rate = c(0.5, 0.25))
  p <- mysterymaps_map_acceptance_rate(df, "region", "rate")
  expect_equal(pct_of(p, "district of columbia"), 50)
  expect_equal(pct_of(p, "colorado"), 25)
})

test_that("character, factor and logical rate columns are refused by name", {
  for (r in list(c("0.5", "0.2"), factor(c("0.5", "0.2")), c(TRUE, FALSE))) {
    df <- data.frame(region = c("CO", "NY"), rate = r)
    expect_error(mysterymaps_map_acceptance_rate(df, "region", "rate"),
                 "Column 'rate' must be numeric")
  }
})

test_that("bad column arguments error clearly", {
  df <- data.frame(region = "CO", rate = 0.5)
  expect_error(mysterymaps_map_acceptance_rate(df, "nope", "rate"), "Column 'nope' not found")
  expect_error(mysterymaps_map_acceptance_rate(df, "region", "nope"), "Column 'nope' not found")
  expect_error(mysterymaps_map_acceptance_rate(df, NULL, "rate"), "region_col")
  expect_error(mysterymaps_map_acceptance_rate(df, c("region", "rate"), "rate"), "region_col")
  expect_error(mysterymaps_map_acceptance_rate(df, "region", 2), "rate_col")
  expect_error(mysterymaps_map_acceptance_rate("CO", "region", "rate"), "must be a data frame")
  expect_error(mysterymaps_map_acceptance_rate(df, "region", "rate", region_type = "hrr"),
               "HRR maps require an sf object")
})
