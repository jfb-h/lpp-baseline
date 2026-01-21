library(tidyverse)
library(scales)
library(gghighlight)
library(ggrepel)
library(mgcv)

theme_set(theme_light())

df_raw <- arrow::read_parquet("data/modeldata-aggregated.parquet")

# Marginalize over sectors - we're only interested in communes

df_raw <- df_raw |>
  summarize(
    y = sum(y, na.rm = TRUE),
    yr = sum(yr, na.rm = TRUE),
    n = sum(n, na.rm = TRUE),
    population = first(population),
    employees = sum(employees, na.rm = TRUE),
    companies = sum(companies, na.rm = TRUE),
    .by = c(region, commune, sector)
  ) |>
  arrange(region, commune, sector)

topk <- df_raw |>
  summarize(y = sum(y), .by = sector) |>
  slice_max(y, n = 5) |>
  pull(sector) |>
  fct_drop() |>
  as.character()

df <- df_raw |>
  mutate(sector = factor(
    fct_other(sector, keep = topk, other_level = "Other"),
    levels = c(topk, "Other")
  )) |>
  mutate(commune = reorder(commune, ifelse(sector == "C", y, 0), fun = sum)) |>
  filter(population > 50000) |>
  drop_na()

p <- ggplot(df, aes(y, commune, fill = sector)) +
  geom_col(position = "fill") +
  scale_x_continuous(labels = scales::percent) +
  scale_fill_brewer(palette = "Set3") +
  theme(legend.position = "bottom") +
  guides(fill = guide_legend(nrow = 1)) +
  labs(x = "Share of local purchases", y = "")

scale <- 1.2

ggsave(
  "figures/figure-sectors-localonly.png", p,
  width = 21 * scale, height = 29 * scale, units = "cm"
)

p <- ggplot(df, aes(n, commune, fill = sector)) +
  geom_col(position = "fill") +
  scale_x_continuous(labels = scales::percent) +
  scale_fill_brewer(palette = "Set3") +
  theme(legend.position = "bottom") +
  guides(fill = guide_legend(nrow = 1)) +
  labs(x = "Share of total purchases", y = "")

scale <- 1.2

ggsave(
  "figures/figure-sectors-allpurchases.png", p,
  width = 21 * scale, height = 29 * scale, units = "cm"
)
