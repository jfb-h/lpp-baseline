library(duckplyr)
library(ggplot2)

theme_set(theme_light())

sector_names <- read_parquet_duckdb("data/sector_name.parquet") |> collect()

sectors <- read_parquet_duckdb("data/sectors.parquet") |>
  collect() |>
  summarize(
    employee_count = sum(employee_count),
    company_count = sum(company_count),
    .by = c(year, commune, sector_code)
  ) |>
  mutate(
    employee_count_total = sum(employee_count),
    .by = c(year, commune)
  ) |>
  arrange(year, commune, sector_code)

population <- read_parquet_duckdb("data/population.parquet") |>
  collect() |>
  rename(
    commune = buyer_unit_commune, population = Poblacion
  )

regionals <- sectors |>
  summarize(
    employee_count_total = first(employee_count_total),
    employee_count = median(employee_count),
    company_count = median(company_count),
    .by = c(commune, sector_code)
  ) |>
  left_join(
    select(population, commune, population),
    by = "commune"
  )

procurement <- read_parquet_duckdb("data/procurement.parquet") |>
  summarize(
    year = min(year),
    buyer_commune = min(buyer_commune),
    supplier_commune = min(supplier_commune),
    buyer_region = min(buyer_region),
    supplier_region = min(supplier_region),
    class = min(class),
    n_items = n(),
    sector_code = min(sector_code),
    purchase_total_amount_clp = min(purchase_total_amount_clp),
    .by = purchase_id
  )

amounts_agg <- procurement |>
  summarize(
    n = n(),
    amount_local = sum(if_else(buyer_commune == supplier_commune, purchase_total_amount_clp, 0), na.rm = TRUE),
    amount_nonlocal = sum(if_else(buyer_commune != supplier_commune, purchase_total_amount_clp, 0), na.rm = TRUE),
    .by = c(buyer_region, buyer_commune, sector_code)
  ) |>
  arrange(buyer_region, buyer_commune, sector_code) |>
  rename(region = buyer_region, commune = buyer_commune)


df <- left_join(amounts_agg, regionals, by = c("commune" = "commune", "sector_code"))

arrow::write_parquet(df, "data/data-aggregated.parquet")

# df <- procurement |>
#   left_join(
#     sectors,
#     by = c("year" = "year", "buyer_commune" = "commune", "sector_code" = "sector_code")
#   ) |>
#   left_join(
#     population,
#     by = c("buyer_commune" = "commune")
#   )
#
# modeldata <- df |>
#   mutate(
#     y = if_else(class == "intra_commune", 1, 0),
#     yr = if_else(class == "intra_region", 1, 0)
#   ) |>
#   select(
#     purchase_id, n_items,
#     year,
#     commune = buyer_commune,
#     region = buyer_region,
#     sector = sector_code,
#     y, yr,
#     purchase_total_amount_clp = purchase_total_amount_clp,
#     population = population,
#     employees = employee_count,
#     total_employees = employee_count_total,
#     companies = company_count,
#   ) |>
#   as_tibble() |>
#   dplyr::mutate(
#     year = year,
#     commune = factor(commune),
#     region = factor(region),
#     sector = factor(sector),
#   )
#
# modeldata_agg <- modeldata |>
#   summarize(
#     n = n(), # total # purchases
#     amount = sum(purchase_total_amount_clp),
#     y_amount = sum(purchase_total_amount_clp[y == 1]),
#     yr_amount = sum(purchase_total_amount_clp[yr == 1]),
#     y = sum(y), # intra-commune # purchases
#     yr = sum(yr), # intra-region # purchases
#     population = first(population),
#     employees = first(employees),
#     total_employees = first(total_employees),
#     companies = first(companies),
#     .by = c(year, commune, region, sector)
#   ) |>
#   filter(
#     year > 2006,
#   ) |>
#   arrange(
#     year, region, commune, sector
#   ) |>
#   as_tibble()
#
# arrow::write_parquet(modeldata, "data/modeldata.parquet")
# arrow::write_parquet(modeldata_agg, "data/modeldata-aggregated.parquet")
