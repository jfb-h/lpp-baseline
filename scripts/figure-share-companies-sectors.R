library(tidyverse)
library(arrow)
library(patchwork)
library(mgcv)
library(marginaleffects)

theme_set(theme_light())

theme_set(theme_light())
theme_update(
  legend.position = "bottom",
  strip.text = element_text(color = "black", face = "bold", size = 10),
  strip.background = element_rect(fill = "transparent"),
)

raw <- arrow::read_parquet("data/modeldata-aggregated.parquet")
sectornames <- arrow::read_parquet("data/sector_name.parquet")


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

# other_levels <- c("X", "L", "T", "S", "K", "E", "O", "E", "D", "B")
other_levels <- c("U", "T", "S", "L", "G")

order <- summarize(raw, n = sum(n), amount = sum(amount), .by = c(sector)) |> arrange(-amount)
order |> print(n = 20)

df <- raw |>
  rename(sector_code = sector) |>
  left_join(sectornames) |>
  mutate(
    local_share = y_amount / amount,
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

# aggregate over years for now - temporal variation is not very strong

agg <- df |>
  summarize(
    y = sum(y), n = sum(n),
    y_amount = sum(y_amount),
    yr_amount = sum(yr_amount),
    amount = sum(amount),
    employees = mean(employees, na.rm = T),
    companies = mean(companies, na.rm = T),
    .by = c(commune, region, sector, sector_code)
  ) |>
  mutate(
    total_employees = sum(employees, na.rm = T),
    .by = c(commune, region)
  ) |>
  arrange(region, commune, sector)

# plot commune-level (share of) local purchases against the # of employees in the sectors

p <- agg |>
  drop_na() |>
  filter(sector_code != "Other") |>
  mutate(region = ifelse(region == "Metropolitana De Santiago", "Santiago Metropolitan Region", "Other")) |>
  ggplot(aes(companies, y_amount / amount, color = region)) +
  annotate("rect", xmin = 1, xmax = 10, ymin = 0.01, ymax = Inf, alpha = 0.2, fill = "lightblue") +
  geom_point(alpha = 0.7, size = 0.5) +
  geom_smooth(method = "gam", alpha = 0.2, linewidth = 0.4, se = FALSE) +
  scale_x_log10(labels = scales::label_log()) +
  scale_y_continuous(labels = scales::percent) +
  scale_color_manual(values = c("grey30", "tomato")) +
  facet_wrap(~sector) +
  labs(
    x = "# businesses",
    y = "Share of local spending",
    color = "",
    # title = "Local procurement and the local economy",
    # subtitle = stringr::str_wrap(paste0(
    #   "Dots represent sectoral employment and local (within-commune) procurement purchases within 344 Chilean communes from 2007 - 2024. ",
    #   "The shaded blue areas highlight communes with low sectoral employment (< 10 individuals) ",
    #   "and reveal many communes with non-negligible local procurement despite low sectoral employment. ",
    #   "Colors distinguish communes in the economically and demographically dominant Santiago Metropolitan Region."
    #   ), width= 140),
    # caption = "Data source: Chile Compra"
  ) +
  theme(legend.position = "bottom", strip.text = element_text(color = "black", face = "bold"))

ggsave("figures/sectors-employees-local.png", p, width = 12, height = 7)


# Get R2 for each sector

library(purrr)
library(broom)

plotdata <- agg |>
  drop_na() |>
  filter(sector_code != "Other") |>
  mutate(
    region = ifelse(
      region == "Metropolitana De Santiago",
      "Santiago Metropolitan Region",
      "Other"
    )
  )

r2_by_sector <- plotdata |>
  group_by(sector) |>
  group_modify(~ {
    m <- gam(
      y_amount / amount ~ s(companies, bs = "tp"),
      data = .x,
      method = "REML"
    )
    tibble(
      r2 = round(summary(m)$r.sq, digits = 2)
    )
  })

print(r2_by_sector)
