import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/firebase_options.dart';
import 'core/localization/localization_service.dart';
import 'core/theme/theme_service.dart';
import 'data/library/library_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await _initFirebase();
  await ThemeService().init();
  await LocalizationService().init();
  await LibraryRepository.instance.load();

  runApp(const StreamixApp());
}

/// Firebase is optional at startup: without it the app still browses, searches
/// and keeps a local watchlist, so a backend hiccup never blanks the screen.
Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (error) {
    debugPrint('Firebase did not start: $error');
  }
}
