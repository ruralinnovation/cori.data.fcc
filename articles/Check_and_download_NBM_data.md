# Check and download NBM data

``` r

library(cori.data.fcc)
```

This example shows a basic workflow:

1.  First, you can inspect what releases are available:

``` r

release <- get_nbm_release() # get the available releases
release
```

    ##   filing_type_id filing_type    filing_subtype
    ## 1         100018    Biannual December 31, 2024
    ## 2         100063    Biannual     June 30, 2026
    ## 3         100055    Biannual     June 30, 2025
    ## 4         100058    Biannual December 31, 2025
    ##                           process_uuid enable_bfm_link
    ## 1 057df9ac-5625-4e30-900f-3df00757d9fd            TRUE
    ## 2 8d1bf0b8-bad3-4e3f-8ffb-4862af8ee13d            TRUE
    ## 3 5f12a9e9-aed5-4bd8-8b7c-4c8710cd8ba0            TRUE
    ## 4 588d0ac0-8949-4202-b3c2-a2d494627c00            TRUE
    ##   enable_challenge_download
    ## 1                      TRUE
    ## 2                      TRUE
    ## 3                      TRUE
    ## 4                      TRUE

2.  Second, you can check what files are available:

``` r

nbm <- get_nbm_available() # get what data is available

# if we are interested in  "Fixed Broadband" / "Nationwide" / released "June 30, 2023"
nbm_filter <- nbm[which(nbm$release == "June 30, 2023" &
                        nbm$data_type == "Fixed Broadband" &
                        nbm$data_category == "Nationwide"), ]
rownames(nbm_filter) <- NULL


# or
nbm_dplyr_filter <- nbm |> dplyr::filter(release == "June 30, 2023" &
                                         data_type == "Fixed Broadband" &
                                         data_category == "Nationwide")

all.equal(nbm_filter, nbm_dplyr_filter)
```

    ## [1] TRUE

``` r

#> [1] TRUE
head(nbm_filter)
```

    ## [1] id              release         data_type       technology_code
    ## [5] state_fips      provider_id     file_name       file_type      
    ## [9] data_category  
    ## <0 rows> (or 0-length row.names)
