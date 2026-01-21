library(tidyverse)
library(brms)
library(ggdist)
library(posterior)

agg <- readRDS("models/brms-postinfo.rds")

pd <- agg$agg |> mutate(
  capital = factor(
    capital, levels = c(1, 0), labels = c("regional capital", "non-capital commune"))
)

theme_set(theme_light())

p <- ggplot(pd, aes(companies, s, color = factor(capital))) +
  stat_pointinterval(
    aes(companies, ydist = shat), 
    .width = 0.9, alpha = 0.7, color = "black",
    linewidth = 0.4, size = 0.4
  ) +
  geom_point(size = 1, shape = 3) +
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

scale <- 1.2

ggsave(
  "figures/figure-predict-communes.png", p,
  width = 18 * scale, height = 18 * scale, units = "cm"
)

p
