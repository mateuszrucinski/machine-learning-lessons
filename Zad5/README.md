# Zadanie 5 – reguły asocjacyjne i klasteryzacja k-średnich

## Treść zadania

1. Zaimportować zbiór groceries (http://jolej.linuxpl.info/groceries.csv) – 9835 transakcji z jednego miesiąca z małego
   sklepu spożywczego – i wygenerować reguły asocjacyjne opisujące interesujące wzorce zakupowe.
2. Zaimportować zbiór mallcustomers (http://jolej.linuxpl.info/mallcustomers.csv) – klienci galerii handlowej – i dokonać
   segmentacji klientów metodą k-średnich w oparciu o zmienne Income i SpendingScore.

## Dane

- **groceries** – transakcje, każdy wiersz to lista kupionych produktów (169 różnych produktów)
- **mallcustomers** – 200 klientów: `CustomerID`, `Gender`, `Age`, `Income` (roczny dochód, zapisany jako tekst np. „15,000 USD”),
  `SpendingScore` (ocena wydatków 1–100)

## Wyniki

- **Reguły asocjacyjne** (apriori, wsparcie 0,003 ≈ wzorzec raz dziennie, ufność 0,5): 421 reguł, 407 po usunięciu
  nadmiarowych. 97% reguł kończy się na mleku lub innych warzywach, więc najciekawsze reguły wybieram według przyrostu:
  owoce i warzywa (przyrost do 5,8), nabiał prowadzący do jogurtu, {liquor} => {bottled beer} (przyrost 5,24).
- **k-średnie** (Income i SpendingScore po standaryzacji): metoda łokcia i średniego zarysu wskazują k = 5. Segmenty:
  niski dochód i wysokie wydatki, przeciętni, wysoki dochód i niskie wydatki, wysoki dochód i wysokie wydatki, niski dochód
  i niskie wydatki. Klienci wydający dużo są wyraźnie młodsi.

## Pliki

- `zad5.ipynb` – notatnik (R) z rozwiązaniem, opisem kolejnych kroków i wnioskami
- `zad5.R` – ten sam kod jako skrypt R
