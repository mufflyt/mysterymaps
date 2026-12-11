#' Classify reliable rates only, and give suppressed ones their own legend entry
#'
#' Shared by [mysterymaps_rate_choropleth_map()] and
#' [mysterymaps_map_acceptance_rate()]. Rates flagged `suppressed` are removed
#' BEFORE [mysterymaps_jenks_zero_scale()] computes its breaks, so a handful of
#' tiny-denominator polygons with extreme rates cannot pull the top classes
#' toward themselves; they are then drawn in `suppressed_color` under a
#' "Suppressed (n < k)" legend entry rather than the "No data" one, because a
#' suppressed rate was measured, just on too few to report.
#'
#' @param rate `numeric`: the rate per polygon (or per row).
#' @param suppressed `logical`, same length: `TRUE` where the denominator is
#'   positive but below the floor.
#' @param min_denominator `numeric(1)`: the floor, used in the legend label.
#' @param suppressed_color `character(1)`.
#' @param ... Passed to [mysterymaps_jenks_zero_scale()].
#' @return `list(fill, leg_cols, leg_labs)`.
#' @keywords internal
#' @noRd
mm_suppressed_scale <- function(rate, suppressed, min_denominator,
                                suppressed_color, ...) {
  suppressed <- suppressed %in% TRUE
  if (any(suppressed) && !any(is.finite(rate[!suppressed]))) {
    stop(sprintf(paste0(
      "every rate is suppressed (denominator below min_denominator = %s) or ",
      "undefined, so there is nothing reliable to classify. Lower ",
      "`min_denominator` (0 disables suppression) or map a coarser geography."),
      format(min_denominator, big.mark = ",", scientific = FALSE)), call. = FALSE)
  }
  kept <- ifelse(suppressed, NA_real_, rate)
  sc <- mysterymaps_jenks_zero_scale(kept[!suppressed], ...)
  fill <- sc$color(kept)
  fill[suppressed] <- suppressed_color
  if (!any(suppressed)) {
    return(list(fill = fill, leg_cols = sc$leg_cols, leg_labs = sc$leg_labs))
  }
  list(fill = fill,
       leg_cols = c(sc$leg_cols, suppressed_color),
       leg_labs = c(sc$leg_labs, mm_suppressed_label(min_denominator)))
}

#' @noRd
mm_suppressed_label <- function(min_denominator) {
  sprintf("Suppressed (n < %s)",
          format(min_denominator, big.mark = ",", scientific = FALSE))
}
