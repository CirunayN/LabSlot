import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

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
            .triggerGhostSlotAutoRelease(active.id);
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
                'Digital Booking Pass',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              if (activeBooking == null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(32),
                  decoration: AppTheme.bentoCard(radius: 24),
                  child: const Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 52,
                          color: AppTheme.primaryBlue,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'No Active Booking Pass',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Select an available green PC station in Labs to generate a 1 to 2 hour Booking Pass.',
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
                                    color: Color(0xFFBFDBFE),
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
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.history_rounded,
                          color: AppTheme.primaryBlue,
                          size: 20,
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

  static const List<String> _quickPrompts = [
    'Need Admin access for Emulator',
    'Mouse click sticking on my PC',
    'Request 15-min slot extension',
  ];

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  void _sendMessage(String text) {
    final res = ref
        .read(labSlotProvider.notifier)
        .sendHelpDeskMessage(messageText: text);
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final currentUser = state.currentUser;
    final activeBooking = state.activeBookingForCurrentUser;
    final timeFormat = DateFormat('h:mm a');
    final messages = state.chatMessages
        .where((m) => m.studentId == currentUser?.id)
        .toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Padding(
      padding: EdgeInsets.all(isPhone ? 12 : 18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Container(
            padding: EdgeInsets.all(isPhone ? 16 : 22),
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
                        'Help Desk Support Chat',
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
                    Container(
                      key: const Key('student-chat-station-tag'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        activeBooking?.stationNumber ?? 'Desk Inquiry',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Messages route in real time to the on-duty Laboratory Custodian with your room and workstation tag.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 10),
                if (isPhone)
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickPrompts.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final prompt = _quickPrompts[idx];
                        return ActionChip(
                          avatar: const Icon(
                            Icons.bolt_rounded,
                            size: 14,
                            color: AppTheme.primaryBlue,
                          ),
                          label: Text(
                            prompt,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () => _sendMessage(prompt),
                        );
                      },
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final prompt in _quickPrompts)
                        ActionChip(
                          avatar: const Icon(
                            Icons.bolt_rounded,
                            size: 15,
                            color: AppTheme.primaryBlue,
                          ),
                          label: Text(
                            prompt,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () => _sendMessage(prompt),
                        ),
                    ],
                  ),
                const Divider(height: 22),
                Expanded(
                  child: messages.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 42,
                                color: AppTheme.borderSubtle,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'No help desk messages yet.\nTap a quick prompt above or type a message below.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final isMe = msg.senderId == currentUser?.id;
                            return Align(
                              alignment: isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(13),
                                constraints: const BoxConstraints(
                                  maxWidth: 480,
                                ),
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
                                            '${msg.senderName} (${msg.stationNumber})',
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
                                          timeFormat.format(msg.createdAt),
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
                            );
                          },
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('student-chat-input'),
                        controller: _msgController,
                        autofillHints: const [],
                        decoration: const InputDecoration(
                          labelText: 'Help Desk Message',
                          hintText: 'Message the Laboratory Custodian...',
                        ),
                        onSubmitted: _sendMessage,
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
                      onPressed: () => _sendMessage(_msgController.text),
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: const Text('Send'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
