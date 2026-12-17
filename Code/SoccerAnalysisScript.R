# Loading packages needed for analysis
install.packages('countrycode')
library(countrycode)
library(dplyr) 
library(tidyr)
library(readr)
library(ggplot2)
library(tidyverse)
library(stringr)

# Importing datasets

## Teams dataset
teams <- read.csv("teams.csv")
View(teams)
summary(teams) ## getting descriptive statistics about data
glimpse(teams)
## FIFA Ranking Dataset
fifa_ranking <- read.csv("fifa_ranking.csv")
View(fifa_ranking)
summary(fifa_ranking)   ## getting descriptive statistics about data
glimpse(fifa_ranking)
## Teams Stats dataset
team_key_stats <- read.csv("team_key_stats.csv")
View(team_key_stats) 
summary(team_key_stats) ## getting descriptive statistics about data
glimpse(team_key_stats)
## attempts at goal
attemps_at_goal <- read.csv("attempts_at_goal.csv")
View(attemps_at_goal)
summary(attemps_at_goal)
glimpse(attemps_at_goal)

# EDA & Data wrangling
## Cleaning FIFA ranking table
### Wrangling
clean_rank <- fifa_ranking %>%
  select(Team,RK)%>%  # subsetting needed columns
  rename(Initial_rank = RK) %>% # changing RK to intial rank for familiarity
  
  separate_wider_delim(cols = Initial_rank,
                       delim = " ",   ## Separating excess numbers by space
                       names = 'Initial_rank',
                       too_many = 'drop') %>%
  mutate(Initial_rank = as.numeric(Initial_rank)) %>% # Having variable as a numreic type
  mutate(Final_rank= case_when(  # manually adding final standing as there was no source :(
    Team == "ESP" ~ 1,
    Team == "ARG" ~ 2,
    Team == "ENG" ~ 3 ,
    Team == "FRA" ~ 4,
    Team == "NOR" ~ 5,
    Team == "BEL" ~ 6,
    Team == "MAR" ~ 7,
    Team ==  "SUI" ~ 8,
    Team == "MEX" ~ 9,
    Team == "COL" ~ 10,
    Team == "BRA" ~ 11,
    Team == "USA" ~ 12,
    Team == "POR" ~ 13,
    Team == "CAN" ~ 14,
    Team == "EGY" ~ 15,
    Team =="PAR" ~ 16,
    Team == "NED" ~ 17,
    Team == "GER" ~ 18,
    Team == "CIV" ~ 19,
    Team == "CRO" ~ 20,
    Team == "JPN" ~ 21,
    Team == "AUS" ~ 22,
    Team == "COD" ~ 23,
    Team == "GHA" ~ 24,
    Team == "ECU" ~ 25,
    Team == "RSA" ~ 26,
    Team == "SWE" ~ 27,
    Team == "AUT" ~ 28,
    Team == "BIH" ~ 29,
    Team == "ALG" ~ 30,
    Team == "SEN" ~ 31,
    Team == "CPV" ~ 32,
    Team == "IRN" ~ 33,
    Team == "KOR" ~ 34,
    Team == "TUR" ~ 35,
    Team == "SCO" ~ 36,
    Team == "URU" ~ 37,
    Team == "KSA" ~ 38,
    Team == "CZE" ~ 39,
    Team == "NZL" ~ 40,
    Team == "QAT" ~ 41,
    Team ==  "CUW" ~ 42,
    Team == "PAN" ~ 43,
    Team == "JOR" ~ 44,
    Team == "HAI" ~ 45,
    Team == "UZB" ~ 46,
    Team == "TUN" ~ 47,
    Team == "IRQ" ~ 48
  ))
### Filtering
clean_rank <- clean_rank |>
  select(Team,Initial_rank,Final_rank) |>
  arrange(Team,Final_rank) |> ## arranging columns order in terms of team then final rank
  filter(!is.na(Final_rank)) |>  # removing teams that did not participate
  mutate(                        # categorizing teams into 5 groups
    seed_group = case_when(
      Initial_rank >= 1  & Initial_rank <= 12 ~ "Seeds 1-12",
      Initial_rank >= 13 & Initial_rank <= 24 ~ "Seeds 13-24",
      Initial_rank >= 25 & Initial_rank <= 36 ~ "Seeds 25-36",
      Initial_rank >= 37 & Initial_rank <= 48 ~ "Seeds 37-48",
      TRUE ~ 'Unseeded')
  )


### Joining clean rank and fifa ranking tables 

clean_rank <- clean_rank %>%
  left_join(
    fifa_ranking,
    by = c("Team" = "Team") # Joining on the mutual column
  )
View(clean_rank)
write.csv(clean_rank,'clean_rank.csv')

glimpse(clean_rank)  ## getting brief summary about data
summary(clean_rank)


## Wrangling key stats 
team_stats_wide <- team_key_stats %>%
  filter(team_id != "CONTEST") %>% # removing teams with consent row
  select(match_id, team, team_id, metric, value) %>% # subsetting
  pivot_wider(
    names_from  = metric,
    values_from = value
  )

View(team_stats_wide) ## getting brief summary about data
glimpse(team_stats_wide)
summary(team_stats_wide)

d <- team_key_stats %>% filter(team_id != "CONTEST")
View(d) # 32 entries / match for 2 team --> having 16 metric per


main_vals <- d %>%
  transmute(team, match_id,
            metric = str_remove(metric, "\\s*\\(.*\\)"),
            v = parse_number(raw))


bracket_vals <- d %>%    # number in brackets only and removing excess
  filter(str_detect(raw, "\\(")) %>%
  transmute(team, match_id,  # creating new columns while keeping some of the selected as well
            metric = paste(str_remove(metric, "\\s*\\(.*\\)"), "-",
                           str_extract(metric, "(?<=\\().*(?=\\))")),
            v = as.numeric(str_extract(raw, "(?<=\\()[0-9.]+(?=\\))")))

country_avg_stats <- bind_rows(main_vals, bracket_vals) %>% #c stacking main_vals over bracket_vals
  group_by(country = team, metric) %>% # country constituting a case
  summarize(avg = round(mean(v, na.rm = TRUE), 2), .groups = "drop") %>%
  pivot_wider(names_from = metric, values_from = avg, names_prefix = "avg_")


country_avg_stats <- country_avg_stats |>
  mutate(
    xG_difference = avg_Goals - avg_xG,
    efficiency = avg_Goals / `avg_Attempts at Goal - On Target`,
    efficiency = round(efficiency, 2))
write_csv(country_avg_stats, "country_avg_stats.csv") # Saving new dataset locally
View(country_avg_stats)
glimpse(country_avg_stats)
summary(country_avg_stats)

## Exploring some variables of interest 
stats_of_team <- country_avg_stats %>%
  select(country,`avg_Attempts at Goal`,`avg_Attempts at Goal - On Target`,
         `avg_Completed Line Breaks`,avg_Goals,avg_Possession,avg_xG
         )


# Visualizations
## Standing vs Seeding
ggplot(clean_rank, aes(x = seed_group, y = Final_rank)) +
  geom_boxplot(fill = "lightblue") +
  scale_y_reverse() + # having the standing reveresed for better results obviously 
   labs(
    title = "Better seeding, Better standing?!",
    x = "Seed group",
    y = "Standing"
  ) +
  theme_minimal()

## xG vs Actual goals for all countries
goals_long <- country_avg_stats %>%
  select(country, avg_Goals, avg_xG) %>%
  pivot_longer(
    cols = c(avg_Goals, avg_xG),
    names_to = "Measure",
    values_to = "Goals"
  )
  
ggplot(goals_long,
        aes(x = Goals, y = country, fill = Measure)) +
  geom_col(position = "dodge") +
  scale_fill_manual(
      values = c(
        "avg_Goals" = "#F8766D",
        "avg_xG" = "#00BFC4"
      ),
      labels = c(
        "Actual Goals",
        "Expected Goals (xG)"
      )
    ) +
  labs(
      title = "Actual Goals vs. xG",
      x = "Tournament Goals",
      y = "Team",
      fill = "Measure"
    ) +
    
  theme_minimal()
  

