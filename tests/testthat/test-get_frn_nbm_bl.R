test_that("FRN should be 10-digit string", {
  expect_error(get_frn_nbm_bl("bob"))
})

# Could change in different release; they had a 0/0 locations in June 2024
test_that("Check nrow on Cogent", {
  skip("vintage J24 — only latest release tested")
  expect_equal(nrow(get_frn_nbm_bl("0019066034", release = "J24")), 1212)
})

# Number of location went down in December 2024 release
test_that("Check nrow on Cogent - D24", {
  skip("vintage D24 — only latest release tested")
  expect_equal(nrow(get_frn_nbm_bl("0019066034", release = "D24")), 1190)
})

# June 2025 release has different data -> 828
test_that("Check nrow on Cogent - J25", {
  skip("vintage J25 — only latest release tested")
  expect_equal(nrow(get_frn_nbm_bl("0019066034", release = "J25")), 828)
})

# ... and so does December 2025 -> 818
test_that("Check nrow on Cogent - D25", {
  expect_equal(nrow(get_frn_nbm_bl("0019066034", release = "D25")), 818)
})

# ... and June 2026 -> 905
test_that("Check nrow on Cogent - J26 (latest)", {
  expect_equal(nrow(get_frn_nbm_bl("0019066034")), 905)
  expect_equal(nrow(get_frn_nbm_bl("0019066034", release = "J26")), 905)
})

# could change in different release
# mostly sat except 3 locations ? so good weird test on data quality our logic
test_that("Check nrow on Skymesh from June 2024 release", {
  skip("vintage J24 — only latest release tested")
  expect_equal(nrow(get_frn_nbm_bl("0027136753", release = "J24")), 3)
})

# number of location went up in December 2024 release
test_that("Check nrow on Skymesh - D24", {
  skip("vintage D24 — only latest release tested")
  expect_equal(nrow(get_frn_nbm_bl("0027136753", release = "D24")), 11)
})

# June 2025 release has different data
test_that("Check nrow on Skymesh - J25", {
  expect_equal(nrow(get_frn_nbm_bl("0027136753", release = "J25")), 12)
})

# December 2025 is unchanged -> 12
test_that("Check nrow on Skymesh - D25", {
  expect_equal(nrow(get_frn_nbm_bl("0027136753", release = "D25")), 12)
})

# June 2026 went down -> 8
test_that("Check nrow on Skymesh - J26 (latest)", {
  expect_equal(nrow(get_frn_nbm_bl("0027136753")), 8)
  expect_equal(nrow(get_frn_nbm_bl("0027136753", release = "J26")), 8)
})
