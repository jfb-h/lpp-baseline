library(tidyverse)
library(arrow)

raw <- arrow::read_parquet("data/modeldata-aggregated.parquet")

# sectornames <- arrow::read_parquet("data/sector_name.parquet")

sectornames <- tribble(
~sector_code, ~sector,
 "A", "Agriculture",
 "B", "Mining",
 "C", "Manufacturing",
 "D", "Electricity & gas supply",
 "E", "Water & waste services",
 "F", "Construction",
 "G", "Wholesale & retail trade; repairs",
 "H", "Transport & storage",
 "I", "Accommodation & food services",
 "J", "Information & communications",
 "K", "Financial & insurance services",
 "L", "Real estate",
 "M", "Professional & technical services",
 "N", "Administrative & support services",
 "O", "Public administration & defense",
 "P", "Education",
 "Q", "Health & social care",
 "R", "Arts, entertainment & recreation",
 "S", "Other services",
 "T", "Household activities",
 "U", "Extraterritorial organizations"
)

other_levels <- c("X", "L", "T", "S", "K", "E", "O", "E", "D", "B")
other_levels <- c("U", "T")

df <- raw |>
  rename(sector_code = sector) |> left_join(sectornames) |> mutate(
    local_share = y / n,
    sector_code = forcats::fct_other(sector_code, drop = other_levels)
)

# capitals and region names

capitals <- c(
  "arica y parinacota" = "arica",
  "tarapacá" = "iquique",
  "antofagasta" = "antofagasta",
  "atacama" = "copiapo",
  "coquimbo" = "la serena",
  "valparaíso" = "valparaiso",
  "metropolitana de santiago" = "santiago",
  "libertador general bernardo o'higgins" = "rancagua",
  "maule" = "talca",
  "ñuble" = "chillan",
  "biobío" = "concepcion",
  "la araucanía" = "temuco",
  "los ríos" = "valdivia",
  "los lagos" = "puerto montt",
  "aysén del general carlos ibáñez del campo" = "coyhaique",
  "magallanes y de la antártica" = "punta arenas"
)

regions <- names(capitals)

df$region <- fct_relevel(df$region, regions)

levels(df$region) <- str_to_title(
  levels(fct_recode(df$region,
    "Aysén" = "aysén del general carlos ibáñez del campo",
    "O'Higgins" = "libertador general bernardo o'higgins"
  ))
)

df$capital <- ifelse(df$commune %in% capitals, 1, 0)

arrow::write_parquet(df, "data/modeldata-cleaned.parquet")
