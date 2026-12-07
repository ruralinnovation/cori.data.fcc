## Fallbacks for data-raw/ scripts when the FCC API refuses scripted requests.
##
## The FCC metadata endpoints (release list, per-release file list) return
## HTTP 403 to scripts, but load in a browser on the FCC data-download page.
## Responses saved from the browser live under inst/broadbandmap.fcc.gov/,
## mirroring the URL path (https://broadbandmap.fcc.gov/<path> ->
## inst/broadbandmap.fcc.gov/<path>.json), and are backed up in
## s3://cori.data.fcc/broadbandmap.fcc.gov/.
##
## These helpers are for data-raw/ only; nothing in R/ falls back.
## Assumes devtools::load_all() has already run (uses internal download_file()).

fcc_local_dir <- "inst/broadbandmap.fcc.gov"
fcc_s3_dir <- "s3://cori.data.fcc/broadbandmap.fcc.gov"

# Read a saved FCC JSON response: local copy first, else fetch it from S3.
read_fcc_json <- function(rel_path) {
  local_file <- file.path(fcc_local_dir, rel_path)

  if (!file.exists(local_file)) {
    s3_file <- paste0(fcc_s3_dir, "/", rel_path)
    message("Not found locally: ", local_file, "; copying from ", s3_file)
    dir.create(dirname(local_file), recursive = TRUE, showWarnings = FALSE)
    status <- system2("aws", c("s3", "cp", shQuote(s3_file), shQuote(local_file)))
    if (status != 0 || !file.exists(local_file)) {
      stop(sprintf("No saved FCC response for '%s' in %s or %s",
                   rel_path, fcc_local_dir, fcc_s3_dir), call. = FALSE)
    }
  }

  jsonlite::fromJSON(local_file)[["data"]]
}

# get_nbm_release(), falling back to the saved release list.
nbm_release_with_fallback <- function() {
  tryCatch(
    get_nbm_release(),
    error = function(e) {
      message("get_nbm_release() failed (", conditionMessage(e),
              "); falling back to saved downloads.json")
      read_fcc_json("downloads.json")
    }
  )
}

# get_nbm_available(), falling back to the saved per-release file lists.
nbm_available_with_fallback <- function(release) {
  tryCatch(
    get_nbm_available(),
    error = function(e) {
      message("get_nbm_available() failed (", conditionMessage(e),
              "); falling back to saved nbm_get_data_download/<process_uuid>.json files")
      dplyr::bind_rows(lapply(seq_len(nrow(release)), function(i) {
        files <- read_fcc_json(paste0(
          "nbm/map/api/national_map_process/nbm_get_data_download/",
          release$process_uuid[i], ".json"
        ))
        # same column get_nbm_available() adds
        files[["release"]] <- release$filing_subtype[i]
        files
      }))
    }
  )
}

# dl_nbm(), falling back to downloading the files directly from a file list.
# dl_nbm() looks up the file list itself (via get_nbm_available()), which is
# what fails; the file downloads (getNBMDataDownloadFile) are not blocked.
dl_nbm_with_fallback <- function(path_to_dl, release_date, data_type,
                                 data_category, nbm_data) {
  tryCatch(
    dl_nbm(path_to_dl = path_to_dl,
           release_date = release_date,
           data_type = data_type,
           data_category = data_category),
    error = function(e) {
      message("dl_nbm() failed (", conditionMessage(e),
              "); falling back to downloading from the saved file list")

      base_url <- "https://broadbandmap.fcc.gov/nbm/map/api/getNBMDataDownloadFile/"

      to_dl <- nbm_data[nbm_data$release == release_date &
                          nbm_data$data_type == data_type &
                          nbm_data$data_category == data_category, ]

      for (i in seq_len(nrow(to_dl))) {
        dest_file <- paste0(path_to_dl, "/", to_dl$file_name[i], ".zip")

        if (file.exists(dest_file)) {
          print(paste(dest_file, "already downloaded, skipping it"))
          next
        }

        download_file(paste0(base_url, to_dl$id[i], "/1"), dest_file)
      }
    }
  )
}
