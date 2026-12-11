# Pre-computed state rates with mysterymaps_map_acceptance_rate()

## The problem

Sometimes the per-state acceptance rate already exists: it came out of a
model, a published table, or a summary someone else made. What is needed
is a map of exactly those numbers, one per state, with no further
averaging.
[`mysterymaps_map_acceptance_rate()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_map_acceptance_rate.md)
takes one row per state and draws it as a percentage choropleth. Each
row also needs its denominator (`n_col`, e.g. calls placed), so states
built on too few calls can be suppressed rather than shaded.

## An offline example

``` r

library(mysterymaps)
state_rates <- data.frame(
  state = c("Colorado", "TX", "ny", "DC", "California", "FL", "WA", "GA"),
  rate  = c(0.62, 0.41, 0.55, 0.70, 0.48, 0.35, 0.66, 0.0),
  n     = c(40, 35, 50, 12, 60, 45, 30, 25)
)
p <- mysterymaps_map_acceptance_rate(state_rates, region_col = "state",
                                     rate_col = "rate", n_col = "n")
p
```

![](map-acceptance-rate_files/figure-html/unnamed-chunk-2-1.png)

## How to read the output

The value drawn is `rate * 100`, stored in `rate_pct` on the returned
plot’s data:

``` r

drawn <- unique(p$data[!is.na(p$data$rate_pct), c("region", "rate_pct")])
drawn[order(drawn$region), ]
#>           region rate_pct
#> 952   california       48
#> 1211    colorado       62
#> 1463     florida       35
#> 2665     georgia        0
#> 9116    new york       55
#> 12590      texas       41
#> 14428 washington       66
```

Georgia’s `0` is a real zero and is coloured as the bottom of the scale;
states not in the input are grey (`na_color`). For a map where zero gets
its own colour class, use `zero_aware = TRUE`. DC (`n = 12`) is below
the default `min_n = 20`, so its 70% is left off the colour scale and
drawn under a separate “Suppressed (n \< 20)” key: one state on 12 calls
should not set the top of the gradient for everyone else.

## Pitfalls

- **One row per state.** `"CO"` and `"Colorado"` are the same state. Two
  rows for one state are an error naming the state, because merging both
  onto the polygon would draw it twice with conflicting fills. If you
  have call-level 0/1 data, use
  [`mysterymaps_geographic_map()`](https://mufflyt.github.io/mysterymaps/reference/mysterymaps_geographic_map.md),
  which aggregates.

``` r

dup <- data.frame(state = c("CO", "Colorado"), rate = c(0.5, 0.6), n = c(30, 30))
tryCatch(mysterymaps_map_acceptance_rate(dup, "state", "rate", n_col = "n"),
         error = conditionMessage)
#> [1] "1 state(s) appear in more than one row (one rate per state expected): colorado"
```

- **Rates must be numeric.** A character or factor column (for example
  one read from a spreadsheet with a stray `"n/a"`) is an error, not a
  silent `NA` map.
- **DC is drawn; territories are not.** DC has a polygon. Puerto Rico,
  the other territories, Alaska and Hawaii parse correctly but are not
  on the basemap, so they produce a warning naming them.
- **Missing regions are ignored.** A row with `NA` or `""` as the state
  contributes nothing.
