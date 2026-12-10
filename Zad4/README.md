# Zadanie 4 – modele klasyfikacyjne (zbiór Wesbrook)

## Treść zadania

Proszę zaimportować zbiór Wesbrook znajdujący się pod adresem http://jolej.linuxpl.info/Wesbrook.csv. Następnie proszę
zbudować i sparametryzować modele klasyfikacyjne z wykorzystaniem następujących metod:

1. K-najbliższych sąsiadów
2. Naiwnego klasyfikatora Bayesa
3. Drzew klasyfikacyjnych
4. Lasów losowych (Random Forest)
5. Algorytmu XGBoost
6. Metody SVM

Dla każdego ze zbudowanych modeli proszę wykonać ewaluację z wykorzystaniem macierzy pomyłek, krzywej ROC
i współczynnika AUC. Dla każdego z modeli (poza XGBoost) proszę wykonać walidację krzyżową trzema metodami: k-krotną,
losową i leave-one-out.
Proszę sformułować wnioski.

## Dane

Zbiór Wesbrook przygotowany tak jak w [zadaniu 1](../Zad1/) (te same zmienne i imputacja braków), bez TOTLGIVE, z której
WESBROOK wynika prawie wprost. Zmienna objaśniana WESBROOK (Y/N), klasy po 50%.

## Wyniki

Zbiór testowy (25%) oraz walidacja krzyżowa na zbiorze treningowym (caret::train: 10-krotna, losowa LGOCV 10 × 75/25,
leave-one-out). Walidacji krzyżowej nie robię dla XGBoost (jego parametry są dobrane przez xgb.cv).

| Model | AUC (test) | Trafność (test) | Trafność 10-krotna CV | Trafność losowa CV | Trafność LOOCV |
|-------|------|------|------|------|------|
| KNN (k = 31) | 0,787 | 0,714 | 0,720 | 0,728 | 0,725 |
| Naiwny Bayes | 0,788 | 0,701 | 0,719 | 0,709 | 0,719 |
| Drzewo (rpart, cp z xerror) | 0,773 | 0,718 | 0,706 | 0,710 | 0,729 |
| Las losowy (mtry = 2) | 0,803 | 0,733 | 0,739 | 0,742 | 0,738 |
| XGBoost (max_depth = 2, eta = 0,05) | 0,817 | 0,738 | – | – | – |
| SVM (radial, gamma = 0,01, cost = 10) | 0,813 | 0,725 | 0,745 | 0,736 | 0,740 |

## Pliki

- `zad4.ipynb` – notatnik (R) z rozwiązaniem, opisem kolejnych kroków i wnioskami
- `zad4.R` – ten sam kod jako skrypt R
