import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_assets.dart';
import '../../core/first_run.dart';
import '../auth/register_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../shell/home_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const String routeName = 'splash';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_decideWhereToGo());
  }

  Future<void> _decideWhereToGo() async {
    // Long enough to feel deliberate, short enough that nobody waits for it.
    final started = DateTime.now();
    final prefs = await SharedPreferences.getInstance();

    final seenOnboarding = prefs.getBool(OnboardingScreen.completedKey) ?? false;
    final legacyFlag = prefs.getBool('showHome') ?? false;
    if (!seenOnboarding && legacyFlag) {
      await prefs.setBool(OnboardingScreen.completedKey, true);
    }
    final hasOnboarded = seenOnboarding || legacyFlag;

    final elapsed = DateTime.now().difference(started);
    const minimum = Duration(milliseconds: 900);
    if (elapsed < minimum) {
      await Future<void>.delayed(minimum - elapsed);
    }
    if (!mounted) return;

    if (!hasOnboarded) {
      _go(const OnboardingScreen());
    } else if (!await FirstRun.seen()) {
      // First run: the account screen introduces accounts, with the guest
      // option underneath. After this once, the app opens into browsing.
      if (!mounted) return;
      _go(const RegisterScreen(firstRun: true));
    } else {
      // Browsing is open: a signed-out visitor lands in the shell as a guest.
      // Signing in is a choice made from Profile, never a gate at the door.
      _go(const MainScreen());
    }
  }

  void _go(Widget screen) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => screen,
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 260),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppAssets.black,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/logo.png', height: 72),
            const SizedBox(height: 18),
            Text(
              'STREAMIX',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppAssets.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                  ),
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppAssets.primary),
            ),
          ],
        ),
      ),
    );
  }
}
