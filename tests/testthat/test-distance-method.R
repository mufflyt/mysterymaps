testthat::local_edition(3)

tag <- function(x, method) {
  attr(x, "distance_method") <- method
  x
}

flow_fixture <- function(method = NULL) {
  routes <- sf::st_sf(
    minutes = c(12, 45),
    geometry = sf::st_sfc(
      sf::st_linestring(rbind(c(-99, 40), c(-98, 40.5))),
      sf::st_linestring(rbind(c(-98, 41), c(-97, 41.2))), crs = 4326))
  if (!is.null(method)) routes$minutes <- tag(routes$minutes, method)
  routes
}
flow_basemap <- function() {
  sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(
    cbind(c(-100, -96, -96, -100, -100), c(39, 39, 43, 43, 39)))), crs = 4326))
}
legend_name <- function(p, aes) p$scales$get_scales(aes)$name

test_that("each method gets its own label and default unit", {
  expect_identical(mysterymaps_distance_label(tag(1, "straight_line")),
                   "Straight-line distance (miles)")
  expect_identical(mysterymaps_distance_label(tag(1, "drive_time")),
                   "Drive time (minutes)")
  expect_identical(mysterymaps_distance_label(tag(1, "drive_distance")),
                   "Drive distance (miles)")
  expect_identical(mysterymaps_distance_label(tag(1, "straight_line"), unit = "km"),
                   "Straight-line distance (km)")
})

test_that("an untagged or mistagged vector is refused, not guessed", {
  expect_error(mysterymaps_distance_label(c(1, 2)), "no \"distance_method\"")
  expect_error(mysterymaps_distance_label(tag(1, "crow_flies")), "must be one of")
  expect_error(mysterymaps_distance_label(tag(1, c("drive_time", "straight_line"))),
               "must be one of")
  expect_error(mysterymaps_distance_label(tag(1, NA_character_)), "must be one of")
  expect_error(mysterymaps_distance_label(tag(1, 1)), "must be one of")
  expect_error(mysterymaps_distance_label(tag(1, "drive_time"), unit = ""))
})

test_that("flow map prints the tagged method in the legend title", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggplot2")
  p <- mysterymaps_flow_map(flow_fixture("drive_time"), flow_basemap(), "minutes")
  expect_identical(legend_name(p, "colour"), "Drive time (minutes)")
})

test_that("flow map keeps the caller's title for an untagged column", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggplot2")
  p <- mysterymaps_flow_map(flow_fixture(), flow_basemap(), "minutes",
                            time_label = "My label")
  expect_identical(legend_name(p, "colour"), "My label")
})

test_that("flow map refuses to label a straight-line column as drive time", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggplot2")
  expect_error(
    mysterymaps_flow_map(flow_fixture("straight_line"), flow_basemap(), "minutes"),
    "labels this column as drive_time.*\"straight_line\"")
  expect_error(
    mysterymaps_flow_map(flow_fixture("drive_distance"), flow_basemap(), "minutes"),
    "\"drive_distance\"")
})

cartogram_fixture <- function(time_method = NULL, dist_method = NULL) {
  counties <- mm_counties(n = 4, rate = c(0, 0, 0, 0))
  counties$hub_lon <- -97.5
  counties$hub_lat <- 40.5
  counties$time_min <- c(10, 20, 30, 60)
  counties$straight_miles <- c(9.6, 19.2, 28.8, 40)
  counties$id <- seq_len(4)
  if (!is.null(time_method)) counties$time_min <- tag(counties$time_min, time_method)
  if (!is.null(dist_method)) {
    counties$straight_miles <- tag(counties$straight_miles, dist_method)
  }
  counties
}
run_cartogram <- function(x) {
  mysterymaps_cartogram_map(x, hub_id_var = "id", hub_lon_var = "hub_lon",
                            hub_lat_var = "hub_lat", time_var = "time_min",
                            straight_distance_var = "straight_miles")
}

test_that("cartogram legend comes from the drive-time tag", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggplot2")
  p <- run_cartogram(cartogram_fixture("drive_time", "straight_line"))
  expect_identical(legend_name(p, "fill"), "Drive time (minutes)")
  p0 <- run_cartogram(cartogram_fixture())
  expect_identical(legend_name(p0, "fill"),
                   "Real Drive Time to Nearest Provider (Minutes)")
})

test_that("cartogram refuses swapped or wrong distance tags", {
  skip_if_not_installed("sf")
  skip_if_not_installed("ggplot2")
  expect_error(run_cartogram(cartogram_fixture("straight_line")),
               "labels this column as drive_time")
  expect_error(run_cartogram(cartogram_fixture(dist_method = "drive_time")),
               "labels this column as straight_line")
})
