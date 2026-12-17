import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/support_ticket_widgets.dart';

class StudentBookingPassTab extends ConsumerStatefulWidget {
  const StudentBookingPassTab({super.key});

  @override
  ConsumerState<StudentBookingPassTab> createState() =>
      _StudentBookingPassTabState();
}

class _StudentBookingPassTabState extends ConsumerState<StudentBookingPassTab> {
  Timer? _countdownTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      setState(() => _now = now);

      final active = ref.read(labSlotProvider).activeBookingForCurrentUser;
      if (active != null &&
          active.status == BookingStatus.reserved &&
          now.isAfter(active.gracePeriodDeadline)) {
        final res = ref
            .read(labSlotProvider.notifier)
            .triggerGhostSlotAutoRelease(active.id, force: false);
        if (mounted && res.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.message),
              backgroundColor: AppTheme.warningAmber,
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _formatRemainingGrace(DateTime deadline) {
    final diff = deadline.difference(_now);
    if (diff.isNegative) return '00:00';
    final minutes = diff.inMinutes.toString().padLeft(2, '0');
    final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final activeBooking = state.activeBookingForCurrentUser;
    final userHistory = state.bookings
        .where((b) => b.studentId == state.currentUser?.id)
        .toList();
    final timeFormat = DateFormat('h:mm a');
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 22),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bookings & QR Pass',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Present your active QR pass at the counter within 10 minutes of reserving.',
                style: TextStyle(
                  fontSize: 12.8,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              if (activeBooking == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: AppTheme.bentoCard(radius: 24),
                  child: Center(
                    child: Column(
                      children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: AppTheme.violetSoft,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.qr_code_2_rounded,
                            size: 30,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No Active Booking Pass',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Select an available workstation in Labs to generate a 1 to 2 hour QR Booking Pass.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                // Clean Apple Wallet Boarding Pass Card
                Container(
                  decoration: AppTheme.bentoCard(radius: 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Bold Navy Boarding Pass Header
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(isPhone ? 18 : 24),
                        decoration: const BoxDecoration(
                          gradient: AppTheme.heroGradient,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(25),
                          ),
                        ),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  activeBooking.roomName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Workstation ${activeBooking.stationNumber} • ${activeBooking.courseworkTag}',
                                  style: const TextStyle(
                                    color: Color(0xFFE2DFFF),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                activeBooking.status.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                  color:
                                      activeBooking.status ==
                                          BookingStatus.checkedIn
                                      ? AppTheme.availableGreen
                                      : AppTheme.warningAmber,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Padding(
                        padding: EdgeInsets.all(isPhone ? 18 : 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (activeBooking.status ==
                                BookingStatus.reserved) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.warningAmber.withValues(
                                      alpha: 0.4,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.timer_outlined,
                                      size: 20,
                                      color: AppTheme.warningAmber,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Check-In Grace Countdown: ${_formatRemainingGrace(activeBooking.gracePeriodDeadline)} remaining',
                                        key: const Key('grace-countdown-text'),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],

                            Center(
                              child: Wrap(
                                spacing: 28,
                                runSpacing: 20,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                alignment: WrapAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppTheme.cardElevated,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: AppTheme.borderSubtle,
                                      ),
                                    ),
                                    child: QrImageView(
                                      data: activeBooking.qrAuthCode,
                                      size: isPhone ? 140 : 156,
                                    ),
                                  ),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 340,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _passDetailRow(
                                          'Booking Reference Code',
                                          activeBooking.qrAuthCode,
                                          highlight: true,
                                        ),
                                        _passDetailRow(
                                          'Student Details',
                                          '${activeBooking.studentName} (${activeBooking.studentIdNumber})',
                                        ),
                                        _passDetailRow(
                                          'Reserved Slot Window',
                                          '${timeFormat.format(activeBooking.scheduledStart)} - ${timeFormat.format(activeBooking.scheduledEnd)} (${activeBooking.durationHours} hr)',
                                        ),
                                        _passDetailRow(
                                          activeBooking.status ==
                                                  BookingStatus.checkedIn
                                              ? 'Session Status'
                                              : '10-Min Check-In Grace Deadline',
                                          activeBooking.status ==
                                                  BookingStatus.checkedIn
                                              ? 'Checked In & Active at Workstation'
                                              : 'Must check in by ${timeFormat.format(activeBooking.gracePeriodDeadline)}',
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            if (activeBooking.status ==
                                BookingStatus.reserved) ...[
                              const Divider(height: 28),
                              if (isPhone)
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    OutlinedButton.icon(
                                      key: const Key('cancel-booking-button'),
                                      onPressed: () {
                                        final res = controller
                                            .cancelPendingBooking(
                                              activeBooking.id,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(res.message)),
                                        );
                                      },
                                      icon: const Icon(Icons.cancel_outlined),
                                      label: const Text('Cancel Reservation'),
                                    ),
                                    const SizedBox(height: 10),
                                    ElevatedButton.icon(
                                      key: const Key(
                                        'simulate-grace-expiry-button',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.warningAmber,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        final res = controller
                                            .triggerGhostSlotAutoRelease(
                                              activeBooking.id,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(res.message)),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.timer_off_outlined,
                                      ),
                                      label: const Text(
                                        'Simulate Grace Expiry (+1 Strike)',
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 10,
                                  children: [
                                    OutlinedButton.icon(
                                      key: const Key('cancel-booking-button'),
                                      onPressed: () {
                                        final res = controller
                                            .cancelPendingBooking(
                                              activeBooking.id,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(res.message)),
                                        );
                                      },
                                      icon: const Icon(Icons.cancel_outlined),
                                      label: const Text('Cancel Reservation'),
                                    ),
                                    ElevatedButton.icon(
                                      key: const Key(
                                        'simulate-grace-expiry-button',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.warningAmber,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        final res = controller
                                            .triggerGhostSlotAutoRelease(
                                              activeBooking.id,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(res.message)),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.timer_off_outlined,
                                      ),
                                      label: const Text(
                                        'Simulate Grace Expiry (+1 Strike)',
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 26),
              const Text(
                'My Reservation History',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (userHistory.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: AppTheme.bentoCard(radius: 18),
                  child: const Center(
                    child: Text(
                      'No past reservations recorded yet.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                for (final b in userHistory)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: AppTheme.bentoCard(radius: 18),
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: AppTheme.violetSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.calendar_today_outlined,
                          color: AppTheme.primaryBlue,
                          size: 19,
                        ),
                      ),
                      title: Text(
                        '${b.roomName} • ${b.stationNumber} (${b.courseworkTag})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        '${b.durationHours} hr${b.durationHours > 1 ? 's' : ''} • Code: ${b.qrAuthCode} • ${b.status.label}',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _passDetailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: highlight ? AppTheme.primaryBlue : AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class StudentHelpDeskChatTab extends ConsumerStatefulWidget {
  const StudentHelpDeskChatTab({super.key});

  @override
  ConsumerState<StudentHelpDeskChatTab> createState() =>
      _StudentHelpDeskChatTabState();
}

class _StudentHelpDeskChatTabState
    extends ConsumerState<StudentHelpDeskChatTab> {
  final _msgController = TextEditingController();
  int _segmentIndex = 0; // 0 = Active, 1 = History

  static const Map<SupportTicketTopic, List<String>> _quickTitlesByTopic = {
    SupportTicketTopic.technicalIssue: [
      'Mouse or keyboard not responding',
      'Monitor display / PC frozen',
      'No internet connection on PC',
    ],
    SupportTicketTopic.softwareAccess: [
      'Need Admin access for Emulator',
      'Missing Flutter / VS Code SDK',
      'Docker or IDE permission issue',
    ],
    SupportTicketTopic.bookingHelp: [
      'QR pass check-in assistance',
      'Request 15-min slot extension',
      'Change assigned workstation',
    ],
    SupportTicketTopic.generalQuestion: [
      'Laboratory operating hours',
      'Software availability inquiry',
      'Lab usage rules question',
    ],
    SupportTicketTopic.other: [
      'General desk assistance',
      'Lost and found inquiry',
    ],
  };

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  void _sendReply(SupportTicketThread thread, String text) {
    final res = ref
        .read(labSlotProvider.notifier)
        .sendHelpDeskMessage(messageText: text, ticketId: thread.ticketId);
    if (res.success) {
      _msgController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppTheme.reservedRed,
        ),
      );
    }
  }

  Future<void> _showCreateTicketSheet() async {
    final state = ref.read(labSlotProvider);
    if (state.rooms.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No computer laboratories exist yet. Please ask an Admin to create a lab room first.',
          ),
          backgroundColor: AppTheme.reservedRed,
        ),
      );
      return;
    }

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) =>
          _CreateSupportTicketSheet(quickTitlesByTopic: _quickTitlesByTopic),
    );

    if (created == true && mounted) {
      setState(() => _segmentIndex = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final currentUser = state.currentUser;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 720;
    final isPhone = screenWidth < 600;

    final activeTickets = currentUser == null
        ? const <SupportTicketThread>[]
        : state.buildTicketThreads(
            onlyForStudentId: currentUser.id,
            isResolved: false,
          );
    final historyTickets = currentUser == null
        ? const <SupportTicketThread>[]
        : state.buildTicketThreads(
            onlyForStudentId: currentUser.id,
            isResolved: true,
          );
    final allOwnTickets = [...activeTickets, ...historyTickets];

    SupportTicketThread? selectedThread;
    if (state.selectedStudentTicketId != null) {
      for (final t in allOwnTickets) {
        if (t.ticketId == state.selectedStudentTicketId) {
          selectedThread = t;
          break;
        }
      }
    }

    if (isWide) {
      final displayedThread =
          selectedThread ??
          (_segmentIndex == 0
              ? (activeTickets.isNotEmpty ? activeTickets.first : null)
              : (historyTickets.isNotEmpty ? historyTickets.first : null));

      return Padding(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Row(
              children: [
                SizedBox(
                  width: 350,
                  child: _buildStudentInboxList(
                    activeTickets: activeTickets,
                    historyTickets: historyTickets,
                    selectedTicketId: displayedThread?.ticketId,
                    isPhone: false,
                    onSelect: (t) => controller.selectStudentTicket(t.ticketId),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: displayedThread != null
                      ? _buildTicketChatDetail(
                          thread: displayedThread,
                          isPhone: false,
                          showBackButton: false,
                        )
                      : _buildEmptyDetailPlaceholder(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Mobile Master-Detail: Ticket Chat if selected, else Ticket Inbox List
    return Padding(
      padding: EdgeInsets.all(isPhone ? 12 : 16),
      child: selectedThread != null
          ? _buildTicketChatDetail(
              thread: selectedThread,
              isPhone: isPhone,
              showBackButton: true,
            )
          : _buildStudentInboxList(
              activeTickets: activeTickets,
              historyTickets: historyTickets,
              selectedTicketId: null,
              isPhone: isPhone,
              onSelect: (t) => controller.selectStudentTicket(t.ticketId),
            ),
    );
  }

  Widget _buildStudentInboxList({
    required List<SupportTicketThread> activeTickets,
    required List<SupportTicketThread> historyTickets,
    required String? selectedTicketId,
    required bool isPhone,
    required ValueChanged<SupportTicketThread> onSelect,
  }) {
    final visibleTickets = _segmentIndex == 0 ? activeTickets : historyTickets;

    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.support_agent_rounded,
                color: AppTheme.primaryBlue,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Support Tickets',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                key: const Key('student-new-ticket-button'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(
                    horizontal: isPhone ? 12 : 14,
                    vertical: 10,
                  ),
                ),
                onPressed: _showCreateTicketSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Ticket'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('student-ticket-segment-toggle'),
              segments: [
                ButtonSegment<int>(
                  value: 0,
                  icon: const Icon(Icons.mark_chat_unread_outlined, size: 16),
                  label: Text('Active (${activeTickets.length})'),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: Text('History (${historyTickets.length})'),
                ),
              ],
              selected: {_segmentIndex},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  setState(() => _segmentIndex = sel.first);
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: visibleTickets.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _segmentIndex == 0
                                ? Icons.confirmation_number_outlined
                                : Icons.history_toggle_off_rounded,
                            size: 44,
                            color: AppTheme.borderSubtle,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _segmentIndex == 0
                                ? 'No active support tickets.\nCreate a ticket to ask a question or report a lab issue.'
                                : 'No resolved support tickets in your history yet.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          if (_segmentIndex == 0) ...[
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: _showCreateTicketSheet,
                              icon: const Icon(Icons.add_comment_outlined),
                              label: const Text('Start a Support Ticket'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: visibleTickets.length,
                    itemBuilder: (context, idx) {
                      final thread = visibleTickets[idx];
                      return SupportTicketListTile(
                        key: Key('student-ticket-tile-${thread.ticketId}'),
                        thread: thread,
                        isSelected: thread.ticketId == selectedTicketId,
                        showStudentHeader: false,
                        onTap: () => onSelect(thread),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyDetailPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.forum_outlined,
              size: 48,
              color: AppTheme.borderSubtle,
            ),
            const SizedBox(height: 12),
            const Text(
              'Select a ticket or create a new support request',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose a topic before chatting so the custodian gets instant context.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _showCreateTicketSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Support Ticket'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketChatDetail({
    required SupportTicketThread thread,
    required bool isPhone,
    required bool showBackButton,
  }) {
    final controller = ref.read(labSlotProvider.notifier);
    final currentUser = ref.read(labSlotProvider).currentUser;

    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showBackButton) ...[
                IconButton(
                  key: const Key('student-chat-back-button'),
                  tooltip: 'Back to Tickets',
                  onPressed: () => controller.selectStudentTicket(null),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 2),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      thread.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TicketTopicPill(topic: thread.topic, compact: true),
                        Container(
                          key: const Key('student-chat-station-tag'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.violetSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            thread.stationNumber,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: thread.isResolved
                                ? AppTheme.availableBg
                                : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            thread.isResolved ? 'Resolved' : 'Open',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: thread.isResolved
                                  ? AppTheme.availableGreen
                                  : AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: thread.messages.length,
              itemBuilder: (context, index) {
                final msg = thread.messages[index];
                final isMe = msg.senderId == currentUser?.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: isMe
                        ? MainAxisAlignment.end
                        : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (!isMe) ...[
                        UserInitialAvatar(name: msg.senderName, size: 28),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          constraints: const BoxConstraints(maxWidth: 480),
                          decoration: BoxDecoration(
                            color: isMe
                                ? AppTheme.primaryBlue
                                : AppTheme.cardElevated,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMe ? 16 : 4),
                              bottomRight: Radius.circular(isMe ? 4 : 16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      isMe ? 'You' : msg.senderName,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isMe
                                            ? Colors.white70
                                            : AppTheme.accentTeal,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatTicketTimestamp(msg.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isMe
                                          ? Colors.white60
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                msg.message,
                                style: TextStyle(
                                  color: isMe
                                      ? Colors.white
                                      : AppTheme.textPrimary,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (thread.isResolved)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.availableBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.availableGreen.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.availableGreen,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Resolved${thread.resolvedByName != null ? ' by ${thread.resolvedByName}' : ''}${thread.resolvedAt != null ? ' • ${formatTicketTimestamp(thread.resolvedAt!)}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.availableGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('reopen-ticket-button'),
                    onPressed: () {
                      final res = controller.reopenSupportTicket(
                        thread.ticketId,
                      );
                      setState(() => _segmentIndex = 0);
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(res.message)));
                    },
                    child: const Text('Reopen'),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('student-chat-input'),
                    controller: _msgController,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'Reply on Ticket',
                      hintText:
                          'Write a message to the Laboratory Custodian...',
                    ),
                    onSubmitted: (v) => _sendReply(thread, v),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  key: const Key('student-chat-send-button'),
                  style: isPhone
                      ? ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                        )
                      : null,
                  onPressed: () => _sendReply(thread, _msgController.text),
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Send'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CreateSupportTicketSheet extends ConsumerStatefulWidget {
  const _CreateSupportTicketSheet({required this.quickTitlesByTopic});

  final Map<SupportTicketTopic, List<String>> quickTitlesByTopic;

  @override
  ConsumerState<_CreateSupportTicketSheet> createState() =>
      _CreateSupportTicketSheetState();
}

class _CreateSupportTicketSheetState
    extends ConsumerState<_CreateSupportTicketSheet> {
  SupportTicketTopic _selectedTopic = SupportTicketTopic.technicalIssue;
  late String _selectedRoomId;
  late final TextEditingController _titleController;
  final _messageController = TextEditingController();
  bool _userEditedTitle = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(labSlotProvider);
    final activeBooking = state.activeBookingForCurrentUser;
    _selectedRoomId =
        activeBooking?.roomId ?? state.selectedRoom?.id ?? state.rooms.first.id;
    _titleController = TextEditingController(text: _selectedTopic.label);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final activeBooking = state.activeBookingForCurrentUser;
    final quickTitles =
        widget.quickTitlesByTopic[_selectedTopic] ?? const <String>[];

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      color: AppTheme.primaryBlue,
                      size: 22,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'New Support Ticket',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Select the purpose of your request so the on-duty Laboratory Custodian can assist faster.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 14),
                const Text(
                  '1. Ticket Purpose',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final topic in SupportTicketTopic.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: InkWell(
                      key: Key('ticket-topic-${topic.dbValue}'),
                      borderRadius: BorderRadius.circular(13),
                      onTap: () {
                        setState(() {
                          _selectedTopic = topic;
                          if (!_userEditedTitle) {
                            _titleController.text = topic.label;
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedTopic == topic
                              ? ticketTopicBg(topic)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: _selectedTopic == topic
                                ? ticketTopicColor(topic)
                                : AppTheme.borderSubtle,
                            width: _selectedTopic == topic ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              ticketTopicIcon(topic),
                              size: 18,
                              color: ticketTopicColor(topic),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    topic.label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    topic.subtitle,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _selectedTopic == topic
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 18,
                              color: _selectedTopic == topic
                                  ? ticketTopicColor(topic)
                                  : AppTheme.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  '2. Ticket Title / Topic',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('ticket-title-field'),
                  controller: _titleController,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Short Topic Title',
                    hintText: 'e.g., Mouse click sticking on PC-01',
                  ),
                  onChanged: (_) => _userEditedTitle = true,
                ),
                if (quickTitles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final suggestion in quickTitles)
                        ActionChip(
                          label: Text(
                            suggestion,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () {
                            setState(() {
                              _titleController.text = suggestion;
                              _userEditedTitle = true;
                            });
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                if (activeBooking != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.violetSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.desktop_windows_rounded,
                          size: 16,
                          color: AppTheme.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Attached Station: ${activeBooking.roomName} • ${activeBooking.stationNumber}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _selectedRoomId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Laboratory Room (Optional Context)',
                    ),
                    items: [
                      for (final room in state.rooms)
                        DropdownMenuItem(
                          value: room.id,
                          child: Text(
                            '${room.code} • ${room.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedRoomId = v);
                      }
                    },
                  ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('ticket-initial-message-field'),
                  controller: _messageController,
                  maxLines: 3,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: '3. Describe Your Question or Issue',
                    hintText:
                        'Share details so the custodian knows how to help...',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('create-ticket-submit-button'),
                    onPressed: () {
                      final res = ref
                          .read(labSlotProvider.notifier)
                          .createSupportTicket(
                            topic: _selectedTopic,
                            title: _titleController.text,
                            messageText: _messageController.text,
                            roomId: _selectedRoomId,
                            stationNumber: activeBooking?.stationNumber,
                          );
                      if (!res.success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res.message),
                            backgroundColor: AppTheme.reservedRed,
                          ),
                        );
                        return;
                      }
                      Navigator.of(context).pop(true);
                    },
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Create Ticket & Open Chat'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
