# library(cori.data.fcc)
devtools::load_all()

source("data-raw/fcc_fallback.R")

data_dir <- "inst/ext_data/nbm"

source_dir <- paste0(data_dir, "/source")

release <- nbm_release_with_fallback()

nbm_data <- nbm_available_with_fallback(release)

system(sprintf("mkdir -p %s", source_dir))

# this is a big loop
for (i in release$filing_subtype){
  print(paste0("release_date:", i))
  dl_nbm_with_fallback(
    path_to_dl = source_dir,
    release_date = i,
    data_type = "Fixed Broadband",
    data_category = "Nationwide",
    nbm_data = nbm_data)
}
