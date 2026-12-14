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
  final _staffIdController = TextEditingController();
  final _programController = TextEditingController();

  String _selectedYearLevel = '3rd Year';
  String _selectedDepartment = 'DPT Laboratories';
  String? _syncedUserSignature;
  bool _isEditing = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _studentIdController.dispose();
    _staffIdController.dispose();
    _programController.dispose();
    super.dispose();
  }

  void _syncControllersFromUser(UserProfile user, {bool force = false}) {
    final sig =
        '${user.id}|${user.role.dbValue}|${user.fullName}|${user.studentIdNumber}|${user.courseDepartment}';
    if (!force && (_isEditing || _syncedUserSignature == sig)) return;
    _syncedUserSignature = sig;
    _fullNameController.text = user.fullName;
    _studentIdController.text = user.studentIdNumber ?? '';
    _staffIdController.text = user.parsedStaffId;
    _programController.text = user.parsedProgram;
    _selectedYearLevel = user.parsedYearLevel;
    _selectedDepartment = user.parsedDepartment;
  }

  List<String> _departmentOptionsFor(String current) {
    final opts = List<String>.from(UserProfile.supportedStaffDepartments);
    if (current.trim().isNotEmpty && !opts.contains(current.trim())) {
      opts.insert(0, current.trim());
    }
    return opts;
  }

  Future<void> _saveProfile(UserProfile user) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final isStudent = user.role == UserRole.student;
    final res = await ref
        .read(labSlotProvider.notifier)
        .updateCurrentUserProfile(
          fullName: _fullNameController.text,
          studentIdNumber: isStudent ? _studentIdController.text : null,
          programOrDepartment: isStudent
              ? _programController.text
              : _selectedDepartment,
          yearLevel: isStudent ? _selectedYearLevel : null,
          staffId: isStudent ? null : _staffIdController.text,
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

  Future<void> _showChangePasswordDialog({required bool isCustodian}) async {
    final accent = isCustodian ? AppTheme.custodianTeal : AppTheme.primaryBlue;
    final softBg = isCustodian ? AppTheme.custodianSoft : AppTheme.violetSoft;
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
                  color: softBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.shield_outlined, color: accent, size: 20),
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
              style: ElevatedButton.styleFrom(backgroundColor: accent),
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

  Future<void> _showAppSettingsSheet({required bool isCustodian}) async {
    final accent = isCustodian ? AppTheme.custodianTeal : AppTheme.primaryBlue;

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
                                    ? 'Real-time PostgreSQL WebSocket sync active · LabSlot v2.1'
                                    : 'Launched without live .env configuration · LabSlot v2.1',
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
                      style: ElevatedButton.styleFrom(backgroundColor: accent),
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
    final isCustodian = user.role == UserRole.custodian;
    final isAdmin = user.role == UserRole.admin;

    final accentColor = isCustodian
        ? AppTheme.custodianTeal
        : AppTheme.primaryBlue;
    final softTint = isCustodian
        ? AppTheme.custodianSoft
        : AppTheme.violetSoft;
    final heroGrad = isCustodian
        ? AppTheme.custodianHeroGradient
        : AppTheme.profileHeroGradient;

    final String heroSubtitle;
    if (isStudent) {
      heroSubtitle =
          '${user.parsedProgram} · ID ${(user.studentIdNumber != null && user.studentIdNumber!.isNotEmpty) ? user.studentIdNumber : 'Unassigned'}';
    } else if (isCustodian) {
      heroSubtitle = 'Laboratory Custodian · Staff ID ${user.parsedStaffId}';
    } else {
      heroSubtitle =
          'Campus Laboratory Administrator · Staff ID ${user.parsedStaffId}';
    }

    final deptOptions = _departmentOptionsFor(_selectedDepartment);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isPhone ? 16 : 24,
        isPhone ? 12 : 20,
        isPhone ? 16 : 24,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Role-Tailored Gradient Hero Card
              Container(
                key: const Key('profile-hero-card'),
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: BoxDecoration(
                  gradient: heroGrad,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.24),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isCustodian
                                    ? const Color(0xFFE6FBF4)
                                    : Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                user.initials,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: isCustodian
                                      ? const Color(0xFF065F46)
                                      : AppTheme.primaryBlue,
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
                                      color: accentColor,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.edit_outlined,
                                    size: 13.5,
                                    color: accentColor,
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
                              if (!isStudent) ...[
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isCustodian
                                            ? Icons.check_rounded
                                            : Icons.shield_outlined,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          isCustodian
                                              ? 'VERIFIED STAFF'
                                              : 'SYSTEM ADMINISTRATOR',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 9.8,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                                  fontSize: 12.6,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.88),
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
                              alpha: 0.13,
                            ),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.30),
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
                                foregroundColor: accentColor,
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

              // 2. Identity Information Card (Personal / Staff / Administrator)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isStudent
                          ? 'Personal information'
                          : (isCustodian
                                ? 'Staff information'
                                : 'Administrator information'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isEditing
                          ? 'Update your details below and tap Save profile.'
                          : (isStudent
                                ? 'Keep your contact details up to date.'
                                : (isCustodian
                                      ? 'Your identity and campus contact details.'
                                      : 'Your identity and system contact details.')),
                      style: const TextStyle(
                        fontSize: 12.8,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),

                    const _ProfileFieldLabel('Full name'),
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
                      const _ProfileFieldLabel('Student ID'),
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
                      const _ProfileFieldLabel('School email'),
                      _ReadOnlyProfileBox(text: user.email),
                      const SizedBox(height: 14),
                      const _ProfileFieldLabel('Program'),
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
                      const SizedBox(height: 14),
                      const _ProfileFieldLabel('Year level'),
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
                    ] else ...[
                      const _ProfileFieldLabel('Staff ID'),
                      TextField(
                        key: const Key('profile-staff-id-field'),
                        controller: _staffIdController,
                        readOnly: !_isEditing,
                        textCapitalization: TextCapitalization.characters,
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
                      const _ProfileFieldLabel('Work email'),
                      _ReadOnlyProfileBox(text: user.email),
                      const SizedBox(height: 14),
                      const _ProfileFieldLabel('Position'),
                      _ReadOnlyProfileBox(text: user.role.label),
                      const SizedBox(height: 14),
                      const _ProfileFieldLabel('Department'),
                      DropdownButtonFormField<String>(
                        key: const Key('profile-department-dropdown'),
                        initialValue: deptOptions.firstWhere(
                          (d) => d == _selectedDepartment,
                          orElse: () => deptOptions.first,
                        ),
                        isExpanded: true,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                        items: [
                          for (final d in deptOptions)
                            DropdownMenuItem(
                              value: d,
                              child: Text(d, overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (val) {
                          if (val == null) return;
                          setState(() {
                            _isEditing = true;
                            _selectedDepartment = val;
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
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
                              ),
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

              // 3. Work Assignment (Custodian) or Administrative Scope (Admin)
              if (isCustodian) ...[
                const SizedBox(height: 18),
                _buildCustodianWorkAssignmentCard(state, isPhone: isPhone),
              ] else if (isAdmin) ...[
                const SizedBox(height: 18),
                _buildAdminScopeCard(isPhone: isPhone),
              ],

              const SizedBox(height: 18),

              // 4. Preferences / Notifications Card
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 20 : 24),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isStudent ? 'Preferences' : 'Notifications',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isStudent
                          ? 'Choose how LabSlot works for you.'
                          : (isCustodian
                                ? 'Choose which operational updates you receive.'
                                : 'Choose which administrative events you receive.'),
                      style: const TextStyle(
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
                            color: softTint,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            color: accentColor,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isStudent
                                    ? 'Booking reminders'
                                    : (isCustodian
                                          ? 'Check-in alerts'
                                          : 'System alerts'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isStudent
                                    ? 'Get notified 30 minutes before a session.'
                                    : (isCustodian
                                          ? 'Get notified when a student enters the queue.'
                                          : 'Get notified about access and service events.'),
                                style: const TextStyle(
                                  fontSize: 12.2,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const Key('profile-reminders-switch'),
                          activeTrackColor: accentColor,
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
                      onTap: () =>
                          _showChangePasswordDialog(isCustodian: isCustodian),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: softTint,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.verified_user_outlined,
                                color: accentColor,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isStudent
                                        ? 'Account security'
                                        : (isCustodian
                                              ? 'Maintenance updates'
                                              : 'Report summaries'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isStudent
                                        ? 'Update password and active session safety.'
                                        : (isCustodian
                                              ? 'Receive changes to active repair tickets.'
                                              : 'Receive weekly utilization reports.'),
                                    style: const TextStyle(
                                      fontSize: 12.2,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              'Manage',
                              style: TextStyle(
                                fontSize: 12.8,
                                fontWeight: FontWeight.w700,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: accentColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 5. Overview Card (Account overview / Today's overview / System overview)
              _buildRoleOverviewCard(state, user, isPhone: isPhone),

              const SizedBox(height: 18),

              // 6. Settings & Sign Out Card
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
                      onTap: () =>
                          _showAppSettingsSheet(isCustodian: isCustodian),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18),
                      child: Divider(height: 1),
                    ),
                    _SettingsActionRow(
                      tileKey: const Key('profile-privacy-security-tile'),
                      icon: Icons.shield_outlined,
                      label: 'Privacy & security',
                      onTap: () =>
                          _showChangePasswordDialog(isCustodian: isCustodian),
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

  Widget _buildCustodianWorkAssignmentCard(
    LabSlotState state, {
    required bool isPhone,
  }) {
    final primaryBuilding = state.rooms.isNotEmpty
        ? state.rooms.first.buildingFloor.split(',').last.trim()
        : 'DPT Building';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isPhone ? 20 : 24),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Work assignment',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.custodianSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: AppTheme.custodianTeal),
                    SizedBox(width: 5),
                    Text(
                      'ON DUTY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppTheme.custodianTeal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Your active shift and managed laboratory rooms.',
            style: TextStyle(fontSize: 12.8, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ScopeMiniTile(
                  icon: Icons.schedule_rounded,
                  iconColor: AppTheme.custodianTeal,
                  iconBg: AppTheme.custodianSoft,
                  eyebrow: 'CURRENT SHIFT',
                  title: '7:30 AM – 5:00 PM',
                  subtitle: 'Monday to Friday',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ScopeMiniTile(
                  icon: Icons.location_on_outlined,
                  iconColor: AppTheme.custodianTeal,
                  iconBg: AppTheme.custodianSoft,
                  eyebrow: 'PRIMARY CAMPUS',
                  title: primaryBuilding,
                  subtitle: state.rooms.isNotEmpty
                      ? '${state.rooms.length} managed rooms'
                      : 'Main Campus',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          const Text(
            'MANAGED LABORATORIES',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          if (state.rooms.isEmpty)
            const Text(
              'No laboratory rooms configured yet.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in state.rooms)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.custodianSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      r.code,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.custodianTeal,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAdminScopeCard({required bool isPhone}) {
    const permissions = [
      'User roles',
      'Lab inventory',
      'Reports',
      'Audit logs',
    ];

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isPhone ? 20 : 24),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Administrative scope',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.violetSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: AppTheme.primaryBlue),
                    SizedBox(width: 5),
                    Text(
                      'ACTIVE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Your system access and managed campus resources.',
            style: TextStyle(fontSize: 12.8, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(
                child: _ScopeMiniTile(
                  icon: Icons.schedule_rounded,
                  iconColor: AppTheme.primaryBlue,
                  iconBg: AppTheme.violetSoft,
                  eyebrow: 'ACCESS LEVEL',
                  title: 'Super Admin',
                  subtitle: 'Full system access',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _ScopeMiniTile(
                  icon: Icons.location_on_outlined,
                  iconColor: AppTheme.primaryBlue,
                  iconBg: AppTheme.violetSoft,
                  eyebrow: 'PRIMARY CAMPUS',
                  title: 'Main Campus',
                  subtitle: 'All laboratory buildings',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          const Text(
            'ADMINISTRATIVE PERMISSIONS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final perm in permissions)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.violetSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    perm,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRoleOverviewCard(
    LabSlotState state,
    UserProfile user, {
    required bool isPhone,
  }) {
    final isStudent = user.role == UserRole.student;
    final isCustodian = user.role == UserRole.custodian;
    final strikes = user.strikeCount;
    final suspended = user.isSuspended || strikes >= 3;

    final String cardHeading;
    final String row1Label;
    final String row1Value;
    final String row2Label;
    final String row2Value;
    final String row3Label;
    final String row3Value;
    final Color row3Color;

    if (isStudent) {
      cardHeading = 'Account overview';
      row1Label = 'Bookings this semester';
      row1Value = '${state.currentUserSemesterBookingsCount}';
      row2Label = 'Total lab hours';
      row2Value = state.currentUserSemesterHours.toStringAsFixed(1);
      row3Label = 'No-show strikes';
      row3Value = '$strikes / 3';
      row3Color = suspended
          ? AppTheme.reservedRed
          : (strikes > 0 ? AppTheme.warningAmber : AppTheme.availableGreen);
    } else if (isCustodian) {
      cardHeading = "Today's overview";
      row1Label = 'Students checked in';
      row1Value = '${state.checkedInSessionsCount}';
      row2Label = 'Active workstations';
      row2Value = '${state.operationalStationsCount}';
      row3Label = 'Open maintenance';
      final openMaint = state.maintenanceTickets
          .where((t) => !t.isResolved)
          .length;
      row3Value = '$openMaint';
      row3Color = AppTheme.custodianTeal;
    } else {
      cardHeading = 'System overview';
      row1Label = 'Managed users';
      row1Value = '${state.users.length}';
      row2Label = 'Laboratories';
      row2Value = '${state.rooms.length}';
      row3Label = 'Active workstations';
      row3Value =
          '${state.operationalStationsCount} / ${state.stations.length}';
      row3Color = AppTheme.availableGreen;
    }

    final Color bannerBg;
    final Color bannerFg;
    final IconData bannerIcon;
    final String bannerTitle;
    final String bannerSub;

    if (isCustodian) {
      bannerBg = AppTheme.custodianSoft;
      bannerFg = AppTheme.custodianTeal;
      bannerIcon = Icons.verified_user_outlined;
      bannerTitle = 'Full staff access';
      bannerSub = 'Check-in and room controls are enabled.';
    } else if (!isStudent) {
      bannerBg = AppTheme.availableBg;
      bannerFg = AppTheme.availableGreen;
      bannerIcon = Icons.verified_user_outlined;
      bannerTitle = 'Protected account';
      bannerSub = 'Full administrative access is enabled.';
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
          Text(
            cardHeading,
            style: const TextStyle(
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

class _ScopeMiniTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String eyebrow;
  final String title;
  final String subtitle;

  const _ScopeMiniTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 390;
    return Container(
      padding: EdgeInsets.all(isNarrow ? 12 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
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
