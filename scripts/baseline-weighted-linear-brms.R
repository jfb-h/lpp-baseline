library(tidyverse)
library(brms)
library(posterior)
library(tidybayes)
library(gtsummary)
library(labelled)
library(gghighlight)
library(ggrepel)

theme_set(theme_light())
theme_update(
  legend.position = "bottom",
  strip.text = element_text(color = "black", face = "bold", size = 10),
  strip.background = element_rect(fill = "transparent"),
)

raw <- arrow::read_parquet("data/data-aggregated.parquet")

df <- raw |>
  drop_na() |>
  mutate(
    amount_total = amount_local + amount_nonlocal,
    amount_local_log = log10(1 + amount_local),
    amount_nonlocal_log = log10(1 + amount_nonlocal),
    amount_total_log = log10(1 + amount_total),
    population_log = log10(1 + population),
    employee_count_total_log = log10(1 + employee_count_total),
    employee_count_log = log10(1 + employee_count),
    company_count_log = log10(1 + company_count),
    sector_code = forcats::fct_other(sector_code, drop = c("T", "X"))
  )

ggplot(df, aes(company_count, amount_local)) +
  geom_point(size = 0.2) +
  scale_x_log10() +
  scale_y_log10() +
  geom_smooth(method = "lm") +
  facet_wrap(~sector_code, scales = "free")

ggsave("figures/companies-amount_total-by-sector.png", width = 12, height = 12)

# With manually specified per-group sd
# amount_mean | se(sqrt(amount_sd / n), sigma = TRUE) ~ log10(1 + companies),

fit <- brm(
  amount_local_log ~ 1 + amount_total_log + company_count_log +
    (1 + amount_total_log + company_count_log | sector_code),
  data = df,
  backend = "cmdstanr", algorithm = "sampling",
  cores = 8, chains = 8,
  iter = 1200, warmup = 700, refresh = 10
)

pred <- df |> add_epred_rvars(fit)

pred_commune <- pred |>
  as_tibble() |>
  summarize(
    amount_local = sum(amount_local),
    pred = rvar_sum(10^.epred - 1),
    amount_nonlocal = sum(amount_nonlocal),
    company_count = sum(company_count),
    .by = c(region, commune)
  )

p <- pred_commune |>
  ggplot(aes(x = company_count, y = amount_local, ydist = pred)) +
  stat_pointinterval(.width = 0.9, size = 0.8) +
  geom_point(shape = 3, size = 1.2, color = "tomato") +
  scale_x_log10() +
  scale_y_log10() +
  facet_wrap(~region, scales = "free")

ggsave("figures/predictions-amount-local.png", p, width = 12, height = 12)
