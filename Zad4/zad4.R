library(tidyverse)
library(caret)
library(ROCR)
library(gridExtra)

options(repr.plot.width = 10, repr.plot.height = 7)


#1. wczytanie i przygotowanie danych (tak jak w zadaniu 1)

wesbrooks <- read_csv('http://jolej.linuxpl.info/Wesbrook.csv',
                      col_types = "ifnDiffffffffcffffinnnnnnnfnnnn",
                      locale = locale(date_format = "%m/%d/%Y"))

# zmienne wybrane w zadaniu 1, bez TOTLGIVE (WESBROOK wynika prawie wprost z wpłat)
Wesbrook2 <- wesbrooks %>%
  select(WESBROOK, GRADYR1, FACULTY1, SEX, MARITAL, PARENT, CHILD, SPOUSE, FACSTAFF, ATHLTCS, OTHERACT,
         PROV, AVE_INC, DWEL_VAL) %>%
  mutate(GRADUATED = factor(!is.na(GRADYR1))) %>%
  mutate(GRADYR1 = ifelse(is.na(GRADYR1), median(GRADYR1, na.rm = TRUE), GRADYR1)) %>%
  mutate(FACULTY1 = as.factor(ifelse(is.na(FACULTY1), "NONE", as.character(FACULTY1)))) %>%
  mutate(MARITAL = as.factor(ifelse(is.na(MARITAL), "U", as.character(MARITAL)))) %>%
  mutate(PROV = as.factor(ifelse(is.na(PROV), "BC", as.character(PROV)))) %>%
  mutate(AVE_INC = ifelse(is.na(AVE_INC), median(AVE_INC, na.rm = TRUE), AVE_INC)) %>%
  mutate(DWEL_VAL = ifelse(is.na(DWEL_VAL), median(DWEL_VAL, na.rm = TRUE), DWEL_VAL))

table(Wesbrook2$PROV)
table(Wesbrook2$MARITAL)

# bardzo rzadkie kategorie łączę w jedną
Wesbrook2 <- Wesbrook2 %>%
  mutate(PROV = fct_lump_min(PROV, 20, other_level = "OTHER")) %>%
  mutate(MARITAL = fct_lump_min(MARITAL, 20, other_level = "OTHER")) %>%
  mutate(WESBROOK = factor(WESBROOK, levels = c("N", "Y")))

sum(is.na(Wesbrook2))
glimpse(Wesbrook2)
prop.table(table(Wesbrook2$WESBROOK))



#2. podział na zbiór treningowy i testowy 75/25

set.seed(1234)
sample_set <- createDataPartition(y = Wesbrook2$WESBROOK, p = .75, list = FALSE)
wes_train <- Wesbrook2[sample_set, ]
wes_test <- Wesbrook2[-sample_set, ]

prop.table(table(wes_train$WESBROOK))
prop.table(table(wes_test$WESBROOK))

# ocena modelu na zbiorze testowym: macierz pomyłek, krzywa ROC i AUC
wyniki <- list()

ocena <- function(prob, nazwa) {
  pred <- factor(ifelse(prob > 0.5, "Y", "N"), levels = c("N", "Y"))
  cm <- confusionMatrix(pred, wes_test$WESBROOK, positive = "Y")
  print(cm)

  roc_pred <- prediction(predictions = prob, labels = wes_test$WESBROOK)
  roc_perf <- performance(roc_pred, measure = "tpr", x.measure = "fpr")
  plot(roc_perf, main = paste("ROC Curve -", nazwa), col = "red", lwd = 3)
  abline(a = 0, b = 1, lwd = 3, lty = 2, col = 1)

  auc_perf <- performance(roc_pred, measure = "auc")
  auc <- unlist(slot(auc_perf, "y.values"))
  print(paste("AUC =", round(auc, 4)))

  list(roc = roc_perf,
       miary = c(Accuracy = unname(cm$overall["Accuracy"]), Kappa = unname(cm$overall["Kappa"]),
                 Sensitivity = unname(cm$byClass["Sensitivity"]), Specificity = unname(cm$byClass["Specificity"]),
                 AUC = auc))
}



#3. K-najbliższych sąsiadów

normalize <- function(x) {
  return((x - min(x)) / (max(x) - min(x)))
}

library(dummies)

wes_knn <- Wesbrook2 %>%
  mutate(across(c(GRADYR1, AVE_INC, DWEL_VAL), normalize)) %>%
  select(-WESBROOK) %>%
  data.frame()
wes_knn <- dummy.data.frame(data = wes_knn, sep = "_",
                            names = c("FACULTY1", "SEX", "MARITAL", "PARENT", "CHILD", "SPOUSE", "FACSTAFF",
                                      "ATHLTCS", "OTHERACT", "PROV", "GRADUATED"))
dim(wes_knn)

knn_train <- wes_knn[sample_set, ]
knn_test <- wes_knn[-sample_set, ]
knn_train_labels <- wes_train$WESBROOK

library(class)

# wybór k: walidacja leave-one-out na zbiorze treningowym (knn.cv)
k_wyniki <- tibble(k = c(1, 3, 5, 7, 9, 11, 15, 21, 31, 45, 61, 81)) %>%
  mutate(Accuracy = map_dbl(k, function(k) {
    set.seed(1234)
    mean(knn.cv(train = knn_train, cl = knn_train_labels, k = k) == knn_train_labels)
  }))
k_wyniki

k_wyniki %>%
  ggplot(aes(x = k, y = Accuracy)) +
  geom_point(size = 3, color = "steelblue") +
  geom_line(color = "steelblue") +
  labs(title = "KNN - accuracy (leave-one-out) vs k", x = "k", y = "Accuracy") +
  theme_minimal() +
  theme(text = element_text(size = 14))

k_best <- k_wyniki$k[which.max(k_wyniki$Accuracy)]
k_best

set.seed(1234)
knn_pred <- knn(train = knn_train, test = knn_test, cl = knn_train_labels, k = k_best, prob = TRUE)
# attr "prob" to odsetek głosów zwycięskiej klasy, zamieniam go na prawdopodobieństwo Y
knn_prob <- ifelse(knn_pred == "Y", attr(knn_pred, "prob"), 1 - attr(knn_pred, "prob"))

wyniki$KNN <- ocena(knn_prob, paste0("KNN (k = ", k_best, ")"))



#4. naiwny klasyfikator Bayesa

library(e1071)

wes_nb0 <- naiveBayes(WESBROOK ~ ., data = wes_train, laplace = 0)
wes_nb <- naiveBayes(WESBROOK ~ ., data = wes_train, laplace = 1)
wes_nb

# czy wygładzanie Laplace'a coś zmienia
nb_prob0 <- predict(wes_nb0, wes_test, type = "raw")[, "Y"]
nb_prob <- predict(wes_nb, wes_test, type = "raw")[, "Y"]
summary(abs(nb_prob - nb_prob0))

wyniki$NB <- ocena(nb_prob, "Naive Bayes")



#5. drzewo klasyfikacyjne

library(rpart)
library(rpart.plot)

set.seed(1234)
wes_tree1 <- rpart(WESBROOK ~ ., method = "class", data = wes_train, cp = 0.0000001)

printcp(wes_tree1)
plotcp(wes_tree1)

# cp z najmniejszym błędem walidacji krzyżowej (xerror)
cp_best <- wes_tree1$cptable[which.min(wes_tree1$cptable[, "xerror"]), "CP"]
cp_best

wes_tree <- prune(wes_tree1, cp = cp_best)

options(repr.plot.width = 16, repr.plot.height = 9)
rpart.plot(wes_tree, fallen.leaves = FALSE, tweak = 1.2)

options(repr.plot.width = 10, repr.plot.height = 7)
tree_prob <- predict(wes_tree, wes_test, type = "prob")[, "Y"]
wyniki$DT <- ocena(tree_prob, "Decision tree")



#6. las losowy

library(randomForest)

# wybór mtry na podstawie błędu OOB
set.seed(1234)
rf_mtry <- tibble(mtry = 1:8) %>%
  mutate(OOB = map_dbl(mtry, function(m) {
    rf <- randomForest(WESBROOK ~ ., data = wes_train, ntree = 500, mtry = m)
    rf$err.rate[500, "OOB"]
  }))
rf_mtry

mtry_best <- rf_mtry$mtry[which.min(rf_mtry$OOB)]

set.seed(1234)
wes_rf <- randomForest(WESBROOK ~ ., data = wes_train, ntree = 500, mtry = mtry_best, importance = TRUE)
wes_rf

# błąd w zależności od liczby drzew
plot(wes_rf, main = "Random forest - error vs number of trees")
legend("topright", colnames(wes_rf$err.rate), col = 1:3, lty = 1:3)

varImpPlot(wes_rf, main = "Random forest - variable importance")

rf_prob <- predict(wes_rf, wes_test, type = "prob")[, "Y"]
wyniki$RF <- ocena(rf_prob, "Random forest")



#7. XGBoost

library(xgboost)

x_train <- model.matrix(WESBROOK ~ ., data = wes_train)[, -1]
x_test <- model.matrix(WESBROOK ~ ., data = wes_test)[, -1]
y_train <- as.integer(wes_train$WESBROOK == "Y")
y_test <- as.integer(wes_test$WESBROOK == "Y")

dtrain <- xgb.DMatrix(data = x_train, label = y_train)
dtest <- xgb.DMatrix(data = x_test, label = y_test)

# wybór max_depth i eta 5-krotną walidacją krzyżową (xgb.cv), liczba drzew z early stopping
xgb_siatka <- expand.grid(max_depth = c(2, 3, 4, 6), eta = c(0.05, 0.3))

xgb_siatka$nrounds <- NA
xgb_siatka$AUC <- NA
for (i in 1:nrow(xgb_siatka)) {
  set.seed(1234)
  cv <- xgb.cv(params = list(objective = "binary:logistic", eval_metric = "auc",
                             max_depth = xgb_siatka$max_depth[i], eta = xgb_siatka$eta[i],
                             subsample = 0.8, colsample_bytree = 0.8),
               data = dtrain, nrounds = 1000, nfold = 5, early_stopping_rounds = 30, verbose = 0)
  xgb_siatka$nrounds[i] <- which.max(cv$evaluation_log$test_auc_mean)
  xgb_siatka$AUC[i] <- max(cv$evaluation_log$test_auc_mean)
}
xgb_siatka %>% arrange(desc(AUC))

xgb_best <- xgb_siatka[which.max(xgb_siatka$AUC), ]
xgb_params <- list(objective = "binary:logistic", eval_metric = "logloss",
                   max_depth = xgb_best$max_depth, eta = xgb_best$eta,
                   subsample = 0.8, colsample_bytree = 0.8)

set.seed(1234)
wes_xgb <- xgb.train(params = xgb_params, data = dtrain, nrounds = xgb_best$nrounds, verbose = 0)

xgb.importance(model = wes_xgb) %>% head(10)

xgb_prob <- predict(wes_xgb, dtest)
wyniki$XGB <- ocena(xgb_prob, "XGBoost")



#8. SVM

# siatka parametrów jądra radialnego, tune.svm używa 10-krotnej walidacji krzyżowej
set.seed(1234)
svm_tune <- tune.svm(WESBROOK ~ ., data = wes_train, kernel = "radial",
                     gamma = c(0.005, 0.01, 0.05, 0.1), cost = c(0.1, 1, 10))
summary(svm_tune)

set.seed(1234)
svm_lin <- tune.svm(WESBROOK ~ ., data = wes_train, kernel = "linear", cost = c(0.1, 1))
svm_lin$performances

svm_best <- svm_tune$best.parameters
svm_best

set.seed(1234)
wes_svm <- svm(WESBROOK ~ ., data = wes_train, kernel = "radial",
               gamma = svm_best$gamma, cost = svm_best$cost, probability = TRUE)
wes_svm

svm_pred <- predict(wes_svm, wes_test, probability = TRUE)
svm_prob <- attr(svm_pred, "probabilities")[, "Y"]
wyniki$SVM <- ocena(svm_prob, "SVM")



#9. porównanie modeli na zbiorze testowym

kolory <- c(KNN = "orange", NB = "purple", DT = "darkgreen", RF = "red", XGB = "blue", SVM = "black")

plot(wyniki$KNN$roc, col = kolory["KNN"], lwd = 2, main = "ROC Curves - test set")
for (m in names(wyniki)[-1]) plot(wyniki[[m]]$roc, col = kolory[m], lwd = 2, add = TRUE)
abline(a = 0, b = 1, lwd = 2, lty = 2, col = "grey")
legend("bottomright", legend = paste0(names(wyniki), " (AUC = ", round(sapply(wyniki, function(x) x$miary["AUC"]), 3), ")"),
       col = kolory[names(wyniki)], lwd = 2)

test_tabela <- t(sapply(wyniki, function(x) round(x$miary, 3)))
test_tabela



#10. walidacja krzyżowa: k-krotna, losowa i leave-one-out (bez XGBoost)

# obliczenia równolegle, bo LOOCV to ponad 2000 modeli na każdą metodę
library(doParallel)
cl <- makePSOCKcluster(detectCores() - 1)
registerDoParallel(cl)

# trzy metody walidacji krzyżowej jak na zajęciach
kontrole <- list(
  "k-fold CV" = trainControl(method = "cv", number = 10),
  "random CV" = trainControl(method = "LGOCV", p = .75, number = 10),
  "LOOCV"     = trainControl(method = "LOOCV")
)

# modele z parametrami dobranymi wyżej
wes_train_x <- wes_train %>% select(-WESBROOK) %>% data.frame()

walidacja <- function(kontrola) {
  list(
    KNN = train(x = knn_train, y = knn_train_labels, method = "knn", metric = "Accuracy",
                tuneGrid = data.frame(k = k_best), trControl = kontrola),
    NB = train(x = wes_train_x, y = wes_train$WESBROOK, method = "naive_bayes", metric = "Accuracy",
               tuneGrid = data.frame(laplace = 1, usekernel = FALSE, adjust = 1), trControl = kontrola),
    DT = train(x = wes_train_x, y = wes_train$WESBROOK, method = "rpart", metric = "Accuracy",
               tuneGrid = data.frame(cp = cp_best), trControl = kontrola),
    RF = train(x = wes_train_x, y = wes_train$WESBROOK, method = "rf", metric = "Accuracy", ntree = 500,
               tuneGrid = data.frame(mtry = mtry_best), trControl = kontrola),
    SVM = train(WESBROOK ~ ., data = wes_train, method = "svmRadial", metric = "Accuracy",
                tuneGrid = data.frame(sigma = svm_best$gamma, C = svm_best$cost), trControl = kontrola)
  )
}

set.seed(1234)
cv_modele <- map(kontrole, walidacja)

stopCluster(cl)
registerDoSEQ()

# wyniki poszczególnych iteracji k-krotnej walidacji dla lasu losowego
cv_modele$`k-fold CV`$RF$resample %>%
  arrange(Resample)

cv_modele$`k-fold CV`$RF$resample %>%
  summarise(AvgAccuracy = mean(Accuracy), AvgKappa = mean(Kappa))

# to samo dla losowej walidacji
cv_modele$`random CV`$RF$resample %>%
  arrange(Resample)

# LOOCV: jedna obserwacja testowa na iterację, więc trafność i Kappa liczone są ze wszystkich predykcji razem
cv_modele$LOOCV$RF$results

# średnie wyniki wszystkich modeli i metod
cv_tabela <- imap_dfr(cv_modele, function(modele, metoda) {
  imap_dfr(modele, function(m, nazwa) {
    tibble(Model = nazwa, Metoda = metoda,
           Accuracy = m$results$Accuracy, Kappa = m$results$Kappa,
           SdAccuracy = if (is.null(m$results$AccuracySD)) NA else m$results$AccuracySD)
  })
}) %>%
  mutate(Model = factor(Model, levels = names(cv_modele[[1]])),
         Metoda = factor(Metoda, levels = names(kontrole))) %>%
  mutate(across(where(is.numeric), ~ round(.x, 3)))
cv_tabela

options(repr.plot.width = 14, repr.plot.height = 7)
imap_dfr(cv_modele[c("k-fold CV", "random CV")], function(modele, metoda) {
  imap_dfr(modele, ~ .x$resample %>% mutate(Model = .y, Metoda = metoda))
}) %>%
  mutate(Model = factor(Model, levels = names(cv_modele[[1]]))) %>%
  ggplot(aes(x = Model, y = Accuracy, fill = Metoda)) +
  geom_boxplot() +
  geom_point(data = filter(cv_tabela, Metoda == "LOOCV"), aes(x = Model, y = Accuracy),
             inherit.aes = FALSE, shape = 4, size = 5, stroke = 2) +
  labs(title = "Cross-validation accuracy (X = LOOCV)", x = "Model", y = "Accuracy", fill = "Method") +
  theme_minimal() +
  theme(text = element_text(size = 14))

# zestawienie: walidacja krzyżowa a zbiór testowy
cv_tabela %>%
  select(Model, Metoda, Accuracy) %>%
  pivot_wider(names_from = Metoda, values_from = Accuracy) %>%
  mutate(TestAccuracy = test_tabela[as.character(Model), "Accuracy"],
         TestAUC = test_tabela[as.character(Model), "AUC"])
