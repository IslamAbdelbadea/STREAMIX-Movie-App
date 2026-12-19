import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/auth_state.dart';
import '../../core/error_messages.dart';
import '../../core/localization/localization_service.dart';
import '../../core/profile_photo.dart';
import '../../core/responsive.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/profile_avatar.dart';
import 'login_screen.dart';

/// The one place an account is edited: who you are, the few optional details
/// the app keeps, and the account actions (email, password, deletion).
///
/// The screen used to be a stack of full-width coloured buttons from the old
/// app: a phone field for an account that has no phone, a grid of built-in
/// avatars to pick from, and three competing buttons at the bottom. This keeps
/// one column, one primary action pinned to the bottom, and the account
/// actions as rows in the same list style the Profile tab uses.
class UpdateProfileScreen extends StatefulWidget {
  static const routeName = "update";
  const UpdateProfileScreen({super.key});

  @override
  State<UpdateProfileScreen> createState() => _UpdateProfileScreenState();
}

class _UpdateProfileScreenState extends State<UpdateProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _aboutController = TextEditingController();
  DateTime? _dateOfBirth;
  String _gender = 'not_selected';

  /// Empty means "no preset": the neutral avatar mark shows instead. The old
  /// default pointed at assets/images/avatar.png, which is not in the bundle,
  /// so every profile without a photo drew a broken image.
  String _currentAvatarPath = '';

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    ProfilePhoto.instance.load();
    _loadUserData();
  }

  /// Firebase is optional at startup, so a missing app must not crash here.
  /// The session comes from the shared state: it is restored after the app
  /// starts on the web, so reading `currentUser` here once would show an empty
  /// form for someone who is signed in.
  User? _authUser() {
    try {
      return AuthState.instance.user;
    } catch (_) {
      return null;
    }
  }

  /// The same sources the profile header reads, so the form shows the name the
  /// app is actually showing instead of a placeholder.
  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _authUser();

    var name = user?.displayName?.trim() ?? '';
    if (name.isEmpty) name = prefs.getString('user_name') ?? '';
    var email = user?.email ?? prefs.getString('user_email') ?? '';
    var avatar = prefs.getString('avatar') ?? prefs.getString('user_avatar') ?? '';
    if (avatar == 'assets/images/avatar.png') avatar = '';
    var about = prefs.getString('about_me') ?? '';
    var gender = prefs.getString('gender') ?? 'not_selected';
    DateTime? dob;
    final dobStr = prefs.getString('date_of_birth');
    if (dobStr != null && dobStr.isNotEmpty) {
      dob = DateTime.tryParse(dobStr) ?? dob;
    }

    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 6));
        final data = doc.data();
        if (data != null) {
          final storedName = (data['name'] as String?)?.trim() ?? '';
          if (storedName.isNotEmpty) name = storedName;
          email = (data['email'] as String?) ?? email;
          avatar = (data['avatar'] as String?) ??
              (data['user_avatar'] as String?) ??
              avatar;
          about = (data['about_me'] as String?) ?? about;
          gender = (data['gender'] as String?) ?? gender;
          final storedDob = data['date_of_birth'];
          if (storedDob is String && storedDob.isNotEmpty) {
            dob = DateTime.tryParse(storedDob) ?? dob;
          }
        }
      } catch (_) {
        // Offline or Firestore unavailable: the cached values above still work.
      }
    }

    if (!mounted) return;
    setState(() {
      _nameController.text = name;
      _emailController.text = email;
      _currentAvatarPath = avatar;
      _aboutController.text = about;
      _dateOfBirth = dob;
      _gender = gender;
      _isLoading = false;
    });
  }

  /// Saves everywhere the app reads the profile: preferences, the auth record
  /// and Firestore, so the name survives a restart and reaches other devices.
  /// There is no phone field any more: an account here has an email, not a
  /// number, and the old screen wrote one that nothing ever read back.
  Future<void> _saveUserData() async {
    final name = _nameController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('avatar', _currentAvatarPath);
    await prefs.setString('user_avatar', _currentAvatarPath);
    await prefs.setString('about_me', _aboutController.text);
    if (_dateOfBirth != null) {
      await prefs.setString('date_of_birth', _dateOfBirth!.toIso8601String());
    }
    await prefs.setString('gender', _gender);

    final user = _authUser();
    if (user == null) return;

    if (name.isNotEmpty && name != (user.displayName ?? '')) {
      try {
        await user.updateDisplayName(name);
      } catch (e) {
        debugPrint('Could not update the auth display name: $e');
      }
    }

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': name,
        'email': user.email ?? _emailController.text,
        'avatar': _currentAvatarPath,
        'user_avatar': _currentAvatarPath,
        'about_me': _aboutController.text,
        'gender': _gender,
        if (_dateOfBirth != null)
          'date_of_birth': _dateOfBirth!.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating user data in Firestore: $e');
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await _saveUserData();
    if (!mounted) return;
    setState(() => _isSaving = false);
    // The Profile tab reloads from the same sources, so popping is enough to
    // show the new name and photo; the confirmation has to outlive this route.
    navigator.pop({
      'name': _nameController.text,
      'avatarPath': _currentAvatarPath,
    });
    messenger.showSnackBar(
      SnackBar(
        content: Text(LocalizationService().t('changes_saved_successfully')),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// A photo from the gallery, or back to the neutral avatar. The old grid of
  /// built-in icons is gone: a photo or nothing, which is what the rest of the
  /// app already shows.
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService().t('photo_not_changed'))),
      );
    }
  }

  Future<void> _changeEmail() async {
    final newEmailController = TextEditingController();
    final passwordController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(LocalizationService().t('change_email')),
        content: AppContent(
            maxWidth: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: newEmailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: LocalizationService().t('new_email'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: LocalizationService().t('enter_password'),
                    ),
                  ),
                ],
              ),
            )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(LocalizationService().t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(LocalizationService().t('change')),
          ),
        ],
      ),
    );

    if (result != true) return;

    if (newEmailController.text.isEmpty) {
      _toast(LocalizationService().t('enter_new_email'), Colors.orange);
      return;
    }

    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(newEmailController.text)) {
      _toast(LocalizationService().t('invalid_email'), Colors.orange);
      return;
    }

    if (passwordController.text.isEmpty) {
      _toast(LocalizationService().t('enter_password'), Colors.orange);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        _toast(LocalizationService().t('user_not_found'), Colors.red);
        return;
      }

      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: passwordController.text,
        );
        await user.reauthenticateWithCredential(credential);
      } catch (e) {
        _toast(LocalizationService().t('incorrect_password'), Colors.red);
        return;
      }

      await user.verifyBeforeUpdateEmail(newEmailController.text);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_email', newEmailController.text);

      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'email': newEmailController.text,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      setState(() {
        _emailController.text = newEmailController.text;
      });
      _toast(LocalizationService().t('email_verification_sent'), Colors.green);
    } on FirebaseAuthException catch (e) {
      _toast('${LocalizationService().t('error')}: ${e.message}', Colors.red);
    } catch (e) {
      _toast(describeError(e), Colors.red);
    }
  }

  Future<void> _changePassword() async {
    final currentPwController = TextEditingController();
    final newPwController = TextEditingController();
    final confirmPwController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(LocalizationService().t('change_password')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPwController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: LocalizationService().t('current_password'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPwController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: LocalizationService().t('new_password'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPwController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: LocalizationService().t('confirm_password'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(LocalizationService().t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(LocalizationService().t('change')),
          ),
        ],
      ),
    );

    if (result != true) return;

    if (currentPwController.text.isEmpty) {
      _toast(LocalizationService().t('enter_current_password'), Colors.orange);
      return;
    }

    if (newPwController.text.isEmpty) {
      _toast(LocalizationService().t('enter_new_password'), Colors.orange);
      return;
    }

    if (newPwController.text.length < 6) {
      _toast(LocalizationService().t('password_min_length'), Colors.orange);
      return;
    }

    if (newPwController.text != confirmPwController.text) {
      _toast(LocalizationService().t('passwords_not_match'), Colors.orange);
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        _toast(LocalizationService().t('user_not_found'), Colors.red);
        return;
      }

      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: currentPwController.text,
        );
        await user.reauthenticateWithCredential(credential);
      } catch (e) {
        _toast(LocalizationService().t('incorrect_password'), Colors.red);
        return;
      }

      await user.updatePassword(newPwController.text);
      _toast(LocalizationService().t('password_changed'), Colors.green);
    } on FirebaseAuthException catch (e) {
      _toast('${LocalizationService().t('error')}: ${e.message}', Colors.red);
    } catch (e) {
      _toast(describeError(e), Colors.red);
    }
  }

  Future<bool> _reauthenticateWithPassword() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      _toast(LocalizationService().t('user_not_found'), Colors.red);
      return false;
    }

    final TextEditingController pwController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(LocalizationService().t('reenter_password')),
        content: TextField(
          controller: pwController,
          obscureText: true,
          decoration: InputDecoration(
              hintText: LocalizationService().t('enter_your_password')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(LocalizationService().t('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(LocalizationService().t('yes'))),
        ],
      ),
    );

    if (confirmed != true) return false;

    try {
      final credential = EmailAuthProvider.credential(
          email: user.email!, password: pwController.text);
      await user.reauthenticateWithCredential(credential);
      return true;
    } on FirebaseAuthException catch (e) {
      String errorMessage = LocalizationService().t('incorrect_password');
      if (e.code == 'user-not-found') {
        errorMessage = LocalizationService().t('user_not_found');
      } else if (e.code == 'wrong-password') {
        errorMessage = LocalizationService().t('incorrect_password');
      } else if (e.code == 'too-many-requests') {
        errorMessage = LocalizationService().t('too_many_attempts');
      }
      _toast(errorMessage, Colors.red);
      return false;
    } catch (e) {
      _toast(describeError(e), Colors.red);
      return false;
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(LocalizationService().t('delete_account')),
        content: Text(LocalizationService().t('delete_account_confirmation')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(LocalizationService().t('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(LocalizationService().t('yes'))),
        ],
      ),
    );
    if (confirmed != true) return;

    // Always require the password before an account and its lists go away.
    final reauthOk = await _reauthenticateWithPassword();
    if (!reauthOk) {
      if (mounted) _toast(LocalizationService().t('reauth_failed'), Colors.red);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _toast(LocalizationService().t('account_delete_error'), Colors.red);
      return;
    }

    if (!mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();
      await user.delete();

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await prefs.setBool('showHome', false);

      navigator.pushNamedAndRemoveUntil(
        LoginScreen.routeName,
        (Route<dynamic> route) => false,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(LocalizationService().t('account_deleted')),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      _toast(describeError(e), Colors.red);
    }
  }

  void _toast(String message, Color background) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: background,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = LocalizationService();
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.maybePop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(t.t('edit_profile')),
          centerTitle: true,
        ),
        body: SafeArea(
          top: false,
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(color: scheme.primary),
                )
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.xxl,
                        ),
                        child: AppContent(
                          maxWidth: 560,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _avatarBlock(),
                              const SizedBox(height: AppSpacing.xxl),
                              _sectionLabel(t.t('your_details')),
                              const SizedBox(height: AppSpacing.sm),
                              TextField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: t.t('name'),
                                  prefixIcon: const Icon(AppIcons.profile),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextField(
                                controller: _aboutController,
                                minLines: 2,
                                maxLines: 4,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  labelText: t.t('about_me'),
                                  alignLabelWithHint: true,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _dateField(t)),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _gender,
                                      isExpanded: true,
                                      items: [
                                        DropdownMenuItem(
                                          value: 'not_selected',
                                          child: Text(
                                            t.t('select_gender'),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        DropdownMenuItem(
                                            value: 'male',
                                            child: Text(t.t('male'))),
                                        DropdownMenuItem(
                                            value: 'female',
                                            child: Text(t.t('female'))),
                                      ],
                                      onChanged: (v) => setState(() {
                                        _gender = v ?? 'not_selected';
                                      }),
                                      decoration: InputDecoration(
                                        labelText: t.t('gender'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xxl),
                              _sectionLabel(t.t('account')),
                              const SizedBox(height: AppSpacing.sm),
                              _accountCard(t),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _saveBar(t),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _avatarBlock() {
    final t = LocalizationService();
    return Column(
      children: [
        const SizedBox(height: AppSpacing.sm),
        ProfileAvatar(
          presetAsset: _currentAvatarPath.isEmpty ? null : _currentAvatarPath,
          size: 96,
          onTap: _chooseAvatar,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton.icon(
          onPressed: _chooseAvatar,
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: Text(t.t('change_photo')),
        ),
      ],
    );
  }

  Widget _dateField(LocalizationService t) {
    final scheme = Theme.of(context).colorScheme;
    final label = _dateOfBirth == null
        ? t.t('date_of_birth')
        : _dateOfBirth!.toLocal().toIso8601String().split('T').first;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _dateOfBirth ?? DateTime(1990),
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
        );
        if (picked != null) setState(() => _dateOfBirth = picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: t.t('date_of_birth')),
        child: Row(
          children: [
            Icon(Icons.cake_outlined, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                _dateOfBirth == null ? t.t('select_date') : label,
                overflow: TextOverflow.ellipsis,
                style: _dateOfBirth == null
                    ? Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant)
                    : Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }

  Widget _accountCard(LocalizationService t) {
    final scheme = Theme.of(context).colorScheme;
    final signedIn = _authUser() != null;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.mail_outline_rounded,
                color: scheme.onSurfaceVariant, size: 20),
            title: Text(
              _emailController.text.isEmpty
                  ? t.t('email')
                  : _emailController.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            subtitle: Text(t.t('email_cannot_change')),
          ),
          if (signedIn) ...[
            Divider(height: 1, indent: 52, color: scheme.outline),
            _row(
              icon: Icons.alternate_email_rounded,
              label: t.t('change_email'),
              onTap: _changeEmail,
            ),
            Divider(height: 1, indent: 52, color: scheme.outline),
            _row(
              icon: Icons.lock_outline_rounded,
              label: t.t('change_password'),
              onTap: _changePassword,
            ),
            Divider(height: 1, indent: 52, color: scheme.outline),
            _row(
              icon: AppIcons.delete,
              label: t.t('delete_account'),
              onTap: _deleteAccount,
              destructive: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool destructive = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.onSurfaceVariant;
    return ListTile(
      onTap: onTap,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Icon(icon, color: color, size: 20),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: destructive ? scheme.error : null,
            ),
      ),
      trailing: Icon(AppIcons.chevronRight, color: scheme.outline, size: 20),
    );
  }

  /// The primary action stays on screen instead of sitting at the end of a
  /// long scroll, which is where it used to be.
  Widget _saveBar(LocalizationService t) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: AppContent(
        maxWidth: 560,
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(t.t('save_changes')),
          ),
        ),
      ),
    );
  }
}
