import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/localization_service.dart';
import '../../core/responsive.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/wordmark.dart';
import '../browse/browse_tab.dart';
import '../home/home_tab.dart';
import '../profile/profile_screen.dart';
import '../search/search_tab.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  static const String routeName = 'Home';

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // A language switch has to reach the screens that are already built. The
    // shell rebuilds itself and the tab stack below it is keyed by language,
    // so the tabs refetch instead of keeping the old language on screen.
    LocalizationService().localeNotifier.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    LocalizationService().localeNotifier.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  // IndexedStack keeps each tab alive, so switching tabs never re-fetches.
  static const List<Widget> _tabs = [
    HomeTab(),
    SearchTab(),
    BrowseTab(),
    ProfileScreen(),
  ];

  /// The tabs are rebuilt from scratch when the language changes, so every
  /// screen refetches and repaints in the new language in one go instead of
  /// leaving the tabs that are already loaded in the old one.
  Widget _tabStack() {
    final language = LocalizationService().currentLocale.languageCode;
    return IndexedStack(
      key: ValueKey('tabs-$language'),
      index: _index,
      children: _tabs,
    );
  }

  /// The last time a system back press was turned into "press again to
  /// exit". Two presses inside this window leave the app.
  DateTime? _lastBackAt;

  /// Back never dumps someone out of the app.
  ///
  /// On a tab other than the first one it goes back to the first tab. On the
  /// first tab it asks for a second press before the app closes, which is what
  /// the system button means on a phone. The browser owns that control on the
  /// web, so there the pop is left alone.
  void _onSystemBack(bool didPop, Object? result) {
    if (didPop || kIsWeb) return;
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }
    final now = DateTime.now();
    final waiting = _lastBackAt != null &&
        now.difference(_lastBackAt!) < const Duration(seconds: 2);
    if (!waiting) {
      _lastBackAt = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(LocalizationService().t('press_back_again_to_exit')),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ));
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: kIsWeb,
      onPopInvokedWithResult: _onSystemBack,
      child: _buildShell(context),
    );
  }

  Widget _buildShell(BuildContext context) {
    final localizations = LocalizationService();
    final size = Window.of(context);

    final destinations = [
      (AppIcons.home, Icons.home_outlined, localizations.t('home')),
      (AppIcons.search, Icons.search_outlined, localizations.t('search')),
      (AppIcons.browse, Icons.explore_outlined, localizations.t('browse')),
      (AppIcons.profile, Icons.person_outline_rounded, localizations.t('profile')),
    ];

    // A tablet or a desktop window gets a rail: a bottom bar under a 1400pt
    // window is a phone control stretched across the screen.
    if (size.usesNavigationRail) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: (value) => setState(() => _index = value),
                extended: size.isExpanded,
                minExtendedWidth: 190,
                labelType: size.isExpanded ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: size.isExpanded ? const _Wordmark() : const _Mark(),
                ),
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: Icon(d.$2),
                      selectedIcon: Icon(d.$1),
                      label: Text(d.$3),
                    ),
                ],
              ),
              VerticalDivider(width: 1, color: Theme.of(context).colorScheme.outline),
              Expanded(child: _tabStack()),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: _tabStack(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        height: 64,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: Icon(d.$2),
              selectedIcon: Icon(d.$1),
              label: d.$3,
            ),
        ],
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return StreamixWordmark(
      gap: AppSpacing.sm,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 2.4,
          ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) => Image.asset('assets/images/logo.png', height: 24);
}
