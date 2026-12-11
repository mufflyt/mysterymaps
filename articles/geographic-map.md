# State acceptance-rate maps with mysterymaps_geographic_map()

## The problem

A mystery-caller study ends with one row per call: which state the
clinic is in and whether the caller was offered an appointment (`1`) or
not (`0`). The question everyone asks first is “where is access worst?”,
and a state map answers it. Two things go wrong when this map is built
by hand:

- State identifiers arrive in every format at once (`"CO"`, `"co"`,
  `"Colorado"`), and a lookup through base R’s `state.abb` /
  `state.name` silently drops the District of Columbia, which those
  tables do not contain.
- A rate computed from three calls looks exactly as confident as one
  computed from three hundred.

[`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md)
normalises every row through
[`mufflyaccess::standardize_state_name()`](https://mufflyt.github.io/mufflyaccess/reference/standardize_state_name.html),
averages the 0/1 outcomes per state, and warns about thin states.

## An offline example

The data below is simulated; no network is needed.

``` r

library(mysterymaps)
set.seed(42)
states <- c("CO", "Colorado", "co", "DC", "District of Columbia",
            "NY", "TX", "CA", "FL", "WA")
calls <- data.frame(
  state   = sample(states, 400, replace = TRUE),
  offered = rbinom(400, 1, 0.6)
)
head(calls)
#>                  state offered
#> 1                   CO       0
#> 2 District of Columbia       1
#> 3                   CO       1
#> 4                   FL       1
#> 5                   WA       1
#> 6                   DC       1

p <- mysterymaps_geographic_map(calls, state_col = "state",
                                outcome_col = "offered",
                                title = "Appointment offered, by state")
p
```

![](geographic-map_files/figure-html/unnamed-chunk-2-1.png)

## How to read the output

The function returns a `ggplot` object (invisibly), so it can be
printed, saved with
[`ggplot2::ggsave()`](https://ggplot2.tidyverse.org/reference/ggsave.html),
or modified with further `+` layers. Its `data` element holds the
polygon table with one `rate` per state:

``` r

rates <- unique(p$data[!is.na(p$data$rate), c("region", "rate")])
rates[order(rates$region), ]
#>                     region      rate
#> 935             california 0.6785714
#> 1220              colorado 0.5964912
#> 1449  district of columbia 0.5750000
#> 1458               florida 0.7234043
#> 9116              new york 0.6666667
#> 12590                texas 0.3793103
#> 14428           washington 0.7037037
```

- `"CO"`, `"Colorado"` and `"co"` pooled into one `colorado` rate.
- `"DC"` and `"District of Columbia"` pooled into one
  `district of columbia` rate, drawn on the DC polygon.
- States with no calls are grey (`na_color`), not zero. Grey means “no
  data”, never “no access”.

## Pitfalls

- **Territories and the non-contiguous states.** Puerto Rico, Guam, the
  U.S. Virgin Islands, American Samoa and the Northern Mariana Islands
  are recognised, but the `maps` basemap cannot draw them; they are
  dropped with a warning naming them. Alaska and Hawaii are removed by
  default (`include_alaska_hawaii = FALSE`); set it to `TRUE` and they
  are kept but warned about for the same reason.

``` r

pr <- data.frame(state = c("PR", "CO"), offered = c(1, 0))
res <- tryCatch(mysterymaps_geographic_map(pr, "state", "offered",
                                           low_states_warn = 0),
                warning = conditionMessage)
res
#> [1] "region(s) not present in the state basemap and will not be drawn: puerto rico"
```

- **Typos are errors, not gaps.** `"Colorad"` or `"Washington DC"` stops
  the function with the offending values named, rather than leaving a
  state silently grey.
- **Thin states.** `low_states_warn` (default 5) warns for every state
  with fewer non-missing observations. Treat those colours with caution.
- **Percent labels assume a proportion.** For a column that is a rate
  per 1,000, pass `labels = function(x) sprintf("%.0f", x)`.
