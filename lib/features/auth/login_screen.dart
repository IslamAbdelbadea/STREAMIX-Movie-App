import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:streamix/features/auth/forgot_password_screen.dart';
import 'package:streamix/features/auth/register_screen.dart';
import 'package:streamix/features/shell/home_shell.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/widgets/google_sign_in_button.dart';
import 'package:streamix/core/theme/theme_service.dart';
import 'package:streamix/features/auth/verification_email.dart';
import '../../core/responsive.dart';
import '../../core/navigation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/error_messages.dart';
import '../../widgets/wordmark.dart';



// Define constants for colors and styles
const kBackgroundColor = Color(0xFF0A1220);
const kTextFieldColor = Color(0xFF121C2E);
var kHintTextStyle = TextStyle(color: Colors.grey[600]);
final kBorder = OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide.none,
);

class LoginScreen extends StatefulWidget {
  static const String routeName = "login";

  /// When the screen was opened from inside the app (Profile, as a guest),
  /// a successful sign-in returns to the shell that is already running
  /// instead of replacing it with a second one.
  const LoginScreen({super.key, this.popOnSuccess = false});

  final bool popOnSuccess;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  late LocalizationService _localizationService;
  late ThemeService _themeService;

  @override
  void initState() {
    super.initState();
    _localizationService = LocalizationService();
    _themeService = ThemeService();
    _loadPreferences();
    // The services are singletons, so a listener left behind outlives the
    // screen and rebuilds a dead State. Held as one method so it can be
    // removed again in dispose.
    _localizationService.localeNotifier.addListener(_rebuild);
    _themeService.themeNotifier.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _localizationService.localeNotifier.removeListener(_rebuild);
    _themeService.themeNotifier.removeListener(_rebuild);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    // Use correct keys that match LocalizationService and ThemeService
    final lang = prefs.getString('app_locale') ?? 'en';
    final isDark = prefs.getBool('isDarkMode') ?? true;
    LocalizationService().setLocale(Locale(lang));
    ThemeService().setDarkMode(isDark);
  }

  Future<void> _setLanguage(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_locale', languageCode);
    LocalizationService().setLocale(Locale(languageCode));
    setState(() {});
  }

  Future<void> _setTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDark);
    ThemeService().setDarkMode(isDark);
    setState(() {});
  }

  // Sign-in function using Firebase
  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Sign in with Firebase Auth
      final userCredential =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Check if email is verified
      if (userCredential.user != null) {
        // Reload user to get latest email verification status
        await userCredential.user!.reload();

        if (!userCredential.user!.emailVerified) {
          if (mounted) {
            // Email not verified - show dialog with resend option
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  LocalizationService().t('email_not_verified'),
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 5),
              ),
            );

            // Show dialog with option to resend verification email
            if (mounted) {
              _showEmailVerificationDialog(userCredential.user!);
            }
          }

          // Sign out the user since email is not verified
          await FirebaseAuth.instance.signOut();

          if (mounted) {
            setState(() => _isLoading = false);
          }
          return;
        }

        // Email is verified, proceed with login
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(userCredential.user!.uid)
              .get();

          if (userDoc.exists) {
            final prefs = await SharedPreferences.getInstance();
            final userData = userDoc.data();

            if (userData != null) {
              await prefs.setString('user_name', userData['name'] ?? '');
              await prefs.setString('user_email', userData['email'] ?? '');
              await prefs.setString('user_avatar', '');
              await prefs.setString(
                  'gender', userData['gender'] ?? 'not_selected');
              await prefs.setString('about_me', userData['about_me'] ?? '');

              if (userData['date_of_birth'] != null) {
                await prefs.setString(
                    'date_of_birth', userData['date_of_birth'].toString());
              }

              // The lists are the library's business: it moves them to the
              // account that just signed in, and never lets one account's
              // films land in another's.
            }
          }
        } catch (firestoreError) {
          debugPrint(
              'Error fetching user data from Firestore: $firestoreError');
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(LocalizationService().t('login_successful')),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
          if (widget.popOnSuccess) {
            Navigator.of(context).pop(true);
          } else {
            Navigator.pushReplacementNamed(context, MainScreen.routeName);
          }
        }
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = LocalizationService().t('error_occurred');

      if (e.code == 'user-not-found') {
        errorMessage = LocalizationService().t('user_not_found');
      } else if (e.code == 'wrong-password') {
        errorMessage = LocalizationService().t('incorrect_password');
      } else if (e.code == 'invalid-email') {
        errorMessage = LocalizationService().t('invalid_email');
      } else if (e.code == 'user-disabled') {
        errorMessage = LocalizationService().t('user_disabled');
      } else if (e.code == 'too-many-requests') {
        errorMessage = LocalizationService().t('too_many_attempts');
      } else if (e.code == 'network-request-failed') {
        errorMessage = LocalizationService().t('network_error');
      } else if (e.message?.contains('reCAPTCHA') == true ||
          e.message?.contains('www.googleapis.com') == true) {
        errorMessage = LocalizationService().t('security_verification_issue');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              describeError(e),
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Show dialog to resend verification email
  void _showEmailVerificationDialog(User user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(LocalizationService().t('email_verification_required')),
        content: Text(
          LocalizationService().t('please_verify_email_message'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(LocalizationService().t('dismiss')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _resendVerificationEmail(user);
            },
            child: Text(LocalizationService().t('resend_verification_email')),
          ),
        ],
      ),
    );
  }

  // Resend verification email
  Future<void> _resendVerificationEmail(User user) async {
    try {
      // The resend goes out in the language the app is running in, not the
      // template's default.
      await prepareVerificationEmail(
        displayName: '',
        languageCode: LocalizationService().currentLocale.languageCode,
        setDisplayName: user.updateDisplayName,
        setLanguage: FirebaseAuth.instance.setLanguageCode,
      );
      await user.sendEmailVerification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LocalizationService().t('verification_email_resent'),
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              describeError(e),
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// EN / عربي as two words in one pill, with the current one filled.
  Widget _languageSwitch() {
    final scheme = Theme.of(context).colorScheme;
    final isArabic = LocalizationService().isArabic;

    Widget option(String label, bool selected, VoidCallback onTap) => GestureDetector(
          // The whole painted pill answers a tap, not just the glyphs: the
          // padding is part of the target.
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

  /// Google is just another way in: same landing as the email form, including
  /// the case where this screen was opened from Profile.
  void _signedInWithGoogle(User user) {
    if (!mounted) return;
    if (widget.popOnSuccess) {
      Navigator.of(context).pop();
    } else {
      Navigator.pushReplacementNamed(context, MainScreen.routeName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: AppContent(
          maxWidth: 460,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            // One group so the phone's password manager can save and refill the
            // pair together instead of treating them as two loose boxes.
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                  // One column, one left edge: every row here starts and ends
                  // at the same place, so the screen reads top to bottom
                  // instead of scattering its parts.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Language and theme: words, not emoji flags. A flag is a
                    // country, and the language is not. The back arrow only
                    // exists when this screen sits on top of something.
                    Row(
                      children: [
                        if (canPop)
                          IconButton(
                            tooltip: LocalizationService().t('back'),
                            padding: EdgeInsets.zero,
                            alignment: AlignmentDirectional.centerStart,
                            icon: Icon(Icons.arrow_back,
                                color: scheme.onSurfaceVariant),
                            onPressed: () => goBack(context,
                                fallbackRoute: MainScreen.routeName),
                          )
                        else
                          const SizedBox(width: 8),
                        const Spacer(),
                        // The switch and the theme toggle stay one pair: no
                        // stretch, no gap, in either direction.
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
                                color: scheme.onSurfaceVariant,
                              ),
                              onPressed: () =>
                                  _setTheme(!ThemeService().isDarkMode),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: StreamixWordmark(
                        markSize: 40,
                        gap: 12,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Says where this screen is and what it is for, so nobody
                    // has to work it out from the buttons.
                    Text(
                      LocalizationService().t('sign_in_subtitle'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email
                      ],
                      style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest,
                        hintText: LocalizationService().t('email'),
                        hintStyle: TextStyle(
                            color:
                                Theme.of(context).textTheme.labelSmall?.color),
                        prefixIcon: Icon(Icons.email,
                            color: Theme.of(context).textTheme.labelSmall?.color),
                        border: kBorder,
                        focusedBorder: kBorder,
                        enabledBorder: kBorder,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 16),
                      ),
                      validator: (value) => value?.isEmpty ?? true
                          ? LocalizationService().t('enter_your_email')
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest,
                        hintText: LocalizationService().t('password'),
                        hintStyle: TextStyle(
                            color:
                                Theme.of(context).textTheme.labelSmall?.color),
                        prefixIcon: Icon(Icons.lock,
                            color: Theme.of(context).textTheme.labelSmall?.color),
                        suffixIcon: IconButton(
                          icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.color),
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                        ),
                        border: kBorder,
                        focusedBorder: kBorder,
                        enabledBorder: kBorder,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 16),
                      ),
                      validator: (value) =>
                          (value?.isEmpty ?? true) || (value?.length ?? 0) < 6
                              ? LocalizationService().t('password_min_length')
                              : null,
                    ),
                    // Belongs to the password field above it, so it sits
                    // against it rather than in a row of its own.
                    // Leading, not trailing: in Arabic it sits on the right
                    // under the field it belongs to, in English on the left.
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          Navigator.pushNamed(
                              context, ForgotPasswordScreen.routeName);
                        },
                        child: Text(
                          LocalizationService().t('forgotPassword'),
                          style: TextStyle(color: scheme.primary, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // The one primary action on this screen.
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _signIn,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: scheme.primary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26)),
                          padding: EdgeInsets.zero,
                        ),
                        child: _isLoading
                            ? CircularProgressIndicator(color: scheme.onPrimary)
                            : Text(LocalizationService().t('sign_in'),
                                style: TextStyle(
                                    color: scheme.onPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(child: Divider(color: scheme.outline)),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(LocalizationService().t('or'),
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 13))),
                      Expanded(child: Divider(color: scheme.outline)),
                    ]),
                    const SizedBox(height: 14),
                    GoogleSignInButton(onSignedIn: _signedInWithGoogle),
                    const SizedBox(height: 28),
                    // Wraps instead of overflowing: the sentence plus the link
                    // is wider than a narrow phone in Arabic.
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(LocalizationService().t('dont_have_account'),
                            style: TextStyle(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color,
                                fontSize: 15)),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(
                              context, RegisterScreen.routeName),
                          child: Text(LocalizationService().t('create_account'),
                              style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Guest browsing stays, at the weight of a way out rather
                    // than a second primary button.
                    Center(
                      child: TextButton(
                        onPressed: _isLoading
                            ? null
                            : () => Navigator.pushReplacementNamed(
                                context, MainScreen.routeName),
                        child: Text(
                          LocalizationService().t('continue_as_guest'),
                          style: TextStyle(
                              color: scheme.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
