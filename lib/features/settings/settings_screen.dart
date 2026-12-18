import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/localization_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_service.dart';
import '../../core/responsive.dart';
import '../../data/local/app_cache.dart';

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

  @override
  void initState() {
    super.initState();
    _isDarkMode = _themeService.isDarkMode;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_localization.t('settings'))),
      body: AppContent(
        maxWidth: 720,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxxl,
        ),
        children: [
          _sectionTitle(_localization.t('language')),
          _card(
            children: [
              _choiceRow(
                label: 'English',
                selected: !_localization.isArabic,
                onTap: () {
                  _localization.setLocale(const Locale('en'));
                  setState(() {});
                },
              ),
              _divider(),
              _choiceRow(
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

  Widget _choiceRow({required String label, required bool selected, required VoidCallback onTap}) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Icon(AppIcons.language, color: scheme.onSurfaceVariant, size: 20),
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

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('history', []);

    // Firebase is optional; a failed sync does not block the local clear.
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'history': []})
            .timeout(const Duration(seconds: 3));
      } catch (error) {
        debugPrint('History sync skipped: $error');
      }
    }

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
