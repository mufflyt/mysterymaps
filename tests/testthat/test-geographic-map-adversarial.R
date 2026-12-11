# Adversarial value tests for mysterymaps_geographic_map(). Every assertion
# checks the per-state rate that actually lands on the polygons, not merely
# that a plot came back.

gm <- function(state, outcome, ...) {
  df <- data.frame(state = state, outcome = outcome, stringsAsFactors = FALSE)
  suppressWarnings(mysterymaps_geographic_map(df, "state", "outcome",
                                              low_states_warn = 0L, ...))
}
# The single rate drawn on a state's polygons (NA when the state is unfilled).
rate_of <- function(g, region) {
  r <- unique(g$data$rate[g$data$region == region])
  expect_length(r, 1L)
  r
}
n_poly_rows <- function() nrow(ggplot2::map_data("state"))

# --- District of Columbia ---------------------------------------------------

test_that("every spelling of DC lands on the DC polygon with its own rate", {
  variants <- c("DC", "dc", "Dc", " DC ", "D.C.", "District of Columbia",
                "district of columbia", "DISTRICT OF COLUMBIA")
  for (v in variants) {
    g <- gm(c(v, "CO"), c(0.75, 0.25))
    expect_equal(rate_of(g, "district of columbia"), 0.75, info = v)
    expect_equal(rate_of(g, "colorado"), 0.25, info = v)
  }
})

test_that("DC binary outcomes aggregate to the exact mean", {
  g <- gm(c("DC", "DC", "DC", "NY"), c(1, 1, 0, 1))
  expect_equal(rate_of(g, "district of columbia"), 2 / 3)
  expect_equal(rate_of(g, "new york"), 1)
})

test_that("DC alone (no other state) still renders", {
  g <- gm("DC", 0.4)
  expect_equal(rate_of(g, "district of columbia"), 0.4)
  expect_true(is.na(rate_of(g, "virginia")))
})

# --- Mixed formats, case, whitespace ---------------------------------------

test_that("abbreviation, full name and lowercase of one state pool together", {
  g <- gm(c("CO", "Colorado", "co", "COLORADO", " Colorado "), c(1, 0, 1, 1, 0))
  expect_equal(rate_of(g, "colorado"), 3 / 5)
})

test_that("row order does not change any state's rate", {
  s <- c("TX", "Texas", "ca", "California")
  o <- c(0.2, 0.4, 0.6, 0.8)
  g1 <- gm(s, o)
  g2 <- gm(rev(s), rev(o))
  expect_equal(rate_of(g1, "texas"), 0.3)
  expect_equal(rate_of(g2, "texas"), 0.3)
  expect_equal(rate_of(g1, "california"), 0.7)
  expect_equal(rate_of(g2, "california"), 0.7)
})

test_that("states with no rows stay unfilled (NA), not zero", {
  g <- gm(c("CO", "NY"), c(0, 1))
  expect_equal(rate_of(g, "colorado"), 0)
  expect_true(is.na(rate_of(g, "texas")))
  expect_true(is.na(rate_of(g, "maine")))
})

# --- Misspelled / non-state values -----------------------------------------

test_that("misspelled or non-state values error and name the offender", {
  for (bad in c("Colorad", "Texs", "Calif", "Washington DC", "XX", "08", "USA")) {
    expect_error(gm(c("CO", bad), c(1, 0)), "not recognisable US states",
                 info = bad)
    err <- tryCatch(gm(c("CO", bad), c(1, 0)), error = conditionMessage)
    expect_match(err, bad, fixed = TRUE, info = bad)
  }
})

# --- Puerto Rico and territories -------------------------------------------

test_that("Puerto Rico and each territory warn by name and do not touch other states", {
  terr <- c(PR = "puerto rico", GU = "guam", VI = "u.s. virgin islands",
            AS = "american samoa", MP = "northern mariana islands")
  for (ab in names(terr)) {
    df <- data.frame(state = c(ab, "CO"), outcome = c(1, 0.5))
    expect_warning(mysterymaps_geographic_map(df, "state", "outcome",
                                              low_states_warn = 0L),
                   terr[[ab]], fixed = TRUE)
    g <- gm(c(ab, "CO"), c(1, 0.5))
    expect_equal(rate_of(g, "colorado"), 0.5, info = ab)
    expect_false(terr[[ab]] %in% g$data$region, info = ab)
  }
})

# --- Alaska / Hawaii toggle -------------------------------------------------

test_that("include_alaska_hawaii = FALSE filters every AK/HI spelling silently", {
  df <- data.frame(state = c("AK", " AK ", "alaska", "Hi", "HAWAII", "CO"),
                   outcome = c(1, 1, 1, 1, 1, 0.2))
  expect_no_warning(mysterymaps_geographic_map(df, "state", "outcome",
                                               low_states_warn = 0L))
  g <- mysterymaps_geographic_map(df, "state", "outcome", low_states_warn = 0L)
  expect_equal(rate_of(g, "colorado"), 0.2)
  expect_false(any(c("alaska", "hawaii") %in% g$data$region))
})

test_that("include_alaska_hawaii = TRUE keeps them, then warns they cannot be drawn", {
  df <- data.frame(state = c("AK", "CO"), outcome = c(1, 0.2))
  expect_warning(mysterymaps_geographic_map(df, "state", "outcome",
                                            include_alaska_hawaii = TRUE,
                                            low_states_warn = 0L),
                 "alaska")
})

# --- NA, empty, zero-length -------------------------------------------------

test_that("NA states are ignored and do not shift other rates", {
  g <- gm(c(NA, "CO", NA, "CO"), c(1, 0, 1, 1))
  expect_equal(rate_of(g, "colorado"), 0.5)
})

test_that("NA outcomes are dropped from the mean, not treated as zero", {
  g <- gm(c("CO", "CO", "CO"), c(1, NA, 0))
  expect_equal(rate_of(g, "colorado"), 0.5)
})

test_that("blank state strings are missing, not garbage", {
  g <- gm(c("", "   ", "CO"), c(1, 1, 0.3))
  expect_equal(rate_of(g, "colorado"), 0.3)
})

test_that("zero-length, all-NA state, and all-NA outcome input all error", {
  expect_error(gm(character(0), numeric(0)), "No non-missing values found in `state_col`")
  expect_error(gm(c(NA, NA), c(1, 0)), "No non-missing values found in `state_col`")
  expect_error(gm(c("CO", "NY"), c(NA_real_, NA_real_)),
               "No non-missing values found in `outcome_col`")
})

# --- Factors and wrong types ------------------------------------------------

test_that("a factor state column behaves exactly like character", {
  df <- data.frame(state = factor(c("DC", "co", "Colorado")),
                   outcome = c(1, 0, 1))
  g <- suppressWarnings(mysterymaps_geographic_map(df, "state", "outcome",
                                                   low_states_warn = 0L))
  expect_equal(rate_of(g, "district of columbia"), 1)
  expect_equal(rate_of(g, "colorado"), 0.5)
})

test_that("non-numeric outcome columns error naming the column", {
  for (o in list(c("1", "0"), factor(c("1", "0")), c(TRUE, FALSE))) {
    df <- data.frame(state = c("CO", "NY"), outcome = o)
    expect_error(mysterymaps_geographic_map(df, "state", "outcome"),
                 "Column 'outcome' must be numeric")
  }
})

test_that("bad column arguments error with a clear message", {
  df <- data.frame(state = "CO", outcome = 1)
  expect_error(mysterymaps_geographic_map(df, "nope", "outcome"), "Column 'nope' not found")
  expect_error(mysterymaps_geographic_map(df, "state", "nope"), "Column 'nope' not found")
  expect_error(mysterymaps_geographic_map(df, 1, "outcome"), "single character string")
  expect_error(mysterymaps_geographic_map(df, c("state", "x"), "outcome"),
               "single character string")
  expect_error(mysterymaps_geographic_map(list(state = "CO"), "state", "outcome"),
               "must be a data frame")
})

# --- Duplicated rows and polygon integrity ----------------------------------

test_that("duplicating every row leaves every rate unchanged", {
  s <- c("CO", "NY", "DC", "TX")
  o <- c(1, 0, 1, 0.5)
  g1 <- gm(s, o)
  g2 <- gm(rep(s, 3), rep(o, 3))
  for (r in c("colorado", "new york", "district of columbia", "texas")) {
    expect_equal(rate_of(g2, r), rate_of(g1, r), info = r)
  }
})

test_that("the polygon table is never duplicated or truncated by the join", {
  expect_equal(nrow(gm(c("CO", "Colorado", "DC"), c(1, 0, 1))$data), n_poly_rows())
  expect_equal(nrow(gm(rep("CO", 50), rep(1, 50))$data), n_poly_rows())
})

test_that("low_states_warn names exactly the thin states", {
  df <- data.frame(state = c(rep("CO", 5), "NY", "DC"), outcome = 1)
  w <- tryCatch(mysterymaps_geographic_map(df, "state", "outcome",
                                           low_states_warn = 5L),
                warning = conditionMessage)
  expect_match(w, "new york")
  expect_match(w, "district of columbia")
  expect_false(grepl("colorado", w))
})
