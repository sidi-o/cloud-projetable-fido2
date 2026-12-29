#!/usr/bin/env python3
"""Analyse des mesures de temps d'authentification -> tableau Markdown + graphique PNG.
Usage : python3 tests/analyser.py [tests/mesures.csv]"""
import csv, sys, statistics as st
from collections import defaultdict

chemin = sys.argv[1] if len(sys.argv) > 1 else "tests/mesures.csv"
lignes = list(csv.DictReader(open(chemin, encoding="utf-8")))
groupes = defaultdict(list)
for l in lignes:
    groupes[(l["methode"], l["conditions"])].append(l)

print("| Méthode | Conditions | Essais | Médiane (s) | P90 (s) | Taux d'échec |")
print("|---|---|---|---|---|---|")
res = {}
for (m, c), ls in sorted(groupes.items()):
    d = sorted(float(l["duree_s"]) for l in ls if l["duree_s"].strip())
    echec = sum(l["succes"].strip().lower() in ("0", "non", "false") for l in ls) / len(ls)
    if not d:
        print(f"| {m} | {c} | {len(ls)} | – | – | {echec:.0%} |")
        continue
    p90 = d[min(len(d) - 1, round(0.9 * (len(d) - 1)))]
    res[(m, c)] = st.median(d)
    print(f"| {m} | {c} | {len(ls)} | {st.median(d):.1f} | {p90:.1f} | {echec:.0%} |")

try:
    import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
    noms = [f"{m}\n({c})" for m, c in res]
    plt.figure(figsize=(9, 4)); plt.bar(noms, list(res.values()), color="#3b6ea5")
    plt.ylabel("Temps médian (s)"); plt.title("Temps d'authentification par méthode")
    plt.tight_layout(); plt.savefig("tests/temps-authentification.png", dpi=150)
    print("\nGraphique : tests/temps-authentification.png")
except ImportError:
    print("\n(pip install matplotlib pour le graphique)")