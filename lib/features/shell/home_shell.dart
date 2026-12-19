import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/localization_service.dart';
import '../../core/rail_preference.dart';
import '../../core/responsive.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/wordmark.dart';
import '../browse/browse_tab.dart';
import '../home/home_tab.dart';
import '../profile/profile_screen.dart';
import '../search/search_tab.dart';

// IndexedStack keeps each tab alive, so switching tabs never re-fetches.
const List<Widget> _tabs = [
  HomeTab(),
  SearchTab(),
  BrowseTab(),
  ProfileScreen(),
];

/// What the shell tells the tab stack: which tab is showing, and in which
/// language, so a language switch rebuilds every tab in the new one.
class _ShellScope extends InheritedWidget {
  const _ShellScope({
    required this.index,
    required this.language,
    required super.child,
  });

  final int index;
  final String language;

  static _ShellScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ShellScope>();
    assert(scope != null, 'the tabs only build under the shell');
    return scope!;
  }

  @override
  bool updateShouldNotify(_ShellScope oldWidget) =>
      oldWidget.index != index || oldWidget.language != language;
}

/// The tabs, as the first route of the shell's own navigator, so a page a tab
/// pushes opens beside the rail instead of on top of the whole app.
class _TabStack extends StatelessWidget {
  const _TabStack();

  @override
  Widget build(BuildContext context) {
    final scope = _ShellScope.of(context);
    // Keyed by language: every tab is rebuilt from scratch on a language
    // switch, so they all refetch and repaint in the new language at once.
    return IndexedStack(
      key: ValueKey('tabs-${scope.language}'),
      index: scope.index,
      children: _tabs,
    );
  }
}

/// Counts the routes on the shell's navigator, so the shell knows when a page
/// is open on top of the tabs.
class _PageDepth extends NavigatorObserver {
  _PageDepth(this.onChanged);

  final ValueChanged<int> onChanged;
  int _depth = 0;

  void _set(int value) {
    if (value == _depth) return;
    _depth = value;
    onChanged(value);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(_depth + 1);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(_depth - 1);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _set(_depth - 1);
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  static const String routeName = 'Home';

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;

  /// The shell's own navigator. Pages a tab pushes land here, so the rail and
  /// the tabs stay where they are while a film or a person is open.
  final GlobalKey<NavigatorState> _contentNav = GlobalKey<NavigatorState>();

  /// Whether a page is open on top of the tabs. Drives the bottom bar, which
  /// only belongs on the tabs.
  final ValueNotifier<bool> _pageOnTop = ValueNotifier<bool>(false);

  /// Whether the back press being dispatched was answered by closing a page in
  /// the shell. Only true for the duration of that press.
  bool _pagePopHandled = false;

  late final _PageDepth _depth = _PageDepth((routes) {
    _pageOnTop.value = routes > 1;
  });

  @override
  void initState() {
    super.initState();
    // A language switch has to reach the screens that are already built. The
    // shell rebuilds itself and the tab stack below it is keyed by language,
    // so the tabs refetch instead of keeping the old language on screen.
    LocalizationService().localeNotifier.addListener(_onLocaleChanged);
    // Collapsing the rail changes the shell's own layout, so the shell listens
    // for the choice instead of only reading it when it builds.
    RailPreferenceService().notifier.addListener(_onRailChanged);
  }

  void _onRailChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    LocalizationService().localeNotifier.removeListener(_onLocaleChanged);
    RailPreferenceService().notifier.removeListener(_onRailChanged);
    _pageOnTop.dispose();
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  /// Switching tabs from the rail or the bar closes whatever page is open
  /// first, so the tab someone lands on is the tab they asked for.
  void _selectTab(int value) {
    final nav = _contentNav.currentState;
    if (nav != null && nav.canPop()) nav.popUntil((route) => route.isFirst);
    setState(() => _index = value);
  }

  /// The tabs, plus whatever a tab has pushed. A push from inside a tab finds
  /// this navigator first, so the page opens beside the rail and the rail keeps
  /// its place and its selection.
  Widget _content() {
    return _ShellScope(
      index: _index,
      language: LocalizationService().currentLocale.languageCode,
      child: NavigatorPopHandler<Object?>(
        onPopWithResult: (_) {
          final nav = _contentNav.currentState;
          if (nav == null || !nav.canPop()) return;
          nav.pop();
          // Every pop scope in the route hears about the same press, in no
          // fixed order. This marks the press as spent until the frame ends.
          _pagePopHandled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _pagePopHandled = false;
          });
        },
        child: Navigator(
          key: _contentNav,
          observers: [_depth],
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const _TabStack(),
          ),
        ),
      ),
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
    if (didPop) return;
    // A page inside the shell takes the press first. The shell's own scope is
    // told about the attempt as well, so it has to step aside both when the
    // page has already closed and when it is about to.
    if (_pagePopHandled) {
      _pagePopHandled = false;
      return;
    }
    final nav = _contentNav.currentState;
    if (nav != null && nav.canPop()) return;
    if (kIsWeb) return;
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
      // The window decides until someone decides for themselves; after that
      // their choice holds at every width.
      final railExpanded = RailPreferenceService().isExpanded(size);
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _selectTab,
                extended: railExpanded,
                minExtendedWidth: 190,
                labelType: railExpanded
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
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
                // The collapse control sits at the end of the item list, so it
                // reads as the last thing in the rail rather than as a header.
                trailing: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: IconButton(
                    key: const ValueKey('rail-toggle'),
                    tooltip: localizations
                        .t(railExpanded ? 'collapse_menu' : 'expand_menu'),
                    onPressed: () => RailPreferenceService()
                        .setExpanded(!railExpanded),
                    // Chevron icons carry matchTextDirection, so an RTL
                    // Directionality mirrors them: asking for "right" drew a
                    // left arrow. The glyph is chosen from the language above,
                    // and it is drawn as chosen, unmirrored.
                    icon: Icon(
                      _railToggleIcon(railExpanded, localizations.isArabic),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                ),
              ),
              VerticalDivider(width: 1, color: Theme.of(context).colorScheme.outline),
              Expanded(child: _content()),
            ],
          ),
        ),
      );
    }

    // A phone has no rail. A page opens over the whole screen the way it does
    // today, so the bar goes away while one is on top.
    return ValueListenableBuilder<bool>(
      valueListenable: _pageOnTop,
      builder: (context, pageOnTop, _) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: _content(),
        ),
        bottomNavigationBar: pageOnTop
            ? null
            : NavigationBar(
                selectedIndex: _index,
                height: 64,
                onDestinationSelected: _selectTab,
                destinations: [
                  for (final d in destinations)
                    NavigationDestination(
                      icon: Icon(d.$2),
                      selectedIcon: Icon(d.$1),
                      label: d.$3,
                    ),
                ],
              ),
      ),
    );
  }
}

/// The chevron points the way the rail will move, which depends on which side
/// the rail is on: left in English, right in Arabic.
// The rail's side comes from the app's language, not from the ambient
// Directionality: this widget is built above the Directionality that wraps the
// shell, so asking it here always answered left-to-right and the Arabic rail
// showed the English arrow.
IconData _railToggleIcon(bool expanded, bool arabic) {
  if (expanded) {
    return arabic ? Icons.chevron_right : Icons.chevron_left;
  }
  return arabic ? Icons.chevron_left : Icons.chevron_right;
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
