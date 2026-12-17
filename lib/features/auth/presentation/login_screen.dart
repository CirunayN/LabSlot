import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/labslot_brand_mark.dart';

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
  String _selectedYearLevel = UserProfile.supportedYearLevels.first;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(labSlotProvider);
      final recoveredEmail = state.passwordRecoveryEmail;
      if (recoveredEmail != null &&
          recoveredEmail.isNotEmpty &&
          _identifierController.text.isEmpty) {
        _identifierController.text = recoveredEmail;
        ref.read(labSlotProvider.notifier).clearPasswordRecoveryEmail();
      }
      final notice = state.pendingAuthNotice;
      if (notice != null && notice.isNotEmpty) {
        _showAuthNotice(notice, isError: state.pendingAuthNoticeIsError);
        ref.read(labSlotProvider.notifier).clearPendingAuthNotice();
      }
    });
  }

  void _showAuthNotice(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? AppTheme.reservedRed
            : AppTheme.availableGreen,
      ),
    );
  }

  Future<void> _openForgotPasswordDialog() async {
    final initialIdentifier = _identifierController.text.trim();
    await showDialog<void>(
      context: context,
      builder: (ctx) =>
          _ForgotPasswordDialog(initialIdentifier: initialIdentifier),
    );
  }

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
      final rawCourse = _departmentController.text.trim();
      final baseCourse = rawCourse.isEmpty
          ? 'BS Information Technology'
          : rawCourse;
      final alreadyHasYear = UserProfile.supportedYearLevels.any(
        (yl) => baseCourse.toLowerCase().endsWith(yl.toLowerCase()),
      );
      final combinedCourseDept = alreadyHasYear
          ? baseCourse
          : '$baseCourse · $_selectedYearLevel';

      res = await controller.signUpWithCredentials(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _fullNameController.text,
        studentIdNumber: _studentIdController.text.trim().isEmpty
            ? null
            : _studentIdController.text.trim(),
        courseDepartment: combinedCourseDept,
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

    ref.listen<LabSlotState>(labSlotProvider, (prev, next) {
      final notice = next.pendingAuthNotice;
      if (notice != null &&
          notice.isNotEmpty &&
          notice != prev?.pendingAuthNotice &&
          mounted) {
        _showAuthNotice(notice, isError: next.pendingAuthNoticeIsError);
        Future.microtask(
          ref.read(labSlotProvider.notifier).clearPendingAuthNotice,
        );
      }
      final recoveredEmail = next.passwordRecoveryEmail;
      if (recoveredEmail != null &&
          recoveredEmail.isNotEmpty &&
          recoveredEmail != prev?.passwordRecoveryEmail &&
          !next.isPasswordRecoveryMode &&
          mounted) {
        _identifierController.text = recoveredEmail;
        Future.microtask(
          ref.read(labSlotProvider.notifier).clearPasswordRecoveryEmail,
        );
      }
    });

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEFEEFF), Color(0xFFF7F8FC), Color(0xFFECFDF5)],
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
                    // Custom LabSlot Brand Emblem
                    const LabSlotBrandMark(size: 64),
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
                                hintText: 'Enter 6-digit Student ID',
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
                                hintText: 'Enter your course or program',
                                prefixIcon: Icon(Icons.school_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            DropdownButtonFormField<String>(
                              key: const Key('signup-yearlevel-dropdown'),
                              initialValue: _selectedYearLevel,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Year Level',
                                prefixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                ),
                              ),
                              items: [
                                for (final yl
                                    in UserProfile.supportedYearLevels)
                                  DropdownMenuItem<String>(
                                    value: yl,
                                    child: Text(yl),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _selectedYearLevel = value);
                                }
                              },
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
                                hintText:
                                    'Enter your email or 6-digit Student ID',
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
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();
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
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();
                                setState(() {
                                  if (_showConfirmErrorOnEmpty &&
                                      _confirmPasswordController
                                          .text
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
                          if (!_isSignUpMode) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const Key('forgot-password-button'),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: _isLoading
                                    ? null
                                    : _openForgotPasswordDialog,
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ] else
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

class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  const _ForgotPasswordDialog({required this.initialIdentifier});

  final String initialIdentifier;

  @override
  ConsumerState<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  late final TextEditingController _identifierController;
  final TextEditingController _otpCodeController = TextEditingController();
  bool _isCodeStep = false;
  bool _isSending = false;
  bool _isVerifying = false;
  String? _errorMessage;
  String? _successMessage;
  int _resendCooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _identifierController = TextEditingController(
      text: widget.initialIdentifier,
    );
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _identifierController.dispose();
    _otpCodeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
      } else {
        setState(() => _resendCooldownSeconds--);
      }
    });
  }

  Future<void> _submitResetRequest() async {
    if (_isSending || _isVerifying || _resendCooldownSeconds > 0) return;

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    final res = await ref
        .read(labSlotProvider.notifier)
        .requestPasswordReset(identifier: _identifierController.text);

    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (res.success) {
        _successMessage = res.message;
        _errorMessage = null;
        _isCodeStep = true;
      } else {
        _errorMessage = res.message;
      }
    });

    if (res.success) {
      _startCooldown();
    }
  }

  Future<void> _submitVerifyCode() async {
    if (_isVerifying || _isSending) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final res = await ref
        .read(labSlotProvider.notifier)
        .verifyPasswordResetCode(
          identifier: _identifierController.text,
          code: _otpCodeController.text,
        );

    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _isVerifying = false;
      _errorMessage = res.message;
    });
  }

  void _jumpToCodeStep() {
    if (_identifierController.text.trim().isEmpty) {
      setState(() {
        _errorMessage =
            'Please enter your registered Email or 6-Digit Student ID first.';
      });
      return;
    }
    setState(() {
      _errorMessage = null;
      _isCodeStep = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isSending || _isVerifying;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.violetSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _isCodeStep
                  ? Icons.verified_user_outlined
                  : Icons.lock_reset_rounded,
              color: AppTheme.primaryBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _isCodeStep ? 'Enter Verification Code' : 'Reset Password',
              style: const TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isCodeStep
                    ? 'Check your Gmail inbox (and spam folder) for your LabSlot verification code, then type it below to set a new password.'
                    : 'Enter your registered Email address or 6-Digit Student ID and we will send a verification code to your email.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              if (!_isCodeStep) ...[
                TextField(
                  key: const Key('forgot-password-identifier-field'),
                  controller: _identifierController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() => _errorMessage = null);
                    }
                  },
                  onSubmitted: (_) => _submitResetRequest(),
                  decoration: const InputDecoration(
                    labelText: 'Email or 6-Digit Student ID',
                    hintText: 'Enter your email or 6-digit Student ID',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('forgot-password-have-code-button'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: busy ? null : _jumpToCodeStep,
                    child: const Text(
                      'Already have a code?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.cardElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.alternate_email_rounded,
                        size: 16,
                        color: AppTheme.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _identifierController.text.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const Key('forgot-password-change-email-button'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                _isCodeStep = false;
                                _errorMessage = null;
                              }),
                        child: const Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('forgot-password-otp-field'),
                  controller: _otpCodeController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 8,
                  autofocus: true,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  autofillHints: const [],
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 6,
                    color: AppTheme.textPrimary,
                  ),
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() => _errorMessage = null);
                    }
                  },
                  onSubmitted: (_) => _submitVerifyCode(),
                  decoration: const InputDecoration(
                    labelText: 'Verification Code',
                    hintText: '000000',
                    hintStyle: TextStyle(
                      letterSpacing: 6,
                      color: AppTheme.textMuted,
                    ),
                    prefixIcon: Icon(Icons.pin_outlined),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      "Didn't receive the code?",
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('forgot-password-resend-button'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: (busy || _resendCooldownSeconds > 0)
                          ? null
                          : _submitResetRequest,
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: Text(
                        _isSending
                            ? 'Sending...'
                            : _resendCooldownSeconds > 0
                            ? 'Resend (${_resendCooldownSeconds}s)'
                            : 'Resend Code',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('forgot-password-error-banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.reservedBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.reservedRed.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 17,
                        color: AppTheme.reservedRed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.reservedRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_successMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('forgot-password-success-banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.availableBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.availableGreen.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.mark_email_read_outlined,
                        size: 18,
                        color: AppTheme.availableGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _successMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.availableGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('forgot-password-close-button'),
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (!_isCodeStep)
          ElevatedButton.icon(
            key: const Key('forgot-password-submit-button'),
            onPressed: (_isSending || _resendCooldownSeconds > 0)
                ? null
                : _submitResetRequest,
            icon: const Icon(Icons.send_rounded, size: 17),
            label: Text(
              _isSending
                  ? 'Sending...'
                  : _resendCooldownSeconds > 0
                  ? 'Resend (${_resendCooldownSeconds}s)'
                  : 'Send Code',
            ),
          )
        else
          ElevatedButton.icon(
            key: const Key('forgot-password-verify-button'),
            onPressed: busy ? null : _submitVerifyCode,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: Text(_isVerifying ? 'Verifying...' : 'Verify Code'),
          ),
      ],
    );
  }
}
