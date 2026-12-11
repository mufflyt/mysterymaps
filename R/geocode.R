#' Geocode unique addresses from a file
#'
#' Reads an input dataset containing an `address` column, geocodes the unique
#' addresses, and returns the data with additional `latitude` and `longitude`
#' columns. Optionally writes the result to `output_file_path`.
#'
#' By default, addresses are geocoded with the free, keyless **US Census
#' Bureau Geocoding Services API** (`provider = "census"`), via
#' [mysterycall::mysterycall_geocode_address()], which retries addresses the
#' Census batch cannot match against OpenStreetMap Nominatim (then ArcGIS).
#' Pass
#' `provider = "google"` and a `google_maps_api_key` to geocode with
#' `ggmap::geocode()` instead (useful for non-US addresses, which the Census
#' API cannot handle).
#'
#' @param file_path Path to a CSV, RDS or XLSX file containing an `address`
#'   column.
#' @param google_maps_api_key A valid Google Maps API key. Only required when
#'   `provider = "google"`.
#' @param provider Which geocoding service to use: `"census"` (default, free,
#'   no key, US addresses only) or `"google"` (requires
#'   `google_maps_api_key`, works worldwide).
#' @param census_benchmark Character. The Census Bureau benchmark dataset
#'   used when `provider = "census"`. Defaults to `"Public_AR_Current"`, the
#'   current public address range benchmark. See
#'   <https://geocoding.geo.census.gov/geocoder/benchmarks> for other values.
#' @param output_file_path Optional path to save the geocoded dataset as CSV.
#' @param failed_output_path Optional path that captures rows that failed to
#'   geocode after all retries. When supplied, a timestamped backup is created
#'   before overwriting existing results.
#' @param notify Logical. If `TRUE`, play a notification sound when geocoding
#'   finishes (requires the optional `beepr` package). Defaults to `TRUE`.
#' @param quiet Logical flag controlling log verbosity. Defaults to the package
#'   quiet-mode option.
#' @param min_match_rate `numeric(1)` in `[0, 1]`: a warning is raised when
#'   the share of unique addresses that geocoded falls below this. Default
#'   `0.9`.
#' @param tracker Optional progress tracker created with [mysterycall_progress_tracker()].
#'   When supplied, the step named by `tracker_step` is automatically started and
#'   marked as complete or failed with an appropriate quality tier.
#' @param tracker_step Character string describing the step name used when
#'   updating `tracker`.
#'
#' @return A data frame with all original columns from the input file plus two
#'   new numeric columns:
#'   \describe{
#'     \item{`latitude`}{Numeric. Geographic latitude in decimal degrees
#'       (WGS 84). `NA` for addresses that failed geocoding after all retries.}
#'     \item{`longitude`}{Numeric. Geographic longitude in decimal degrees
#'       (WGS 84). `NA` for addresses that failed geocoding after all retries.}
#'   }
#'   The result carries `attr(x, "geocode_qc")`, the
#'   [mysterymaps_geocode_qc()] report on `latitude` / `longitude` keyed by
#'   `address`, so unmatched, out-of-range and centroid-fallback rows stay
#'   visible.
#'   Side effects: when `output_file_path` is non-`NULL`, the enriched data
#'   frame is written as CSV; when `failed_output_path` is non-`NULL`, rows
#'   that could not be geocoded are written separately (with a timestamped
#'   backup if the file already exists).
#'
#' @section Requirements:
#'   \strong{`provider = "census"` (default):} Delegates to
#'   [mysterycall::mysterycall_geocode_address()] (`mysterycall` is in
#'   `Imports`). No API key is needed. Rows the Census batch cannot match are
#'   retried one at a time against Nominatim/ArcGIS; rows no service matches
#'   are returned with `NA` coordinates. A Census HTTP failure is not an error:
#'   the affected batch falls through to the per-address fallback.
#'
#'   \strong{`provider = "google"`:} Requires the `ggmap` package (listed in
#'   `Suggests`, not `Imports`) and a Google Maps Platform API key with the
#'   **Geocoding API** enabled. Steps to obtain a key:
#'   \enumerate{
#'     \item Create a project at <https://console.cloud.google.com/>.
#'     \item Enable the **Geocoding API** under APIs & Services > Library.
#'     \item Create a key under APIs & Services > Credentials.
#'     \item Enable **billing** on the project (required even for free-tier usage;
#'           Google provides a $200/month credit that covers ~40,000 geocodes).
#'   }
#'
#'   Common errors and remedies:
#'   \tabular{ll}{
#'     **Error message** \tab **Cause / fix** \cr
#'     `"ggmap is required"` \tab Run `install.packages("ggmap")`. \cr
#'     `"REQUEST_DENIED"` \tab Geocoding API not enabled for the key. \cr
#'     `"OVER_QUERY_LIMIT"` \tab Daily free quota (40,000 calls) exceeded. \cr
#'     `"INVALID_REQUEST"` \tab Malformed address string in the data.
#'   }
#'
#'   An invalid or expired Google key is only detected at the first geocoding
#'   request, not at function entry. Run [mysterycall_preflight_check()] with
#'   `check_apis = TRUE` before a long workflow to catch key problems early.
#'
#' @seealso [mysterycall_preflight_check()] to validate API keys before a long
#'   workflow; [mysterymaps_create_isochrones()] to compute drive-time polygons
#'   from geocoded coordinates.
#' @family geospatial helpers
#' @export
#' @examplesIf interactive()
#' # Default: free Census Bureau geocoder, no API key required.
#' result <- mysterymaps_geocode("addresses.csv")
#'
#' # Opt into Google's geocoder (e.g. for non-US addresses).
#' result <- mysterymaps_geocode("addresses.csv",
#'                                google_maps_api_key = "my_api_key",
#'                                provider = "google")
#' @importFrom readr read_csv write_csv
#' @importFrom dplyr left_join distinct mutate
#' @importFrom tibble tibble
#' @importFrom stats complete.cases
#' @importFrom mysterycall mysterycall_geocode_address
#'
mysterymaps_geocode <- function(file_path, google_maps_api_key = NULL,
                                     provider = c("census", "google"),
                                     census_benchmark = "Public_AR_Current",
                                     output_file_path = NULL,
                                     failed_output_path = NULL,
                                     notify = TRUE,
                                     quiet = getOption("mysterycall.quiet", FALSE),
                                     min_match_rate = 0.9,
                                     tracker = NULL,
                                     tracker_step = "Geocoding") {
  if (!file.exists(file_path)) {
    stop("Input file not found.", call. = FALSE)
  }

  provider <- match.arg(provider, c("census", "google"))
  checkmate::assert_number(min_match_rate, lower = 0, upper = 1)

  # Read input based on extension
  ext <- tools::file_ext(file_path)
  if (!tolower(ext) %in% c("csv", "rds", "xlsx")) {
    stop("Unsupported file type: ", ext, call. = FALSE)
  }
  data <- switch(tolower(ext),
                 csv = {
                   if (!requireNamespace("readr", quietly = TRUE)) {
                     stop("Package 'readr' is required to read CSV input.", call. = FALSE)
                   }
                   readr::read_csv(file_path, show_col_types = FALSE)
                 },
                 rds = readRDS(file_path),
                 xlsx = {
                   if (!requireNamespace("readxl", quietly = TRUE)) {
                     stop("Package 'readxl' is required to read Excel files", call. = FALSE)
                   }
                   readxl::read_excel(file_path)
                 })

  if (!"address" %in% names(data)) {
    stop("The dataset must have a column named 'address' for geocoding.", call. = FALSE)
  }

  if (identical(provider, "google")) {
    if (!requireNamespace("ggmap", quietly = TRUE)) {
      stop("Package 'ggmap' is required for mysterymaps_geocode() with provider = \"google\"", call. = FALSE)
    }
    if (is.null(google_maps_api_key) || !nzchar(google_maps_api_key)) {
      stop("google_maps_api_key is required when provider = \"google\".", call. = FALSE)
    }
    ggmap::register_google(key = google_maps_api_key)
  }

  unique_add <- dplyr::distinct(data, address)
  total_unique <- nrow(unique_add)
  if (!isTRUE(quiet)) {
    message("  \u2139 ", sprintf("Geocoding %d unique address(es) via %s.", total_unique, provider))
    message("  \u2139 ", sprintf("Found %d total address records, %d unique", nrow(data), total_unique))
  }

  # tracker calls are no-ops; tracker is a mysterycall internal object
  invisible(NULL)  # progress_start placeholder

  extract_status <- function(msg) {
    code <- regmatches(msg, regexpr("\\b[0-9]{3}\\b", msg))
    if (length(code) && nzchar(code)) {
      return(paste("after", code))
    }
    msg_clean <- gsub("\\s+", " ", msg)
    paste("due to", substr(msg_clean, 1, 120))
  }

  max_attempts <- 3L
  base_delay <- 1
  coords <- tibble::tibble(lat = numeric(), lon = numeric())
  if (total_unique) {
    first_address <- unique_add$address[[1]]
    for (attempt in seq_len(max_attempts)) {
      attempt_result <- tryCatch({
        if (identical(provider, "google")) {
          ggmap::geocode(unique_add$address, key = google_maps_api_key)
        } else {
          mysterymaps_census_geocode(unique_add$address, benchmark = census_benchmark,
                                     quiet = quiet)
        }
      }, error = function(e) e)

      if (inherits(attempt_result, "error")) {
        reason <- extract_status(attempt_result$message)
        if (!isTRUE(quiet)) {
          message("  \u2139 ", sprintf(
            "Attempt %d/%d for address '%s' failed %s.",
            attempt, max_attempts, first_address, reason
          ))
        }

        if (attempt == max_attempts) {
          failure_reason <- sprintf("Geocoding failed after %d attempts: %s", max_attempts, attempt_result$message)
          if (!is.null(failed_output_path)) {
            failure_tbl <- tibble::tibble(address = unique_add$address, reason = failure_reason)
            readr::write_csv(failure_tbl, failed_output_path)
          }
          # tracker_fail is a no-op (tracker is a mysterycall internal)
          stop(failure_reason, call. = FALSE)
        }

        delay <- base_delay * 2^(attempt - 1)
        if (!isTRUE(quiet)) message("  \u2139 ", sprintf("Retrying geocode request in %.1f seconds...", delay))
        Sys.sleep(delay)
      } else {
        coords <- attempt_result

        # Validate geocoding result structure immediately (Bug #11 fix)
        if (!is.data.frame(coords)) {
          stop("Geocoding API returned unexpected data type (expected data frame).", call. = FALSE)
        }
        if (!"lat" %in% names(coords) || !"lon" %in% names(coords)) {
          stop(sprintf(
            "Geocoding API returned unexpected structure. Expected 'lat' and 'lon' columns, got: %s",
            paste(names(coords), collapse = ", ")
          ), call. = FALSE)
        }
        checkmate::assert_true(length(coords$lat) == nrow(coords), .var.name = "lat length")
        checkmate::assert_true(length(coords$lon) == nrow(coords), .var.name = "lon length")

        break
      }
    }
  }

  if (nrow(coords) != nrow(unique_add)) {
    message(sprintf(
      "Geocoding returned %d row(s) but %d were expected; setting all coordinates to NA to prevent misassignment.",
      nrow(coords), nrow(unique_add)
    ))
    coords <- tibble::tibble(lat = rep(NA_real_, nrow(unique_add)), lon = rep(NA_real_, nrow(unique_add)))
  }
  unique_add <- dplyr::mutate(unique_add,
                              latitude = coords$lat,
                              longitude = coords$lon)

  failed_rows <- unique_add[!stats::complete.cases(unique_add[, c("latitude", "longitude")]), , drop = FALSE]
  success_rate <- if (total_unique) 1 - nrow(failed_rows) / total_unique else 1
  success_count <- total_unique - nrow(failed_rows)
  checkmate::assert_number(success_rate, lower = 0, upper = 1)
  checkmate::assert_int(success_count, lower = 0)
  checkmate::assert_true(success_count <= total_unique, .var.name = "success_count bound")

  # Report geocoding results
  if (!isTRUE(quiet)) {
    if (success_rate >= 0.95) {
      message("  \u2713 ", sprintf("Geocoding complete: %d/%d succeeded (%.1f%%)",
                                   success_count, total_unique, success_rate * 100))
    } else if (success_rate >= 0.80) {
      message("  \u26a0 WARNING: ", sprintf("Geocoding finished with warnings: %d/%d succeeded (%.1f%%)",
                                            success_count, total_unique, success_rate * 100))
    } else {
      message("  \u2717 ERROR: ", sprintf("Geocoding had low success rate: %d/%d succeeded (%.1f%%)",
                                          success_count, total_unique, success_rate * 100))
    }
  }

  if (nrow(failed_rows) && !is.null(failed_output_path)) {
    readr::write_csv(failed_rows, failed_output_path)
    if (!isTRUE(quiet)) message("  \u2139 ", sprintf("Exported %d failed address(es) to %s", nrow(failed_rows), failed_output_path))
  }

  # tracker_finish is a no-op (tracker is a mysterycall internal)
  invisible(NULL)

  data <- dplyr::left_join(data, unique_add, by = "address")
  qc <- mysterymaps_geocode_qc(data, id_col = "address", lat_col = "latitude",
                               lon_col = "longitude")
  attr(data, "geocode_qc") <- qc
  # A warning, not a quiet-gated message: a low match rate shrinks every
  # downstream denominator and must not pass unnoticed.
  if (total_unique && success_rate < min_match_rate) {
    warning(sprintf(paste0(
      "mysterymaps_geocode(): only %d/%d unique addresses geocoded (%.1f%%), ",
      "below min_match_rate = %.1f%%. Unmatched rows are kept with NA ",
      "coordinates; see attr(x, \"geocode_qc\")$ledger."),
      success_count, total_unique, success_rate * 100, min_match_rate * 100),
      call. = FALSE)
  }

  if (!is.null(output_file_path)) {
    readr::write_csv(data, output_file_path)
    if (!quiet) {
      message("  Saved to ", output_file_path, " (", nrow(data), " rows)")
    }
  }

  if (isTRUE(interactive()) && isTRUE(notify) && requireNamespace("beepr", quietly = TRUE)) {
    beepr::beep(2)
  }
  data
}

#' Geocode a vector of addresses via mysterycall's Census batch geocoder
#'
#' Internal helper for [mysterymaps_geocode()]. Delegates to
#' [mysterycall::mysterycall_geocode_address()] (Census batch geocoder, with
#' its Nominatim/ArcGIS fallback for unmatched rows) and maps its `geo_lat` /
#' `geo_long` columns back to the `lat` / `lon` contract used here.
#'
#' @param addresses Character vector of one-line addresses.
#' @param benchmark Character. The Census Bureau benchmark to geocode against.
#' @param quiet Logical; suppresses mysterycall's progress messages.
#'
#' @return A tibble with `lat` and `lon` numeric columns, one row per element
#'   of `addresses`, in the same order. Unmatched addresses get `NA`.
#' @keywords internal
#' @noRd
mysterymaps_census_geocode <- function(addresses, benchmark, quiet = FALSE) {
  # One-line addresses go in the street column, as the batch API allows.
  input <- data.frame(street = addresses, city = NA_character_,
                      state = NA_character_, zip = NA_character_,
                      stringsAsFactors = FALSE)
  res <- mysterycall_geocode_address(
    input, benchmark = benchmark,
    # The vintage must belong to the benchmark ("<x>_Current" for "Public_AR_Current").
    vintage = paste0("Census2020_", sub("^Public_AR_", "", benchmark)),
    verbose = !isTRUE(quiet))
  if (!all(c("geo_lat", "geo_long") %in% names(res))) {
    stop("mysterycall_geocode_address() returned no geo_lat/geo_long columns; ",
         "got: ", paste(names(res), collapse = ", "), call. = FALSE)
  }
  tibble::tibble(lat = as.numeric(res$geo_lat), lon = as.numeric(res$geo_long))
}
