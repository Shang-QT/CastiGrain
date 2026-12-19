import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/firestore_user_repository.dart';
import '../services/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_widgets.dart';

typedef CustomerAccountCreator = Future<bool> Function({
  required String fullName,
  required String email,
  required String password,
});

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.createCustomerAccount,
    this.userRepository,
  });

  /// Optional override used by widget tests. Production falls back to
  /// Firebase Authentication.
  final CustomerAccountCreator? createCustomerAccount;

  /// Optional profile storage override used by tests.
  final UserRepository? userRepository;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();
  late final UserRepository _userRepository =
      widget.userRepository ?? FirestoreUserRepository();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  String? _emailAuthError;
  String? _passwordAuthError;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    FocusScope.of(context).unfocus();

    final hasAuthError = _emailAuthError != null || _passwordAuthError != null;
    if (_autovalidateMode != AutovalidateMode.onUserInteraction ||
        hasAuthError) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
        _emailAuthError = null;
        _passwordAuthError = null;
      });
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    HapticFeedback.lightImpact();

    try {
      final displayNameUpdated = await _createCustomerAccount(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      // Stop the loading spinner before showing the success dialog; otherwise
      // the indeterminate progress indicator keeps animating behind it.
      setState(() => _isSubmitting = false);
      await _showSuccessAndReturnToLogin(displayNameUpdated);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      _showRegistrationError(error);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Unable to create the account right now. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<bool> _createCustomerAccount({
    required String fullName,
    required String email,
    required String password,
  }) {
    final override = widget.createCustomerAccount;
    if (override != null) {
      return override(fullName: fullName, email: email, password: password);
    }
    return _createFirebaseAccount(
      fullName: fullName,
      email: email,
      password: password,
    );
  }

  Future<bool> _createFirebaseAccount({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    final user = credential.user;

    if (user == null) {
      throw FirebaseAuthException(
        code: 'unknown',
        message: 'No user was returned after account creation.',
      );
    }

    var displayNameUpdated = false;
    try {
      await user.updateDisplayName(fullName);
      displayNameUpdated = true;
    } catch (_) {
      // The account already exists; a display-name failure must not make the
      // registration look like it failed entirely.
    }

    // Every self-service registration is a customer. The role is written to
    // Firestore while the new account is still signed in; rules allow only the
    // customer role on create.
    try {
      await _userRepository.createCustomerProfile(
        uid: user.uid,
        email: user.email ?? email,
        fullName: fullName,
      );
    } finally {
      // Never leave the new account signed in, even if the profile write fails.
      // The user must return to the login screen and authenticate explicitly.
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {
        // The registration flow still does not navigate to the dashboard.
      }
    }

    return displayNameUpdated;
  }

  Future<void> _showSuccessAndReturnToLogin(bool displayNameUpdated) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AuthColors.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Account created',
            style: TextStyle(
              color: AuthColors.ink,
              fontSize: AppTextSizes.screenTitle,
              fontWeight: AppFontWeights.bold,
            ),
          ),
          content: Text(
            displayNameUpdated
                ? 'Your account is ready. Please log in with the new '
                      'credentials.'
                : 'The account was created, but the display name could not '
                      'be saved. Please log in and update it later.',
            style: const TextStyle(
              color: AuthColors.muted,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: authTextButtonStyle(),
              child: const Text('Go to Login'),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  void _showRegistrationError(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        setState(() {
          _emailAuthError = 'An account already exists for this email address.';
        });
        _formKey.currentState?.validate();
        break;
      case 'invalid-email':
        setState(() {
          _emailAuthError = 'Enter a valid email address';
        });
        _formKey.currentState?.validate();
        break;
      case 'weak-password':
        setState(() {
          _passwordAuthError =
              'Password is too weak. Use at least 6 characters.';
        });
        _formKey.currentState?.validate();
        break;
      case 'network-request-failed':
        _showMessage('Network error. Check your connection and try again.');
        break;
      case 'too-many-requests':
        _showMessage('Too many attempts. Please wait a moment and try again.');
        break;
      case 'operation-not-allowed':
        _showMessage('Account creation is not enabled for this app.');
        break;
      default:
        _showMessage(
          'Unable to create the account right now. Please try again.',
        );
    }
  }

  void _clearAuthErrors() {
    if (_emailAuthError == null && _passwordAuthError == null) return;
    setState(() {
      _emailAuthError = null;
      _passwordAuthError = null;
    });
    _formKey.currentState?.validate();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _goToLogin() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacementNamed('/login');
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenScaffold(card: _buildFormCard());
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
              'Register',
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
              'Create your account to get started.',
              style: TextStyle(
                color: AuthColors.muted,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _fullNameController,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => _clearAuthErrors(),
              onFieldSubmitted: (_) => _emailFocusNode.requestFocus(),
              decoration: authFieldDecoration(
                hint: 'Full name',
                icon: Icons.person_outline_rounded,
                enabled: !_isSubmitting,
              ),
              validator: (value) {
                if ((value?.trim() ?? '').isEmpty) {
                  return 'Enter your full name';
                }
                return null;
              },
            ),
            const SizedBox(height: 4),
            TextFormField(
              controller: _emailController,
              focusNode: _emailFocusNode,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.none,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              enableSuggestions: false,
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => _clearAuthErrors(),
              onFieldSubmitted: (_) => _passwordFocusNode.requestFocus(),
              decoration: authFieldDecoration(
                hint: 'Email address',
                icon: Icons.alternate_email_rounded,
                enabled: !_isSubmitting,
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
              enabled: !_isSubmitting,
              obscureText: _obscurePassword,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => _clearAuthErrors(),
              onFieldSubmitted: (_) => _confirmPasswordFocusNode.requestFocus(),
              decoration: authFieldDecoration(
                hint: 'Password',
                icon: Icons.lock_outline_rounded,
                enabled: !_isSubmitting,
                suffixIcon: AuthPasswordVisibilityButton(
                  obscureText: _obscurePassword,
                  enabled: !_isSubmitting,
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
            const SizedBox(height: 4),
            TextFormField(
              controller: _confirmPasswordController,
              focusNode: _confirmPasswordFocusNode,
              enabled: !_isSubmitting,
              obscureText: _obscureConfirmPassword,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              style: authFieldTextStyle,
              cursorColor: AppColors.ink,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              onChanged: (_) => _clearAuthErrors(),
              onFieldSubmitted: (_) => _submit(),
              decoration: authFieldDecoration(
                hint: 'Confirm password',
                icon: Icons.lock_reset_rounded,
                enabled: !_isSubmitting,
                suffixIcon: AuthPasswordVisibilityButton(
                  obscureText: _obscureConfirmPassword,
                  enabled: !_isSubmitting,
                  showLabel: 'Show confirm password',
                  hideLabel: 'Hide confirm password',
                  onPressed: () {
                    setState(
                      () => _obscureConfirmPassword = !_obscureConfirmPassword,
                    );
                  },
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Confirm your password';
                }
                if (value != _passwordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            AuthPrimaryButton(
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _submit,
              idleLabel: 'Create Account',
              loadingLabel: 'Creating account...',
              loadingSemanticsLabel: 'Creating account',
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Already have an account?',
                  style: TextStyle(
                    color: AuthColors.muted,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.4,
                  ),
                ),
                TextButton(
                  onPressed: _isSubmitting ? null : _goToLogin,
                  style: authTextButtonStyle(),
                  child: const Text('Log In'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
