import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/google_auth.dart';
import '../core/localization/localization_service.dart';

/// Continue with Google, or nothing at all when this build cannot offer it.
///
/// The failure paths are the point of this widget: a provider that is not
/// configured says so in words, a cancelled picker changes nothing, and a
/// network failure is reported without losing the form underneath.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({super.key, required this.onSignedIn});

  final void Function(User user) onSignedIn;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  bool _busy = false;

  Future<void> _run() async {
    final t = LocalizationService();
    setState(() => _busy = true);
    try {
      final user = await GoogleAuth.instance.signIn();
      if (!mounted) return;
      if (user != null) {
        widget.onSignedIn(user);
      }
    } on GoogleSignInUnavailable {
      if (!mounted) return;
      _say(t.t('google_unavailable'));
    } catch (error) {
      if (!mounted) return;
      _say(t.t('google_failed'));
      debugPrint('Google sign-in failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<GoogleAuthState>(
      valueListenable: GoogleAuth.instance.state,
      builder: (context, _, __) {
        // Hidden rather than disabled when this build has no provider: a button
        // that can never work is worse than no button.
        if (!GoogleAuth.instance.canOffer) return const SizedBox.shrink();

        return SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _run,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: scheme.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
              ),
            ),
            icon: _busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : Icon(Icons.account_circle_outlined, color: scheme.onSurface),
            label: Text(
              LocalizationService().t('continue_with_google'),
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }
}
