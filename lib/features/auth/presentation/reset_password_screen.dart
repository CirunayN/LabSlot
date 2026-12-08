import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _showConfirmErrorOnEmpty = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? get _confirmPasswordError {
    final pass = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;
    if (confirm.isEmpty) {
      return _showConfirmErrorOnEmpty
          ? 'Please confirm your new password.'
          : null;
    }
    if (pass != confirm) {
      return 'Passwords do not match.';
    }
    return null;
  }

  bool get _passwordsMatch {
    final pass = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;
    return pass.length >= 6 && confirm.isNotEmpty && pass == confirm;
  }

  Future<void> _handleUpdatePassword() async {
    final pass = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;
    if (pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New password must be at least 6 characters long.'),
          backgroundColor: AppTheme.reservedRed,
        ),
      );
      return;
    }
    if (confirm.isEmpty) {
      setState(() => _showConfirmErrorOnEmpty = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please confirm your new password.'),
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

    setState(() => _isSubmitting = true);
    final res = await ref
        .read(labSlotProvider.notifier)
        .completePasswordReset(newPassword: pass, confirmPassword: confirm);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppTheme.reservedRed,
        ),
      );
    }
  }

  Future<void> _handleCancel() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    await ref.read(labSlotProvider.notifier).cancelPasswordRecovery();
    if (!mounted) return;
    setState(() => _isSubmitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final recoveryEmail = ref.watch(
      labSlotProvider.select((state) => state.passwordRecoveryEmail),
    );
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
                        Icons.lock_reset_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Set New Password',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose a strong new password for your LabSlot account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: EdgeInsets.all(isPhone ? 20 : 28),
                      decoration: AppTheme.bentoCard(radius: 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (recoveryEmail != null &&
                              recoveryEmail.trim().isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppTheme.primaryBlue.withValues(
                                    alpha: 0.22,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 18,
                                    color: AppTheme.primaryBlue,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Resetting password for $recoveryEmail',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primaryDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          TextField(
                            key: const Key('reset-new-password-field'),
                            controller: _newPasswordController,
                            obscureText: _obscureNew,
                            autofillHints: const [],
                            textInputAction: TextInputAction.next,
                            onChanged: (_) {
                              ScaffoldMessenger.of(
                                context,
                              ).hideCurrentSnackBar();
                              setState(() {});
                            },
                            decoration: InputDecoration(
                              labelText: 'New Password',
                              hintText: 'Enter new password (min. 6 chars)',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscureNew
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () {
                                  setState(() => _obscureNew = !_obscureNew);
                                },
                                icon: Icon(
                                  _obscureNew
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('reset-confirm-password-field'),
                            controller: _confirmPasswordController,
                            obscureText: _obscureConfirm,
                            autofillHints: const [],
                            textInputAction: TextInputAction.done,
                            onChanged: (_) {
                              ScaffoldMessenger.of(
                                context,
                              ).hideCurrentSnackBar();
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
                              if (!_isSubmitting) _handleUpdatePassword();
                            },
                            decoration: InputDecoration(
                              labelText: 'Confirm New Password',
                              hintText: 'Re-enter your new password',
                              errorText: _confirmPasswordError,
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscureConfirm
                                    ? 'Show confirm password'
                                    : 'Hide confirm password',
                                onPressed: () {
                                  setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  );
                                },
                                icon: Icon(
                                  _obscureConfirm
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
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              key: const Key('reset-submit-password-button'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              onPressed: _isSubmitting
                                  ? null
                                  : _handleUpdatePassword,
                              icon: const Icon(Icons.check_rounded),
                              label: Text(
                                _isSubmitting
                                    ? 'Updating Password...'
                                    : 'Update Password',
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              key: const Key('reset-cancel-button'),
                              onPressed: _isSubmitting ? null : _handleCancel,
                              child: const Text('Cancel & Return to Sign In'),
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
