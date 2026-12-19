import 'package:flutter/material.dart';
import 'package:streamix/features/auth/avatar_selection_screen.dart';
import 'package:streamix/features/auth/login_screen.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/auth_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/error_messages.dart';
import '../../core/navigation.dart';
import '../shell/home_shell.dart';
import '../../core/responsive.dart';

class UpdateProfileScreen extends StatefulWidget {
  static const routeName = "update";
  const UpdateProfileScreen({super.key});

  @override
  State<UpdateProfileScreen> createState() => _UpdateProfileScreenState();
}

class _UpdateProfileScreenState extends State<UpdateProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _aboutController = TextEditingController();
  DateTime? _dateOfBirth;
  String _gender = 'not_selected';

  String _currentAvatarPath =
      'assets/images/avatar.png'; // default avatar image

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData(); // load user data when screen initializes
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
    var phone = prefs.getString('user_phone') ?? '';
    var avatar = prefs.getString('avatar') ??
        prefs.getString('user_avatar') ??
        'assets/images/avatar.png';
    var about = prefs.getString('about_me') ?? '';
    var gender = prefs.getString('gender') ?? 'not_selected';
    DateTime? dob;
    final dobStr = prefs.getString('date_of_birth');
    if (dobStr != null && dobStr.isNotEmpty) {
      try {
        dob = DateTime.parse(dobStr);
      } catch (_) {}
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
          phone = (data['phone'] as String?) ?? phone;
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
      _phoneController.text = phone;
      _emailController.text = email;
      _currentAvatarPath = avatar;
      _aboutController.text = about;
      _dateOfBirth = dob;
      _gender = gender;
      _isLoading = false;
    });
  }

  // Save user data everywhere the app reads it: local prefs, Firestore and
  // the auth profile itself, so the name survives a restart.
  Future<void> _saveUserData() async {
    final name = _nameController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name);
    await prefs.setString('user_phone', _phoneController.text);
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

    // Also save to Firestore so changes sync across devices
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'name': name,
        'email': user.email ?? _emailController.text,
        'phone': _phoneController.text,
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

  // Change email function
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
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: LocalizationService().t('enter_password'),
                      border: OutlineInputBorder(),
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

    // Validate inputs
    if (newEmailController.text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('enter_new_email')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(newEmailController.text)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('invalid_email')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (passwordController.text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('enter_password')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('user_not_found')),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Re-authenticate with current password
      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: passwordController.text,
        );
        await user.reauthenticateWithCredential(credential);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('incorrect_password')),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Change email
      await user.verifyBeforeUpdateEmail(newEmailController.text);

      // Update in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_email', newEmailController.text);

      // Update in Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'email': newEmailController.text,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('email_verification_sent')),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        setState(() {
          _emailController.text = newEmailController.text;
        });
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${LocalizationService().t('error')}: ${e.message}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeError(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _aboutController.dispose();
    super.dispose();
  }

  Future<bool> _reauthenticateWithPassword() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('user_not_found')),
            backgroundColor: Colors.red,
          ),
        );
      }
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

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('authentication_success')),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 1),
          ),
        );
      }
      return true;
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        String errorMessage = LocalizationService().t('incorrect_password');
        if (e.code == 'user-not-found') {
          errorMessage = LocalizationService().t('user_not_found');
        } else if (e.code == 'wrong-password') {
          errorMessage = LocalizationService().t('incorrect_password');
        } else if (e.code == 'too-many-requests') {
          errorMessage = LocalizationService().t('too_many_attempts');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return false;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeError(e)),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return false;
    }
  }

  // Change password function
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
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPwController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: LocalizationService().t('new_password'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPwController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: LocalizationService().t('confirm_password'),
                  border: OutlineInputBorder(),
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

    // Validate inputs
    if (currentPwController.text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('enter_current_password')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (newPwController.text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('enter_new_password')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (newPwController.text.length < 6) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('password_min_length')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (newPwController.text != confirmPwController.text) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('passwords_not_match')),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.email == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('user_not_found')),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Re-authenticate with current password
      try {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: currentPwController.text,
        );
        await user.reauthenticateWithCredential(credential);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('incorrect_password')),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Change password
      await user.updatePassword(newPwController.text);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService().t('password_changed')),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${LocalizationService().t('error')}: ${e.message}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeError(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back,
                color: Theme.of(context).iconTheme.color),
            onPressed: () {
              // Don't save - just go back
              goBack(context, fallbackRoute: MainScreen.routeName);
            },
          ),
          title: Text(
            LocalizationService().t('pick_avatar'),
            style: TextStyle(
                color: Theme.of(context).textTheme.titleLarge?.color,
                fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      // Tappable profile avatar
                      GestureDetector(
                        onTap: () async {
                          final selectedAvatar = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const AvatarSelectionScreen(),
                            ),
                          );

                          if (selectedAvatar != null) {
                            setState(() {
                              _currentAvatarPath = selectedAvatar;
                            });
                          }
                        },
                        child: CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.transparent,
                          child: ClipOval(
                            child: Image.asset(
                              _currentAvatarPath, // use the current avatar path
                              fit: BoxFit.cover,
                              width: 100,
                              height: 100,
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(Icons.person,
                                    size: 80, color: Colors.grey);
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 25),

                      // Name field
                      _buildTextField(
                        controller: _nameController,
                        hintText: LocalizationService().t('enter_your_name'),
                        icon: Icons.person,
                      ),
                      const SizedBox(height: 15),

                      // Phone field
                      _buildTextField(
                        controller: _phoneController,
                        hintText: LocalizationService().t('enter_phone_number'),
                        icon: Icons.phone,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 15),

                      // Email (read-only)
                      _buildTextField(
                        controller: _emailController,
                        hintText: LocalizationService().t('email'),
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        enabled: false, // Display only
                      ),
                      const SizedBox(height: 15),

                      // About me
                      _buildTextField(
                        controller: _aboutController,
                        hintText: LocalizationService().t('about_me'),
                        icon: Icons.info,
                      ),
                      const SizedBox(height: 15),

                      // Date of Birth & Gender
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _dateOfBirth ?? DateTime(1990),
                                  firstDate: DateTime(1900),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setState(() {
                                    _dateOfBirth = picked;
                                  });
                                }
                              },
                              child: Text(_dateOfBirth == null
                                  ? LocalizationService().t('date_of_birth')
                                  : _dateOfBirth!
                                      .toLocal()
                                      .toIso8601String()
                                      .split('T')
                                      .first),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _gender,
                              items: [
                                DropdownMenuItem(
                                  value: 'not_selected',
                                  child: Text(
                                    LocalizationService().t('select_gender'),
                                    style: TextStyle(
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                    value: 'male',
                                    child:
                                        Text(LocalizationService().t('male'))),
                                DropdownMenuItem(
                                    value: 'female',
                                    child: Text(
                                        LocalizationService().t('female'))),
                              ],
                              onChanged: (v) => setState(() {
                                _gender = v ?? 'not_selected';
                              }),
                              decoration: InputDecoration(
                                labelText: LocalizationService().t('gender'),
                                hintText:
                                    LocalizationService().t('select_gender'),
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Update Data button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            await _saveUserData();
                            if (!mounted) return;
                            // ignore: use_build_context_synchronously
                            Navigator.pop(context, {
                              'name': _nameController.text,
                              'avatarPath': _currentAvatarPath,
                            });
                            // ignore: use_build_context_synchronously
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  LocalizationService()
                                      .t('changes_saved_successfully'),
                                ),
                                backgroundColor: Colors.green,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFDD835),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            LocalizationService().t('update_data'),
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),

                      // Change Password button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _changePassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6C63FF),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            LocalizationService().t('change_password'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Change Email button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _changeEmail,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF00BCD4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            LocalizationService().t('change_email'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Delete Account button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            // Show confirmation dialog before deleting account
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text(
                                    LocalizationService().t('delete_account')),
                                content: Text(LocalizationService()
                                    .t('delete_account_confirmation')),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: Text(
                                          LocalizationService().t('cancel'))),
                                  TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child:
                                          Text(LocalizationService().t('yes'))),
                                ],
                              ),
                            );

                            if (confirmed == true) {
                              // Always require password verification before deletion
                              final reauthOk =
                                  await _reauthenticateWithPassword();
                              if (!reauthOk) {
                                if (mounted) {
                                  // ignore: use_build_context_synchronously
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(LocalizationService()
                                          .t('reauth_failed')),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                                return;
                              }

                              final user = FirebaseAuth.instance.currentUser;
                              if (user == null) {
                                if (mounted) {
                                  // ignore: use_build_context_synchronously
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(LocalizationService()
                                          .t('account_delete_error')),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                                return;
                              }

                              final ctx = context;
                              try {
                                // 1. Delete user data from Firestore
                                await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(user.uid)
                                    .delete();

                                // 2. Delete Firebase Authentication account
                                await user.delete();

                                // 3. Clear local preferences
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.clear();
                                await prefs.setBool('showHome', false);

                                if (mounted) {
                                  Navigator.pushNamedAndRemoveUntil(
                                    // ignore: use_build_context_synchronously
                                    ctx,
                                    LoginScreen.routeName,
                                    (Route<dynamic> route) => false,
                                  );
                                  ScaffoldMessenger.of(
                                          ctx) // ignore: use_build_context_synchronously
                                      .showSnackBar(
                                    // ignore: use_build_context_synchronously
                                    SnackBar(
                                      content: Text(LocalizationService()
                                          .t('account_deleted')),
                                      backgroundColor: Colors.green,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  // ignore: use_build_context_synchronously
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(describeError(e)),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE53935),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            LocalizationService().t('delete_account'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool enabled = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        enabled: enabled,
        style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color),
        decoration: InputDecoration(
          prefixIcon:
              Icon(icon, color: Theme.of(context).textTheme.bodyMedium?.color),
          hintText: hintText,
          hintStyle:
              TextStyle(color: Theme.of(context).textTheme.labelSmall?.color),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        ),
      ),
    );
  }
}
