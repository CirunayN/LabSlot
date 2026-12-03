import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifierController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _departmentController = TextEditingController();

  bool _isSignUpMode = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _showConfirmErrorOnEmpty = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    _studentIdController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  String? get _confirmPasswordError {
    if (!_isSignUpMode) return null;
    final pass = _passwordController.text;
    final confirm = _confirmPasswordController.text;
    if (confirm.isEmpty) {
      return _showConfirmErrorOnEmpty ? 'Please confirm your password.' : null;
    }
    if (pass != confirm) {
      return 'Passwords do not match.';
    }
    return null;
  }

  bool get _passwordsMatch {
    if (!_isSignUpMode) return false;
    final pass = _passwordController.text;
    final confirm = _confirmPasswordController.text;
    return pass.length >= 6 && confirm.isNotEmpty && pass == confirm;
  }

  Future<void> _handleAuthAction() async {
    final wasSignUp = _isSignUpMode;

    if (wasSignUp) {
      final pass = _passwordController.text;
      final confirm = _confirmPasswordController.text;
      if (confirm.isEmpty) {
        setState(() => _showConfirmErrorOnEmpty = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please confirm your password.'),
            backgroundColor: AppTheme.reservedRed,
          ),
        );
        return;
      }
      if (pass != confirm) {
        setState(() => _showConfirmErrorOnEmpty = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Passwords do not match.'),
            backgroundColor: AppTheme.reservedRed,
          ),
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    final controller = ref.read(labSlotProvider.notifier);

    final ActionResult res;
    if (wasSignUp) {
      res = await controller.signUpWithCredentials(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _fullNameController.text,
        studentIdNumber: _studentIdController.text.trim().isEmpty
            ? null
            : _studentIdController.text.trim(),
        courseDepartment: _departmentController.text,
        role: UserRole.student,
      );
    } else {
      res = await controller.signInWithCredentials(
        identifier: _identifierController.text,
        password: _passwordController.text,
      );
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      // When email confirmation is required, return to Sign In tab after account creation
      if (wasSignUp &&
          res.success &&
          ref.read(labSlotProvider).currentUser == null) {
        _isSignUpMode = false;
        _identifierController.text = _emailController.text.trim();
        _passwordController.clear();
        _confirmPasswordController.clear();
        _showConfirmErrorOnEmpty = false;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success
            ? AppTheme.availableGreen
            : AppTheme.reservedRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF1FF), Color(0xFFF4F6FB), Color(0xFFECFDF5)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isPhone ? 16 : 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Crisp Bento Brand Header
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryBlue.withValues(alpha: 0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.grid_view_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'LabSlot',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Campus Computer Laboratory Booking System',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Pure White Soft-Shadow Bento Auth Card
                    Container(
                      padding: EdgeInsets.all(isPhone ? 20 : 28),
                      decoration: AppTheme.bentoCard(radius: 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: false,
                                  label: Text(
                                    'Sign In',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text(
                                    'Create Account',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              selected: {_isSignUpMode},
                              onSelectionChanged: (selection) {
                                setState(() {
                                  _isSignUpMode = selection.first;
                                  _confirmPasswordController.clear();
                                  _showConfirmErrorOnEmpty = false;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 22),
                          if (_isSignUpMode) ...[
                            TextField(
                              key: const Key('signup-fullname-field'),
                              controller: _fullNameController,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Full Name',
                                hintText: 'Enter your full name',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const Key('signup-id-field'),
                              controller: _studentIdController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Student ID (Optional)',
                                hintText: 'Enter 6-digit ID (e.g., 556466)',
                                prefixIcon: Icon(Icons.badge_outlined),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const Key('signup-department-field'),
                              controller: _departmentController,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Course',
                                hintText:
                                    'Enter your course (e.g., BSIT - 3rd Year)',
                                prefixIcon: Icon(Icons.school_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const Key('signup-email-field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                hintText: 'Enter your email address',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                          ] else ...[
                            TextField(
                              key: const Key('login-email-field'),
                              controller: _identifierController,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Email or 6-Digit Student ID',
                                hintText: 'e.g., 556466 or student@campus.edu',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('login-password-field'),
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            autofillHints: const [],
                            textInputAction: _isSignUpMode
                                ? TextInputAction.next
                                : TextInputAction.done,
                            onChanged: (_) {
                              if (_isSignUpMode) {
                                ScaffoldMessenger.of(
                                  context,
                                ).hideCurrentSnackBar();
                                setState(() {});
                              }
                            },
                            onSubmitted: (_) {
                              if (!_isSignUpMode && !_isLoading) {
                                _handleAuthAction();
                              }
                            },
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: _isSignUpMode
                                  ? 'Create a password (min. 6 characters)'
                                  : 'Enter your account password',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () {
                                  setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  );
                                },
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          if (_isSignUpMode) ...[
                            const SizedBox(height: 14),
                            TextField(
                              key: const Key('signup-confirm-password-field'),
                              controller: _confirmPasswordController,
                              obscureText: _obscureConfirmPassword,
                              autofillHints: const [],
                              textInputAction: TextInputAction.done,
                              onChanged: (_) {
                                ScaffoldMessenger.of(
                                  context,
                                ).hideCurrentSnackBar();
                                setState(() {
                                  if (_showConfirmErrorOnEmpty &&
                                      _confirmPasswordController.text
                                          .isNotEmpty) {
                                    _showConfirmErrorOnEmpty = false;
                                  }
                                });
                              },
                              onSubmitted: (_) {
                                if (!_isLoading) _handleAuthAction();
                              },
                              decoration: InputDecoration(
                                labelText: 'Confirm Password',
                                hintText: 'Re-enter your password',
                                errorText: _confirmPasswordError,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirmPassword
                                      ? 'Show confirm password'
                                      : 'Hide confirm password',
                                  onPressed: () {
                                    setState(
                                      () => _obscureConfirmPassword =
                                          !_obscureConfirmPassword,
                                    );
                                  },
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                            if (_passwordsMatch) ...[
                              const SizedBox(height: 6),
                              const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 15,
                                    color: AppTheme.availableGreen,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Passwords match',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.availableGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              key: const Key('sign-in-button'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              onPressed: _isLoading ? null : _handleAuthAction,
                              icon: Icon(
                                _isSignUpMode
                                    ? Icons.person_add_alt_1_rounded
                                    : Icons.arrow_forward_rounded,
                              ),
                              label: Text(
                                _isLoading
                                    ? 'Processing...'
                                    : (_isSignUpMode
                                          ? 'Create Account'
                                          : 'Sign In to LabSlot'),
                              ),
                            ),
                          ),
                        ],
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
