# Streamix

A Flutter app for deciding what to watch: browse TMDb by genre, search any title, and open a film
for its cast, rating, runtime, synopsis and trailer.

Streamix is my individual graduation project for the Artificial Intelligence specialization at the
Arab Open University, Egypt. The recommendation model is a separate, documented piece of work; this
repository is the app.

## Features

- **Home feed** - a trending carousel plus top-rated and genre rows, loaded in parallel and cached.
- **Browse** - 18 genres, each mapped to a real TMDb genre id, with infinite scroll.
- **Search** - debounced title search with paged results and an empty state.
- **Movie details** - backdrop, rating, runtime, genres, synopsis, cast, trailer link and similar films.
- **Watchlist, favourites and history** - kept on the device, so they work offline and without an
  account; mirrored to Firestore with `arrayUnion`/`arrayRemove` when someone is signed in.
- **Guest browsing** - the whole catalogue is reachable without an account.
- **Caching** - API responses are cached in memory and on disk for 30 minutes (lists) and 12 hours
  (details); artwork is cached by `cached_network_image`.
- **Arabic and English**, light and dark theme.
- **Offline behaviour** - a cached list is shown instead of an error screen when the network drops.

## Architecture

```
lib/
  main.dart              app startup: Firebase (optional), theme, locale, local library
  app.dart               MaterialApp, routes, theme and locale wiring
  core/                  config, genres, theme, localisation, error messages
  data/
    models/              Movie, MovieDetails, PagedMovies
    tmdb/                TmdbClient (one HTTP entry point, retries, two-level cache)
                         MovieRepository (typed reads, no JSON in the UI)
    library/             LibraryRepository: watchlist, favourites, history
    local/               AppCache: what Settings can clear
  features/              one folder per screen, each with its own cubit
    splash  onboarding  auth  shell  home  browse  search  details  profile  settings  about
  widgets/               MovieCard, PosterImage, ActorCard, skeletons, status views, TMDb credit
```

Rules the code follows: screens never build URLs or parse JSON, every list has an error state that
does not destroy what is already on screen, and every request goes through `TmdbClient` so caching
and retries are impossible to forget.

## How to run

```
flutter pub get
flutter run --dart-define=TMDB_API_KEY=your_key
```

A TMDb API key is required. Get one from themoviedb.org. The key is supplied at build time and is
never committed; the app reads nothing from `assets/`.

## Tests

```
flutter analyze
flutter test
```

`flutter analyze` must report no issues, and the unit tests cover model parsing, browse pagination
(including a failed page that must not wipe the grid) and search debouncing.

## Data and attribution

This product uses the TMDb API but is not endorsed or certified by TMDb. Movie data and artwork
belong to TMDb; the credit appears in the app on the home feed, the details screen, search and the
About screen.

## License

The app's source code is MIT licensed. See `LICENSE`.

The recommender model bundled at `assets/model/streamix_model.bin` is **not** MIT. It is
derived from the MovieLens 32M dataset and is redistributed under the GroupLens usage
licence, which allows redistribution of the data, including transformations of it, only
under those same conditions. The full terms, the required acknowledgment and the citation
are in [`NOTICE`](NOTICE); the artifact's own directory carries the same terms in
[`assets/model/LICENSE`](assets/model/LICENSE).

What the GroupLens terms require, in short: no statement or implication of endorsement by
the University of Minnesota or GroupLens; acknowledgment of the dataset (Harper & Konstan
2015); the same conditions on any redistribution, including transformed data such as this
model; and no commercial or revenue-bearing use without permission from a GroupLens
faculty member. Streamix is a personal, non-revenue project. Monetising it would require
that permission first.
