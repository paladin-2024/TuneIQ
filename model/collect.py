"""Collects which artists people listen to from ListenBrainz (CC0), to train the taste model.

python3 collect.py [number of listeners]    Run it again to go on where it stopped.

data/listeners.jsonl gets one line per listener: [[artist id, name, listens], ...]. User names are only used for the
request and never written; a hash marks who is done.
"""
import gzip
import hashlib
import json
import random
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

DATA = Path(__file__).parent / "data"
LISTENS = "https://api.listenbrainz.org/1/stats"
# The site's own top artists are mostly Western rock, so every genre of the app gets its own way in.
TAGS = ["afrobeats", "afrobeat", "amapiano", "bongo flava", "highlife", "african", "hip hop", "r&b", "soul", "pop",
        "rock", "reggae", "dancehall", "jazz", "country", "blues", "latin", "reggaeton", "salsa", "gospel",
        "electronic", "house", "metal", "k-pop", "folk", "classical"]
# Hardly present among the top artists, and many have no tags. Their listeners go first.
COUNTRIES = ["RW", "UG", "KE", "TZ", "BI", "CD", "NG", "GH", "ZA", "ET", "SN", "CI", "CM", "ZM", "ZW", "AO"]

_gate = threading.Lock()
_next = {}


def wait_for_turn(host, seconds):
    with _gate:
        at = max(time.monotonic(), _next.get(host, 0))
        _next[host] = at + seconds
    time.sleep(max(0, at - time.monotonic()))


def get(url, tries=6):
    host = urllib.parse.urlsplit(url).netloc
    for attempt in range(tries):
        # ListenBrainz allows 30 requests in 10 seconds, MusicBrainz one a second.
        wait_for_turn(host, 0.4 if "listenbrainz" in host else 1.1)
        try:
            request = urllib.request.Request(url, headers={"Accept-Encoding": "gzip", "User-Agent": "taste-model/1.0"})
            with urllib.request.urlopen(request, timeout=20) as response:
                body = response.read()
                if response.status == 204:
                    return None
                return json.loads(gzip.decompress(body) if response.headers.get("Content-Encoding") == "gzip" else body)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            time.sleep(10 if e.code == 429 else 2 ** attempt)
        except (OSError, ValueError, EOFError):
            time.sleep(min(8, 2 ** attempt))
    return None


def find_artists(query, limit=60):
    query = urllib.parse.urlencode({"query": query, "limit": limit, "fmt": "json"})
    return [a["id"] for a in (get(f"https://musicbrainz.org/ws/2/artist?{query}") or {}).get("artists", [])]


def top_artists(offset):
    page = get(f"{LISTENS}/sitewide/artists?count=100&offset={offset}&range=all_time")
    return [a["artist_mbid"] for a in page["payload"]["artists"] if a.get("artist_mbid")] if page else []


def listeners(artist):
    page = get(f"{LISTENS}/artist/{artist}/listeners")
    return [u["user_name"] for u in page["payload"]["listeners"]] if page else []


def history(user):
    page = get(f"{LISTENS}/user/{urllib.parse.quote(user, safe='')}/artists?count=200&range=all_time")
    artists = page["payload"]["artists"] if page else []
    return [[a["artist_mbid"], a["artist_name"], a["listen_count"]] for a in artists if a.get("artist_mbid")]


def main(target):
    DATA.mkdir(exist_ok=True)
    done_file, out_file, seeds_file = DATA / "done.txt", DATA / "listeners.jsonl", DATA / "seeds.json"
    done = set(done_file.read_text().split()) if done_file.exists() else set()
    count = sum(1 for _ in out_file.open()) if out_file.exists() else 0

    with ThreadPoolExecutor(8) as pool:
        if seeds_file.exists():
            seeds = json.loads(seeds_file.read_text())
        else:
            local = pool.map(lambda country: find_artists(f"country:{country}", 100), COUNTRIES)
            tagged = pool.map(lambda tag: find_artists(f'tag:"{tag}"'), TAGS)
            top = pool.map(top_artists, range(0, 1000, 100))
            first = list(dict.fromkeys(a for group in local for a in group))
            others = list({a for group in [*tagged, *top] for a in group} - set(first))
            random.shuffle(others)
            seeds = first + others
            seeds_file.write_text(json.dumps(seeds))
        print(f"{len(seeds)} artists to start from, {count} listeners so far", flush=True)

        lock = threading.Lock()
        started = time.monotonic()

        def collect(user):
            nonlocal count
            key = hashlib.sha256(user.encode()).hexdigest()[:16]
            with lock:
                if key in done or count >= target:
                    return
                done.add(key)
            artists = history(user)
            if len(artists) < 20:
                return  # too little to learn from, or the connection failed
            with lock:
                with out_file.open("a") as out:
                    out.write(json.dumps(artists, ensure_ascii=False) + "\n")
                with done_file.open("a") as marks:
                    marks.write(key + "\n")
                count += 1
                if count % 100 == 0:
                    print(f"{count} listeners after {time.monotonic() - started:.0f}s", flush=True)

        for i in range(0, len(seeds), 24):
            if count >= target:
                break
            found = pool.map(listeners, seeds[i:i + 24])
            list(pool.map(collect, {user for users in found for user in users}))
    print(f"finished with {count} listeners")


if __name__ == "__main__":
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 6000)
