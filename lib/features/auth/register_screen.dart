import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/first_run.dart';
import 'package:streamix/core/google_auth.dart';
import 'package:streamix/core/profile_photo.dart';
import 'package:streamix/core/theme/theme_service.dart';
import 'package:streamix/widgets/profile_avatar.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/features/auth/verification_email.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/widgets/google_sign_in_button.dart';
import '../../core/error_messages.dart';
import '../../core/navigation.dart';
import 'login_screen.dart';
import '../../widgets/wordmark.dart';
import '../../core/responsive.dart';

// Define constants for colors and styles to improve maintainability
const kBackgroundColor = Color(0xFF0A1220);
const kTextFieldColor = Color(0xFF121C2E);
const kButtonColor = Color(0xFF8FC2F5);
final kBorder = OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide.none,
);
final kFocusedBorder = OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide(color: kButtonColor, width: 2),
);
final kErrorBorder = OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide(color: Colors.red, width: 1),
);
final kFocusedErrorBorder = OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide(color: Colors.red, width: 2),
);

class RegisterScreen extends StatefulWidget {
  static const String routeName = "register";

  const RegisterScreen({super.key, this.firstRun = false});

  /// Shown right after onboarding: the account screen is the introduction, and
  /// the guest option sits underneath it rather than being the way in.
  final bool firstRun;
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final obscurePasswordNotifier = ValueNotifier<bool>(true);
  final obscureConfirmPasswordNotifier = ValueNotifier<bool>(true);

  bool _isLoading = false;

  /// Firebase is optional at startup, so asking for the instances must not
  /// throw on a device or a browser where it never started. The screen still
  /// builds, and signing up reports that accounts are unavailable.
  FirebaseAuth? get _auth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _firestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    LocalizationService().localeNotifier.addListener(_onLocaleChanged);
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString('app_locale') ?? 'en';
    final isDark = prefs.getBool('isDarkMode') ?? true;
    LocalizationService().setLocale(Locale(lang));
    ThemeService().setDarkMode(isDark);
    if (mounted) setState(() {});
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _setLanguage(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_locale', languageCode);
    LocalizationService().setLocale(Locale(languageCode));
    if (mounted) setState(() {});
  }

  Future<void> _setTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDark);
    ThemeService().setDarkMode(isDark);
    if (mounted) setState(() {});
  }

  /// EN / عربي as two words in one pill, with the current one filled. The
  /// same control, in the same place, as on the sign-in screen.
  Widget _languageSwitch() {
    final scheme = Theme.of(context).colorScheme;
    final isArabic = LocalizationService().isArabic;

    Widget option(String label, bool selected, VoidCallback onTap) =>
        GestureDetector(
          // The whole painted pill answers a tap, not just the glyphs.
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          option('EN', !isArabic, () => _setLanguage('en')),
          option('عربي', isArabic, () => _setLanguage('ar')),
        ],
      ),
    );
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService().t('passwords_not_match')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final auth = _auth;
    final firestore = _firestore;
    if (auth == null || firestore == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService().t('accounts_unavailable')),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Register the user in Firebase Authentication
      UserCredential userCredential = await auth.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      User? user = userCredential.user;
      if (user != null) {
        // Before anything is sent: the verification email greets the person by
        // their auth display name, and it is written in the auth language. Both
        // default to nothing useful, so they are set from what was typed here
        // and from the language the app is running in.
        try {
          await prepareVerificationEmail(
            displayName: _nameController.text,
            languageCode: LocalizationService().currentLocale.languageCode,
            setDisplayName: user.updateDisplayName,
            setLanguage: auth.setLanguageCode,
          );
        } catch (e) {
          debugPrint('Could not prepare the verification email: $e');
        }

        // Save user data to Firestore (best-effort)
        try {
          await firestore.collection('users').doc(user.uid).set({
            'name': _nameController.text.trim(),
            'email': _emailController.text.trim(),
            'gender': 'not_selected',
            'about_me': '',
            'created_at': DateTime.now().toIso8601String(),
            'watchlist': [],
            'history': [],
            'favorites': [],
          });
        } catch (firestoreError) {
          debugPrint('Error saving data to Firestore: $firestoreError');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(LocalizationService().t('failed_save_server')),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 4),
              ),
            );
          }
        }

        // Persist basic profile fields locally so Profile and Edit Profile show them immediately
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('user_name', _nameController.text.trim());
          await prefs.setString('user_email', _emailController.text.trim());
          // Use default avatar asset path for now
          await prefs.setString('user_avatar', '');
          // Set gender to not_selected by default
          await prefs.setString('gender', 'not_selected');
          // The lists stay with the library: a new account starts with
          // whatever this phone had as a guest, not with a wiped library.
        } catch (prefsError) {
          debugPrint('Failed to write SharedPreferences: $prefsError');
        }

        // Send email verification
        try {
          if (!user.emailVerified) {
            await user.sendEmailVerification();

            if (mounted) {
              // Show email verification message
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    LocalizationService().t('email_verification_link_sent'),
                  ),
                  backgroundColor: Colors.blue,
                  duration: Duration(seconds: 4),
                ),
              );

              // Wait briefly before navigation
              await Future.delayed(Duration(seconds: 4));

              // Navigate to the login page
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      LocalizationService()
                          .t('please_verify_email_before_login'),
                    ),
                    duration: Duration(seconds: 5),
                  ),
                );

                await Future.delayed(Duration(seconds: 2));

                if (mounted) {
                  Navigator.pushReplacementNamed(context, 'login');
                }
              }
            }
          }
        } catch (emailError) {
          debugPrint('Error sending verification email: $emailError');

          if (mounted) {
            // Even if email verification fails, allow user to proceed
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  LocalizationService()
                      .t('registration_successful_but_email_issue'),
                ),
                duration: Duration(seconds: 5),
              ),
            );

            await Future.delayed(Duration(seconds: 3));

            if (mounted) {
              Navigator.pushReplacementNamed(context, 'login');
            }
          }
        }

        if (mounted) {
          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('registration_successful')),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );

          // Wait briefly to ensure the message is visible before navigation
          await Future.delayed(Duration(seconds: 3));

          // Navigate to the login page
          if (mounted) {
            Navigator.pushReplacementNamed(context, 'login');
          }
        }
      }
    } on FirebaseAuthException catch (error) {
      String errorMessage = LocalizationService().t('error_occurred');
      if (error.code == 'email-already-in-use') {
        errorMessage = LocalizationService().t('email_already_in_use');
      } else if (error.code == 'weak-password') {
        errorMessage = LocalizationService().t('weak_password');
      } else if (error.code == 'invalid-email') {
        errorMessage = LocalizationService().t('invalid_email');
      } else if (error.code == 'network-request-failed') {
        errorMessage = LocalizationService().t('network_error');
      } else if (error.message?.contains('reCAPTCHA') == true ||
          error.message?.contains('www.googleapis.com') == true) {
        errorMessage = LocalizationService().t('security_verification_issue');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (error) {
      // Log the unexpected error for debugging
      debugPrint('Unexpected error: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(describeError(error)),
            backgroundColor: Theme.of(context).colorScheme.error,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _measureFooter();
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        // One group so the phone's password manager saves the new login.
        child: AutofillGroup(
          child: AppContent(
            maxWidth: 560,
            child: Column(
              children: [
                // The same top line as the sign-in screen: the way back,
                // then the language and theme words. The wordmark below is
                // the title, so there is no second one here.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      // On the first run there is nothing behind this screen,
                      // so no back arrow: the two ways forward are an account
                      // or a guest.
                      if (widget.firstRun)
                        const SizedBox(width: 8)
                      else
                        IconButton(
                          tooltip: LocalizationService().t('back'),
                          padding: EdgeInsets.zero,
                          alignment: AlignmentDirectional.centerStart,
                          icon: Icon(Icons.arrow_back,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                          onPressed: () => goBack(context,
                              fallbackRoute: LoginScreen.routeName),
                        ),
                      const Spacer(),
                      // One pair, the same as on the sign-in screen: the
                      // switch and the theme toggle never separate.
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _languageSwitch(),
                          const SizedBox(width: 2),
                          IconButton(
                            tooltip: LocalizationService().t('theme'),
                            icon: Icon(
                              ThemeService().isDarkMode
                                  ? Icons.dark_mode_outlined
                                  : Icons.light_mode_outlined,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            onPressed: () =>
                                _setTheme(!ThemeService().isDarkMode),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Scrollable content
                Expanded(
                  child: SingleChildScrollView(
                    // The last field has to be able to scroll clear of the pinned
                    // footer, so the room at the end is the footer's measured
                    // height rather than a guess that breaks in Arabic.
                    padding: EdgeInsets.fromLTRB(24, 8, 24, _footerHeight + 16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // The same wordmark as the home header: the mark on its
                          // own read as an unfinished logo at this size.
                          ...[
                            StreamixWordmark(
                              markSize: 32,
                              gap: 10,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 3,
                                  ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          // Says what this screen is for, under the mark.
                          Text(
                            LocalizationService().t('create_account_subtitle'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color:
                                  Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                          SizedBox(height: 20),
                          // A real photo, picked from the gallery, instead of
                          // three preset faces: the picture someone chooses is
                          // their own, and it is optional.
                          _buildPhotoPicker(),
                          SizedBox(height: 20),
                          _buildTextField(
                            controller: _nameController,
                            hintText: LocalizationService().t('name'),
                            icon: Icons.person_outline,
                            autofillHints: const [AutofillHints.name],
                            keyboardType: TextInputType.name,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return LocalizationService()
                                    .t('please_enter_your_name');
                              }
                              if (value.length < 2) {
                                return '${LocalizationService().t('name')} must be at least 2 characters';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 16),
                          _buildTextField(
                            controller: _emailController,
                            hintText: LocalizationService().t('email'),
                            icon: Icons.email_outlined,
                            autofillHints: const [AutofillHints.email],
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return LocalizationService()
                                    .t('please_enter_your_email');
                              }
                              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                                  .hasMatch(value)) {
                                return LocalizationService().t('invalid_email');
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 16),
                          ValueListenableBuilder<bool>(
                            valueListenable: obscurePasswordNotifier,
                            builder: (context, obscurePassword, child) {
                              return _buildTextField(
                                controller: _passwordController,
                                hintText: LocalizationService().t('password'),
                                icon: Icons.lock_outline,
                                obscureText: obscurePassword,
                                autofillHints: const [
                                  AutofillHints.newPassword
                                ],
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    obscurePassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: Theme.of(context).iconTheme.color,
                                  ),
                                  onPressed: () {
                                    obscurePasswordNotifier.value =
                                        !obscurePassword;
                                  },
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return LocalizationService()
                                        .t('please_enter_password');
                                  }
                                  if (value.length < 6) {
                                    return LocalizationService()
                                        .t('password_min_length');
                                  }
                                  return null;
                                },
                              );
                            },
                          ),
                          SizedBox(height: 16),
                          ValueListenableBuilder<bool>(
                            valueListenable: obscureConfirmPasswordNotifier,
                            builder: (context, obscureConfirmPassword, child) {
                              return _buildTextField(
                                controller: _confirmPasswordController,
                                hintText:
                                    LocalizationService().t('confirm_password'),
                                icon: Icons.lock_outline,
                                obscureText: obscureConfirmPassword,
                                autofillHints: const [
                                  AutofillHints.newPassword
                                ],
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    obscureConfirmPassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: Theme.of(context).iconTheme.color,
                                  ),
                                  onPressed: () {
                                    obscureConfirmPasswordNotifier.value =
                                        !obscureConfirmPassword;
                                  },
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return LocalizationService()
                                        .t('please_confirm_password');
                                  }
                                  if (value != _passwordController.text) {
                                    return LocalizationService()
                                        .t('passwords_not_match');
                                  }
                                  return null;
                                },
                              );
                            },
                          ),
                          SizedBox(height: 16),
                          // The other way in, placed after the form it is an
                          // alternative to, so the screen has one primary
                          // action instead of two.
                          _googleSection(),
                          SizedBox(height: 20),
                          // Wraps rather than overflows: "already have an account"
                          // plus the link is longer than a narrow phone in Arabic.
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                LocalizationService().t('have_account'),
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.color,
                                  fontSize: 14,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  Navigator.pushReplacementNamed(
                                      context, 'login');
                                },
                                child: Text(
                                  LocalizationService().t('sign_in'),
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!widget.firstRun) ...[
                            const SizedBox(height: 4),
                            // Same wording and same weight as sign-in, in the
                            // same place: under the form, at the weight of a
                            // way out rather than a second button.
                            Center(
                              child: TextButton(
                                onPressed: _continueAsGuest,
                                child: Text(
                                  LocalizationService().t('continue_as_guest'),
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
                // A pinned footer needs its own surface: without one, the scroll
                // viewport's edge cuts the next field and the button looks like it
                // is lying on top of the form.
                Container(
                  key: _footerKey,
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                        width: 1,
                      ),
                    ),
                    // A soft shadow above the bar reads as a raised surface, so
                    // content clipped at the scroll edge is visibly under it.
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: Theme.of(context).brightness == Brightness.dark
                              ? 0.28
                              : 0.07,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: widget.firstRun
                      ? _guestSection(context)
                      : _createButton(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A Google account is an account: the first-run screen is done with, and the
  /// person lands in the app signed in.
  Future<void> _signedInWithGoogle(User user) async {
    await FirstRun.markSeen();
    try {
      final firestore = _firestore;
      if (firestore != null) {
        await firestore.collection('users').doc(user.uid).set({
          'name': user.displayName ?? '',
          'email': user.email ?? '',
          'lastSeen': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (error) {
      // The account exists either way; a failed profile write is not a reason
      // to keep someone on the sign-up screen.
      debugPrint('Google profile write failed: $error');
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(MainScreen.routeName);
  }

  /// The footer's height, measured once laid out. The scroll's bottom padding
  /// uses it, so the last field always clears the footer whatever the text
  /// scale, language or width.
  double _footerHeight = 96;
  final GlobalKey _footerKey = GlobalKey();

  void _measureFooter() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _footerKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final height = box.size.height;
      if ((height - _footerHeight).abs() > 0.5 && mounted) {
        setState(() => _footerHeight = height);
      }
    });
  }

  /// The primary action, pinned under the form so it can never scroll away.
  Widget _createButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isLoading ? null : _signUp,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            elevation: 0,
          ),
          child: _isLoading
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.onPrimary,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  LocalizationService().t('create_account'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  /// The guest way in, pinned under the form rather than buried at the bottom
  /// of a long scroll: the escape hatch has to be visible without hunting.
  Widget _guestSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _createButton(context),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextButton(
            onPressed: _continueAsGuest,
            child: Text(
              LocalizationService().t('continue_as_guest'),
              style: TextStyle(
                color: scheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Guest browsing stays: the account screen introduces accounts, it does not
  /// demand one. This is remembered so the screen never comes back.
  Future<void> _continueAsGuest() async {
    await FirstRun.markSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(MainScreen.routeName);
  }

  /// Google and its divider, or nothing at all: a divider with no provider
  /// above it would be a line to nowhere.
  Widget _googleSection() {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<GoogleAuthState>(
      valueListenable: GoogleAuth.instance.state,
      builder: (context, _, __) {
        if (!GoogleAuth.instance.canOffer) return const SizedBox.shrink();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Divider(color: scheme.outline)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    LocalizationService().t('or'),
                    style:
                        TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                  ),
                ),
                Expanded(child: Divider(color: scheme.outline)),
              ],
            ),
            const SizedBox(height: 14),
            GoogleSignInButton(onSignedIn: _signedInWithGoogle),
          ],
        );
      },
    );
  }

  /// A photo from the gallery, or an invitation to pick one. No preset faces:
  /// the avatar is either the person's own picture or nothing yet.
  Widget _buildPhotoPicker() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            ProfileAvatar(size: 88, onTap: _pickPhoto),
            PositionedDirectional(
              bottom: 0,
              end: 0,
              child: GestureDetector(
                onTap: _pickPhoto,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  child: Icon(Icons.photo_camera_rounded,
                      size: 16, color: scheme.onPrimary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: _pickPhoto,
          child: Text(
            LocalizationService().t('add_profile_photo'),
            style: TextStyle(color: scheme.primary, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Future<void> _pickPhoto() async {
    final picked = await ProfilePhoto.instance.pickFromGallery();
    if (!picked && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LocalizationService().t('photo_not_changed'))),
      );
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
    Iterable<String>? autofillHints,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      // What the phone's password manager is allowed to fill in. Without these
      // every field is an anonymous box, so nothing is offered or saved.
      autofillHints: autofillHints,
      textInputAction: TextInputAction.next,
      style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle:
            TextStyle(color: Theme.of(context).textTheme.labelSmall?.color),
        prefixIcon: Icon(icon, color: Theme.of(context).iconTheme.color),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              BorderSide(color: Theme.of(context).colorScheme.error, width: 1),
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    obscurePasswordNotifier.dispose();
    obscureConfirmPasswordNotifier.dispose();
    LocalizationService().localeNotifier.removeListener(_onLocaleChanged);
    super.dispose();
  }
}

/// A phone number the app will store, or an empty field.
///
/// Empty is allowed: the field is optional. Anything typed has to be a real
/// number in some country's shape, so it accepts a leading +, spaces, dashes
/// and brackets, and counts the digits the way E.164 does, between 7 and 15.
bool isValidPhoneNumber(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return true;
  if (!RegExp(r'^\+?[0-9 ()\-]+$').hasMatch(trimmed)) return false;
  final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 7 && digits.length <= 15;
}
