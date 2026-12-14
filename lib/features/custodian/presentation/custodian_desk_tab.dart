import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';
import 'qr_pass_scanner_page.dart';

class CustodianDeskTab extends ConsumerStatefulWidget {
  const CustodianDeskTab({super.key});

  @override
  ConsumerState<CustodianDeskTab> createState() => _CustodianDeskTabState();
}

class _CustodianDeskTabState extends ConsumerState<CustodianDeskTab> {
  final _searchCodeController = TextEditingController();
  String _searchQuery = '';
  int _deskSegmentIndex = 0;

  @override
  void dispose() {
    _searchCodeController.dispose();
    super.dispose();
  }

  bool _matchesQuery(Booking b) {
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    return b.qrAuthCode.toLowerCase().contains(q) ||
        b.studentName.toLowerCase().contains(q) ||
        b.studentIdNumber.toLowerCase().contains(q) ||
        b.stationNumber.toLowerCase().contains(q) ||
        b.roomName.toLowerCase().contains(q);
  }

  Future<void> _openQrScanner() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrPassScannerPage()),
    );
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;

    final clean = scanned.trim();
    _searchCodeController.text = clean;
    setState(() {
      _searchQuery = clean;
      _deskSegmentIndex = 0;
    });

    var pendingMatches = ref
        .read(labSlotProvider)
        .pendingCheckInBookings
        .where((b) => b.qrAuthCode.toLowerCase() == clean.toLowerCase())
        .toList();

    if (pendingMatches.isEmpty && SupabaseConfig.isLiveConnected) {
      await ref.read(labSlotProvider.notifier).syncFromSupabase(silent: true);
      if (!mounted) return;
      pendingMatches = ref
          .read(labSlotProvider)
          .pendingCheckInBookings
          .where((b) => b.qrAuthCode.toLowerCase() == clean.toLowerCase())
          .toList();
    }

    if (pendingMatches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Scanned "$clean" — filtered queue. No pending check-in pass matched.',
          ),
          backgroundColor: AppTheme.warningAmber,
        ),
      );
      return;
    }

    await _confirmScannedCheckIn(pendingMatches.first);
  }

  Future<void> _confirmScannedCheckIn(Booking booking) async {
    final timeFormat = DateFormat('h:mm a');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Booking Pass Scanned'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.warningBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Pass Code: ${booking.qrAuthCode}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: AppTheme.warningAmber,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${booking.studentName} (${booking.studentIdNumber})',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${booking.roomName} • Workstation ${booking.stationNumber}',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Grace deadline: ${timeFormat.format(booking.gracePeriodDeadline)} (${booking.durationHours} hr • ${booking.courseworkTag})',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Filter Only'),
          ),
          ElevatedButton.icon(
            key: const Key('confirm-scanned-checkin-button'),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .processStudentCheckIn(bookingId: booking.id);
              Navigator.of(ctx).pop();
              if (res.success) {
                _searchCodeController.clear();
                setState(() => _searchQuery = '');
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor: res.success
                      ? AppTheme.availableGreen
                      : AppTheme.reservedRed,
                ),
              );
            },
            icon: const Icon(Icons.how_to_reg_rounded),
            label: const Text('Confirm Check-In'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final timeFormat = DateFormat('h:mm a');

    final pendingList = state.pendingCheckInBookings
        .where(_matchesQuery)
        .toList();
    final activeList = state.activeCheckedInBookings
        .where(_matchesQuery)
        .toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Custodian Operations Hero Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: EdgeInsets.all(isPhone ? 18 : 22),
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CUSTODIAN FRONT DESK',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white.withValues(alpha: 0.84),
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Counter Check-In & Sessions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${state.pendingCheckInBookings.length} pending check-in · ${state.activeCheckedInBookings.length} seated now',
                        style: TextStyle(
                          fontSize: 12.2,
                          color: Colors.white.withValues(alpha: 0.86),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Counter Search + Camera QR Scanner Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.bentoCard(radius: 20),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('custodian-qr-search-field'),
                    controller: _searchCodeController,
                    autofillHints: const [],
                    decoration: InputDecoration(
                      labelText: 'Search Counter Queue',
                      hintText: isPhone ? 'QR code, 6-digit ID, name, or PC' : 'Enter QR code, 6-digit student ID (e.g., 556466), name, or PC',
                      prefixIcon: IconButton(
                        tooltip: 'Open QR Camera Scanner',
                        onPressed: _openQrScanner,
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchCodeController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  key: const Key('custodian-open-qr-scanner-button'),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(
                      horizontal: isPhone ? 12 : 16,
                      vertical: 14,
                    ),
                  ),
                  onPressed: _openQrScanner,
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: Text(isPhone ? 'Scan' : 'Scan QR'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('custodian-desk-segment-toggle'),
              segments: [
                ButtonSegment<int>(
                  value: 0,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                  label: Text('Pending (${pendingList.length})'),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: const Icon(Icons.computer_rounded, size: 17),
                  label: Text('Seated (${activeList.length})'),
                ),
              ],
              selected: {_deskSegmentIndex},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  setState(() => _deskSegmentIndex = sel.first);
                }
              },
            ),
          ),

          const SizedBox(height: 16),

          if (_deskSegmentIndex == 0) ...[
            Text(
              'Check-In Queue (${pendingList.length} Pending)',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Inspect student QR Booking Pass within the 10-minute grace period and confirm workstation check-in.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),

            if (pendingList.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: AppTheme.bentoCard(radius: 18),
                child: const Center(
                  child: Text(
                    'No pending reservations waiting for counter check-in.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            else
              for (final b in pendingList)
                _PendingCheckInCard(
                  booking: b,
                  timeFormat: timeFormat,
                  isPhone: isPhone,
                ),
          ] else ...[
            Text(
              'Active Seated Sessions (${activeList.length} Seated)',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'End active student workstation sessions and release the PC station back to Available.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),

            if (activeList.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: AppTheme.bentoCard(radius: 18),
                child: const Center(
                  child: Text(
                    'No active checked-in workstation sessions right now.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            else
              for (final b in activeList)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: AppTheme.bentoCard(radius: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.reservedBg,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${b.stationNumber} • OCCUPIED',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 11,
                                      color: AppTheme.reservedRed,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${b.studentName} (${b.studentIdNumber})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${b.roomName} • Slot: ${timeFormat.format(b.scheduledStart)} - ${timeFormat.format(b.scheduledEnd)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isPhone) ...[
                            const SizedBox(width: 12),
                            _buildCheckOutButton(context, b),
                          ],
                        ],
                      ),
                      if (isPhone) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: _buildCheckOutButton(context, b),
                        ),
                      ],
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildCheckOutButton(BuildContext context, Booking b) {
    return ElevatedButton.icon(
      key: Key('checkout-button-${b.id}'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.availableGreen,
        foregroundColor: Colors.white,
      ),
      onPressed: () {
        final res = ref
            .read(labSlotProvider.notifier)
            .processStudentCheckOut(b.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.message),
            backgroundColor: res.success
                ? AppTheme.availableGreen
                : AppTheme.reservedRed,
          ),
        );
      },
      icon: const Icon(Icons.assignment_returned_rounded),
      label: const Text('Check Out'),
    );
  }
}

class _PendingCheckInCard extends ConsumerWidget {
  final Booking booking;
  final DateFormat timeFormat;
  final bool isPhone;

  const _PendingCheckInCard({
    required this.booking,
    required this.timeFormat,
    required this.isPhone,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    final checkInBtn = ElevatedButton.icon(
      key: Key('checkin-button-${b.id}'),
      onPressed: () {
        final res = ref
            .read(labSlotProvider.notifier)
            .processStudentCheckIn(bookingId: b.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.message),
            backgroundColor: res.success
                ? AppTheme.availableGreen
                : AppTheme.reservedRed,
          ),
        );
      },
      icon: const Icon(Icons.how_to_reg_rounded),
      label: const Text('Confirm Check-In'),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: AppTheme.bentoCard(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Pass Code: ${b.qrAuthCode}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              color: AppTheme.warningAmber,
                            ),
                          ),
                        ),
                        Text(
                          'Grace: ${timeFormat.format(b.gracePeriodDeadline)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${b.studentName} (${b.studentIdNumber})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${b.roomName} • Workstation ${b.stationNumber} (${b.durationHours} hr • ${b.courseworkTag})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isPhone) ...[const SizedBox(width: 12), checkInBtn],
            ],
          ),
          if (isPhone) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: checkInBtn),
          ],
        ],
      ),
    );
  }
}
