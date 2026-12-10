library(tidyverse)
library(arules)
library(arulesViz)
library(factoextra)

options(repr.plot.width = 10, repr.plot.height = 7)
options(width = 160)


#------------------------------------------------------------
# CZĘŚĆ 1 - reguły asocjacyjne (zbiór groceries)
#------------------------------------------------------------

#1. wczytanie danych

groceries <- read.transactions("http://jolej.linuxpl.info/groceries.csv", sep = ",")

summary(groceries)

inspect(groceries[1:5])



#2. częstość produktów

itemFrequency(groceries[, "whole milk"])

groceries_frequency <-
  tibble(
    Items = names(itemFrequency(groceries)),
    Frequency = itemFrequency(groceries)
  )

groceries_frequency %>%
  arrange(desc(Frequency)) %>%
  slice(1:10)

groceries_frequency %>%
  arrange(desc(Frequency)) %>%
  slice(1:20) %>%
  ggplot(aes(x = reorder(Items, Frequency), y = Frequency)) +
  geom_col(fill = "steelblue", color = "black") +
  coord_flip() +
  labs(title = "20 most frequent items", x = "Item", y = "Support") +
  theme_minimal() +
  theme(text = element_text(size = 14))

# ile produktów pojawia się przynajmniej raz dziennie (30 razy w miesiącu)
sum(groceries_frequency$Frequency >= 30 / length(groceries))



#3. dobór parametrów

# minimalne wsparcie: wzorzec ma się pojawiać przynajmniej raz dziennie,
# dane są z jednego miesiąca, więc 30 transakcji
30 / length(groceries)

# liczba reguł dla różnych progów wsparcia i ufności
expand.grid(support = c(0.01, 0.005, 0.003, 0.002), confidence = c(0.25, 0.5, 0.75)) %>%
  mutate(rules = map2_int(support, confidence, function(s, c) {
    length(apriori(groceries, parameter = list(support = s, confidence = c, minlen = 2),
                   control = list(verbose = FALSE)))
  })) %>%
  pivot_wider(names_from = confidence, names_prefix = "confidence_", values_from = rules)



#4. generowanie reguł

groceryrules <-
  apriori(groceries,
          parameter = list(
            support = 0.003,
            confidence = 0.5,
            minlen = 2
          ))

groceryrules

summary(groceryrules)

inspect(groceryrules[1:10])

# następniki reguł
sort(table(labels(rhs(groceryrules))), decreasing = TRUE)



#5. najciekawsze reguły

# 10 reguł o największym przyroście
groceryrules %>%
  sort(by = "lift") %>%
  head(n = 10) %>%
  inspect()

# reguły nadmiarowe: istnieje reguła ogólniejsza (krótszy poprzednik) o co najmniej takiej samej ufności
sum(is.redundant(groceryrules))

groceryrules2 <- groceryrules[!is.redundant(groceryrules)]
groceryrules2

# reguły z następnikiem innym niż whole milk i other vegetables
groceryrules2 %>%
  subset(!(rhs %in% c("whole milk", "other vegetables"))) %>%
  sort(by = "lift") %>%
  inspect()

# reguły zawierające wołowinę (beef)
groceryrules2 %>%
  subset(items %in% "beef") %>%
  sort(by = "lift") %>%
  head(n = 10) %>%
  inspect()

# reguły zawierające napoje gazowane (soda)
groceryrules2 %>%
  subset(items %in% "soda") %>%
  sort(by = "lift") %>%
  inspect()

# reguły prowadzące do piwa (bottled beer) - przy ufności 0,5 nie ma żadnej, więc obniżam ją do 0,25
beerrules <-
  apriori(groceries,
          parameter = list(support = 0.003, confidence = 0.25, minlen = 2),
          appearance = list(rhs = "bottled beer"),
          control = list(verbose = FALSE))

beerrules %>%
  sort(by = "lift") %>%
  inspect()



#6. wizualizacja reguł

plot(groceryrules2)

plot(head(sort(groceryrules2, by = "lift"), n = 10), method = "graph")



#------------------------------------------------------------
# CZĘŚĆ 2 - klasteryzacja metodą k-średnich (zbiór mallcustomers)
#------------------------------------------------------------

#7. wczytanie danych

mallcustomers <- read_csv("http://jolej.linuxpl.info/mallcustomers.csv", col_types = "nfncn")

glimpse(mallcustomers)

# Income jest tekstem, np. "15,000 USD" - usuwam " USD" i przecinek i zamieniam na liczbę
mallcustomers <- mallcustomers %>%
  mutate(Income = str_replace_all(Income, c(" USD" = "", "," = ""))) %>%
  mutate(Income = as.numeric(Income))

summary(mallcustomers)

mallcustomers %>%
  ggplot(aes(x = Income, y = SpendingScore)) +
  geom_point(size = 3, color = "steelblue") +
  labs(title = "Mall customers - Income vs SpendingScore", x = "Income (USD)", y = "SpendingScore") +
  theme_minimal() +
  theme(text = element_text(size = 14))



#8. normalizacja

mallcustomers_scaled <- mallcustomers %>%
  select(Income, SpendingScore) %>%
  scale()

summary(mallcustomers_scaled)



#9. wybór liczby klastrów

# metoda łokcia
set.seed(1234)
fviz_nbclust(mallcustomers_scaled, kmeans, method = "wss")

# metoda średniego zarysu
set.seed(1234)
fviz_nbclust(mallcustomers_scaled, kmeans, method = "silhouette")

# statystyka odstępu
set.seed(1234)
fviz_nbclust(mallcustomers_scaled, kmeans, method = "gap_stat")



#10. klasteryzacja k = 5

set.seed(1234)
k_5 <- kmeans(mallcustomers_scaled, centers = 5, nstart = 25)

k_5$size

k_5$centers

fviz_cluster(k_5,
             data = mallcustomers_scaled,
             geom = "point",
             main = "Mall customers segmented by Income and SpendingScore",
             ggtheme = theme_minimal()) +
  theme(text = element_text(size = 14))

mallcustomers <- mallcustomers %>%
  mutate(cluster = as.factor(k_5$cluster))

mallcustomers %>%
  ggplot(aes(x = Income, y = SpendingScore, color = cluster)) +
  geom_point(size = 3) +
  labs(title = "Clusters in original units", x = "Income (USD)", y = "SpendingScore") +
  theme_minimal() +
  theme(text = element_text(size = 14))

# porównanie klastrów, także pod względem zmiennych, których nie użyłem do klasteryzacji (Age, Gender)
mallcustomers %>%
  group_by(cluster) %>%
  summarise(n = n(),
            Income = mean(Income),
            SpendingScore = mean(SpendingScore),
            Age = mean(Age),
            Female = mean(Gender == "Female")) %>%
  mutate(across(c(SpendingScore, Age, Female), ~ round(.x, 2)))

mallcustomers %>%
  ggplot(aes(x = cluster, y = Age, fill = cluster)) +
  geom_boxplot() +
  labs(title = "Age by cluster", x = "Cluster", y = "Age") +
  theme_minimal() +
  theme(text = element_text(size = 14), legend.position = "none")
