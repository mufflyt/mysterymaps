# Small-denominator suppression in rate maps. Synthetic data only.

fill_scale <- function(p) p$scales$get_scales("fill")

reliable_counties <- function(n_tiny = 0L, tiny_num = 1, tiny_den = 50) {
  n <- 12L + n_tiny
  cc <- mm_counties(n = n)
  cc$num <- c(c(0, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144), rep(tiny_num, n_tiny))
  cc$den <- c(rep(1e5, 12), rep(tiny_den, n_tiny))
  cc
}

rcm <- function(cc, ...) {
  mysterymaps_rate_choropleth_map(cc, "num", "den", "Providers", "People", ...)
}

test_that("Jenks class labels do not move when extreme tiny-denominator polygons are added", {
  skip_if_not_installed("ggplot2")
  base <- fill_scale(rcm(reliable_counties()))$labels
  # 1 / 50 * 1e5 = 2000 per 100k, far above every reliable rate (max 144).
  noisy <- fill_scale(rcm(reliable_counties(n_tiny = 3)))$labels
  expect_identical(noisy[seq_along(base)], base)
  expect_identical(noisy[[length(noisy)]], "Suppressed (n < 1,000)")
  expect_length(noisy, length(base) + 1L)
})

test_that("without suppression the same tiny polygons DO move the breaks (the test has teeth)", {
  skip_if_not_installed("ggplot2")
  base <- fill_scale(rcm(reliable_counties(), min_denominator = 0))$labels
  noisy <- fill_scale(rcm(reliable_counties(n_tiny = 3), min_denominator = 0))$labels
  expect_false(identical(noisy, base))
})

test_that("suppressed polygons are drawn in suppressed_color and counted under that legend key", {
  skip_if_not_installed("ggplot2")
  p <- rcm(reliable_counties(n_tiny = 3), suppressed_color = "#123456")
  d <- p$layers[[1]]$data
  expect_equal(sum(d$.mm_fill_color == "#123456"), 3L)
  expect_true("#123456" %in% fill_scale(p)$breaks)
  # The real rate is kept in .mm_rate; only its classification is withheld.
  expect_equal(d$.mm_rate[13], 2000)
})

test_that("zero denominator stays 'No data', not suppressed", {
  skip_if_not_installed("ggplot2")
  cc <- reliable_counties(n_tiny = 2)
  cc$den[13] <- 0
  p <- rcm(cc)
  d <- p$layers[[1]]$data
  expect_false(d$.mm_suppressed[13])
  expect_true(d$.mm_suppressed[14])
  expect_true(all(c("No data", "Suppressed (n < 1,000)") %in% fill_scale(p)$labels))
})

test_that("denominator exactly at the floor is kept (floor is n < k)", {
  skip_if_not_installed("ggplot2")
  cc <- reliable_counties(n_tiny = 1, tiny_den = 1000)
  expect_false(any(rcm(cc)$layers[[1]]$data$.mm_suppressed))
})

test_that("all polygons suppressed is an error naming min_denominator", {
  skip_if_not_installed("ggplot2")
  cc <- reliable_counties()
  cc$den <- rep(10, 12)
  expect_error(rcm(cc), "min_denominator = 1,000")
  expect_s3_class(rcm(cc, min_denominator = 0), "ggplot")
})

test_that("hostile min_denominator values are rejected", {
  skip_if_not_installed("ggplot2")
  cc <- reliable_counties()
  expect_error(rcm(cc, min_denominator = -1))
  expect_error(rcm(cc, min_denominator = NA_real_))
  expect_error(rcm(cc, min_denominator = Inf))
  expect_error(rcm(cc, min_denominator = "20"))
})

# ---- mysterymaps_map_acceptance_rate --------------------------------------

skip_unless_state_map <- function() {
  skip_if_not_installed("ggplot2")
  skip_if_not_installed("maps")
  skip_if_not_installed("mapproj")
}

states_df <- function() {
  data.frame(state = c("Colorado", "Texas", "Ohio", "Utah", "Iowa", "Maine",
                       "Idaho", "Kansas"),
             rate = c(0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75),
             n = c(50, 60, 70, 80, 90, 100, 110, 120))
}

test_that("n_col is required, must exist, be numeric and non-negative", {
  skip_unless_state_map()
  df <- states_df()
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate"), "`n_col` is required")
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "calls"),
               "'calls' \\(n_col\\) not found")
  df$n_chr <- as.character(df$n)
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n_chr"),
               "must be numeric")
  df$n[1] <- -3
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n"),
               "negative")
})

test_that("zero_aware breaks do not move when a tiny-n state with an extreme rate is added", {
  skip_unless_state_map()
  base <- fill_scale(mysterymaps_map_acceptance_rate(
    states_df(), "state", "rate", n_col = "n", zero_aware = TRUE))$labels
  noisy_df <- rbind(states_df(), data.frame(state = "Nevada", rate = 1, n = 2))
  noisy <- fill_scale(mysterymaps_map_acceptance_rate(
    noisy_df, "state", "rate", n_col = "n", zero_aware = TRUE))$labels
  expect_identical(noisy[seq_along(base)], base)
  expect_identical(noisy[[length(noisy)]], "Suppressed (n < 20)")
})

test_that("continuous scale: tiny-n state is NA on the gradient and gets its own legend key", {
  skip_unless_state_map()
  df <- rbind(states_df(), data.frame(state = "Nevada", rate = 1, n = 2))
  p <- mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n")
  nv <- p$data[p$data$region == "nevada", ]
  expect_true(all(is.na(nv$rate_pct)))
  expect_equal(max(p$data$rate_pct, na.rm = TRUE), 75)
  # ggplot_build() under coord_map() is too slow for a unit test; check the
  # legend's source instead: the suppressed layer and its manual colour key.
  expect_identical(unique(p$layers[[2]]$data$.mm_supp_lab), "Suppressed (n < 20)")
  expect_identical(unique(p$layers[[2]]$data$region), "nevada")
  expect_false(is.null(p$scales$get_scales("colour")))
})

test_that("n of 0 or NA is undefined (no data), not suppressed", {
  skip_unless_state_map()
  df <- states_df()
  df$n[1:2] <- c(0, NA)
  p <- mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n")
  expect_true(all(is.na(p$data$rate_pct[p$data$region %in% c("colorado", "texas")])))
  expect_false(any(p$data$suppressed))
  expect_null(p$scales$get_scales("colour"))
})

test_that("every state suppressed is an error in both modes; min_n = 0 disables", {
  skip_unless_state_map()
  df <- states_df()
  df$n <- rep(5, nrow(df))
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n"),
               "suppressed")
  expect_error(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n",
                                               zero_aware = TRUE), "suppressed")
  expect_s3_class(mysterymaps_map_acceptance_rate(df, "state", "rate", n_col = "n",
                                                  min_n = 0), "ggplot")
})

# ---- mysterymaps_hex_bin_rate ---------------------------------------------

test_that("hex: suppressed flags positive-but-small cells, not zero-denominator ones", {
  skip_if_not_installed("sf")
  boundary_sf <- sf::st_sf(geometry = sf::st_sfc(
    sf::st_polygon(list(cbind(c(-100, -97, -97, -100, -100), c(39, 39, 42, 42, 39)))),
    crs = 4326))
  points_sf <- sf::st_as_sf(data.frame(lon = -99.1, lat = 40.1),
                            coords = c("lon", "lat"), crs = 4326)
  denominator_sf <- sf::st_sf(
    population = 10000,
    geometry = sf::st_sfc(
      sf::st_polygon(list(cbind(c(-100, -98.5, -98.5, -100, -100), c(39, 39, 42, 42, 39)))),
      crs = 4326))
  out <- suppressWarnings(mysterymaps_hex_bin_rate(
    boundary_sf, points_sf, denominator_sf, "population", cellsize = 0.5))
  expect_true(any(out$suppressed))
  expect_false(any(out$suppressed[out$denominator == 0]))
  expect_true(all(is.na(out$rate[out$suppressed])))
  expect_true(all(out$suppressed == (out$denominator > 0 & out$denominator < 1000)))
})
