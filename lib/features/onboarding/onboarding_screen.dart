import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_assets.dart';
import '../../core/localization/localization_service.dart';
import '../../core/services.dart';
import '../../data/models/movie.dart';
import '../auth/register_screen.dart';

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.title,
    required this.description,
  });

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

  /// One film per slide, so the introduction shows what the app is for instead
  /// of an illustration of it. Filled from TMDb on every launch, so the slides
  /// follow what is out now rather than whatever shipped with the build.
  List<Movie> _films = const [];
  bool _artSettled = false;

  @override
  void initState() {
    super.initState();
    _loadArt();
  }

  Future<void> _loadArt() async {
    try {
      final pages = await Future.wait([
        Services.movie.trending(),
        Services.movie.topRated(),
      ]);
      final trending = pages[0].movies;
      final topRated = pages[1].movies;

      // New releases and the best rated, alternating down the slides.
      final mixed = <Movie>[];
      for (var i = 0; i < 3; i++) {
        if (i < trending.length) mixed.add(trending[i]);
        if (i < topRated.length) mixed.add(topRated[i]);
      }

      if (!mounted) return;
      setState(() {
        _films = mixed;
        _artSettled = true;
      });
    } catch (error) {
      debugPrint('Onboarding artwork unavailable: $error');
      if (mounted) setState(() => _artSettled = true);
    }
  }

  /// The copy is read through the localisation service rather than written
  /// here, so the Arabic app says these words in Arabic.
  List<_OnboardingPageData> _pages() {
    final t = LocalizationService();
    return [
      _OnboardingPageData(
        title: t.t('onboard_1_title'),
        description: t.t('onboard_1_body'),
      ),
      _OnboardingPageData(
        title: t.t('onboard_2_title'),
        description: t.t('onboard_2_body'),
      ),
      _OnboardingPageData(
        title: t.t('onboard_3_title'),
        description: t.t('onboard_3_body'),
      ),
      _OnboardingPageData(
        title: t.t('onboard_4_title'),
        description: t.t('onboard_4_body'),
      ),
      _OnboardingPageData(
        title: t.t('onboard_5_title'),
        description: t.t('onboard_5_body'),
      ),
    ];
  }

  Movie? _filmFor(int index) {
    if (_films.isEmpty) return null;
    return _films[index % _films.length];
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

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = LocalizationService();
    final pages = _pages();

    return Scaffold(
      backgroundColor: AppAssets.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: pages.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) => _OnboardingPage(
              data: pages[index],
              movie: _filmFor(index),
              settled: _artSettled,
            ),
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: TextButton(
                  onPressed: _finish,
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  child: Text(localizations.t('skip')),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(pages.length, (i) {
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
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppAssets.primary,
                          foregroundColor: AppAssets.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _isLast
                              ? localizations.t('get_started')
                              : localizations.t('next'),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One slide: the film fills the frame behind itself, blurred, and stands in
/// front of it whole. Nothing is cropped, so a poster never shows a seam where
/// a stretched image gave up.
class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.data,
    required this.movie,
    required this.settled,
  });

  final _OnboardingPageData data;
  final Movie? movie;

  /// Whether the artwork lookup has finished, so a slow network shows the
  /// brand while it waits instead of an empty frame.
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final poster = movie?.posterUrl(size: 'w780');
    final backdrop = movie?.backdropUrl(size: 'w780') ?? poster;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (backdrop != null)
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: 32,
              sigmaY: 32,
              tileMode: TileMode.clamp,
            ),
            child: Image.network(
              backdrop,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const _BrandBackdrop(),
            ),
          )
        else
          const _BrandBackdrop(),
        // The scrim keeps the words readable over any poster, and hides the
        // hard edge where the blurred image ends.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppAssets.black.withValues(alpha: 0.35),
                AppAssets.black.withValues(alpha: 0.72),
                AppAssets.black.withValues(alpha: 0.96),
              ],
              stops: const [0, 0.6, 1],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 150),
            child: Column(
              children: [
                Expanded(
                  child: poster == null
                      ? Center(
                          child: settled
                              ? const _BrandMark()
                              : const SizedBox.shrink(),
                        )
                      : Center(
                          child: FractionallySizedBox(
                            heightFactor: 0.9,
                            child: AspectRatio(
                              aspectRatio: 2 / 3,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 32,
                                      offset: const Offset(0, 18),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.network(
                                    poster,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                    errorBuilder: (_, __, ___) =>
                                        const _BrandMark(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 24),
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
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// What fills the frame before the artwork arrives, and whenever TMDb cannot
/// be reached: the app's own navy, not a picture of something.
class _BrandBackdrop extends StatelessWidget {
  const _BrandBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF12203A), AppAssets.black],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/images/logo.png', height: 44);
  }
}
