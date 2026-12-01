# Tests for get_nbm_bl()
#
# Known values are pinned to an explicit release (J26 = June 2026 BDC release,
# nbm_raw release=2026-06-01) so they keep passing after newer releases are
# published. Orange County, VT (50017) is small and has a mix of fiber, cable,
# copper and licensed fixed wireless.

nbm_bl_cols <- c(
  "geoid_bl", "geoid_st", "geoid_co",
  "cnt_total_locations", "cnt_bead_locations",
  "cnt_copper_locations", "cnt_cable_locations", "cnt_fiber_locations",
  "cnt_other_locations", "cnt_unlicensed_fixed_wireless_locations",
  "cnt_licensed_fixed_wireless_locations", "cnt_LBR_fixed_wireless_locations",
  "cnt_terrestrial_locations",
  "cnt_25_3", "cnt_100_20", "cnt_100_100",
  "cnt_distcint_frn", "array_frn", "combo_frn",
  "release", "state_abbr"
)

cnt_cols <- grep("^cnt_", nbm_bl_cols, value = TRUE)

# ---- input validation (no network) ------------------------------------------

test_that("geoid_co must be a 5-digit string", {
  expect_error(get_nbm_bl("5001"), "5-digit")
  expect_error(get_nbm_bl("500170"), "5-digit")
})

test_that("release must be one of the published vintages", {
  expect_error(get_nbm_bl("50017", release = "J20"))
})

# ---- latest -----------------------------------------------------------------

test_that("release = 'latest' resolves to the _LATEST pointer", {
  latest <- latest_fcc_vintage()
  expect_match(latest, "^[JD][0-9]{2}$")
  expect_identical(get_nbm_bl("50017"), get_nbm_bl("50017", release = latest))
})

# ---- structure (J26) --------------------------------------------------------

test_that("J26 returns one row per 2020 census block with the expected columns", {
  bl <- get_nbm_bl("50017", release = "J26")

  expect_s3_class(bl, "data.frame")
  expect_identical(names(bl), nbm_bl_cols)
  expect_equal(nrow(bl), 1608)
  expect_false(anyDuplicated(bl$geoid_bl) > 0)
  expect_true(all(nchar(bl$geoid_bl) == 15))
  expect_true(all(startsWith(bl$geoid_bl, "50017")))
})

test_that("J26 geography and release columns are constant and correct", {
  bl <- get_nbm_bl("50017", release = "J26")

  expect_true(all(bl$geoid_co == "50017"))
  expect_true(all(bl$geoid_st == "50"))
  expect_true(all(bl$state_abbr == "VT"))
  expect_true(all(bl$release == as.Date("2026-06-01")))
})

# ---- known values (J26) -----------------------------------------------------
# Verified against an independent recomputation from nbm_raw release=2026-06-01.

test_that("J26 location totals for Orange County, VT", {
  bl <- get_nbm_bl("50017", release = "J26")

  expect_equal(sum(!is.na(bl$cnt_total_locations)), 1308)
  expect_equal(sum(bl$cnt_total_locations, na.rm = TRUE), 14578)
  expect_equal(sum(bl$cnt_bead_locations, na.rm = TRUE), 14400)
  expect_equal(sum(bl$cnt_fiber_locations, na.rm = TRUE), 12171)
  expect_equal(sum(bl$cnt_cable_locations, na.rm = TRUE), 4106)
  expect_equal(sum(bl$cnt_copper_locations, na.rm = TRUE), 7889)
  expect_equal(sum(bl$cnt_licensed_fixed_wireless_locations, na.rm = TRUE), 9968)
  expect_equal(sum(bl$cnt_25_3, na.rm = TRUE), 14287)
  expect_equal(sum(bl$cnt_100_20, na.rm = TRUE), 13755)
  expect_equal(sum(bl$cnt_100_100, na.rm = TRUE), 12173)
})

test_that("J26 and D25 cover the same census blocks", {
  j26 <- get_nbm_bl("50017", release = "J26")
  d25 <- get_nbm_bl("50017", release = "D25")

  expect_setequal(j26$geoid_bl, d25$geoid_bl)
  expect_true(all(d25$release == as.Date("2025-12-01")))
})

# ---- known values, previous release (D25) ----------------------------------
# December 2025 values for the same county, from the same independent check
# against nbm_raw release=2025-12-01 / the published nbm_block-D25.

test_that("D25 location totals for Orange County, VT", {
  bl <- get_nbm_bl("50017", release = "D25")

  expect_equal(nrow(bl), 1608)
  expect_true(all(bl$release == as.Date("2025-12-01")))
  expect_equal(sum(bl$cnt_total_locations, na.rm = TRUE), 14534)
  expect_equal(sum(bl$cnt_bead_locations, na.rm = TRUE), 14031)
  expect_equal(sum(bl$cnt_fiber_locations, na.rm = TRUE), 11522)
  expect_equal(sum(bl$cnt_100_20, na.rm = TRUE), 12814)
})

test_that("D25 location totals for Franklin County, TN", {
  bl <- get_nbm_bl("47051", release = "D25")

  expect_equal(nrow(bl), 2146)
  expect_equal(sum(bl$cnt_total_locations, na.rm = TRUE), 21632)
  expect_equal(sum(bl$cnt_bead_locations, na.rm = TRUE), 19670)
  expect_equal(sum(bl$cnt_fiber_locations, na.rm = TRUE), 9051)
  expect_equal(sum(bl$cnt_100_20, na.rm = TRUE), 18179)
})

test_that("J26 location totals for Franklin County, TN", {
  bl <- get_nbm_bl("47051", release = "J26")

  expect_equal(nrow(bl), 2146)
  expect_true(all(bl$release == as.Date("2026-06-01")))
  expect_equal(sum(bl$cnt_total_locations, na.rm = TRUE), 21607)
  expect_equal(sum(bl$cnt_bead_locations, na.rm = TRUE), 20152)
  expect_equal(sum(bl$cnt_fiber_locations, na.rm = TRUE), 9186)
  expect_equal(sum(bl$cnt_100_20, na.rm = TRUE), 18298)
})

# ---- internal consistency (J26) ---------------------------------------------

test_that("J26 blocks without locations are NA in every count column", {
  bl <- get_nbm_bl("50017", release = "J26")
  empty <- is.na(bl$cnt_total_locations)

  expect_gt(sum(empty), 0)
  for (col in cnt_cols) {
    expect_true(all(is.na(bl[[col]][empty])), label = col)
  }
})

test_that("J26 blocks with locations have no NA counts (zero-filled)", {
  bl <- get_nbm_bl("50017", release = "J26")
  has_loc <- !is.na(bl$cnt_total_locations)

  # cnt_distcint_frn is not zero-filled by nbm_block.R: it stays NA when a
  # block has locations but none qualify as BEAD-served.
  for (col in setdiff(cnt_cols, "cnt_distcint_frn")) {
    expect_false(anyNA(bl[[col]][has_loc]), label = col)
  }
})

test_that("J26 counts are internally consistent", {
  bl <- get_nbm_bl("50017", release = "J26")
  b <- bl[!is.na(bl$cnt_total_locations), ]

  expect_true(all(b$cnt_bead_locations <= b$cnt_total_locations))
  expect_true(all(b$cnt_unlicensed_fixed_wireless_locations <= b$cnt_total_locations))

  per_tech <- c("cnt_copper_locations", "cnt_cable_locations", "cnt_fiber_locations",
                "cnt_other_locations", "cnt_licensed_fixed_wireless_locations",
                "cnt_LBR_fixed_wireless_locations", "cnt_terrestrial_locations",
                "cnt_25_3")
  for (col in per_tech) {
    expect_true(all(b[[col]] <= b$cnt_bead_locations), label = col)
  }

  # speed tiers are nested
  expect_true(all(b$cnt_100_100 <= b$cnt_100_20))
  expect_true(all(b$cnt_100_20 <= b$cnt_25_3))

  expect_true(all(unlist(b[cnt_cols]) >= 0, na.rm = TRUE))
})

test_that("J26 cnt_distcint_frn matches array_frn and combo_frn", {
  bl <- get_nbm_bl("50017", release = "J26")
  served <- !is.na(bl$cnt_distcint_frn)

  expect_equal(bl$cnt_distcint_frn[served], lengths(bl$array_frn[served]))
  expect_false(anyNA(bl$combo_frn[served]))
  expect_true(all(is.na(bl$combo_frn[!served])))
  expect_true(all(nchar(unlist(bl$array_frn)) == 10))

  # array_frn is sorted and distinct (it feeds the combo_frn hash)
  sorted <- vapply(bl$array_frn[served],
                   function(x) identical(x, sort(unique(x))), logical(1))
  expect_true(all(sorted))
})
