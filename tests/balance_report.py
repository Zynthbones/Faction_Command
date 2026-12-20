#!/usr/bin/env python3
"""Card strength report from tests/balance_run.gd output.

python3 tests/balance_report.py /tmp/bal/run*.jsonl

Strength: a logistic regression of "deck A wins" on (copies in A - copies in B) for every
card, plus who went first. The coefficient is the change in win odds per extra copy,
shown as percentage points of win rate around 50%. Usage columns show how the AI used
each card, to tell a weak card from one the AI misplays.
"""
import json
import sys
from collections import defaultdict

import numpy as np

games = []
for path in sys.argv[1:]:
    for line in open(path):
        try:
            games.append(json.loads(line))
        except json.JSONDecodeError:
            pass   # a run still writing its last line

done = [g for g in games if g["winner"] in (0, 1)]
print(f"{len(games)} games, {len(done)} finished, {len(games) - len(done)} unfinished or stuck")
turns = np.array([g["turns"] for g in done])
print(f"Turns: median {np.median(turns):.0f}, mean {turns.mean():.0f}, 90th pct {np.percentile(turns, 90):.0f}")
first_wins = np.mean([g["winner"] == g["first"] for g in done])
print(f"First player wins {first_wins:.1%}")

cards = sorted({c for g in done for d in g["decks"] for c in d})
idx = {c: i for i, c in enumerate(cards)}


def counts(deck):
    v = np.zeros(len(cards))
    for c in deck:
        v[idx[c]] += 1
    return v


X = np.array([np.append(counts(g["decks"][0]) - counts(g["decks"][1]), 1.0 if g["first"] == 0 else -1.0)
              for g in done])
y = np.array([1.0 if g["winner"] == 0 else 0.0 for g in done])

# Logistic regression with a light ridge penalty, Newton's method.
lam = 1.0
w = np.zeros(X.shape[1])
for _ in range(50):
    p = 1 / (1 + np.exp(-X @ w))
    grad = X.T @ (p - y) + lam * w
    H = X.T @ (X * (p * (1 - p))[:, None]) + lam * np.eye(len(w))
    step = np.linalg.solve(H, grad)
    w -= step
    if np.abs(step).max() < 1e-8:
        break
# Every deck has 30 cards, so only differences between cards are measurable:
# report each card against the average card, with the standard error of that contrast.
C = np.linalg.inv(H)
n = len(cards)
A = np.eye(len(w))[:n] - np.append(np.full(n, 1 / n), 0.0)
first_term = w[-1]
w = A @ w
se = np.sqrt(np.einsum("ij,jk,ik->i", A, C, A))

# Usage from the per-game stats.
use = defaultdict(lambda: defaultdict(float))
for g in done:
    for side in (0, 1):
        n = counts(g["decks"][side])
        won = g["winner"] == side
        for c in cards:
            k = n[idx[c]]
            if k:
                use[c]["copies"] += k
                use[c]["decks"] += 1
                use[c]["deck_wins"] += won
        for c, s in g["stats"][side].items():
            for key, v in s.items():
                use[c][key] += v

rows = []
for c in cards:
    i = idx[c]
    u = use[c]
    played = u["play"] + u["setup"]
    rows.append({
        "card": c, "coef": w[i], "se": se[i], "pp": w[i] * 25,  # vs an average card; d(win%)/d(logit) at 50% = 25 pp
        "deck_wr": u["deck_wins"] / max(u["decks"], 1),
        "play_per_copy": played / max(u["copies"], 1),
        "disc_per_copy": u["discarded"] / max(u["copies"], 1),
        "kills_per_play": u["kills"] / max(played, 1),
        "lost_per_play": u["lost"] / max(played, 1),
        "ability_per_play": u["ability"] / max(played, 1),
    })
rows.sort(key=lambda r: -r["coef"])
print(f"\nFirst-player term: {first_term * 25:+.1f} pp")
print(f"\n{'card':16s} {'pp/copy':>8s} {'±2se':>6s} {'deckWR':>7s} {'play/cp':>8s} {'disc/cp':>8s} {'kill/pl':>8s} {'lost/pl':>8s} {'abil/pl':>8s}")
for r in rows:
    print(f"{r['card']:16s} {r['pp']:+8.2f} {2 * r['se'] * 25:6.2f} {r['deck_wr']:7.1%} {r['play_per_copy']:8.2f} "
          f"{r['disc_per_copy']:8.2f} {r['kills_per_play']:8.2f} {r['lost_per_play']:8.2f} {r['ability_per_play']:8.2f}")

# Deck shape: units / buildings / actions.
def shape(deck):
    from collections import Counter
    t = Counter()
    for c in deck:
        t[card_type[c]] += 1
    return t

card_type = {}
try:
    import re
    src = open("scripts/rules/card_db.gd").read()
    for kind, cid in re.findall(r'_(unit|building|action)\("([a-z_]+)"', src):
        card_type[cid] = kind
except OSError:
    pass
if card_type:
    print("\nWin rate by unit count in deck:")
    by = defaultdict(lambda: [0, 0])
    for g in done:
        for side in (0, 1):
            u = shape(g["decks"][side])["unit"]
            b = (u // 3) * 3
            by[b][0] += g["winner"] == side
            by[b][1] += 1
    for b in sorted(by):
        print(f"  {b:2d}-{b + 2:2d} units: {by[b][0] / by[b][1]:.1%} of {by[b][1]}")
