import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth_state.dart';
import 'core/firebase_options.dart';
import 'core/google_auth.dart';
import 'core/localization/localization_service.dart';
import 'core/profile_photo.dart';
import 'core/sensitive_content.dart';
import 'core/theme/theme_service.dart';
import 'core/view_mode.dart';
import 'core/rail_preference.dart';
import 'data/library/library_repository.dart';
import 'data/local/arabic_poster_store.dart';
import 'data/local/search_history_repository.dart';
import 'data/ratings/rating_repository.dart';
import 'data/recommender/streamix_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await _initFirebase();
  // A saved session is only known after the first auth event. Waiting for it
  // here means the lists load for the right person and no screen ever paints
  // Guest over a signed-in session.
  await AuthState.instance.waitForRestore();
  await ThemeService().init();
  await LocalizationService().init();
  await ViewModeService().init();
  await RailPreferenceService().init();
  await ProfilePhoto.instance.load();
  // The only thing knowable without a tap: whether this build has what Google
  // needs. A build without it hides the button instead of failing on it.
  GoogleAuth.instance.probe();
  await LibraryRepository.instance.load();
  // The filter is remembered across launches, and it belongs to whoever is
  // signed in, the same way the lists do.
  await SensitiveContentService().init();
  // Lists belong to an account, so a sign-in or sign-out has to move them.
  LibraryRepository.instance.watchAccount();
  await ArabicPosterStore.instance.load();
  await RatingRepository.instance.load();
  await SearchHistoryRepository.instance.load();
  await _loadRecommender();

  runApp(const StreamixApp());
}

/// The recommender is bundled, so this is a file read, not a download.
Future<void> _loadRecommender() async {
  try {
    final model = await StreamixModel.ensureLoaded();
    debugPrint('Recommender ready: ${model.length} films, ${model.nFactors} factors');
  } catch (error) {
    debugPrint('Recommender unavailable: $error');
  }
}

/// Firebase is optional at startup: without it the app still browses, searches
/// and keeps a local watchlist, so a backend hiccup never blanks the screen.
Future<void> _initFirebase() async {
  try {
    final app =
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    debugPrint('Firebase started: ${app.name} (project ${app.options.projectId})');
  } catch (error) {
    debugPrint('Firebase did not start: $error');
  }
}
