import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import '../services/firestore_user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';

typedef EmailPasswordSignIn = Future<void> Function(
  String email,
  String password,
);
typedef PasswordResetEmailSender = Future<void> Function(String email);
typedef SignedInProfileLoader = Future<AppUser> Function();

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.signInWithEmailAndPassword,
    this.sendPasswordResetEmail,
    this.loadSignedInProfile,
  });

  /// Optional overrides used by widget tests. Production code falls back to
  /// [FirebaseAuth.instance].
  final EmailPasswordSignIn? signInWithEmailAndPassword;
  final PasswordResetEmailSender? sendPasswordResetEmail;

  /// Resolves the Firestore profile and role after authentication. Tests can
  /// inject this to exercise admin/customer routing without Firebase.
  final SignedInProfileLoader? loadSignedInProfile;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();

  static const String _passwordResetConfirmation =
      'If an account exists for this email, a password reset link will be '
      'sent. Please check your inbox.';

  static Future<void>? _googleSignInInitialization;

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isSubmitting = false;
  bool _isGoogleSubmitting = false;
  bool _isSendingReset = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  String? _emailAuthError;
  String? _passwordAuthError;
  String? _credentialError;

  bool get _isBusy => _isSubmitting || _isGoogleSubmitting || _isSendingReset;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy) return;

    FocusScope.of(context).unfocus();

    // Only start showing validation feedback after the first submit attempt.
    // Clear any previous server-side credential errors before retrying.
    final hasAuthError =
        _emailAuthError != null ||
        _passwordAuthError != null ||
        _credentialError != null;
    if (_autovalidateMode != AutovalidateMode.onUserInteraction ||
        hasAuthError) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
        _emailAuthError = null;
        _passwordAuthError = null;
        _credentialError = null;
      });
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    HapticFeedback.lightImpact();

    try {
      await _signInWithEmail(
        email: _identifierController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      await _routeToRoleHome();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      if (!_showCredentialAuthError(error)) {
        _showMessage(_emailAuthErrorMessage(error));
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('Unable to sign in right now. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  /// Loads the account's Firestore profile and opens the matching home.
  ///
  /// Admin accounts open the admin dashboard; every other account opens the
  /// customer shell. The role is never chosen by the client.
  Future<void> _routeToRoleHome() async {
    final profile = await _loadSignedInProfile();
    if (!mounted) return;
    if (profile.isAdmin) {
      Navigator.of(context)
          .pushReplacementNamed('/dashboard', arguments: profile);
      return;
    }
    Navigator.of(context).pushReplacementNamed('/customer', arguments: profile);
  }

  Future<AppUser> _loadSignedInProfile() async {
    final override = widget.loadSignedInProfile;
    if (override != null) return override();

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('No signed-in account was found.');
    }
    return FirestoreUserRepository().ensureProfile(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
    );
  }

  /// Sends a Firebase password reset email.
  ///
  /// Only the email field is validated. The password field is intentionally
  /// left alone because it is not needed to request a reset link.
  Future<void> _sendPasswordReset() async {
    if (_isBusy) return;

    // A reset request is independent of a previous sign-in attempt, so clear
    // any stale credential errors before validating the email field.
    if (_emailAuthError != null ||
        _passwordAuthError != null ||
        _credentialError != null) {
      setState(() {
        _emailAuthError = null;
        _passwordAuthError = null;
        _credentialError = null;
      });
    }

    // Validate only the email field. This avoids triggering the login form's
    // password validation when the user only wants to reset their password.
    if (!(_emailFieldKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSendingReset = true);
    HapticFeedback.lightImpact();

    try {
      await _requestPasswordReset(_identifierController.text.trim());
      if (!mounted) return;
      _showPasswordResetConfirmation();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'user-not-found':
        case 'user-disabled':
          // Do not reveal whether the account exists. Firebase accepting the
          // request is not proof that a mailbox exists or received the email.
          _showPasswordResetConfirmation();
          break;
        case 'network-request-failed':
          _showMessage('Network error. Check your connection and try again.');
          break;
        case 'too-many-requests':
          _showMessage(
            'Too many reset requests. Please wait a moment before trying again.',
          );
          break;
        case 'invalid-email':
          _emailFieldKey.currentState?.validate();
          break;
        default:
          _showMessage(
            'Unable to send a password reset link right now. Please try again.',
          );
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Unable to send a password reset link right now. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isSendingReset = false);
      }
    }
  }

  Future<void> _signInWithEmail({
    required String email,
    required String password,
  }) {
    final override = widget.signInWithEmailAndPassword;
    if (override != null) {
      return override(email, password);
    }
    return FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> _requestPasswordReset(String email) {
    final override = widget.sendPasswordResetEmail;
    if (override != null) {
      return override(email);
    }
    return FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }

  Future<void> _signInWithGoogle() async {
    if (_isBusy) return;

    FocusScope.of(context).unfocus();
    setState(() => _isGoogleSubmitting = true);
    HapticFeedback.lightImpact();

    try {
      await _ensureGoogleSignInInitialized();

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        if (!mounted) return;
        _showMessage('Google sign-in is not available on this device.');
        return;
      }

      final GoogleSignInAccount googleAccount = await GoogleSignIn.instance
          .authenticate();
      final String? idToken = googleAccount.authentication.idToken;

      if (idToken == null || idToken.isEmpty) {
        if (!mounted) return;
        _showMessage('Google sign-in failed: no ID token was returned.');
        return;
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await FirebaseAuth.instance.signInWithCredential(credential);

      if (!mounted) return;
      await _routeToRoleHome();
    } on GoogleSignInException catch (error) {
      if (!mounted) return;
      _showMessage(_googleSignInErrorMessage(error));
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      _showMessage(_googleAuthErrorMessage(error));
    } catch (_) {
      if (!mounted) return;
      _showMessage('Unable to sign in with Google. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isGoogleSubmitting = false);
      }
    }
  }

  /// Initializes the Google Sign-In SDK exactly once.
  ///
  /// If initialization fails, the cached future is cleared so that a later
  /// attempt can try again instead of reusing a failed future.
  Future<void> _ensureGoogleSignInInitialized() async {
    final existing = _googleSignInInitialization;
    if (existing != null) {
      await existing;
      return;
    }

    final initialization = GoogleSignIn.instance.initialize();
    _googleSignInInitialization = initialization;

    try {
      await initialization;
    } catch (_) {
      _googleSignInInitialization = null;
      rethrow;
    }
  }

  /// Clears stale server-side credential errors as soon as either field is
  /// edited, then re-runs local validation.
  void _clearCredentialErrors() {
    if (_emailAuthError == null &&
        _passwordAuthError == null &&
        _credentialError == null) {
      return;
    }

    setState(() {
      _emailAuthError = null;
      _passwordAuthError = null;
      _credentialError = null;
    });
    _formKey.currentState?.validate();
  }

  /// Shows credential errors after a login attempt.
  ///
  /// Specific Firebase error codes are attached to the relevant field. The
  /// ambiguous `invalid-credential` response (used when email enumeration
  /// protection is enabled) is shown once as a shared message without marking
  /// either input field as invalid.
  bool _showCredentialAuthError(FirebaseAuthException error) {
    String? emailError;
    String? passwordError;
    String? credentialError;

    switch (error.code) {
      case 'invalid-email':
        emailError = 'Enter a valid email address.';
        break;
      case 'user-not-found':
        emailError = 'Email address not found.';
        break;
      case 'user-disabled':
        emailError = 'This account has been disabled.';
        break;
      case 'wrong-password':
        passwordError = 'Incorrect password. Please try again.';
        break;
      case 'invalid-credential':
        credentialError = 'Incorrect email or password. Please try again.';
        break;
      default:
        return false;
    }

    setState(() {
      _emailAuthError = emailError;
      _passwordAuthError = passwordError;
      _credentialError = credentialError;
    });
    _formKey.currentState?.validate();
    return true;
  }

  String _emailAuthErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled for this app.';
      default:
        return 'Unable to sign in. Please try again.';
    }
  }

  String _googleSignInErrorMessage(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Google sign-in was cancelled.';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google sign-in is not configured correctly. '
            'Contact your administrator.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google sign-in is unavailable right now. Please try again.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google sign-in was interrupted. Please try again.';
      default:
        return 'Google sign-in failed. Please try again.';
    }
  }

  String _googleAuthErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      case 'user-disabled':
        return 'This account has been disabled. Contact your administrator.';
      case 'operation-not-allowed':
        return 'Google sign-in is not enabled for this app.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return 'Unable to sign in with Google. Please try again.';
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Shows the same neutral confirmation for accepted requests and for
  /// `user-not-found`, so account existence is never exposed.
  void _showPasswordResetConfirmation() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(_passwordResetConfirmation),
          duration: Duration(seconds: 6),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenScaffold(card: _buildFormCard());
  }

  void _openRegister() {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pushNamed('/register');
  }

  Widget _buildFormCard() {
    return AutofillGroup(
      child: Form(
        key: _formKey,
        autovalidateMode: _autovalidateMode,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthBrandHeader(),
            const SizedBox(height: 24),
            const Text(
              'Login',
              style: TextStyle(
                color: AuthColors.ink,
                fontSize: AppTextSizes.screenTitle,
                fontWeight: AppFontWeights.bold,
                letterSpacing: -0.5,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Please sign in to continue.',
              style: TextStyle(
                color: AuthColors.muted,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              key: _emailFieldKey,
              controller: _identifierController,
              enabled: !_isBusy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.none,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              autocorrect: false,
              enableSuggestions: false,
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) {
                _clearCredentialErrors();
                if (_emailFieldKey.currentState?.hasError ?? false) {
                  _emailFieldKey.currentState?.validate();
                }
              },
              onFieldSubmitted: (_) => _passwordFocusNode.requestFocus(),
              decoration: authFieldDecoration(
                hint: 'Email address',
                icon: Icons.alternate_email_rounded,
                enabled: !_isBusy,
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) {
                  return 'Enter your email address';
                }
                if (!authEmailPattern.hasMatch(email)) {
                  return 'Enter a valid email address';
                }
                return _emailAuthError;
              },
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: _passwordController,
              focusNode: _passwordFocusNode,
              enabled: !_isBusy,
              obscureText: _obscurePassword,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => _clearCredentialErrors(),
              onFieldSubmitted: (_) => _submit(),
              decoration: authFieldDecoration(
                hint: 'Password',
                icon: Icons.lock_outline_rounded,
                enabled: !_isBusy,
                suffixIcon: AuthPasswordVisibilityButton(
                  obscureText: _obscurePassword,
                  enabled: !_isBusy,
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Enter your password';
                }
                if (value.length < 6) {
                  return 'Password must be at least 6 characters';
                }
                return _passwordAuthError;
              },
            ),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _isBusy
                        ? null
                        : () => setState(() => _rememberMe = !_rememberMe),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: _rememberMe,
                            onChanged: _isBusy
                                ? null
                                : (value) => setState(
                                    () => _rememberMe = value ?? false,
                                  ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Flexible(
                          child: Text(
                            'Remember me',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AuthColors.inkSoft,
                              fontSize: AppTextSizes.body,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _isBusy ? null : _sendPasswordReset,
                  style: authTextButtonStyle().copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 4),
                    ),
                    minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: _isSendingReset
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AuthColors.inkSoft,
                                semanticsLabel: 'Sending password reset email',
                              ),
                            ),
                            SizedBox(width: 8),
                            Text('Sending...'),
                          ],
                        )
                      : const Text('Forgot Password?'),
                ),
              ],
            ),
            SizedBox(
              height: 16,
              child: _credentialError == null
                  ? null
                  : Semantics(
                      liveRegion: true,
                      child: Text(
                        _credentialError!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AuthColors.error,
                          fontSize: AppTextSizes.caption,
                          fontWeight: AppFontWeights.medium,
                          height: 1.2,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            AuthPrimaryButton(
              isLoading: _isSubmitting,
              onPressed: _isBusy ? null : _submit,
              idleLabel: 'Log In',
              loadingLabel: 'Signing in...',
              loadingSemanticsLabel: 'Signing in',
            ),
            const SizedBox(height: 20),
            const Row(
              children: [
                Expanded(child: Divider(color: AppColors.border, height: 1)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'OR',
                    style: TextStyle(
                      color: AuthColors.muted,
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.medium,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                Expanded(child: Divider(color: AppColors.border, height: 1)),
              ],
            ),
            const SizedBox(height: 20),
            _GoogleButton(
              isLoading: _isGoogleSubmitting,
              onPressed: _isBusy ? null : _signInWithGoogle,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  "Don't have an account?",
                  style: TextStyle(
                    color: AuthColors.muted,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.4,
                  ),
                ),
                TextButton(
                  onPressed: _isBusy ? null : _openRegister,
                  style: authTextButtonStyle(),
                  child: const Text('Register'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: isLoading ? null : onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        disabledForegroundColor: AppColors.inkSoft,
        disabledBackgroundColor: AppColors.surfaceMuted,
        side: const BorderSide(color: AppColors.border),
        minimumSize: const Size.fromHeight(50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: isLoading
            ? const Row(
                key: ValueKey('google-loading'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.ink,
                      semanticsLabel: 'Connecting to Google',
                    ),
                  ),
                  SizedBox(width: 10),
                  Text('Connecting...'),
                ],
              )
            : const Row(
                key: ValueKey('google-label'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  GoogleLogo(size: 18),
                  SizedBox(width: 10),
                  Text('Continue with Google'),
                ],
              ),
      ),
    );
  }
}
