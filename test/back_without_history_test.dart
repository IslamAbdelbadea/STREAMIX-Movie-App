import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/navigation.dart';
import 'package:streamix/features/auth/login_screen.dart';
import 'package:streamix/features/auth/register_screen.dart';
import 'package:streamix/widgets/wordmark.dart';

/// On the web a screen can be the first one shown: a reload, a bookmark, a
/// link someone shared. Going back from there used to pop the only route and
/// leave a blank window.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('back with no history lands on the screen that leads here',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      initialRoute: '/register',
      routes: {
        '/login': (_) => const Scaffold(body: Text('login')),
        '/register': (_) => Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => goBack(context, fallbackRoute: '/login'),
                    child: const Text('back')))),
      },
    ));
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    expect(find.text('back'), findsNothing);
  });

  testWidgets('back with history still just goes back', (tester) async {
    await tester.pumpWidget(MaterialApp(
      initialRoute: '/login',
      routes: {
        '/login': (_) => const Scaffold(body: Text('login')),
        '/register': (_) => Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => goBack(context, fallbackRoute: '/elsewhere'),
                    child: const Text('back')))),
      },
    ));
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/register');
    await tester.pumpAndSettle();
    await tester.tap(find.text('back'));
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    expect(find.text('elsewhere'), findsNothing,
        reason: 'a real pop must not be replaced by a jump to the fallback');
  });

  testWidgets('the register screen carries the STREAMIX wordmark, not just the mark',
      (tester) async {
    LocalizationService().setLocale(const Locale('en'));
    await tester.pumpWidget(MaterialApp(
      initialRoute: RegisterScreen.routeName,
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        RegisterScreen.routeName: (_) => const RegisterScreen(),
      },
    ));
    await tester.pumpAndSettle();
    expect(find.byType(StreamixWordmark), findsOneWidget);
    expect(find.text('STREAMIX'), findsOneWidget);
  });

  testWidgets('the login screen carries the STREAMIX wordmark too',
      (tester) async {
    LocalizationService().setLocale(const Locale('en'));
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(StreamixWordmark), findsOneWidget);
    expect(find.text('STREAMIX'), findsOneWidget);
  });

  testWidgets('the real register screen goes back to the login screen',
      (tester) async {
    LocalizationService().setLocale(const Locale('en'));
    await tester.pumpWidget(MaterialApp(
      initialRoute: RegisterScreen.routeName,
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        RegisterScreen.routeName: (_) => const RegisterScreen(),
      },
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(RegisterScreen), findsNothing);
  });
}