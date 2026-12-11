# Normalise state region values to lowercase full names for basemap joins

Shared implementation for the state choropleths. Every row is normalised
independently through the mufflyaccess SSOT – the previous
implementations sampled only the FIRST non-missing row to decide whether
the whole column was abbreviations or full names, so mixed input (`"CO"`
in one row, `"Texas"` in another) silently dropped whichever half the
heuristic did not match, and lowercase abbreviations (`"co"`) never
matched at all.

## Usage

``` r
.mm_state_regions_lower(x, warn_unmappable = TRUE)
```

## Arguments

- x:

  Character vector of raw state values (names or abbreviations, any
  case, mixed formats allowed).

- warn_unmappable:

  Logical scalar; pass `FALSE` when the caller has already deliberately
  filtered unmappable regions (e.g. the Alaska/Hawaii toggle in the
  geographic map).

## Value

Character vector of lowercase full state names; `NA` where the input is
`NA` or blank.

## Details

Fail loud, never silently filter (package rule): values that cannot be
parsed as a US state at all are an error naming the offenders; values
that parse fine but the `maps`-package state basemap cannot draw (Puerto
Rico, Alaska, Hawaii – the basemap carries the 48 contiguous states plus
DC) are a warning naming them, because national datasets legitimately
include them and erroring would force every caller to pre-filter.
