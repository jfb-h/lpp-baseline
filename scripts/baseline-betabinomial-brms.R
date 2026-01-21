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

df_raw <- arrow::read_parquet("data/modeldata-cleaned.parquet") |>
  summarize(
    n = sum(n), y = sum(y), yr = sum(yr),
    amount = sum(amount), y_amount = sum(y_amount), yr_amount = sum(yr_amount),
    population = median(population),
    companies = median(companies),
    capital = first(capital),
    log_population = log10(1 + first(population)),
    log_companies = log10(1 + first(companies)),
    .by = c(commune, region, sector_code, sector)
  ) |>
  drop_na()

pop_region <- df_raw |>
  mutate(total_companies = sum(companies), .by = commune) |>
  distinct(region, commune, population, total_companies) |>
  summarize(
    population_region = sum(population),
    companies_region = sum(total_companies),
    .by = region
  )

df <- left_join(df_raw, pop_region)

var_label(df$log_population) <- "log10(1 + Population)"
var_label(df$log_companies) <- "log10(1 + # Companies)"
var_label(df$capital) <- "Capital"

fit <- brm(
  y | trials(n) ~
    log10(1 + population) + log10(1 + companies) +
    log10(1 + population_region) + log10(1 + companies_region) +
    capital +
    # (1 | region / commune) +
    # (1 + log10(1 + companies) | region) + # badly affects posterior geometry
    (1 + log10(1 + companies) | sector),
  data = df, family = beta_binomial(),
  backend = "cmdstanr", algorithm = "sampling",
  cores = 8, chains = 8,
  iter = 1200, warmup = 700, refresh = 10
)

# Plot random effects

re <- ranef(fit)

# re$region |>
#   as_tibble(rownames = "region") |>
#   mutate(region = factor(region, levels = rev(levels(df$region)))) |>
#   ggplot(aes(
#     x = region, y = Estimate.Intercept,
#     ymin = Q2.5.Intercept, ymax = Q97.5.Intercept
#   )) +
#   geom_hline(yintercept = 0, color = "grey20") +
#   geom_point() +
#   geom_linerange() +
#   labs(x = "", y = "Logit offset (random effects)") +
#   coord_flip()
#
# ggsave(
#   "figures/brms-betabinomial-ranef-region.png",
#   width = 18 * scale, height = 10 * scale, units = "cm"
# )

re$sector |>
  as_tibble(rownames = "sector") |>
  ggplot(aes(
    x = sector, y = Estimate.Intercept,
    ymin = Q2.5.Intercept, ymax = Q97.5.Intercept
  )) +
  geom_hline(yintercept = 0, color = "grey20") +
  geom_point() +
  geom_linerange() +
  labs(x = "", y = "Logit offset (random effects)") +
  coord_flip()

ggsave(
  "figures/brms-betabinomial-ranef-sector.png",
  width = 18 * scale, height = 10 * scale, units = "cm"
)

re$sector |>
  as_tibble(rownames = "sector") |>
  ggplot(aes(
    x = Estimate.Intercept, y = Estimate.log101Pcompanies,
    xmin = Q2.5.Intercept, xmax = Q97.5.Intercept,
    ymin = Estimate.log101Pcompanies, ymax = Estimate.log101Pcompanies,
    label = sector
  )) +
  geom_hline(yintercept = 0, color = "grey70") +
  geom_vline(xintercept = 0, color = "grey70") +
  geom_point() +
  ggrepel::geom_text_repel() +
  labs(
    x = "← less likely to be bought locally | more likely to be bought locally →",
    y = "← less dependent on size of local economy | more dependent on size of local economy →"
  )

ggsave(
  "figures/brms-betabinomial-ranef-sector-cor.png",
  width = 18 * scale, height = 16 * scale, units = "cm"
)

# make aggregate commune predictions

pred <- df |> add_epred_rvars(
  fit,
  ndraws = 1000,
  re_formula = ~ (1 | sector) + (1 | region)
)

agg <- pred |> summarize(
  y = sum(y), n = sum(n), s = y / n,
  yhat = rvar_sum(.epred), shat = yhat / n,
  population = first(population), companies = sum(companies),
  capital = first(capital),
  .by = c(commune, region)
)

# postinfo <- list(
#   # data = df, fit = fit,
#   # pred = pred,
#   agg = agg
# )

# saveRDS(postinfo, file = "models/brms-postinfo.rds")

pd <- agg |> mutate(
  capital = factor(
    capital,
    levels = c(1, 0), labels = c("regional capital", "non-capital commune")
  )
)

ggplot(pd, aes(companies, s, color = factor(capital))) +
  stat_pointinterval(
    aes(companies, ydist = shat),
    .width = 0.9, alpha = 0.7, color = "black",
    linewidth = 0.4, size = 0.4
  ) +
  geom_point(size = 1, shape = 3) +
  # geom_text_repel(aes(label = commune), size = 2) +
  facet_wrap(~region) +
  scale_x_log10(labels = scales::label_log()) +
  scale_y_continuous(labels = scales::percent) +
  scale_color_manual(values = c("red", "blue")) +
  theme(legend.position = "bottom") +
  labs(
    x = "# businesses",
    y = "Share of local purchases",
    color = ""
  )

ggsave(
  "figures/figure-predict-communes.png",
  width = 12, height = 7
  # width = 18 * scale, height = 18 * scale, units = "cm"
)
