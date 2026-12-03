import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/labslot_models.dart';
import '../theme/app_theme.dart';

Color ticketTopicColor(SupportTicketTopic topic) {
  switch (topic) {
    case SupportTicketTopic.technicalIssue:
      return AppTheme.warningAmber;
    case SupportTicketTopic.softwareAccess:
      return AppTheme.primaryIndigo;
    case SupportTicketTopic.bookingHelp:
      return AppTheme.accentTeal;
    case SupportTicketTopic.generalQuestion:
      return AppTheme.primaryBlue;
    case SupportTicketTopic.other:
      return AppTheme.maintenanceSlate;
  }
}

Color ticketTopicBg(SupportTicketTopic topic) {
  switch (topic) {
    case SupportTicketTopic.technicalIssue:
      return AppTheme.warningBg;
    case SupportTicketTopic.softwareAccess:
      return const Color(0xFFEEF2FF);
    case SupportTicketTopic.bookingHelp:
      return const Color(0xFFF0FDFA);
    case SupportTicketTopic.generalQuestion:
      return const Color(0xFFEFF6FF);
    case SupportTicketTopic.other:
      return AppTheme.maintenanceBg;
  }
}

IconData ticketTopicIcon(SupportTicketTopic topic) {
  switch (topic) {
    case SupportTicketTopic.technicalIssue:
      return Icons.build_circle_outlined;
    case SupportTicketTopic.softwareAccess:
      return Icons.terminal_rounded;
    case SupportTicketTopic.bookingHelp:
      return Icons.qr_code_2_rounded;
    case SupportTicketTopic.generalQuestion:
      return Icons.help_outline_rounded;
    case SupportTicketTopic.other:
      return Icons.chat_bubble_outline_rounded;
  }
}

String formatTicketTimestamp(DateTime dt) {
  final now = DateTime.now();
  final isSameDay =
      now.year == dt.year && now.month == dt.month && now.day == dt.day;
  if (isSameDay) {
    return DateFormat('h:mm a').format(dt);
  }
  return DateFormat('MMM d, h:mm a').format(dt);
}

class UserInitialAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool showUnreadDot;

  const UserInitialAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.showUnreadDot = false,
  });

  static const List<Color> _palette = [
    Color(0xFF2563EB),
    Color(0xFF0D9488),
    Color(0xFF4F46E5),
    Color(0xFF059669),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final color = _palette[trimmed.hashCode.abs() % _palette.length];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
            border: Border.all(
              color: color.withValues(alpha: 0.32),
              width: 1.4,
            ),
          ),
          child: Text(
            initial,
            style: TextStyle(
              fontSize: size * 0.42,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        if (showUnreadDot)
          Positioned(
            top: -1,
            right: -1,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppTheme.reservedRed,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class TicketTopicPill extends StatelessWidget {
  final SupportTicketTopic topic;
  final bool compact;

  const TicketTopicPill({
    super.key,
    required this.topic,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = ticketTopicColor(topic);
    final bg = ticketTopicBg(topic);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ticketTopicIcon(topic), size: compact ? 11.5 : 13, color: fg),
          const SizedBox(width: 4),
          Text(
            compact ? topic.shortLabel : topic.label,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class SupportTicketListTile extends StatelessWidget {
  final SupportTicketThread thread;
  final bool isSelected;
  final bool showStudentHeader;
  final VoidCallback onTap;

  const SupportTicketListTile({
    super.key,
    required this.thread,
    required this.isSelected,
    required this.showStudentHeader,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final topicColor = ticketTopicColor(thread.topic);
    final topicBg = ticketTopicBg(thread.topic);
    final latest = thread.latestMessage;
    final displayTime = formatTicketTimestamp(
      thread.isResolved
          ? (thread.resolvedAt ?? thread.lastActivityAt)
          : thread.lastActivityAt,
    );

    final previewPrefix = !showStudentHeader && latest.senderRole == UserRole.student
        ? 'You: '
        : (showStudentHeader && latest.senderRole != UserRole.student
              ? 'Staff: '
              : '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(13),
          decoration: AppTheme.bentoCard(
            radius: 18,
            backgroundColor: isSelected
                ? const Color(0xFFF0F6FF)
                : (thread.isUnread ? const Color(0xFFFAFCFF) : Colors.white),
            borderColor: isSelected
                ? AppTheme.primaryBlue
                : (thread.isUnread
                      ? AppTheme.primaryBlue.withValues(alpha: 0.35)
                      : null),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showStudentHeader)
                UserInitialAvatar(
                  name: thread.studentName,
                  size: 44,
                  showUnreadDot: thread.isUnread,
                )
              else
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: topicBg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: topicColor.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(
                        ticketTopicIcon(thread.topic),
                        color: topicColor,
                        size: 20,
                      ),
                    ),
                    if (thread.isUnread)
                      Positioned(
                        top: -1,
                        right: -1,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: AppTheme.reservedRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            showStudentHeader ? thread.studentName : thread.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: thread.isUnread
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          displayTime,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: thread.isUnread
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: thread.isUnread
                                ? AppTheme.primaryBlue
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TicketTopicPill(topic: thread.topic, compact: true),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.cardElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            thread.stationNumber,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: thread.isResolved
                                ? AppTheme.availableBg
                                : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            thread.isResolved ? 'Resolved' : 'Open',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: thread.isResolved
                                  ? AppTheme.availableGreen
                                  : AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (showStudentHeader) ...[
                      Text(
                        thread.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      '$previewPrefix${latest.message}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: thread.isUnread
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: thread.isUnread
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                      ),
                    ),
                    if (thread.isResolved && thread.resolvedByName != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 12.5,
                            color: AppTheme.availableGreen,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Resolved by ${thread.resolvedByName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.availableGreen,
                              ),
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
      ),
    );
  }
}
