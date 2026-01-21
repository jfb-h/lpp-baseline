library(tidyverse)
library(scales)
library(gghighlight)
library(ggrepel)
library(mgcv)

theme_set(theme_light())
theme_update(
  legend.position = "bottom",
  strip.text = element_text(color = "black", face = "bold", size = 10),
  strip.background = element_rect(fill = "transparent"),
)

df_raw <- arrow::read_parquet("data/modeldata-aggregated.parquet")

# Marginalize over sectors - we're only interested in communes

df <- df_raw |>
  summarize(
    # y = sum(yr, na.rm = TRUE) + sum(y, na.rm = TRUE),
    y = sum(y_amount, na.rm = TRUE),
    yr = sum(y_amount, na.rm = TRUE) + sum(yr_amount, na.rm = TRUE),
    n = sum(amount, na.rm = TRUE),
    n_purchases = sum(n, na.rm = TRUE),
    population = first(population),
    employees = sum(employees, na.rm = TRUE),
    companies = sum(companies, na.rm = TRUE),
    .by = c(region, commune, year)
  ) |>
  arrange(region, commune, year)

# Extreme trends for inspection and outlier identification

extremes <- summarize(
  df,
  max = max(y / n),
  min = min(y / n),
  diff = max - min,
  population = first(population),
  .by = commune
)

p_extremes <- ggplot(extremes, aes(population, diff)) +
  geom_point() +
  gghighlight(diff > 0.6) +
  geom_text_repel(
    data = filter(extremes, diff > 0.6),
    aes(label = commune)
  ) +
  labs(x = "Population", y = "diff(share local)") +
  scale_x_log10(labels = scales::label_log())

ggsave("figures/extremes-diff.png", p_extremes)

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

# selected outlier communes

communes <- c("florida", "el bosque", "queilen", "punta arenas")

# plot trends by region with capitals and outliers highlighted

df_highlight <- filter(df, commune %in% communes) |> arrange(region, commune, year)
df_regional <- summarize(df, share = sum(y) / sum(n), .by = region)
df_capital <- filter(df, commune %in% capitals)

p <- ggplot(df, aes(year, y / n, group = commune)) +
  geom_line(color = "navyblue", alpha = 0.2, linewidth = 0.2) +
  geom_line(
    data = df_capital,
    aes(group = commune), color = "navyblue"
  ) +
  # geom_line(
  #   data = df_highlight,
  #   aes(group = commune), color = "orange"
  # ) +
  # geom_smooth(se = FALSE, group = "", color = "grey40", linewidth = 0.6) +
  geom_hline(aes(yintercept = mean(y / n)), linetype = "dashed", color = "tomato") +
  geom_hline(data = df_regional, aes(yintercept = share)) +
  # geom_text_repel(
  #   data = slice_head(df_highlight, n = 1, by = commune),
  #   aes(label = str_to_title(commune)), color = "orange", hjust = 1, size = 3
  # ) +
  geom_text_repel(
    data = slice_tail(df_capital, n = 1, by = commune),
    aes(label = str_to_title(commune)), color = "navyblue", hjust = 1, size = 3
  ) +
  facet_wrap(~region) +
  scale_y_continuous(labels = scales::percent) +
  labs(x = "", y = "Share of local spending") +
  theme(
    # panel.grid.major.x = element_blank(),
    # panel.grid.major.y = element_blank(),
    panel.grid.minor.x = element_blank(),
    panel.grid.minor.y = element_blank(),
  )

# scale <- 1.2
# ggsave(
#   "figures/figure-trends.png", p,
#   width = 21 * scale, height = 22.7 * scale, units = "cm"
# )

ggsave("figures/figure-trends.png", p, width = 12, height = 7)
