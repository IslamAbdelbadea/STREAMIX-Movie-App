import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/localization_service.dart';
import '../../data/library/library_repository.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/status_views.dart';
import '../about/about_screen.dart';
import '../auth/login_screen.dart';
import '../auth/update_profile_screen.dart';
import '../settings/settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final LibraryRepository _library = LibraryRepository.instance;
  int _tab = 0;
  String _name = '';
  String _email = '';
  String? _avatar;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  /// Firebase is optional at startup, so a missing app must not crash the tab.
  User? _currentUser() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadProfile() async {
    final user = _currentUser();
    final prefs = await SharedPreferences.getInstance();

    var name = user?.displayName ?? '';
    var email = user?.email ?? '';
    var avatar = prefs.getString('avatar');

    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 6));
        final data = doc.data();
        if (data != null) {
          name = (data['name'] as String?)?.trim().isNotEmpty == true ? data['name'] as String : name;
          email = (data['email'] as String?) ?? email;
          avatar = (data['avatar'] as String?) ?? avatar;
        }
      } catch (_) {
        // Offline or Firestore unavailable: the cached values above still work.
      }
      await _library.syncFromCloud();
    }

    if (!mounted) return;
    setState(() {
      _name = name;
      _email = email;
      _avatar = avatar;
    });
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _currentUser() != null;

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _library,
          builder: (context, _) {
            final movies = switch (_tab) {
              0 => _library.watchlist,
              1 => _library.favorites,
              _ => _library.history,
            };

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header(signedIn)),
                SliverToBoxAdapter(child: _stats()),
                SliverToBoxAdapter(child: _tabs()),
                if (movies.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyView(
                      message: switch (_tab) {
                        0 => LocalizationService().t('watchlist_empty'),
                        1 => LocalizationService().t('favorites_empty'),
                        _ => LocalizationService().t('history_empty'),
                      },
                      icon: Icons.movie_filter_outlined,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 150,
                        mainAxisExtent: MovieCard.heightForWidth(
                          context,
                          (MediaQuery.sizeOf(context).width - 32 - 24) / 3,
                        ),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 16,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => MovieCard(movie: movies[index], width: double.infinity),
                        childCount: movies.length,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(child: _menu(signedIn)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(bool signedIn) {
    final label = signedIn
        ? (_name.isNotEmpty ? _name : _email)
        : LocalizationService().t('guest');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            backgroundImage: _avatar != null ? AssetImage(_avatar!) : null,
            child: _avatar == null
                ? Icon(Icons.person_rounded, size: 34, color: Theme.of(context).colorScheme.onSurfaceVariant)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                if (signedIn && _email.isNotEmpty)
                  Text(
                    _email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                  ),
                if (!signedIn)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      LocalizationService().t('browsing_as_guest'),
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          if (signedIn)
            IconButton(
              tooltip: LocalizationService().t('edit_profile'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const UpdateProfileScreen()),
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
    );
  }

  Widget _stats() {
    Widget stat(String label, int value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  '$value',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          stat(LocalizationService().t('watch_list'), _library.watchlistCount),
          const SizedBox(width: 10),
          stat(LocalizationService().t('favorites'), _library.favoriteCount),
          const SizedBox(width: 10),
          stat(LocalizationService().t('history'), _library.historyCount),
        ],
      ),
    );
  }

  Widget _tabs() {
    final labels = [
      LocalizationService().t('watch_list'),
      LocalizationService().t('favorites'),
      LocalizationService().t('history'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _tab == i ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _tab == i ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            if (i != labels.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _menu(bool signedIn) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Column(
        children: [
          _menuTile(
            icon: Icons.settings_outlined,
            label: LocalizationService().t('settings'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
          _menuTile(
            icon: Icons.info_outline_rounded,
            label: LocalizationService().t('about'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AboutScreen()),
            ),
          ),
          _menuTile(
            icon: signedIn ? Icons.logout_rounded : Icons.login_rounded,
            label: signedIn
                ? LocalizationService().t('logout')
                : LocalizationService().t('sign_in'),
            onTap: signedIn ? _signOut : _goToLogin,
          ),
        ],
      ),
    );
  }

  Widget _menuTile({required IconData icon, required String label, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant, size: 20),
          title: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14)),
          trailing: Icon(Icons.chevron_right_rounded, color: Theme.of(context).colorScheme.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (error) {
      debugPrint('Sign out skipped: $error');
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _goToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }
}
