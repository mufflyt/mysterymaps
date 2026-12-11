# Calls mysterymaps_map_acceptance_rate() with a large-n column added, so the
# pre-existing tests (written before n_col was required) keep testing what
# they were written for rather than tripping small-n suppression.
map_ar <- function(data, region_col, rate_col, ...) {
  if (is.data.frame(data) && !"n" %in% names(data)) data$n <- rep(100, nrow(data))
  mysterymaps_map_acceptance_rate(data, region_col, rate_col, n_col = "n", ...)
}
