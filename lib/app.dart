import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/localization/localization_service.dart';
import 'core/theme/theme_service.dart';
import 'features/about/about_screen.dart';
import 'features/auth/avatar_selection_screen.dart';
import 'features/auth/forgot_password_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/register_screen.dart';
import 'features/auth/update_profile_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/home_shell.dart';
import 'features/splash/splash_screen.dart';

class StreamixApp extends StatefulWidget {
  const StreamixApp({super.key});

  @override
  State<StreamixApp> createState() => _StreamixAppState();
}

/// Empty in a normal build; set with --dart-define=STREAMIX_START=ROUTE.
const String _qaStart = String.fromEnvironment('STREAMIX_START');
const String _qaStartRoute = _qaStart == '' ? SplashScreen.routeName : _qaStart;

class _StreamixAppState extends State<StreamixApp> {
  final ThemeService _themeService = ThemeService();
  final LocalizationService _localization = LocalizationService();

  @override
  void initState() {
    super.initState();
    _themeService.themeNotifier.addListener(_rebuild);
    _localization.localeNotifier.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _themeService.themeNotifier.removeListener(_rebuild);
    _localization.localeNotifier.removeListener(_rebuild);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Streamix',
      debugShowCheckedModeBanner: false,
      theme: _themeService.getTheme(),
      locale: _localization.currentLocale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // QA builds can open on any declared route: build with
      // --dart-define=STREAMIX_START=Home (or about, settings) to skip the
      // splash and land there. Without the define the app starts normally.
      initialRoute: _qaStartRoute,
      routes: {
        SplashScreen.routeName: (_) => const SplashScreen(),
        OnboardingScreen.routeName: (_) => const OnboardingScreen(),
        LoginScreen.routeName: (_) => const LoginScreen(),
        RegisterScreen.routeName: (_) => const RegisterScreen(),
        ForgotPasswordScreen.routeName: (_) => const ForgotPasswordScreen(),
        MainScreen.routeName: (_) => const MainScreen(),
        UpdateProfileScreen.routeName: (_) => const UpdateProfileScreen(),
        SettingsScreen.routeName: (_) => const SettingsScreen(),
        AboutScreen.routeName: (_) => const AboutScreen(),
        AvatarSelectionScreen.routeName: (_) => const AvatarSelectionScreen(),
      },
    );
  }
}
