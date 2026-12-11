import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key});

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  final _fullNameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _programController = TextEditingController();

  String _selectedYearLevel = '3rd Year';
  String? _syncedUserSignature;
  bool _isEditing = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _studentIdController.dispose();
    _programController.dispose();
    super.dispose();
  }

  void _syncControllersFromUser(UserProfile user, {bool force = false}) {
    final sig =
        '${user.id}|${user.fullName}|${user.studentIdNumber}|${user.courseDepartment}';
    if (!force && (_isEditing || _syncedUserSignature == sig)) return;
    _syncedUserSignature = sig;
    _fullNameController.text = user.fullName;
    _studentIdController.text = user.studentIdNumber ?? '';
    _programController.text = user.parsedProgram;
    _selectedYearLevel = user.parsedYearLevel;
  }

  Future<void> _saveProfile(UserProfile user) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final res = await ref
        .read(labSlotProvider.notifier)
        .updateCurrentUserProfile(
          fullName: _fullNameController.text,
          studentIdNumber: user.role == UserRole.student
              ? _studentIdController.text
              : null,
          programOrDepartment: _programController.text,
          yearLevel: user.role == UserRole.student ? _selectedYearLevel : null,
        );

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (res.success) {
        _isEditing = false;
        final latest = ref.read(labSlotProvider).currentUser;
        if (latest != null) {
          _syncControllersFromUser(latest, force: true);
        }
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

  Future<void> _showChangePasswordDialog() async {
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool submitting = false;
    String? inlineError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.violetSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppTheme.primaryBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Account Security',
                  style: TextStyle(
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
                  const Text(
                    'Update your LabSlot account password. Use at least 6 characters.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('profile-new-password-field'),
                    controller: newPassCtrl,
                    obscureText: obscureNew,
                    autofillHints: const [],
                    onChanged: (_) {
                      if (inlineError != null) {
                        setDialogState(() => inlineError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'New password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setDialogState(() => obscureNew = !obscureNew),
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('profile-confirm-password-field'),
                    controller: confirmPassCtrl,
                    obscureText: obscureConfirm,
                    autofillHints: const [],
                    onChanged: (_) {
                      if (inlineError != null) {
                        setDialogState(() => inlineError = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () => setDialogState(
                          () => obscureConfirm = !obscureConfirm,
                        ),
                        icon: Icon(
                          obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppTheme.reservedBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        inlineError!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.reservedRed,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('profile-update-password-submit'),
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() {
                        submitting = true;
                        inlineError = null;
                      });
                      final res = await ref
                          .read(labSlotProvider.notifier)
                          .changeCurrentUserPassword(
                            newPassword: newPassCtrl.text,
                            confirmPassword: confirmPassCtrl.text,
                          );
                      if (!ctx.mounted) return;
                      if (res.success) {
                        Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(res.message),
                              backgroundColor: AppTheme.availableGreen,
                            ),
                          );
                        }
                      } else {
                        setDialogState(() {
                          submitting = false;
                          inlineError = res.message;
                        });
                      }
                    },
              child: Text(submitting ? 'Updating...' : 'Update password'),
            ),
          ],
        ),
      ),
    );

    newPassCtrl.dispose();
    confirmPassCtrl.dispose();
  }

  Future<void> _showAppSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final st = sheetRef.watch(labSlotProvider);
          final live = SupabaseConfig.isLiveConnected;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'App settings',
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cloud synchronization and application environment status.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: live ? AppTheme.availableBg : AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          live
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_off_outlined,
                          color: live
                              ? AppTheme.availableGreen
                              : AppTheme.warningAmber,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                live
                                    ? 'Connected to Live Supabase Cloud'
                                    : 'Offline Local Mode',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: live
                                      ? AppTheme.availableGreen
                                      : AppTheme.warningAmber,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                live
                                    ? 'Real-time PostgreSQL WebSocket sync active · LabSlot v2.0'
                                    : 'Launched without live .env configuration · LabSlot v2.0',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (!live || st.isSyncing)
                          ? null
                          : () async {
                              final res = await sheetRef
                                  .read(labSlotProvider.notifier)
                                  .syncFromSupabase();
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(res.message),
                                    backgroundColor: res.success
                                        ? AppTheme.availableGreen
                                        : AppTheme.reservedRed,
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: Text(
                        st.isSyncing
                            ? 'Synchronizing...'
                            : 'Refresh live cloud data',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final user = state.currentUser;
    if (user == null) return const SizedBox.shrink();

    _syncControllersFromUser(user);

    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final isStudent = user.role == UserRole.student;
    final heroSubtitle = isStudent
        ? '${user.parsedProgram} · ID ${(user.studentIdNumber != null && user.studentIdNumber!.isNotEmpty) ? user.studentIdNumber : 'Unassigned'}'
        : '${user.courseDepartment} · ${user.role.label}';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isPhone ? 16 : 24,
        isPhone ? 12 : 20,
        isPhone ? 16 : 24,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Gradient Profile Hero Card
              Container(
                key: const Key('profile-hero-card'),
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: BoxDecoration(
                  gradient: AppTheme.profileHeroGradient,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryBlue.withValues(alpha: 0.24),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                user.initials,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryBlue,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _isEditing = !_isEditing),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTheme.primaryBlue,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.edit_outlined,
                                    size: 13.5,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                heroSubtitle,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.86),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (!_isEditing)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('profile-edit-toggle-button'),
                          onPressed: () => setState(() => _isEditing = true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.28),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text(
                            'Edit profile',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSaving
                                  ? null
                                  : () {
                                      setState(() {
                                        _isEditing = false;
                                        _syncControllersFromUser(
                                          user,
                                          force: true,
                                        );
                                      });
                                    },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.10,
                                ),
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              key: const Key('profile-save-hero-button'),
                              onPressed: _isSaving
                                  ? null
                                  : () => _saveProfile(user),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppTheme.primaryBlue,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              icon: const Icon(Icons.check_rounded, size: 17),
                              label: Text(
                                _isSaving ? 'Saving...' : 'Save changes',
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 2. Personal Information Card
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Personal information',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isEditing
                          ? 'Update your details below and tap Save changes.'
                          : 'Keep your contact details up to date.',
                      style: const TextStyle(
                        fontSize: 12.8,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),

                    _ProfileFieldLabel('Full name'),
                    TextField(
                      key: const Key('profile-fullname-field'),
                      controller: _fullNameController,
                      readOnly: !_isEditing,
                      onTap: () {
                        if (!_isEditing) setState(() => _isEditing = true);
                      },
                      autofillHints: const [],
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (isStudent) ...[
                      _ProfileFieldLabel('Student ID'),
                      TextField(
                        key: const Key('profile-student-id-field'),
                        controller: _studentIdController,
                        readOnly: !_isEditing,
                        onTap: () {
                          if (!_isEditing) setState(() => _isEditing = true);
                        },
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        autofillHints: const [],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: '6-digit Student ID (e.g., 556466)',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                    ] else ...[
                      _ProfileFieldLabel('Campus role'),
                      _ReadOnlyProfileBox(text: user.role.label),
                      const SizedBox(height: 14),
                    ],

                    _ProfileFieldLabel('School email'),
                    _ReadOnlyProfileBox(text: user.email),
                    const SizedBox(height: 14),

                    _ProfileFieldLabel(
                      isStudent ? 'Program' : 'Department / Office',
                    ),
                    TextField(
                      key: const Key('profile-program-field'),
                      controller: _programController,
                      readOnly: !_isEditing,
                      onTap: () {
                        if (!_isEditing) setState(() => _isEditing = true);
                      },
                      autofillHints: const [],
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),

                    if (isStudent) ...[
                      const SizedBox(height: 14),
                      _ProfileFieldLabel('Year level'),
                      DropdownButtonFormField<String>(
                        key: const Key('profile-year-dropdown'),
                        initialValue:
                            UserProfile.supportedYearLevels.contains(
                              _selectedYearLevel,
                            )
                            ? _selectedYearLevel
                            : '3rd Year',
                        isExpanded: true,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                        items: [
                          for (final yl in UserProfile.supportedYearLevels)
                            DropdownMenuItem(value: yl, child: Text(yl)),
                        ],
                        onChanged: (val) {
                          if (val == null) return;
                          setState(() {
                            _isEditing = true;
                            _selectedYearLevel = val;
                          });
                        },
                      ),
                    ],

                    if (_isEditing) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSaving
                                  ? null
                                  : () {
                                      setState(() {
                                        _isEditing = false;
                                        _syncControllersFromUser(
                                          user,
                                          force: true,
                                        );
                                      });
                                    },
                              child: const Text('Discard'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              key: const Key('profile-save-button'),
                              onPressed: _isSaving
                                  ? null
                                  : () => _saveProfile(user),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                _isSaving ? 'Saving...' : 'Save profile',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 3. Preferences Card
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Preferences',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose how LabSlot works for you.',
                      style: TextStyle(
                        fontSize: 12.8,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppTheme.violetSoft,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.notifications_none_rounded,
                            color: AppTheme.primaryBlue,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Booking reminders',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Get notified 30 minutes before a session.',
                                style: TextStyle(
                                  fontSize: 12.2,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const Key('profile-reminders-switch'),
                          value: state.bookingRemindersEnabled,
                          onChanged: controller.toggleBookingReminders,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    InkWell(
                      key: const Key('profile-security-manage-button'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: _showChangePasswordDialog,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppTheme.violetSoft,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.verified_user_outlined,
                                color: AppTheme.primaryBlue,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Account security',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Update password and active session safety.',
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              'Manage',
                              style: TextStyle(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: AppTheme.primaryBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 4. Account Overview Card
              _buildAccountOverviewCard(state, user, isPhone: isPhone),

              const SizedBox(height: 18),

              // 5. Settings & Sign Out Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  children: [
                    _SettingsActionRow(
                      tileKey: const Key('profile-app-settings-tile'),
                      icon: Icons.settings_outlined,
                      label: 'App settings',
                      onTap: _showAppSettingsSheet,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: Divider(height: 1),
                    ),
                    _SettingsActionRow(
                      tileKey: const Key('profile-privacy-security-tile'),
                      icon: Icons.shield_outlined,
                      label: 'Privacy & security',
                      onTap: _showChangePasswordDialog,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: Divider(height: 1),
                    ),
                    _SettingsActionRow(
                      tileKey: const Key('sign-out-button'),
                      icon: Icons.logout_rounded,
                      label: 'Sign out',
                      isDestructive: true,
                      onTap: controller.signOut,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountOverviewCard(
    LabSlotState state,
    UserProfile user, {
    required bool isPhone,
  }) {
    final isStudent = user.role == UserRole.student;
    final strikes = user.strikeCount;
    final suspended = user.isSuspended || strikes >= 3;

    final String row1Label;
    final String row1Value;
    final String row2Label;
    final String row2Value;
    final String row3Label;
    final String row3Value;
    final Color row3Color;

    if (isStudent) {
      row1Label = 'Bookings this semester';
      row1Value = '${state.currentUserSemesterBookingsCount}';
      row2Label = 'Total lab hours';
      row2Value = state.currentUserSemesterHours.toStringAsFixed(1);
      row3Label = 'No-show strikes';
      row3Value = '$strikes / 3';
      row3Color = suspended
          ? AppTheme.reservedRed
          : (strikes > 0 ? AppTheme.warningAmber : AppTheme.availableGreen);
    } else if (user.role == UserRole.custodian) {
      row1Label = 'Pending counter check-ins';
      row1Value = '${state.pendingCheckInBookings.length}';
      row2Label = 'Active seated sessions';
      row2Value = '${state.activeCheckedInBookings.length}';
      row3Label = 'Open maintenance tickets';
      final openMaint = state.maintenanceTickets
          .where((t) => !t.isResolved)
          .length;
      row3Value = '$openMaint';
      row3Color = openMaint > 0
          ? AppTheme.warningAmber
          : AppTheme.availableGreen;
    } else {
      row1Label = 'Managed laboratories';
      row1Value = '${state.rooms.length}';
      row2Label = 'Total workstations';
      row2Value = '${state.stations.length}';
      row3Label = 'Registered campus users';
      row3Value = '${state.users.length}';
      row3Color = AppTheme.primaryBlue;
    }

    final Color bannerBg;
    final Color bannerFg;
    final IconData bannerIcon;
    final String bannerTitle;
    final String bannerSub;

    if (!isStudent) {
      bannerBg = AppTheme.availableBg;
      bannerFg = AppTheme.availableGreen;
      bannerIcon = Icons.verified_user_outlined;
      bannerTitle = user.role == UserRole.admin
          ? 'Administrator privileges active'
          : 'Custodian desk access active';
      bannerSub = user.role == UserRole.admin
          ? 'Full room inventory, RBAC role control, and utilization reports.'
          : 'Authorized for QR pass check-in, room control, and repairs.';
    } else if (suspended) {
      bannerBg = AppTheme.reservedBg;
      bannerFg = AppTheme.reservedRed;
      bannerIcon = Icons.block_rounded;
      bannerTitle = 'Booking restricted';
      bannerSub =
          '3/3 no-show strikes reached. Ask an Administrator to reset strikes.';
    } else if (strikes > 0) {
      bannerBg = AppTheme.warningBg;
      bannerFg = AppTheme.warningAmber;
      bannerIcon = Icons.warning_amber_rounded;
      bannerTitle = 'Fair-use notice ($strikes/3 strikes)';
      bannerSub =
          'Remember to check in at the counter within 10 minutes of booking.';
    } else {
      bannerBg = AppTheme.availableBg;
      bannerFg = AppTheme.availableGreen;
      bannerIcon = Icons.verified_user_outlined;
      bannerTitle = 'Good standing';
      bannerSub = 'Your account has full booking access.';
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isPhone ? 20 : 24),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Account overview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          _OverviewStatRow(label: row1Label, value: row1Value),
          const Divider(height: 1),
          _OverviewStatRow(label: row2Label, value: row2Value),
          const Divider(height: 1),
          _OverviewStatRow(
            label: row3Label,
            value: row3Value,
            valueColor: row3Color,
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bannerBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(bannerIcon, color: bannerFg, size: 21),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bannerTitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: bannerFg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        bannerSub,
                        style: TextStyle(
                          fontSize: 12.2,
                          color: bannerFg.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileFieldLabel extends StatelessWidget {
  final String text;
  const _ProfileFieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.2,
          fontWeight: FontWeight.w700,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _ReadOnlyProfileBox extends StatelessWidget {
  final String text;
  const _ReadOnlyProfileBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _OverviewStatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _OverviewStatRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  final Key? tileKey;
  final IconData icon;
  final String label;
  final bool isDestructive;
  final VoidCallback onTap;

  const _SettingsActionRow({
    this.tileKey,
    required this.icon,
    required this.label,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDestructive ? AppTheme.reservedRed : AppTheme.textPrimary;
    final iconColor = isDestructive
        ? AppTheme.reservedRed
        : AppTheme.textSecondary;

    return InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: isDestructive
                  ? AppTheme.reservedRed.withValues(alpha: 0.7)
                  : AppTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
