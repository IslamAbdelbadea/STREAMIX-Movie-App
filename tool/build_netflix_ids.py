"""Resolve TMDb films to their Netflix title ids, at build time.

TMDb knows a film's IMDb id but not its Netflix id, and Netflix has no public
lookup. Wikidata carries both: P345 is the IMDb id, P1874 is the Netflix title
id. So the chain is TMDb -> imdb_id -> Wikidata -> netflix id, done once here
and shipped as an asset. Anything the chain misses keeps the search fallback in
the app; nothing is guessed.

    TMDB_API_KEY=... python3 tool/build_netflix_ids.py
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

TMDB = "https://api.themoviedb.org/3"
WIKIDATA = "https://query.wikidata.org/sparql"
AGENT = "StreamixBuild/1.0 (https://github.com/IslamAbdelbadea/STREAMIX-Movie-App)"
BATCH = 50

LISTS = [
    ("/trending/movie/week", 3),
    ("/movie/popular", 3),
    ("/movie/top_rated", 3),
]
GENRES = [28, 35, 18, 27, 878]


def get(url):
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def tmdb(path, key, **params):
    query = urllib.parse.urlencode({**params, "api_key": key})
    return get(f"{TMDB}{path}?{query}")


def catalogue(key):
    ids = []
    seen = set()

    def add(batch):
        for item in batch:
            movie_id = item.get("id")
            if isinstance(movie_id, int) and movie_id not in seen:
                seen.add(movie_id)
                ids.append(movie_id)

    for path, pages in LISTS:
        for page in range(1, pages + 1):
            add(tmdb(path, key, page=page).get("results", []))
    for genre in GENRES:
        for page in range(1, 3):
            add(
                tmdb(
                    "/discover/movie",
                    key,
                    **{
                        "with_genres": genre,
                        "sort_by": "popularity.desc",
                        "vote_count.gte": 200,
                        "page": page,
                    },
                ).get("results", [])
            )
    return ids


def imdb_ids(key, ids):
    pairs = {}
    for movie_id in ids:
        try:
            external = tmdb(f"/movie/{movie_id}/external_ids", key)
        except Exception:
            continue
        imdb = (external.get("imdb_id") or "").strip()
        if imdb.startswith("tt"):
            pairs[movie_id] = imdb
        time.sleep(0.01)
    return pairs


def wikidata_netflix(imdb_list):
    found = {}
    for start in range(0, len(imdb_list), BATCH):
        chunk = imdb_list[start : start + BATCH]
        values = " ".join(f'"{imdb}"' for imdb in chunk)
        query = (
            "SELECT ?imdb ?netflix WHERE { VALUES ?imdb { %s } "
            "?film wdt:P345 ?imdb . ?film wdt:P1874 ?netflix . }" % values
        )
        url = f"{WIKIDATA}?format=json&query=" + urllib.parse.quote(query)
        try:
            data = get(url)
        except Exception as error:
            print(f"  wikidata batch failed: {error}", file=sys.stderr)
            continue
        for row in data["results"]["bindings"]:
            found[row["imdb"]["value"]] = row["netflix"]["value"]
        time.sleep(0.5)
    return found


def main():
    key = os.environ.get("TMDB_API_KEY", "").strip()
    if not key:
        sys.exit("TMDB_API_KEY is not set")

    ids = catalogue(key)
    print(f"catalogue: {len(ids)} films")
    pairs = imdb_ids(key, ids)
    print(f"with an IMDb id: {len(pairs)}")

    netflix = wikidata_netflix(sorted(set(pairs.values())))
    print(f"resolved on Wikidata: {len(netflix)}")

    resolved = {
        str(movie_id): netflix[imdb]
        for movie_id, imdb in pairs.items()
        if imdb in netflix
    }

    payload = {
        "schema_version": 1,
        "checked_on": time.strftime("%Y-%m-%d"),
        "source": [
            "TMDb /movie/{id}/external_ids for the IMDb id",
            "Wikidata P345 (IMDb id) to P1874 (Netflix title id)",
        ],
        "note": (
            "Only films confirmed by both sides are listed. A film that is not "
            "here has no confirmed Netflix title page, so the app falls back to "
            "the provider's own search rather than inventing an id."
        ),
        "netflix_ids": resolved,
    }

    out = os.path.join(os.path.dirname(__file__), "..", "assets", "netflix_ids.json")
    with open(out, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, ensure_ascii=False, indent=1, sort_keys=True)
    print(f"wrote {len(resolved)} Netflix ids to {os.path.normpath(out)}")


if __name__ == "__main__":
    main()
