import 'package:flutter/material.dart';

import '../../core/localization/localization_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_service.dart';
import '../../core/sensitive_content.dart';
import '../../core/view_mode.dart';
import '../../core/responsive.dart';
import '../../widgets/back_arrow.dart';
import '../shell/home_shell.dart';
import '../../data/local/app_cache.dart';
import '../../data/library/library_repository.dart';

class SettingsScreen extends StatefulWidget {
  static const String routeName = 'settings';

  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _isDarkMode;
  final LocalizationService _localization = LocalizationService();
  final ThemeService _themeService = ThemeService();
  final ViewModeService _viewMode = ViewModeService();
  final SensitiveContentService _sensitive = SensitiveContentService();
  late bool _sensitiveOn;

  @override
  void initState() {
    super.initState();
    _isDarkMode = _themeService.isDarkMode;
    _sensitiveOn = _sensitive.isEnabled;
    _localization.localeNotifier.addListener(_onLocaleChanged);
    _viewMode.notifier.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _localization.localeNotifier.removeListener(_onLocaleChanged);
    _viewMode.notifier.removeListener(_onLocaleChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AppContent(
          maxWidth: 720,
          child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxxl,
        ),
        children: [
          // One arrow and one title, inside the column the page is centred
          // on: the same header shape as the sign-in and sign-up pages. An
          // AppBar pins its title to the window edge, which on a wide window
          // strands it above a centred page.
          Row(
            children: [
              const AppBackButton(fallbackRoute: MainScreen.routeName),
              const SizedBox(width: AppSpacing.xs),
              Text(
                _localization.t('settings'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
              ),
            ],
          ),
          _sectionTitle(_localization.t('language')),
          _card(
            children: [
              _choiceRow(
                icon: AppIcons.language,
                label: 'English',
                selected: !_localization.isArabic,
                onTap: () {
                  _localization.setLocale(const Locale('en'));
                  setState(() {});
                },
              ),
              _divider(),
              _choiceRow(
                icon: AppIcons.language,
                label: 'العربية',
                selected: _localization.isArabic,
                onTap: () {
                  _localization.setLocale(const Locale('ar'));
                  setState(() {});
                },
              ),
            ],
          ),
          _sectionTitle(_localization.t('theme')),
          _card(
            children: [
              SwitchListTile.adaptive(
                value: _isDarkMode,
                onChanged: (value) {
                  setState(() => _isDarkMode = value);
                  _themeService.setDarkMode(value);
                },
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                secondary: Icon(AppIcons.theme, color: Theme.of(context).colorScheme.onSurfaceVariant, size: 20),
                title: Text(
                  _localization.t('darkMode'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          _sectionTitle(_localization.t('sensitive_content')),
          _card(
            children: [
              SwitchListTile.adaptive(
                value: _sensitiveOn,
                onChanged: (value) {
                  setState(() => _sensitiveOn = value);
                  _sensitive.setEnabled(value);
                },
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                secondary: Icon(AppIcons.shield, color: Theme.of(context).colorScheme.onSurfaceVariant, size: 20),
                title: Text(
                  _localization.t('sensitive_content'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _localization.t('sensitive_content_note'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          _sectionTitle(_localization.t('poster_layout')),
          _card(
            children: [
              _choiceRow(
                icon: AppIcons.grid,
                label: _localization.t('view_grid'),
                selected: _viewMode.view == CollectionView.grid,
                onTap: () => _viewMode.set(CollectionView.grid),
              ),
              _divider(),
              _choiceRow(
                icon: AppIcons.list,
                label: _localization.t('view_list'),
                selected: _viewMode.view == CollectionView.list,
                onTap: () => _viewMode.set(CollectionView.list),
              ),
            ],
          ),
          _sectionTitle(_localization.t('cache')),
          _card(
            children: [
              _actionRow(
                icon: AppIcons.history,
                label: _localization.t('clear_history'),
                onTap: _clearHistory,
              ),
              _divider(),
              _actionRow(
                icon: AppIcons.cache,
                label: _localization.t('clear_cache'),
                onTap: _clearCache,
              ),
            ],
          ),
        ],
        ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String label) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.xl, AppSpacing.xs, AppSpacing.sm),
        child: Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.1),
        ),
      );

  Widget _card({required List<Widget> children}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _divider() => Divider(height: 1, indent: 52, color: Theme.of(context).colorScheme.outline);

  Widget _choiceRow({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Icon(icon, color: scheme.onSurfaceVariant, size: 20),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      trailing: selected
          ? Icon(Icons.check_rounded, color: scheme.primary, size: 20)
          : const SizedBox(width: 20),
    );
  }

  Widget _actionRow({required IconData icon, required String label, required VoidCallback onTap}) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Icon(icon, color: scheme.onSurfaceVariant, size: 20),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.error,
            ),
      ),
    );
  }

  Future<bool> _confirm(String title, String message) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_localization.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_localization.t('yes'))),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> _clearHistory() async {
    final confirmed = await _confirm(
      _localization.t('clear_history'),
      _localization.t('clear_history_confirmation'),
    );
    if (!confirmed) return;

    // The repository owns history: it holds the in-memory list the screens
    // paint from, the stored key, and the cloud copy. Writing the preference
    // directly from here left the in-memory list alive, so the screen kept
    // showing what had just been "cleared".
    await LibraryRepository.instance.clearHistory();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_localization.t('history_cleared'))),
    );
  }

  Future<void> _clearCache() async {
    final confirmed = await _confirm(
      _localization.t('clear_cache'),
      _localization.t('clear_cache_confirmation'),
    );
    if (!confirmed) return;

    await AppCache.clearAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_localization.t('cache_cleared'))),
    );
  }
}
