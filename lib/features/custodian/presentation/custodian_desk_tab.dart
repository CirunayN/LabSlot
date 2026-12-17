import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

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
  String? _roomFilterId;
  int _deskSegmentIndex = 0;

  @override
  void dispose() {
    _searchCodeController.dispose();
    super.dispose();
  }

  String _shiftEyebrow() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'TODAY · MORNING SHIFT';
    if (hour < 17) return 'TODAY · AFTERNOON SHIFT';
    return 'TODAY · EVENING SHIFT';
  }

  String _roomCodeFor(Booking b, List<LabRoom> rooms) {
    for (final r in rooms) {
      if (r.id == b.roomId) return r.code;
    }
    return b.roomName;
  }

  bool _matchesFilters(Booking b, List<LabRoom> rooms) {
    if (_roomFilterId != null && b.roomId != _roomFilterId) {
      return false;
    }
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    final roomCode = _roomCodeFor(b, rooms).toLowerCase();
    return b.qrAuthCode.toLowerCase().contains(q) ||
        b.studentName.toLowerCase().contains(q) ||
        b.studentIdNumber.toLowerCase().contains(q) ||
        b.courseworkTag.toLowerCase().contains(q) ||
        b.stationNumber.toLowerCase().contains(q) ||
        b.roomName.toLowerCase().contains(q) ||
        roomCode.contains(q);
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
    var seatedMatches = ref
        .read(labSlotProvider)
        .activeCheckedInBookings
        .where((b) => b.qrAuthCode.toLowerCase() == clean.toLowerCase())
        .toList();

    if (pendingMatches.isEmpty &&
        seatedMatches.isEmpty &&
        SupabaseConfig.isLiveConnected) {
      await ref.read(labSlotProvider.notifier).syncFromSupabase(silent: true);
      if (!mounted) return;
      pendingMatches = ref
          .read(labSlotProvider)
          .pendingCheckInBookings
          .where((b) => b.qrAuthCode.toLowerCase() == clean.toLowerCase())
          .toList();
      seatedMatches = ref
          .read(labSlotProvider)
          .activeCheckedInBookings
          .where((b) => b.qrAuthCode.toLowerCase() == clean.toLowerCase())
          .toList();
    }

    if (pendingMatches.isNotEmpty) {
      setState(() => _deskSegmentIndex = 0);
      await _confirmScannedCheckIn(pendingMatches.first);
      return;
    }

    if (seatedMatches.isNotEmpty) {
      setState(() => _deskSegmentIndex = 1);
      await _confirmScannedCheckOut(seatedMatches.first);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Scanned "$clean" — filtered queue. No active pending or seated pass matched.',
        ),
        backgroundColor: AppTheme.warningAmber,
      ),
    );
  }

  Future<void> _confirmScannedCheckOut(Booking booking) async {
    final timeFormat = DateFormat('h:mm a');
    final overstay = booking.isOverstay(DateTime.now());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Active Session Pass Scanned'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: overstay ? AppTheme.reservedBg : AppTheme.custodianSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                overstay
                    ? 'OVERSTAY • ${booking.qrAuthCode}'
                    : 'Seated Active • ${booking.qrAuthCode}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: overstay
                      ? AppTheme.reservedRed
                      : AppTheme.custodianTeal,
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
              'Slot window: ${timeFormat.format(booking.scheduledStart)} – ${timeFormat.format(booking.scheduledEnd)} (${booking.durationHours} hr)',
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
            key: const Key('confirm-scanned-checkout-button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.custodianTeal,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .processStudentCheckOut(booking.id);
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
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Confirm Check-Out'),
          ),
        ],
      ),
    );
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
                color: AppTheme.custodianSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Pass Code: ${booking.qrAuthCode}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: AppTheme.custodianTeal,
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
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.custodianTeal,
              foregroundColor: Colors.white,
            ),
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
            icon: const Icon(Icons.check_rounded),
            label: const Text('Confirm Check-In'),
          ),
        ],
      ),
    );
  }

  Future<void> _showBookingPassInspectionModal(
    Booking booking,
    String roomCode,
  ) async {
    final timeFormat = DateFormat('h:mm a');
    final isPending = booking.status == BookingStatus.reserved;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Booking pass details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.custodianSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isPending ? 'Valid pass' : 'Seated active',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.custodianTeal,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.cardElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: QrImageView(data: booking.qrAuthCode, size: 136),
                ),
              ),
              const SizedBox(height: 16),
              _PassDetailLine(
                label: 'Reference code',
                value: booking.qrAuthCode,
                accent: true,
              ),
              _PassDetailLine(
                label: 'Student',
                value: '${booking.studentName} (ID ${booking.studentIdNumber})',
              ),
              _PassDetailLine(
                label: 'Assigned station',
                value: '$roomCode · ${booking.stationNumber}',
              ),
              _PassDetailLine(
                label: 'Coursework',
                value: booking.courseworkTag,
              ),
              _PassDetailLine(
                label: 'Slot window',
                value:
                    '${timeFormat.format(booking.scheduledStart)} – ${timeFormat.format(booking.scheduledEnd)} (${booking.durationHours}h)',
              ),
              _PassDetailLine(
                label: isPending ? 'Grace deadline' : 'Checked-in time',
                value: isPending
                    ? 'Check in before ${timeFormat.format(booking.gracePeriodDeadline)}'
                    : timeFormat.format(
                        booking.checkInTime ?? booking.scheduledStart,
                      ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.custodianTeal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    final ctrl = ref.read(labSlotProvider.notifier);
                    final res = isPending
                        ? ctrl.processStudentCheckIn(bookingId: booking.id)
                        : ctrl.processStudentCheckOut(booking.id);
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.message),
                        backgroundColor: res.success
                            ? AppTheme.availableGreen
                            : AppTheme.reservedRed,
                      ),
                    );
                  },
                  icon: Icon(
                    isPending
                        ? Icons.check_rounded
                        : Icons.assignment_returned_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isPending ? 'Confirm check-in' : 'Check out & release PC',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRoomQueueFilterSheet(List<LabRoom> rooms) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter queue by laboratory',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(
                  Icons.apps_rounded,
                  color: AppTheme.custodianTeal,
                ),
                title: const Text(
                  'All laboratories',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: _roomFilterId == null
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppTheme.custodianTeal,
                      )
                    : null,
                onTap: () {
                  setState(() => _roomFilterId = null);
                  Navigator.of(ctx).pop();
                },
              ),
              for (final r in rooms)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const Icon(
                    Icons.desktop_windows_outlined,
                    color: AppTheme.textSecondary,
                  ),
                  title: Text(
                    '${r.code} · ${r.name}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: _roomFilterId == r.id
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppTheme.custodianTeal,
                        )
                      : null,
                  onTap: () {
                    setState(() => _roomFilterId = r.id);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final timeFormat = DateFormat('h:mm a');

    final pendingList = state.pendingCheckInBookings
        .where((b) => _matchesFilters(b, state.rooms))
        .toList();
    final activeList = state.activeCheckedInBookings
        .where((b) => _matchesFilters(b, state.rooms))
        .toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        isPhone ? 12 : 18,
        horizontalPad,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Global Search Pill
              Container(
                decoration: AppTheme.bentoCard(radius: 18),
                child: TextField(
                  key: const Key('custodian-qr-search-field'),
                  controller: _searchCodeController,
                  autofillHints: const [],
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  style: const TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimary,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    hintText: 'Search labs, software, or PC...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppTheme.textMuted,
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
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                        color: AppTheme.custodianTeal,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 2. Shift Eyebrow + Check-in Desk Title + Emerald Scan Button
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _shiftEyebrow(),
                          style: const TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Check-in desk',
                          style: TextStyle(
                            fontSize: isPhone ? 26 : 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Verify reservations and assign students to their workstations.',
                          style: TextStyle(
                            fontSize: 13.3,
                            height: 1.4,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    key: const Key('custodian-open-qr-scanner-button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.custodianTeal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: _openQrScanner,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                    label: const Text(
                      'Scan',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 3. 3-Column Bento KPI Strip (Checked in | Waiting | Seats free)
              Row(
                children: [
                  Expanded(
                    child: _CustodianKpiTile(
                      icon: Icons.check_rounded,
                      iconColor: AppTheme.custodianTeal,
                      iconBg: AppTheme.custodianSoft,
                      value: '${state.checkedInSessionsCount}',
                      label: 'Checked in',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CustodianKpiTile(
                      icon: Icons.schedule_rounded,
                      iconColor: AppTheme.primaryBlue,
                      iconBg: AppTheme.violetSoft,
                      value: '${state.pendingCheckInBookings.length}',
                      label: 'Waiting',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CustodianKpiTile(
                      icon: Icons.desktop_windows_outlined,
                      iconColor: AppTheme.warningAmber,
                      iconBg: AppTheme.warningBg,
                      value: '${state.availableStationsNowCount}',
                      label: 'Seats free',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 4. Custom Pending / Seated Pill Switcher
              Container(
                key: const Key('custodian-desk-segment-toggle'),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF0F5),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _DeskSegmentPill(
                        label: 'Pending',
                        count: pendingList.length,
                        selected: _deskSegmentIndex == 0,
                        onTap: () => setState(() => _deskSegmentIndex = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _DeskSegmentPill(
                        label: 'Seated',
                        count: activeList.length,
                        selected: _deskSegmentIndex == 1,
                        onTap: () => setState(() => _deskSegmentIndex = 1),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 5. Queue Header + Room Filter Button
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _deskSegmentIndex == 0
                              ? 'Check-in queue'
                              : 'Active seated sessions',
                          style: const TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _deskSegmentIndex == 0
                              ? 'Confirm each booking within the 10-minute grace period.'
                              : 'End active student sessions and release workstations back to Available.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    key: const Key('custodian-queue-room-filter-button'),
                    borderRadius: BorderRadius.circular(13),
                    onTap: () => _showRoomQueueFilterSheet(state.rooms),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _roomFilterId != null
                            ? AppTheme.custodianSoft
                            : Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: _roomFilterId != null
                              ? AppTheme.custodianTeal
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      child: Icon(
                        Icons.filter_list_rounded,
                        size: 19,
                        color: _roomFilterId != null
                            ? AppTheme.custodianTeal
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 6. Queue Cards List
              if (_deskSegmentIndex == 0) ...[
                if (pendingList.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: AppTheme.bentoCard(radius: 22),
                    child: const Center(
                      child: Text(
                        'No pending reservations waiting for counter check-in.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  )
                else
                  for (int i = 0; i < pendingList.length; i++)
                    _CustodianBookingQueueCard(
                      booking: pendingList[i],
                      roomCode: _roomCodeFor(pendingList[i], state.rooms),
                      timeFormat: timeFormat,
                      colorSeed: i,
                      isSeated: false,
                      onViewPass: () => _showBookingPassInspectionModal(
                        pendingList[i],
                        _roomCodeFor(pendingList[i], state.rooms),
                      ),
                    ),
              ] else ...[
                if (activeList.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: AppTheme.bentoCard(radius: 22),
                    child: const Center(
                      child: Text(
                        'No active checked-in workstation sessions right now.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  )
                else
                  for (int i = 0; i < activeList.length; i++)
                    _CustodianBookingQueueCard(
                      booking: activeList[i],
                      roomCode: _roomCodeFor(activeList[i], state.rooms),
                      timeFormat: timeFormat,
                      colorSeed: i + 1,
                      isSeated: true,
                      onViewPass: () => _showBookingPassInspectionModal(
                        activeList[i],
                        _roomCodeFor(activeList[i], state.rooms),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CustodianKpiTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String value;
  final String label;

  const _CustodianKpiTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 390;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isPhone ? 10 : 14,
        vertical: 14,
      ),
      decoration: AppTheme.bentoCard(radius: 20),
      child: Row(
        children: [
          Container(
            width: isPhone ? 32 : 36,
            height: isPhone ? 32 : 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: isPhone ? 16 : 18, color: iconColor),
          ),
          SizedBox(width: isPhone ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isPhone ? 16.5 : 18.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textMuted,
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

class _DeskSegmentPill extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _DeskSegmentPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected
                    ? AppTheme.custodianTeal
                    : AppTheme.textSecondary,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? AppTheme.custodianTeal
                    : const Color(0xFFDDE2EC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustodianBookingQueueCard extends ConsumerWidget {
  final Booking booking;
  final String roomCode;
  final DateFormat timeFormat;
  final int colorSeed;
  final bool isSeated;
  final VoidCallback onViewPass;

  const _CustodianBookingQueueCard({
    required this.booking,
    required this.roomCode,
    required this.timeFormat,
    required this.colorSeed,
    required this.isSeated,
    required this.onViewPass,
  });

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const avatarPalettes = [
      (AppTheme.violetSoft, AppTheme.primaryBlue),
      (AppTheme.custodianSoft, AppTheme.custodianTeal),
      (AppTheme.warningBg, AppTheme.warningAmber),
    ];
    final (avatarBg, avatarFg) =
        avatarPalettes[colorSeed % avatarPalettes.length];
    final isOverstay = isSeated && booking.isOverstay(DateTime.now());

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.bentoCard(
        radius: 24,
        borderColor: isOverstay
            ? AppTheme.reservedRed.withValues(alpha: 0.45)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Initials Squircle + Student Name / Coursework + Start Time
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: avatarBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _initials(booking.studentName),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: avatarFg,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      booking.courseworkTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.2,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isOverstay
                    ? 'Ended ${timeFormat.format(booking.scheduledEnd)}'
                    : timeFormat.format(booking.scheduledStart),
                style: TextStyle(
                  fontSize: 11.8,
                  fontWeight: isOverstay ? FontWeight.w800 : FontWeight.w600,
                  color: isOverstay
                      ? AppTheme.reservedRed
                      : AppTheme.textMuted,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Middle Route Box: LABORATORY -> WORKSTATION + Valid pass pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FB),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LABORATORY',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        roomCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 17,
                    color: AppTheme.textMuted,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'WORKSTATION',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        booking.stationNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isOverstay
                        ? AppTheme.reservedBg
                        : AppTheme.custodianSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOverstay
                            ? Icons.timer_off_outlined
                            : (isSeated ? Icons.circle : Icons.check_rounded),
                        size: isOverstay ? 12.5 : (isSeated ? 7 : 13),
                        color: isOverstay
                            ? AppTheme.reservedRed
                            : AppTheme.custodianTeal,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isOverstay
                            ? 'OVERSTAY'
                            : (isSeated ? 'Seated' : 'Valid pass'),
                        style: TextStyle(
                          fontSize: 10.8,
                          fontWeight: FontWeight.w800,
                          color: isOverstay
                              ? AppTheme.reservedRed
                              : AppTheme.custodianTeal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Bottom Dual Buttons: View pass + Confirm check-in / Check Out
          Row(
            children: [
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  key: Key('view-pass-button-${booking.id}'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: onViewPass,
                  child: const Text(
                    'View pass',
                    style: TextStyle(
                      fontSize: 12.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 7,
                child: ElevatedButton.icon(
                  key: Key(
                    isSeated
                        ? 'checkout-button-${booking.id}'
                        : 'checkin-button-${booking.id}',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.custodianTeal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: () {
                    final ctrl = ref.read(labSlotProvider.notifier);
                    final res = isSeated
                        ? ctrl.processStudentCheckOut(booking.id)
                        : ctrl.processStudentCheckIn(bookingId: booking.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.message),
                        backgroundColor: res.success
                            ? AppTheme.availableGreen
                            : AppTheme.reservedRed,
                      ),
                    );
                  },
                  icon: Icon(
                    isSeated
                        ? Icons.assignment_returned_rounded
                        : Icons.check_rounded,
                    size: 17,
                  ),
                  label: Text(
                    isSeated ? 'Check Out' : 'Confirm check-in',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PassDetailLine extends StatelessWidget {
  final String label;
  final String value;
  final bool accent;

  const _PassDetailLine({
    required this.label,
    required this.value,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: accent ? AppTheme.custodianTeal : AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
