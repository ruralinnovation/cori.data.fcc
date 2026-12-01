## code to prepare `NBM` dataset goes here

library(duckdb)
# library(cori.data.fcc)
devtools::load_all()

source("data-raw/fcc_fallback.R")

data_dir <- "inst/ext_data/nbm"

data_raw <- paste0(data_dir, "/nbm_raw")
source_dir <- paste0(data_dir, "/source")
raw_dta_dir <- paste0(data_dir, "/raw")

## files name follow some nice pattern but J23 or D22 are hard to convert in sql to a Date
# better do that in R
better_fcc_name <- function(file_name) {
  print(file_name)
  # First check if full release month is already in the file name
  if (grepl("December", file_name) || grepl("June", file_name)) {
    return(file_name)

  } else {

    convert_date <- function(string) {
        m <- substring(string, 1, 1)
        y <- substring(string, 2, 3)
        if (m == "D") month <- "December" else month <- "June"
        year <- paste0("20", y)
        return(paste0(month, year))
    }

    dir_name <- dirname(file_name)
    bad_file_name <- basename(file_name)
    split_bad_file_name <- unlist(strsplit(bad_file_name, split = "_"))
    split_bad_file_name[6] <- convert_date(split_bad_file_name[6])
    good_file_name <- paste(split_bad_file_name, collapse = "_")
    good_file_path <- paste(dir_name, good_file_name, sep = "/")

    print(paste0(bad_file_name, " changed to ", good_file_name))

    return(good_file_path)
  }
}

## Which releases are missing from nbm_raw?
# filing_subtype "June 30, 2026" -> nbm_raw partition "release=2026-06-01"
release <- nbm_release_with_fallback()
release$release_date <- format(as.Date(release$filing_subtype, format = "%B %d, %Y"),
                               "%Y-%m-01")

missing_releases <- release[
  !dir.exists(file.path(data_raw, paste0("release=", release$release_date))), ]

message("Releases in nbm_raw: ",
        paste(setdiff(release$release_date, missing_releases$release_date), collapse = ", "))
message("Releases to process: ",
        if (nrow(missing_releases) > 0) paste(missing_releases$release_date, collapse = ", ") else "none")

if (nrow(missing_releases) > 0) {

  nbm_data <- nbm_available_with_fallback(missing_releases)

  dir.create(data_raw, recursive = TRUE, showWarnings = FALSE)

  duck_dir <- paste0(data_dir, "/duckdb")
  dir.create(duck_dir, recursive = TRUE, showWarnings = FALSE)

  for (r in seq_len(nrow(missing_releases))) {

    filing_subtype <- missing_releases$filing_subtype[r]
    release_date <- missing_releases$release_date[r]

    print(paste0("Processing release ", release_date, " (", filing_subtype, ")"))

    ## Download this release's zips
    rel_source_dir <- file.path(source_dir, release_date)
    dir.create(rel_source_dir, recursive = TRUE, showWarnings = FALSE)

    dl_nbm_with_fallback(
      path_to_dl = rel_source_dir,
      release_date = filing_subtype,
      data_type = "Fixed Broadband",
      data_category = "Nationwide",
      nbm_data = nbm_data)

    # checking if we have all the files
    nbm_data_files <- (nbm_data |>
      dplyr::filter(release == .env$filing_subtype &
                      data_type == "Fixed Broadband" &
                      data_category == "Nationwide")
    )$file_name

    file_dl <- list.files(rel_source_dir, pattern = "\\.zip$")
    file_names <- substring(file_dl, 1, nchar(file_dl) - 4)

    missing_files <- setdiff(nbm_data_files, file_names)

    if (length(missing_files) > 0) {
      stop(paste0("We are missing some files for ", release_date, ":
      ", paste(missing_files , collapse = "\n")))
    }

    ## Unzip this release
    rel_raw_dir <- file.path(raw_dta_dir, release_date)
    dir.create(rel_raw_dir, recursive = TRUE, showWarnings = FALSE)

    system(sprintf("unzip -o '%s/*.zip' -d %s", rel_source_dir, rel_raw_dir))

    system(sprintf("du -sh %s", rel_raw_dir))

    ## Fix some files names (from "...December20ec..." to "...December20dec...")
    csv_files <- list.files(rel_raw_dir, pattern = "\\.csv$", full.names = TRUE)

    bad_file_names <- csv_files[grepl("December20ec_", basename(csv_files))]
    for (file in bad_file_names) {
      new_name <- gsub("December20ec_", "December20_", basename(file))
      file.rename(file, file.path(dirname(file), new_name))
      cat("Renamed:", basename(file), "->", new_name, "\n")
    }
    cat("Total files renamed:", length(bad_file_names), "\n")

    # Find "June20..." files that contain the incorrect pattern
    bad_file_names <- csv_files[grepl("June20un_", basename(csv_files))]
    for (file in bad_file_names) {
      new_name <- gsub("June20un_", "June20_", basename(file))
      file.rename(file, file.path(dirname(file), new_name))
      cat("Renamed:", basename(file), "->", new_name, "\n")
    }
    cat("Total files renamed:", length(bad_file_names), "\n")

    # J23 / D22 -> June2023 / December2022
    raw_csv <- list.files(rel_raw_dir, pattern = "\\.csv$", full.names = TRUE)
    better_name <- vapply(raw_csv, better_fcc_name, FUN.VALUE = character(1))
    rename_results <- file.rename(raw_csv, better_name)
    cat("Total files renamed:", sum(rename_results), "\n")

    ## Convert this release to parquet
    # Written to a temporary directory first, then moved into nbm_raw, so the
    # releases already in nbm_raw are never overwritten.
    tmp_parquet_dir <- paste0(data_dir, "/nbm_raw_tmp")
    unlink(tmp_parquet_dir, recursive = TRUE)

    con <- DBI::dbConnect(duckdb::duckdb(), dbdir = paste0(duck_dir, "/nbm.duckdb"))

    ## I went overkill with that one, it is probably not needed
    DBI::dbExecute(con, "PRAGMA max_temp_directory_size='10GiB'")

    copy_stat <- paste0("
    COPY
        (SELECT
          frn,
          provider_id,
          brand_name,
          location_id,
          technology,
          max_advertised_download_speed,
          max_advertised_upload_speed,
          low_latency,
          business_residential_code,
          state_usps,
          block_geoid as geoid_bl,
          substring(block_geoid, 1, 5) as geoid_co,
          -- file name (not path): bdc_<st>_<tech>_fixed_broadband_<June2026>_<24nov2026>.csv
          strptime(split_part(split_part(parse_filename(filename), '_', 7), '.', 1), '%d%b%Y')::DATE
           as file_time_stamp,
          strptime(split_part(parse_filename(filename), '_', 6), '%B%Y')::DATE as release
        FROM
        read_csv(
                 '", rel_raw_dir, "/*.csv',
                  types = {
                            'frn'        : 'VARCHAR(10)',
                            'provider_id': 'TEXT',
                            'brand_name' : 'TEXT',
                            'location_id': 'TEXT',
                            'technology' : 'VARCHAR(2)',
                            'max_advertised_download_speed' : INTEGER,
                            'max_advertised_upload_speed' : INTEGER,
                            'low_latency' : 'BOOLEAN',
                            'business_residential_code': 'VARCHAR(1)',
                            'state_usps' : 'VARCHAR(2)',
                            'block_geoid': 'VARCHAR(15)'
        },
                  ignore_errors = true,
                  delim=',', quote='\"',
                  new_line='\\n', skip=0,
                  header=true, filename=true))
        TO '", tmp_parquet_dir, "' (FORMAT 'parquet', PARTITION_BY(release, state_usps, technology), OVERWRITE true);
        "
    )

    cat(copy_stat)

    DBI::dbExecute(con, copy_stat)

    DBI::dbDisconnect(con)

    # The release parsed from the file names must match the release we asked for
    written <- list.files(tmp_parquet_dir)
    expected <- paste0("release=", release_date)
    if (!identical(written, expected)) {
      stop(sprintf("Expected only %s in %s, got: %s",
                   expected, tmp_parquet_dir, paste(written, collapse = ", ")))
    }

    file.rename(file.path(tmp_parquet_dir, expected), file.path(data_raw, expected))
    unlink(tmp_parquet_dir, recursive = TRUE)

    print(paste0("Added ", file.path(data_raw, expected)))
  }
}


# system("aws s3 sync nbm_raw s3://cori.data.fcc/nbm_raw")

# ## update January 2025, adding June2024
# # assuming list of csv in data_swamp

# library(duckdb)

# con <- DBI::dbConnect(duckdb::duckdb(),  tempfile())

# # I needed to run because FCC naming J24 can be june, january ... 
# data_dir <- "data_swamp/10dec2024/"

# raw_csv <- list.files(data_dir, pattern = "*.csv", recursive = TRUE)
# raw_csv <- paste0(data_dir, raw_csv)

# # better names is defined above
# better_name <- vapply(raw_csv, better_fcc_name, FUN.VALUE = character(1))

# file.rename(raw_csv, better_name)


# ## I went overkill with that one, it is probably not needed
# DBI::dbExecute(con, "PRAGMA max_temp_directory_size='10GiB'")

# copy_stat <- "
# COPY
#     (SELECT 
#       frn, 
#       provider_id, 
#       brand_name,
#       location_id,
#       technology,
#       max_advertised_download_speed,
#       max_advertised_upload_speed,
#       low_latency,
#       business_residential_code,
#       state_usps,
#       block_geoid as geoid_bl, 
#       substring(block_geoid, 1, 5) as geoid_co,
#       strptime(split_part(split_part(filename, '_', 8), '.', 1), '%d%b%Y')::DATE
#        as file_time_stamp,
#       strptime(split_part(filename, '_', 7), '%B%Y')::DATE as release 
#     FROM 
#     read_csv(
#              'data_swamp/10dec2024/*.csv',
#               types = { 
#                         'frn'        : 'VARCHAR(10)',
#                         'provider_id': 'TEXT',
#                         'brand_name' : 'TEXT',
#                         'location_id': 'TEXT', 
#                         'technology' : 'VARCHAR(2)', 
#                         'max_advertised_download_speed' : INTEGER,
#                         'max_advertised_upload_speed' : INTEGER,
#                         'low_latency' : 'BOOLEAN',
#                         'business_residential_code': 'VARCHAR(1)',
#                         'state_usps' : 'VARCHAR(2)',
#                         'block_geoid': 'VARCHAR(15)'  
#     },   
#               ignore_errors = true,         
#               delim=',', quote='\"',
#               new_line='\\n', skip=0, 
#               header=true, filename=true))
#     TO 'nbm_raw' (FORMAT 'parquet', PARTITION_BY(release, state_usps, technology)
#     );"

# DBI::dbExecute(con, copy_stat)

# DBI::dbDisconnect(con)

# system("aws s3 sync nbm_raw/release=2024-12-01 s3://cori.data.fcc/nbm_raw/release=2024-12-01")
