# US bounding boxes (xmin, ymin, xmax, ymax). CONUS alone would flag every
# Alaska, Hawaii and territory address as a geocoding failure; Guam, the
# Northern Marianas and the western Aleutians sit at positive longitude.
.MM_US_BBOXES <- rbind(
  conus          = c(-125.0, 24.3, -66.8, 49.5),
  alaska         = c(-180.0, 51.0, -129.9, 71.5),
  aleutians_east = c(172.0, 51.0, 180.0, 53.1),
  hawaii         = c(-178.5, 18.5, -154.5, 28.6),
  puerto_rico_vi = c(-68.0, 17.6, -64.5, 18.6),
  american_samoa = c(-171.2, -14.7, -168.0, -11.0),
  guam_cnmi      = c(144.5, 13.2, 146.2, 20.6)
)

mm_in_bboxes <- function(lon, lat, boxes) {
  inside <- rep(FALSE, length(lon))
  for (i in seq_len(nrow(boxes))) {
    b <- boxes[i, ]
    inside <- inside | (lon >= b[1] & lon <= b[3] & lat >= b[2] & lat <= b[4])
  }
  inside & !is.na(inside)
}

#' Geocoding quality report
#'
#' @description
#' Checks a geocoded table for the failures that otherwise vanish quietly
#' downstream: unmatched rows, coordinates outside the study bounding box,
#' swapped or sign-dropped latitude/longitude, many distinct addresses sharing
#' one coordinate (a ZIP or city centroid fallback), and low match scores.
#' Nothing is dropped; every failing row is listed in the ledger.
#'
#' @param geocoded `data.frame` of geocoded rows.
#' @param id_col `character(1)`: column identifying each address (e.g. the
#'   address string or a record id).
#' @param lat_col,lon_col `character(1)`: numeric latitude / longitude columns.
#' @param score_col `character(1)` or `NULL`: numeric match-score column.
#' @param state_col `character(1)` or `NULL`: column to break the match rate
#'   down by.
#' @param min_score `numeric(1)` or `NULL`: scores below this are flagged.
#'   Required when `score_col` is given.
#' @param bbox `"us"` (default: the 50 states, DC, Puerto Rico, the US Virgin
#'   Islands, Guam, the Northern Marianas and American Samoa) or a numeric
#'   `c(xmin, ymin, xmax, ymax)`.
#' @param max_shared `integer(1)`: a coordinate shared by more than this many
#'   distinct `id_col` values is flagged as a probable centroid fallback.
#'   Default `5`.
#'
#' @return A list with
#'   \describe{
#'     \item{`summary`}{`data.frame`, one row for `"ALL"` then one per state
#'       (when `state_col` is given): `n`, `n_matched`, `match_rate`,
#'       `n_missing`, `n_swapped`, `n_outside_bbox`, `n_shared`,
#'       `n_low_score`.}
#'     \item{`ledger`}{`data.frame`, one row per failing row and reason:
#'       `row`, `id`, `reason`, `lat`, `lon`. Reasons are
#'       `"missing_coordinates"`, `"swapped_lat_long"`, `"outside_bbox"`,
#'       `"shared_coordinates"` and `"low_score"`.}
#'   }
#' @family geospatial helpers
#' @export
#' @examples
#' g <- data.frame(id = c("a", "b", "c"), lat = c(39.7, NA, -104.9),
#'                 long = c(-104.9, NA, 39.7))
#' mysterymaps_geocode_qc(g, "id")$ledger
mysterymaps_geocode_qc <- function(geocoded, id_col, lat_col = "lat",
                                   lon_col = "long", score_col = NULL,
                                   state_col = NULL, min_score = NULL,
                                   bbox = "us", max_shared = 5L) {
  checkmate::assert_data_frame(geocoded)
  checkmate::assert_string(id_col)
  checkmate::assert_string(lat_col)
  checkmate::assert_string(lon_col)
  checkmate::assert_string(score_col, null.ok = TRUE)
  checkmate::assert_string(state_col, null.ok = TRUE)
  checkmate::assert_subset(c(id_col, lat_col, lon_col, score_col, state_col),
                           names(geocoded))
  checkmate::assert_numeric(geocoded[[lat_col]], .var.name = lat_col)
  checkmate::assert_numeric(geocoded[[lon_col]], .var.name = lon_col)
  checkmate::assert_count(max_shared, positive = TRUE)
  if (!is.null(score_col)) {
    checkmate::assert_numeric(geocoded[[score_col]], .var.name = score_col)
    if (is.null(min_score)) {
      stop("mysterymaps_geocode_qc(): `min_score` is required when ",
           "`score_col` is given.", call. = FALSE)
    }
  }
  checkmate::assert_number(min_score, null.ok = TRUE)
  boxes <- if (identical(bbox, "us")) {
    .MM_US_BBOXES
  } else {
    checkmate::assert_numeric(bbox, len = 4L, any.missing = FALSE)
    if (bbox[1] >= bbox[3] || bbox[2] >= bbox[4]) {
      stop("mysterymaps_geocode_qc(): `bbox` must be c(xmin, ymin, xmax, ymax) ",
           "with xmin < xmax and ymin < ymax.", call. = FALSE)
    }
    matrix(bbox, nrow = 1L)
  }

  lat <- geocoded[[lat_col]]
  lon <- geocoded[[lon_col]]
  id <- geocoded[[id_col]]
  missing <- !is.finite(lat) | !is.finite(lon)
  inside <- mm_in_bboxes(lon, lat, boxes)
  # Swapped columns put |lat| > 90, or land in the box once swapped back; a
  # dropped minus sign lands in the box once longitude is negated.
  swapped <- !missing & !inside &
    (abs(lat) > 90 | mm_in_bboxes(lat, lon, boxes) |
       (lon > 0 & mm_in_bboxes(-lon, lat, boxes)))
  outside <- !missing & !inside & !swapped

  key <- ifelse(missing, NA_character_,
                paste(round(lat, 6), round(lon, 6)))
  n_ids <- tapply(id[!missing], key[!missing], function(v) length(unique(v)))
  shared <- !missing & as.vector(n_ids[key] > max_shared) %in% TRUE

  low <- if (is.null(score_col)) {
    rep(FALSE, nrow(geocoded))
  } else {
    (geocoded[[score_col]] < min_score) %in% TRUE
  }

  flags <- list(missing_coordinates = missing, swapped_lat_long = swapped,
                outside_bbox = outside, shared_coordinates = shared,
                low_score = low)
  ledger <- do.call(rbind, lapply(names(flags), function(reason) {
    w <- which(flags[[reason]])
    data.frame(row = w, id = as.character(id[w]), reason = rep(reason, length(w)),
               lat = lat[w], lon = lon[w], stringsAsFactors = FALSE)
  }))
  ledger <- ledger[order(ledger$row), , drop = FALSE]
  rownames(ledger) <- NULL

  summarise <- function(keep, label) {
    n <- sum(keep)
    data.frame(group = label, n = n, n_matched = sum(!missing[keep]),
               match_rate = if (n) sum(!missing[keep]) / n else NA_real_,
               n_missing = sum(missing[keep]), n_swapped = sum(swapped[keep]),
               n_outside_bbox = sum(outside[keep]), n_shared = sum(shared[keep]),
               n_low_score = sum(low[keep]), stringsAsFactors = FALSE)
  }
  rows <- list(summarise(rep(TRUE, nrow(geocoded)), "ALL"))
  if (!is.null(state_col)) {
    st <- as.character(geocoded[[state_col]])
    st[is.na(st)] <- "(missing state)"
    rows <- c(rows, lapply(sort(unique(st)), function(s) summarise(st == s, s)))
  }
  list(summary = do.call(rbind, rows), ledger = ledger)
}
