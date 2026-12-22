// Codice eseguito: `run-box` con SQL e Python.
//
// I risultati stanno in `code.run.json`. Dopo aver cambiato un blocco:
//
//   uv run --with seaborn scripts/run-code.py --root . examples/code.typ

#import "@preview/touying:0.8.1": *
#import "../uniud-theme.typ": *

#show: uniud-theme.with(
  lang: "it",
  wide: true,
  run-results: json("code.run.json"),
  config-info(
    title: [Codice eseguito],
    subtitle: [SQL e Python con il loro risultato],
    author: [Prof. Mario Rossi],
    date: [Udine, 22 dicembre 2026],
    institution: [Università degli Studi di Udine],
  ),
)

#let shop = run-box.with(db: "assets/shop.sql", numbered: true)

#title-slide()

= SQL

== Una query e il suo risultato

#shop(caption: [prodotti sopra i 100 euro], highlight: 3)[
  ```sql
  SELECT name, price, in_stock
  FROM product
  WHERE price > 100
  ORDER BY price;
  ```
]

== Passi sul codice, poi il risultato con un clic

#shop(steps: (none, "1", "2"), reveal: true, columns: (3fr, 2fr))[
  ```sql
  SELECT count(*) AS products, 7 / 2 AS ratio,
         round(avg(price), 2) AS average
  FROM product;
  ```
]

== Una sessione prosegue da un blocco all'altro

#shop(session: "scorte")[
  ```sql
  UPDATE product
  SET in_stock = in_stock - 2
  WHERE code = 'P-3';
  ```
]

#shop(session: "scorte")[
  ```sql
  SELECT name, in_stock
  FROM product
  WHERE code = 'P-3';
  ```
]

== Un errore voluto

#shop(session: "scorte", error: true, arrange: "below")[
  ```sql
  UPDATE product SET in_stock = in_stock - 1 WHERE code = 'P-3';
  ```
]

== Il risultato come tabella corporate

#shop(echo: false, output: "table", rows: 3)[
  ```sql
  SELECT * FROM product;
  ```
]

= Python

== Un ciclo e quello che stampa

#run-box(numbered: true, steps: (none, "1", "3-4"))[
  ```python
  prices = [34.9, 149.0, 59.5]

  for p in prices:
      print(f"{p:7.2f} -> {p * 1.22:7.2f}")
  ```
]

== L'ultima espressione si mostra da sola

#run-box(session: "media")[
  ```python
  from statistics import mean
  prices = [34.9, 149.0, 59.5]
  ```
]

#run-box(session: "media")[
  ```python
  round(mean(prices), 2)
  ```
]

== Un errore in Python

#run-box(error: true, size: .7em)[
  ```python
  stock = {"P-1": 12}
  stock["P-9"]
  ```
]

== Un grafico nello stile d'Ateneo

#run-box(columns: (5fr, 4fr))[
  ```python
  import matplotlib.pyplot as plt

  mesi = ["gen", "feb", "mar", "apr", "mag"]
  plt.plot(mesi, [12, 15, 14, 19, 23], label="Udine")
  plt.plot(mesi, [9, 11, 13, 12, 16], label="Gorizia")
  plt.title("Ordini evasi per sede")
  plt.ylabel("ordini")
  plt.legend()
  ```
]

== Una mappa di calore con seaborn

#run-box(columns: (5fr, 4fr))[
  ```python
  import seaborn as sns

  ore = [[4, 7, 9], [6, 8, 3], [2, 5, 8]]
  ax = sns.heatmap(ore, annot=True, cmap="uniud",
                   xticklabels=["lun", "mar", "mer"],
                   yticklabels=["M1", "M2", "M3"])
  ax.set_title("Ore di lavoro per macchina")
  ```
]
