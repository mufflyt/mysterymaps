#' Choropleth map of appointment acceptance rates by US state
#'
#' @name mysterymaps_map_acceptance_rate
NULL

#' Map appointment acceptance rates by US state (or HRR)
#'
#' Draws a choropleth map of appointment acceptance rates using base-R map
#' data (no external spatial packages required for state-level maps).
#'
#' @param data A data frame with at least two columns: `region_col` and
#'   `rate_col`.
#' @param region_col Character scalar. Name of the column that identifies
#'   regions. For `region_type = "state"` this can be full state names
#'   (e.g. `"Colorado"`) or standard two-letter abbreviations (e.g. `"CO"`),
#'   normalised with [mufflyaccess::standardize_state_name()]. DC is mapped;
#'   Puerto Rico, other territories, Alaska and Hawaii are not on the state
#'   basemap and are dropped with a warning; non-state values are an error.
#'   Each state may appear in only one row (`"CO"` and `"Colorado"` count as
#'   the same state); duplicates are an error. Rows with a missing region are
#'   ignored.
#' @param rate_col Character scalar. Name of a numeric column with acceptance
#'   rates between 0 and 1 (a character or factor column is an error).
#'   Values are multiplied by 100 for display.
#' @param region_type Character scalar. Either `"state"` (default) or `"hrr"`.
#'   `"hrr"` immediately raises an error with instructions to use the sf-based
#'   workflow.
#' @param palette Character scalar. Viridis color-scale option passed to
#'   [ggplot2::scale_fill_viridis_c()]. Default `"viridis"`.
#' @param title Character scalar. Plot title. Default
#'   `"Appointment Acceptance Rate (%)"`.
#' @param legend_title Character scalar. Legend title. Default
#'   `"Acceptance\\nRate (%)"`.
#' @param limits Numeric vector of length 2 or `NULL`. Explicit limits for
#'   the fill scale. `NULL` (default) lets ggplot2 choose.
#' @param na_color Character scalar. Fill color for states with no data.
#'   Default `"grey80"`.
#' @param save_path Character scalar or `NULL`. When not `NULL`, the plot is
#'   written to this path via [mysterycall_save_plot()].
#' @param width Numeric. Width in inches passed to [mysterycall_save_plot()].
#'   Default `10`.
#' @param height Numeric. Height in inches passed to [mysterycall_save_plot()].
#'   Default `7`.
#' @param dpi Integer. Resolution passed to [mysterycall_save_plot()].
#'   Default `300L`.
#' @param zero_aware Logical scalar. Default `FALSE`, which keeps this
#'   function's existing continuous `scale_fill_viridis_c()` behaviour
#'   unchanged. Pass `TRUE` to classify the percentage with
#'   [mysterymaps_jenks_zero_scale()] instead, so a state with a measured 0%
#'   acceptance rate gets `zero_color` rather than the same dark end of the
#'   gradient as a merely low rate -- the same fix already applied to
#'   [mysterymaps_rate_choropleth_map()]. `limits` is ignored in this mode.
#' @param k Integer scalar. Target number of Jenks classes for the positive
#'   rates when `zero_aware = TRUE`. Default `6`.
#' @param digits Integer scalar or `NULL`. Decimal places in the legend's
#'   percentage labels when `zero_aware = TRUE`. Default `0` (whole
#'   percentage points).
#' @param zero_color Character scalar. Fill color for a measured-0% rate
#'   when `zero_aware = TRUE`. Default matches
#'   [mysterymaps_jenks_zero_scale()]'s own.
#'
#' @return A `ggplot` object of class `c("gg", "ggplot")`, returned invisibly.
#'   When `save_path` is not `NULL`, also writes the plot to disk via
#'   [mysterycall_save_plot()].
#'
#' @seealso [mysterycall_save_plot()] to write the result to disk;
#'   [mysterymaps_hrr_maps()] for HRR-level choropleth maps.
#' @family mapping
#' @importFrom mysterycall mysterycall_save_plot
#' @export
#'
#' @examplesIf requireNamespace("maps", quietly = TRUE)
#' set.seed(7)
#' df <- data.frame(
#'   state = c("Colorado", "California", "Texas", "New York", "Florida"),
#'   rate  = c(0.55, 0.72, 0.48, 0.63, 0.81)
#' )
#' mysterymaps_map_acceptance_rate(df, region_col = "state", rate_col = "rate")
#'
#' # zero_aware = TRUE: a measured-0% state gets its own colour, not the dark
#' # end of the same gradient as a merely low rate.
#' zero_df <- data.frame(state = c("Colorado", "California", "Texas"),
#'                       rate = c(0, 0.72, 0.48))
#' mysterymaps_map_acceptance_rate(zero_df, region_col = "state", rate_col = "rate",
#'                                 zero_aware = TRUE)
mysterymaps_map_acceptance_rate <- function(data,
                                             region_col,
                                             rate_col,
                                             region_type  = c("state", "hrr"),
                                             palette      = "viridis",
                                             title        = "Appointment Acceptance Rate (%)",
                                             legend_title = "Acceptance\nRate (%)",
                                             limits       = NULL,
                                             na_color     = "grey80",
                                             save_path    = NULL,
                                             width        = 10,
                                             height       = 7,
                                             dpi          = 300L,
                                             zero_aware   = FALSE,
                                             k            = 6L,
                                             digits       = 0L,
                                             zero_color   = "#e0e0e0") {

  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("Package 'ggplot2' is required for mysterymaps_map_acceptance_rate(). Install with: install.packages('ggplot2')", call. = FALSE)
  }
  region_type <- match.arg(region_type)

  if (!requireNamespace("maps", quietly = TRUE)) {
    stop("Package 'maps' is required for state choropleth maps.", call. = FALSE)
  }
  # coord_map("albers") is resolved by mapproj at RENDER time. Without this the
  # returned ggplot looks fine and blows up later, inside someone else's
  # print() or ggsave(), with an error that names ggplot2 rather than this.
  if (!requireNamespace("mapproj", quietly = TRUE)) {
    stop("Package 'mapproj' is required by coord_map(). ",
         "Install with: install.packages('mapproj')", call. = FALSE)
  }

  # ---- HRR guard -------------------------------------------------------------
  if (region_type == "hrr") {
    stop(
      "HRR maps require an sf object; use map_create_base() and join manually.",
      call. = FALSE
    )
  }

  # ---- Validate data ---------------------------------------------------------
  if (!is.data.frame(data)) {
    stop("`data` must be a data frame.", call. = FALSE)
  }
  checkmate::assert_string(region_col)
  checkmate::assert_string(rate_col)
  if (nrow(data) == 0L) {
    stop("`data` has no rows; there is nothing to map.", call. = FALSE)
  }
  if (!region_col %in% names(data)) {
    stop(sprintf("Column '%s' not found in `data`.", region_col), call. = FALSE)
  }
  if (!rate_col %in% names(data)) {
    stop(sprintf("Column '%s' not found in `data`.", rate_col), call. = FALSE)
  }
  mm_validate_zero_aware_args(zero_aware, k, digits, zero_color)
  if (zero_aware && !is.null(limits)) {
    warning("`limits` is ignored when `zero_aware = TRUE`.", call. = FALSE)
  }

  # ---- Prepare working copy --------------------------------------------------
  work        <- data[, c(region_col, rate_col), drop = FALSE]
  names(work) <- c("region_raw", "rate_raw")

  # ---- Normalise regions to lowercase full names ------------------------------
  # Delegated to the shared SSOT-backed helper: the first-row heuristic that
  # used to live here silently dropped every row that did not match whatever
  # format the first row happened to use, and DC never matched at all.
  work$region_join <- .mm_state_regions_lower(work$region_raw)
  if (!is.numeric(work$rate_raw)) {
    stop(sprintf("Column '%s' must be numeric, not %s.", rate_col,
                 class(work$rate_raw)[[1L]]), call. = FALSE)
  }
  # Two rows for one state ("CO" and "Colorado") would each be merged onto the
  # polygon, doubling its vertices with conflicting fills. Refuse, do not guess.
  dup <- unique(work$region_join[!is.na(work$region_join) &
                                   duplicated(work$region_join)])
  if (length(dup)) {
    stop(sprintf(
      "%d state(s) appear in more than one row (one rate per state expected): %s",
      length(dup), paste(utils::head(dup, 10L), collapse = ", ")), call. = FALSE)
  }
  work$rate_pct    <- work$rate_raw * 100

  # ---- Fetch state map data --------------------------------------------------
  map_df <- ggplot2::map_data("state")

  # ---- Join ------------------------------------------------------------------
  merged <- merge(map_df, work,
                  by.x  = "region",
                  by.y  = "region_join",
                  all.x = TRUE)
  # Restore draw order after merge
  merged <- merged[order(merged$group, merged$order), ]

  # ---- Build plot ------------------------------------------------------------
  if (zero_aware) {
    sc <- mysterymaps_jenks_zero_scale(
      merged$rate_pct, k = k, digits = digits, zero_col = zero_color, na_col = na_color,
      palette = function(kk) viridisLite::viridis(kk, option = palette))
    merged$.mm_fill_color <- sc$color(merged$rate_pct)
    p <- ggplot2::ggplot(merged,
           ggplot2::aes(x = long, y = lat, group = group, fill = .mm_fill_color)) +
      ggplot2::geom_polygon(color = "white", linewidth = 0.2) +
      ggplot2::coord_map("albers", lat0 = 39, lat1 = 45) +
      ggplot2::scale_fill_identity(
        name = legend_title, guide = "legend",
        breaks = sc$leg_cols, labels = sc$leg_labs) +
      ggplot2::theme_void() +
      ggplot2::labs(title = title)
  } else {
    p <- ggplot2::ggplot(merged,
           ggplot2::aes(x = long, y = lat, group = group, fill = rate_pct)) +
      ggplot2::geom_polygon(color = "white", linewidth = 0.2) +
      ggplot2::coord_map("albers", lat0 = 39, lat1 = 45) +
      ggplot2::scale_fill_viridis_c(
        option   = palette,
        limits   = limits,
        na.value = na_color,
        name     = legend_title
      ) +
      ggplot2::theme_void() +
      ggplot2::labs(title = title)
  }

  # ---- Optional save ---------------------------------------------------------
  if (!is.null(save_path)) {
    mysterycall_save_plot(p, save_path, width = width, height = height, dpi = dpi)
  }

  invisible(p)
}
