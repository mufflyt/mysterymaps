.MM_DISTANCE_METHODS <- c(straight_line = "Straight-line distance",
                          drive_time = "Drive time",
                          drive_distance = "Drive distance")
.MM_DISTANCE_UNITS <- c(straight_line = "miles", drive_time = "minutes",
                        drive_distance = "miles")

#' Legend title for a distance or travel-time column
#'
#' @description
#' Reads `attr(x, "distance_method")` and returns the legend title that says
#' how the value was measured, e.g. `"Straight-line distance (miles)"` or
#' `"Drive time (minutes)"`. A straight-line distance and a routed drive time
#' are not interchangeable, so a map legend must say which one it shows.
#'
#' @param x A vector (typically a data frame column) carrying
#'   `attr(x, "distance_method")`, one of `"straight_line"`, `"drive_time"`
#'   or `"drive_distance"`.
#' @param unit `character(1)` or `NULL`: unit shown in parentheses. `NULL`
#'   (default) uses `"miles"` for distances and `"minutes"` for drive time.
#'
#' @return `character(1)`, the legend title.
#' @family mapping
#' @export
#' @examples
#' d <- c(12, 30)
#' attr(d, "distance_method") <- "straight_line"
#' mysterymaps_distance_label(d)
mysterymaps_distance_label <- function(x, unit = NULL) {
  method <- mm_distance_method(x)
  if (is.null(method)) {
    stop("mysterymaps_distance_label(): `x` has no \"distance_method\" ",
         "attribute; set it to one of ",
         paste(names(.MM_DISTANCE_METHODS), collapse = ", "), ".", call. = FALSE)
  }
  checkmate::assert_string(unit, min.chars = 1L, null.ok = TRUE)
  sprintf("%s (%s)", .MM_DISTANCE_METHODS[[method]],
          unit %||% .MM_DISTANCE_UNITS[[method]])
}

# NULL when untagged; errors on a tag outside the three known methods.
mm_distance_method <- function(x) {
  method <- attr(x, "distance_method", exact = TRUE)
  if (is.null(method)) return(NULL)
  if (!is.character(method) || length(method) != 1L ||
      !method %in% names(.MM_DISTANCE_METHODS)) {
    stop("\"distance_method\" attribute must be one of ",
         paste(names(.MM_DISTANCE_METHODS), collapse = ", "), "; got ",
         paste(format(method), collapse = ", "), ".", call. = FALSE)
  }
  method
}

# Legend title for a column a map labels as `expected`: errors when the
# column's tag contradicts it, returns `default` when the column is untagged.
mm_distance_legend <- function(x, expected, default, fn) {
  method <- mm_distance_method(x)
  if (is.null(method)) return(default)
  if (!identical(method, expected)) {
    stop(sprintf(paste0(
      "%s(): the map labels this column as %s, but its \"distance_method\" ",
      "attribute is \"%s\". Recompute it as %s or tag it correctly."),
      fn, expected, method, expected), call. = FALSE)
  }
  mysterymaps_distance_label(x)
}
