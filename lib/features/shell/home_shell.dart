import 'package:flutter/material.dart';

import '../../core/localization/localization_service.dart';
import '../../core/responsive.dart';
import '../../core/theme/app_theme.dart';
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

  // IndexedStack keeps each tab alive, so switching tabs never re-fetches.
  static const List<Widget> _tabs = [
    HomeTab(),
    SearchTab(),
    BrowseTab(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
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
              Expanded(child: IndexedStack(index: _index, children: _tabs)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: _tabs),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/images/logo.png', width: 26, height: 26),
        const SizedBox(width: AppSpacing.sm),
        Text(
          'STREAMIX',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 2.4,
              ),
        ),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) => Image.asset('assets/images/logo.png', width: 26, height: 26);
}
