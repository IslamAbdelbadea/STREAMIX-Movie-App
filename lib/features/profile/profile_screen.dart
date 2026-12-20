import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/auth_state.dart';
import '../../core/first_run.dart';
import '../../core/google_auth.dart';
import '../../core/session_end.dart';
import '../../core/localization/localization_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/profile_photo.dart';
import '../../core/responsive.dart';
import '../../core/sensitive_content.dart';
import '../../core/view_mode.dart';
import '../../data/library/library_repository.dart';
import '../details/movie_details_screen.dart';
import '../../data/models/movie.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/movie_list_tile.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/status_views.dart';
import '../about/about_screen.dart';
import '../auth/login_screen.dart';
import '../auth/update_profile_screen.dart';
import '../settings/settings_screen.dart';
import 'visible_history.dart';
import '../../core/app_snackbar.dart';
import '../../widgets/movie_collection.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SensitiveContentAware<ProfileScreen> {
  final LibraryRepository _library = LibraryRepository.instance;
  int _tab = 0;
  final Set<int> _selected = {};
  bool _selecting = false;
  bool _signingOut = false;
  String _name = '';
  String _email = '';
  String? _avatar;

  /// The history entries that survive the content filter, or null while the
  /// first check is still running. Null shows nothing rather than showing the
  /// unfiltered list and pulling titles out a moment later.
  List<Movie>? _visibleHistory;
  int _historyToken = 0;

  @override
  void initState() {
    super.initState();
    // The session is restored after the app starts on the web, so the name and
    // the email have to follow it instead of being read once.
    AuthState.instance.addListener(_onSessionChanged);
    _library.addListener(_onLibraryChanged);
    _loadProfile();
    _resolveHistory();
  }

  void _onLibraryChanged() => _resolveHistory();

  /// History is filtered like every other row in the app: a title the filter
  /// hides is not listed here at all.
  Future<void> _resolveHistory() async {
    final token = ++_historyToken;
    final visible = await visibleHistory(_library.history);
    if (!mounted || token != _historyToken) return;
    setState(() => _visibleHistory = visible);
  }

  @override
  void onSensitiveContentChanged() => _resolveHistory();

  @override
  void dispose() {
    AuthState.instance.removeListener(_onSessionChanged);
    _library.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (mounted) _loadProfile();
  }

  /// Firebase is optional at startup, so a missing app must not crash the tab.
  User? _currentUser() {
    try {
      return AuthState.instance.user;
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
          name = (data['name'] as String?)?.trim().isNotEmpty == true
              ? data['name'] as String
              : name;
          email = (data['email'] as String?) ?? email;
          avatar = (data['avatar'] as String?) ?? avatar;
        }
      } catch (_) {
        // Offline or Firestore unavailable: the cached values above still work.
      }
      // Whoever is signed in owns the lists; switching accounts moves them.
      final switched = await _library.onAccountChanged();
      if (!switched) await _library.syncFromCloud();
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
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          // The saved lists, the restored session and the grid/list choice all
          // repaint this tab. The session belongs here because it arrives after
          // the first frame: read once, it left the header on Guest for good.
          listenable: Listenable.merge([
            _library,
            AuthState.instance,
            ViewModeService().notifier,
          ]),
          builder: (context, _) {
            final auth = AuthState.instance;
            final signedIn = auth.signedIn;
            final movies = switch (_tab) {
              0 => _library.watchlist,
              1 => _library.favorites,
              _ => _visibleHistory ?? const <Movie>[],
            };
            // The stored history is not empty, but the filter hides all of it:
            // saying "no history yet" would be a lie.
            final historyHiddenByFilter = _tab == 2 &&
                movies.isEmpty &&
                _library.history.isNotEmpty &&
                SensitiveContentService().isEnabled;

            return AppContent(
              centered: false,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    // While the session is still being restored, wait: showing
                    // Guest here and correcting it a moment later reads as a
                    // sign-out that never happened.
                    child: auth.restoring
                        ? const _HeaderLoading()
                        : _header(signedIn),
                  ),
                  SliverToBoxAdapter(child: _tabs()),
                  if (_selecting)
                    SliverToBoxAdapter(
                      child: _selectionBar(movies.length),
                    ),
                  if (movies.isEmpty && _library.isSyncing)
                    // The account's lists are on their way. A skeleton, not an
                    // empty state: "you have nothing saved" for the second
                    // before the cloud answers is the wrong sentence.
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: SizedBox(
                          height: 320,
                          child: MovieCollection(
                            movies: [],
                            skeletonCount: 6,
                          ),
                        ),
                      ),
                    ),
                  if (movies.isEmpty && !_library.isSyncing)
                    // Compact, not full height: the menu below has to stay
                    // reachable without scrolling past a wall of empty space.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xxl),
                        child: EmptyView(
                          message: switch (_tab) {
                            0 => LocalizationService().t('watchlist_empty'),
                            1 => LocalizationService().t('favorites_empty'),
                            _ => historyHiddenByFilter
                                ? '${LocalizationService().t('hidden_by_filter')}\n${LocalizationService().t('hidden_by_filter_note')}'
                                : LocalizationService().t('history_empty'),
                          },
                          icon: AppIcons.empty,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      sliver: ViewModeService().isList
                          ? SliverList.separated(
                              itemCount: movies.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 2),
                              itemBuilder: (context, index) {
                                final movie = movies[index];
                                return MovieListTile(
                                  movie: movie,
                                  selected: _selected.contains(movie.id),
                                  onLongPress: () => _startSelection(movie),
                                  onTap: _selecting
                                      ? () => _toggleSelection(movie)
                                      : () => MovieDetailsScreen.open(
                                          context, movie),
                                );
                              },
                            )
                          : SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 150,
                                mainAxisExtent: MovieCard.heightForWidth(
                                  context,
                                  (MediaQuery.sizeOf(context).width - 32 - 24) /
                                      3,
                                ),
                                crossAxisSpacing: AppSpacing.md,
                                mainAxisSpacing: AppSpacing.lg,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final movie = movies[index];
                                  return MovieCard(
                                    movie: movie,
                                    width: double.infinity,
                                    selected: _selected.contains(movie.id),
                                    onLongPress: () => _startSelection(movie),
                                    onTap: _selecting
                                        ? () => _toggleSelection(movie)
                                        : () => MovieDetailsScreen.open(
                                            context, movie),
                                  );
                                },
                                childCount: movies.length,
                              ),
                            ),
                    ),
                  SliverToBoxAdapter(child: _menu(signedIn)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// A photo from the gallery, or back to the preset. The preset picker lives
  /// on the edit-profile screen; this sheet is the one-tap way to either.
  Future<void> _chooseAvatar() async {
    final photo = ProfilePhoto.instance;
    final hasPhoto = photo.hasPhoto;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_library_outlined,
                  color: Theme.of(sheetContext).colorScheme.primary),
              title: Text(LocalizationService().t('choose_from_gallery')),
              onTap: () => Navigator.pop(sheetContext, 'gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    color: Theme.of(sheetContext).colorScheme.error),
                title: Text(LocalizationService().t('remove_photo')),
                onTap: () => Navigator.pop(sheetContext, 'remove'),
              ),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;

    if (choice == 'remove') {
      await photo.clear();
      return;
    }

    final picked = await photo.pickFromGallery();
    if (!picked && mounted) {
      showAppSnack(
        context,
        LocalizationService().t('photo_not_changed'),
        kind: SnackKind.info,
      );
    }
  }

  LibraryList get _currentList => switch (_tab) {
        0 => LibraryList.watchlist,
        1 => LibraryList.favorites,
        _ => LibraryList.history,
      };

  List<Movie> get _currentMovies => switch (_tab) {
        0 => _library.watchlist,
        1 => _library.favorites,
        _ => _library.history,
      };

  void _startSelection(Movie movie) {
    setState(() {
      _selecting = true;
      _selected
        ..clear()
        ..add(movie.id);
    });
  }

  void _toggleSelection(Movie movie) {
    setState(() {
      if (!_selected.remove(movie.id)) _selected.add(movie.id);
      if (_selected.isEmpty) _selecting = false;
    });
  }

  void _selectAll() {
    setState(() {
      _selected
        ..clear()
        ..addAll(_currentMovies.map((m) => m.id));
    });
  }

  void _deselectAll() {
    setState(() {
      _selected.clear();
      _selecting = false;
    });
  }

  Future<void> _deleteSelected() async {
    final list = _currentList;
    final removed =
        _currentMovies.where((m) => _selected.contains(m.id)).toList();
    if (removed.isEmpty) return;

    setState(() {
      _selected.clear();
      _selecting = false;
    });
    await _library.removeMany(list, removed);
    if (!mounted) return;

    showAppSnack(
      context,
      LocalizationService()
          .t('removed_count')
          .replaceFirst('%n', '${removed.length}'),
      kind: SnackKind.info,
      action: SnackBarAction(
        label: LocalizationService().t('undo'),
        onPressed: () => _library.restoreMany(list, removed),
      ),
    );
  }

  Widget _selectionBar(int total) {
    final scheme = Theme.of(context).colorScheme;
    final t = LocalizationService();
    final all = _selected.length == total && total > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: t.t('cancel'),
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: _deselectAll,
            ),
            Expanded(
              child: Text(
                t.t('selected_count').replaceFirst('%n', '${_selected.length}'),
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: all ? _deselectAll : _selectAll,
              child: Text(t.t(all ? 'deselect_all' : 'select_all')),
            ),
            IconButton(
              tooltip: t.t('delete'),
              icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
              onPressed: _selected.isEmpty ? null : _deleteSelected,
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(bool signedIn) {
    final type = Theme.of(context).textTheme;
    final label = signedIn
        ? (_name.isNotEmpty ? _name : _email)
        : LocalizationService().t('guest');

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          // The photo from the gallery wins, the preset is the fallback, and
          // tapping it is how either changes.
          ProfileAvatar(
            presetAsset: _avatar,
            size: 60,
            onTap: _chooseAvatar,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.titleMedium),
                const SizedBox(height: 2),
                Text(
                  signedIn && _email.isNotEmpty
                      ? _email
                      : LocalizationService().t('browsing_as_guest'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodySmall,
                ),
              ],
            ),
          ),
          if (signedIn)
            IconButton(
              tooltip: LocalizationService().t('edit_profile'),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const UpdateProfileScreen()),
                );
                // The edit screen writes the name and photo; show them here
                // without waiting for a restart.
                if (mounted) await _loadProfile();
              },
              icon: const Icon(AppIcons.edit),
            ),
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
    final counts = [
      _library.watchlistCount,
      _library.favoriteCount,
      // The label must count the rows under it. With the content filter on,
      // stored entries can be hidden, so show the resolved visible count.
      _visibleHistory?.length ?? _library.historyCount,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: _Segment(
                label: labels[i],
                count: counts[i],
                selected: _tab == i,
                onTap: () => setState(() => _tab = i),
              ),
            ),
            if (i != labels.length - 1) const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _menu(bool signedIn) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxxl),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _menuTile(
              icon: AppIcons.settings,
              label: LocalizationService().t('settings'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
            Divider(height: 1, indent: 52, color: scheme.outline),
            _menuTile(
              icon: AppIcons.info,
              label: LocalizationService().t('about'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
            Divider(height: 1, indent: 52, color: scheme.outline),
            _menuTile(
              icon: signedIn ? AppIcons.logout : AppIcons.login,
              label: signedIn
                  ? LocalizationService().t('logout')
                  : LocalizationService().t('sign_in'),
              onTap: signedIn ? _signOut : _goToLogin,
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuTile(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Icon(icon, color: scheme.onSurfaceVariant, size: 20),
      title: Text(label,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w600)),
      trailing: Icon(AppIcons.chevronRight, color: scheme.outline, size: 20),
    );
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);

    final auth = FirebaseAuth.instance;
    // Clearing the in-memory user is not enough: the web build keeps the
    // session in IndexedDB, so a sign-out that leaves it there comes back on
    // the next reload.
    final ended = await endSession(
      signOut: auth.signOut,
      isSignedIn: () => auth.currentUser != null,
      clearPersisted: () => clearWebPersistence(auth),
    );
    // The Google plugin keeps its own account, which would otherwise sign the
    // same person straight back in on the next tap.
    await GoogleAuth.instance.signOut();
    await clearLocalProfile();

    if (!mounted) return;
    setState(() => _signingOut = false);

    if (!ended) {
      // Saying "signed out" when the session survived is the defect itself.
      showAppSnack(
        context,
        LocalizationService().t('sign_out_failed'),
        kind: SnackKind.error,
        duration: const Duration(seconds: 4),
      );
      return;
    }

    // Back to the library the phone had before anyone signed in.
    await LibraryRepository.instance.onAccountChanged();
    // And back to the start of the app: signed out must not open into
    // browsing, not now and not on the next launch.
    await FirstRun.reset();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  /// Signing in is an upgrade from guest, not a replacement for the app:
  /// the shell stays underneath, so backing out of sign-in costs nothing.
  /// It opens on the root navigator, though, so the rail is not left standing
  /// beside a focused sign-in form.
  Future<void> _goToLogin() async {
    final signedIn =
        await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(builder: (_) => const LoginScreen(popOnSuccess: true)),
    );
    if (!mounted) return;
    if (signedIn == true) await _loadProfile();
  }
}

/// One third of a segmented control.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected
                          ? scheme.onPrimary.withValues(alpha: 0.8)
                          : scheme.onSurfaceVariant.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The header's shape while the session is being restored.
class _HeaderLoading extends StatelessWidget {
  const _HeaderLoading();

  @override
  Widget build(BuildContext context) {
    // The same pulsing block the rest of the app waits with, so the header is
    // not a different kind of loading from the screen under it.
    Widget bar(double width, double height) =>
        Skeleton(width: width, height: height, borderRadius: AppRadius.sm);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          const Skeleton(width: 60, height: 60, borderRadius: 30),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                bar(140, 14),
                const SizedBox(height: 8),
                bar(200, 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
