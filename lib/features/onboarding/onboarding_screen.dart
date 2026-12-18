import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_assets.dart';
import '../../core/localization/localization_service.dart';
import '../auth/register_screen.dart';

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.image,
    required this.title,
    required this.description,
  });

  final String image;
  final String title;
  final String description;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const String routeName = 'onboarding';
  static const String completedKey = 'onboarding_complete';

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  /// The copy is read through the localisation service rather than written
  /// here, so the Arabic app says these words in Arabic.
  List<_OnboardingPageData> _pages() {
    final t = LocalizationService();
    return [
      _OnboardingPageData(
        image: 'assets/images/onboarding_1.png',
        title: t.t('onboard_1_title'),
        description: t.t('onboard_1_body'),
      ),
      _OnboardingPageData(
        image: 'assets/images/onboarding_2.png',
        title: t.t('onboard_2_title'),
        description: t.t('onboard_2_body'),
      ),
      _OnboardingPageData(
        image: 'assets/images/onboarding_3.png',
        title: t.t('onboard_3_title'),
        description: t.t('onboard_3_body'),
      ),
      _OnboardingPageData(
        image: 'assets/images/onboarding_4.png',
        title: t.t('onboard_4_title'),
        description: t.t('onboard_4_body'),
      ),
      _OnboardingPageData(
        image: 'assets/images/onboarding_5.png',
        title: t.t('onboard_5_title'),
        description: t.t('onboard_5_body'),
      ),
    ];
  }

  bool get _isLast => _index == _pages().length - 1;

  /// Onboarding ends on the account screen, with continuing as a guest
  /// underneath it: an introduction to what an account is for, not a gate.
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(OnboardingScreen.completedKey, true);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RegisterScreen(firstRun: true)),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = LocalizationService();

    return Scaffold(
      backgroundColor: AppAssets.black,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _finish(),
                child: Text(localizations.t('skip')),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages().length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) => _OnboardingPage(data: _pages()[index]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pages().length, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  height: 8,
                  width: active ? 22 : 8,
                  decoration: BoxDecoration(
                    color: active ? AppAssets.primary : Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: () {
                        if (_isLast) {
                          _finish();
                        } else {
                          _controller.nextPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOut,
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppAssets.primary,
                        foregroundColor: AppAssets.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _isLast ? localizations.t('get_started') : localizations.t('next'),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.data});

  final _OnboardingPageData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Image.asset(data.image, fit: BoxFit.contain),
          ),
          const SizedBox(height: 28),
          Text(
            data.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppAssets.white,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            data.description,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                  height: 1.5,
                ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
