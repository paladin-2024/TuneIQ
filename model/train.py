"""Trains the taste model: a vector per artist, close together when the same people love them.

python3 train.py            Tests on listeners the model has not seen, against suggesting what is popular.
python3 train.py --write    Also trains on everyone and writes the vectors for the backend.
"""
import gzip
import json
import struct
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

DATA = Path(__file__).parent / "data" / "listeners.jsonl"
OUTPUT = Path(__file__).parent.parent / "backend/src/main/resources/taste.bin.gz"
MIN_LISTENERS = 5
SIZE = 128
SIZES = (32, 64, 128)
PICKS = 5  # what a new user tells the app
MAPPED = 1500  # the best known artists, as stars on the map
LIST = 30  # the length of a playlist


def load():
    rows = [json.loads(line) for line in DATA.open()]
    names, listeners = {}, {}
    for row in rows:
        for artist, name, _ in row:
            names[artist] = name
            listeners[artist] = listeners.get(artist, 0) + 1
    # "Various Artists" and "[unknown]" are nobody's taste.
    kept = sorted((a for a, n in listeners.items() if n >= MIN_LISTENERS
                   and names[a] != "Various Artists" and not names[a].startswith("[")),
                  key=lambda a: -listeners[a])
    column = {a: i for i, a in enumerate(kept)}
    plays = np.zeros((len(rows), len(kept)), np.float32)
    for i, row in enumerate(rows):
        for artist, _, count in row:
            if artist in column:
                plays[i, column[artist]] = np.log1p(count)
    return [names[a] for a in kept], plays


def factorise(plays, flatten=0.5):
    """The slow part, for vectors of any size: popular artists count less, and everyone counts the same."""
    listeners = (plays > 0).sum(0) + 1
    x = plays / listeners ** flatten
    x /= np.linalg.norm(x, axis=1, keepdims=True) + 1e-9
    # Only the strongest directions, from a random start that a few rounds pull towards them. All of them would take
    # minutes for thousands of listeners.
    u = np.random.default_rng(1).standard_normal((len(x), max(SIZES) + 40)).astype(np.float32)
    for _ in range(8):
        u, _ = np.linalg.qr(x @ (x.T @ u))
    _, singular, directions = np.linalg.svd(u.T @ x, full_matrices=False)
    return directions[:max(SIZES)].T, singular[:max(SIZES)]


def train(factors, size=SIZE, spread=0.5):
    directions, singular = factors
    vectors = directions[:, :size] * singular[:size] ** spread
    return vectors / (np.linalg.norm(vectors, axis=1, keepdims=True) + 1e-9)


def evaluate(plays, scorers, random):
    """How many of the 30 suggestions a listener already loves, and how often a loved artist beats an equally known one."""
    popularity = (plays > 0).sum(0)
    by_popularity = np.argsort(-popularity)
    place = np.argsort(by_popularity)
    hits, wins = {n: [] for n in scorers}, {n: [] for n in scorers}
    for row in plays:
        known = np.flatnonzero(row)
        loved = known[np.argsort(-row[known])][:50]
        if len(loved) < 25:
            continue
        picks = random.choice(loved, PICKS, replace=False)
        hidden = np.setdiff1d(loved, picks)
        strangers = by_popularity[np.clip(place[hidden] + random.integers(-20, 21, len(hidden)), 0, len(row) - 1)]
        fair = row[strangers] == 0
        for name, scorer in scorers.items():
            score = scorer(picks).astype(np.float64)
            score[picks] = -np.inf
            hits[name].append(np.isin(np.argpartition(-score, LIST)[:LIST], hidden).mean())
            if fair.any():
                wins[name].append((score[hidden[fair]] > score[strangers[fair]]).mean())
    return {n: (np.mean(hits[n]), np.mean(wins[n]), np.std(hits[n]) / np.sqrt(len(hits[n])), len(hits[n]))
            for n in scorers}


def calibrate(plays, vectors, random):
    """What Taste.liking means as a chance: fitted on votes like the app's, on listeners the vectors were not made from."""
    popularity = np.argsort(-(plays > 0).sum(0))
    likings, answers = [], []
    for row in plays:
        loved = np.flatnonzero(row)
        loved = random.permutation(loved[np.argsort(-row[loved])][:50])
        others = popularity[:600][row[popularity[:600]] == 0]
        if len(loved) < 30 or len(others) < 30:
            continue
        yes, no = random.integers(4, 12), random.integers(2, 8)
        others = random.permutation(others)
        x = np.vstack([vectors[loved[:yes]], vectors[others[:no]]]).astype(np.float64)
        y = np.r_[np.ones(yes), -np.ones(no)]
        direction = np.linalg.solve(np.eye(x.shape[1]) + x.T @ x, x.T @ y)
        ask = np.r_[loved[yes:yes + 15], others[no:no + 15]]
        likings.append(vectors[ask] @ direction)
        answers.append(np.r_[np.ones(len(loved[yes:yes + 15])), np.zeros(15)])
    x, y = np.concatenate(likings), np.concatenate(answers)
    steep, start = 1.0, 0.0
    for _ in range(50):  # Newton's method for a logistic regression
        p = 1 / (1 + np.exp(-(steep * x + start)))
        slope, w = np.array([((p - y) * x).sum(), (p - y).sum()]), p * (1 - p)
        steep, start = np.array([steep, start]) - np.linalg.solve(
            [[(w * x * x).sum() + 1e-6, (w * x).sum()], [(w * x).sum(), w.sum() + 1e-6]], slope)
    p = 1 / (1 + np.exp(-(steep * x + start)))
    print(f"a guess is right {((p > 0.5) == (y > 0.5)).mean():.0%} of the time, against 50% for a coin")
    for low in (0.5, 0.6, 0.7, 0.8, 0.9):
        said = (p >= low) & (p < low + 0.1)
        if said.sum() > 20:
            print(f"  said {low:.0%} to {low + 0.1:.0%}: loved {y[said].mean():.0%} of {said.sum()}")
    return steep, start


def draw(vectors, steps=600):
    """t-SNE: places in a flat round map where close vectors stay close. Exact, so for a few thousand artists at most."""
    n = len(vectors)
    distance = np.maximum(0, 2 - 2 * vectors @ vectors.T).astype(np.float64)
    np.fill_diagonal(distance, np.inf)
    # Each artist's reach is set so that it counts about 25 neighbours.
    low, high, beta = np.zeros(n), np.full(n, np.inf), np.full(n, 5.0)
    for _ in range(40):
        near = np.exp(-(distance - distance.min(1, keepdims=True)) * beta[:, None])
        near /= near.sum(1, keepdims=True)
        wide = -(near * np.log(near + 1e-12)).sum(1) > np.log(25)
        low, high = np.where(wide, beta, low), np.where(wide, high, beta)
        beta = np.where(np.isinf(high), beta * 2, (low + high) / 2)
    near = np.maximum((near + near.T) / (2 * n), 1e-12)
    # From the two main directions, so the same data gives the same map.
    _, _, main = np.linalg.svd(vectors - vectors.mean(0), full_matrices=False)
    place = (vectors @ main[:2].T).astype(np.float64) * 1e-2
    speed = np.zeros_like(place)
    for step in range(steps):
        square = (place ** 2).sum(1)
        pull = 1 / (1 + np.maximum(0, square[:, None] + square - 2 * place @ place.T))
        np.fill_diagonal(pull, 0)
        force = ((12 if step < 150 else 1) * near - pull / pull.sum()) * pull
        slope = 4 * (force.sum(1)[:, None] * place - force @ place)
        speed = (0.5 if step < 150 else 0.8) * speed - max(n / 12, 50) * slope
        place += speed
    place -= np.median(place, 0)
    return place / np.percentile(np.linalg.norm(place, axis=1), 99)


def write(names, vectors, plays, meaning):
    share = (plays > 0).mean(0)
    places = np.full((len(names), 2), np.nan)
    places[:MAPPED] = draw(vectors[:MAPPED])
    with gzip.open(OUTPUT, "wb") as out:
        out.write(struct.pack(">iiff", len(names), vectors.shape[1], *meaning))
        for name, vector, known, place in zip(names, vectors, share, places):
            text = name.encode()
            out.write(struct.pack(">H", len(text)) + text + struct.pack(">fff", known, *place) + vector.astype(">f4").tobytes())
    print(f"wrote {len(names)} artists, {OUTPUT.stat().st_size / 1e6:.1f} MB")


def main():
    names, plays = load()
    random = np.random.default_rng(7)
    order = random.permutation(len(plays))
    test, rest = plays[order[:len(plays) // 5]], plays[order[len(plays) // 5:]]
    print(f"{len(plays)} listeners, {len(names)} artists, testing on {len(test)} unseen listeners")
    popularity = (rest > 0).sum(0)
    scorers = {"popular": lambda picks: popularity}
    flattens = (0.3, 0.5, 0.7)
    with ThreadPoolExecutor() as threads:  # numpy works on one core, but lets others run beside it
        everyone = threads.submit(factorise, plays)
        factors = dict(zip(flattens, threads.map(lambda flatten: factorise(rest, flatten), flattens)))
        everyone = everyone.result()
    for flatten in flattens:
        for size in SIZES:
            v = train(factors[flatten], size)
            scorers[f"model {size}, {flatten}"] = lambda picks, v=v: v @ v[picks].mean(0)
    for name, (hit, win, error, n) in evaluate(test, scorers, random).items():
        print(f"{name:16} right in {LIST}: {hit * LIST:4.1f} ± {error * LIST:.1f}   loved beats equally known: {win:.0%}")
    meaning = calibrate(test, train(factors[0.5]), random)
    if "--write" in sys.argv:
        write(names, train(everyone), plays, meaning)


if __name__ == "__main__":
    main()
