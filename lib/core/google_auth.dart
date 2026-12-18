import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// What the app knows about Google sign-in right now.
enum GoogleAuthState {
  /// Nothing has been tried yet.
  unknown,

  /// The provider answered, or the configuration looks complete.
  ready,

  /// The provider is not configured for this build: no client id on the web,
  /// or Firebase reports that Google is not enabled for the project.
  unavailable,
}

/// Google sign-in, with the failure modes named rather than thrown.
///
/// The button is not allowed to fail at the tap: when the provider is not
/// configured, this reports [GoogleAuthState.unavailable] and the screen says
/// so instead of showing a raw platform error. The configuration lives in the
/// Firebase console and in the client id, so a build without it still has to
/// behave sensibly.
class GoogleAuth {
  GoogleAuth._();

  static final GoogleAuth instance = GoogleAuth._();

  /// The web OAuth client from the Firebase project. Android uses it as the
  /// server client id, the web build uses it as its client id, and a build
  /// without one cannot offer Google at all.
  ///
  /// The default is the project's real web client, so a normal build works with
  /// no extra flags; the define exists so another project can override it.
  static const String webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '27402467934-38988jotdkn58n8mn7df4nm9tjfiphnf.apps.googleusercontent.com',
  );

  final ValueNotifier<GoogleAuthState> state =
      ValueNotifier<GoogleAuthState>(GoogleAuthState.unknown);

  /// Where a Google sign-in can actually happen in this build.
  ///
  /// The decision is made from the platform, not from an error: a button that
  /// fails at the tap has already cost the person a tap. The Google plugin
  /// ships for android, ios, macos and the web, and the web build needs its
  /// client id, so windows and linux never get a button.
  static bool platformCanSignIn() {
    if (kIsWeb) return webClientId.isNotEmpty;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return true;
      default:
        return false;
    }
  }

  /// Whether a button is worth showing at all.
  bool get canOffer {
    if (!platformCanSignIn()) return false;
    return state.value != GoogleAuthState.unavailable;
  }

  /// Called once at startup: the only thing that can be known without a tap is
  /// whether this build has the pieces Google needs.
  void probe() {
    if (!platformCanSignIn()) {
      state.value = GoogleAuthState.unavailable;
    }
  }

  /// Tests replace the platform call with this, so the failure paths can be
  /// exercised without a Google account or a device.
  @visibleForTesting
  static Future<User?> Function()? debugSignIn;

  /// Returns the signed-in user, or null when the person backed out.
  ///
  /// Throws [GoogleSignInUnavailable] when the provider is not configured, so
  /// the caller can say that in words the person understands.
  Future<User?> signIn() async {
    if (!canOffer) throw const GoogleSignInUnavailable();
    final override = debugSignIn;
    if (override != null) return override();

    try {
      // On the web the sign-in is Firebase's own popup: the browser session is
      // the authority there, and the popup needs no client id of ours. The
      // native SDKs below cannot open a browser session, so they keep their own
      // path.
      if (kIsWeb) {
        final result =
            await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
        state.value = GoogleAuthState.ready;
        return result.user;
      }

      // Android needs the web client as serverClientId to get an id token back;
      // the web build passes it as its client id.
      final google = GoogleSignIn(
        scopes: const ['email', 'profile'],
        clientId: kIsWeb ? webClientId : null,
        serverClientId: kIsWeb ? null : webClientId,
      );

      final account = await google.signIn();
      if (account == null) return null; // backed out of the picker

      final tokens = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: tokens.idToken,
        accessToken: tokens.accessToken,
      );
      final result = await FirebaseAuth.instance.signInWithCredential(credential);
      state.value = GoogleAuthState.ready;
      return result.user;
    } on FirebaseAuthException catch (error) {
      // The person closing the popup is a normal answer, not a failure.
      if (error.code == 'popup-closed-by-user' ||
          error.code == 'cancelled-popup-request') {
        return null;
      }
      if (error.code == 'operation-not-allowed' ||
          error.code == 'unauthorized-domain' ||
          error.code == 'internal-error' ||
          (error.message?.contains('configuration') ?? false)) {
        state.value = GoogleAuthState.unavailable;
        throw const GoogleSignInUnavailable();
      }
      rethrow;
    } catch (error) {
      // The Android SDK reports a missing SHA-1 or client id as a platform
      // exception with code 10; either way the provider is not set up here.
      final text = error.toString();
      if (text.contains('PlatformException') &&
          (text.contains('10:') || text.contains('DEVELOPER_ERROR') || text.contains('ApiException'))) {
        state.value = GoogleAuthState.unavailable;
        throw const GoogleSignInUnavailable();
      }
      rethrow;
    }
  }

  /// Signing out has to clear the Google session too, or the next tap silently
  /// signs the same account straight back in.
  Future<void> signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (error) {
      debugPrint('Google sign-out failed: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    state.value = GoogleAuthState.unknown;
    debugSignIn = null;
  }
}

/// The provider is not configured for this build.
class GoogleSignInUnavailable implements Exception {
  const GoogleSignInUnavailable();

  @override
  String toString() => 'Google sign-in is not configured for this build';
}
