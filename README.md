# Streamix

A Flutter app for finding something to watch: browse TMDB by genre, search by title, and open a film for its trailer link, cast, rating and synopsis.
The chat tab recommends films from a mood, genre or keyword, using a movie index bundled with the app.

## Features

- **Browse by genre** - genre tabs that load films from TMDB's discover endpoint.
- **Home feed** - a starting list of films on the home tab.
- **Search** - search TMDB by title, with a short debounce while typing.
- **Movie details** - poster, rating, runtime, synopsis, cast, and a button that opens the trailer on YouTube.
- **Recommender chat** - ask for a genre, a mood, or a film you liked. Suggestions come from the bundled movie index and its similarity data, scored on the device.
- **Voice input** - dictate a chat message instead of typing it.
- **Email/password accounts** - sign up, sign in and reset a password with Firebase Auth.
- **Watchlist, history and favourites** - stored on the device and synced to the signed-in user's Firestore document.
- **Saved chat history** - conversations are stored per user in Firestore.
- **Local caching** - movie responses and images are cached with `flutter_cache_manager`.
- **Arabic support** - the interface and the chat work in Arabic and English.
- **Theme and language** - light/dark theme and language choice in settings.

## Built with

- Flutter and Dart
- `flutter_bloc` for state management
- Firebase Auth and Cloud Firestore
- The TMDB API for movie data
- A bundled movie index and similarity table in `assets/model_ai/` for the recommender

## How to run

```
flutter pub get
flutter run --dart-define=TMDB_API_KEY=your_key
```

A TMDB API key is required: browsing and search return no data without one. Get a key from themoviedb.org.

## Preview

![Streamix cover](<assets/Cover(3).png>)

![Streamix splash screen](<assets/Splash Screen.png>)

## About

Streamix is my individual graduation project for the Artificial Intelligence specialization at the Arab Open University, Egypt.
