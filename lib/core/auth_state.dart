import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// One place that knows who is signed in.
///
/// On the web a saved session is restored *after* the app starts, so
/// `currentUser` is null for the first moments even when someone is signed in.
/// A screen that reads it once in `initState` or `build` shows Guest and never
/// corrects itself. Screens listen here instead, and [restoring] lets them show
/// a loading state rather than a wrong answer.
class AuthState extends ChangeNotifier {
  AuthState._();

  static final AuthState instance = AuthState._();

  User? _user;
  bool _restoring = false;
  bool _started = false;
  StreamSubscription<User?>? _sub;

  User? get user => _user;

  bool get signedIn => _user != null;

  /// True until the first auth event arrives. On the web that event is the
  /// restored session; on a phone it lands almost immediately.
  bool get restoring => _restoring;

  /// Firebase is optional at startup, so a missing app must not crash here.
  FirebaseAuth? get _auth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  /// Starts following the session. Safe to call more than once.
  void start() {
    if (_started) return;
    _started = true;

    final auth = _auth;
    if (auth == null) {
      _restoring = false;
      notifyListeners();
      return;
    }

    _user = auth.currentUser;
    // From here until the first event the answer is "not known yet".
    _restoring = true;
    _sub = auth.authStateChanges().listen(
      (user) {
        _user = user;
        _restoring = false;
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('Session changes stopped: $error');
        _restoring = false;
        notifyListeners();
      },
    );
  }

  /// Waits for the restored session so the first frame already knows who is
  /// signed in. Bounded: a slow or missing backend must never hold the app.
  Future<void> waitForRestore({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    start();
    if (!_restoring) return;

    final done = Completer<void>();
    void check() {
      if (!_restoring && !done.isCompleted) done.complete();
    }

    addListener(check);
    try {
      await done.future.timeout(timeout, onTimeout: () {});
    } finally {
      removeListener(check);
    }

    // Timed out: treat the unknown session as no session, the way a guest
    // browse already works offline.
    if (_restoring) {
      _restoring = false;
      notifyListeners();
    }
  }

  @visibleForTesting
  void debugSet({bool? restoring}) {
    if (restoring != null) _restoring = restoring;
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _sub?.cancel();
    _sub = null;
    _started = false;
    _user = null;
    _restoring = false;
  }
}
