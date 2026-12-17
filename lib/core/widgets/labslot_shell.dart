import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../features/admin/presentation/admin_inventory_and_roles_tabs.dart';
import '../../features/admin/presentation/admin_reports_tab.dart';
import '../../features/custodian/presentation/custodian_desk_tab.dart';
import '../../features/custodian/presentation/custodian_operations_tabs.dart';
import '../../features/profile/presentation/profile_tab.dart';
import '../../features/student/presentation/student_labs_tab.dart';
import '../../features/student/presentation/student_pass_and_chat_tabs.dart';
import '../config/supabase_config.dart';
import '../models/labslot_models.dart';
import '../providers/labslot_controller.dart';
import '../theme/app_theme.dart';
import 'labslot_brand_mark.dart';

class LabSlotShell extends ConsumerStatefulWidget {
  const LabSlotShell({super.key});

  @override
  ConsumerState<LabSlotShell> createState() => _LabSlotShellState();
}

class _LabSlotShellState extends ConsumerState<LabSlotShell> {
  int _selectedIndex = 0;

  void _selectTab(int idx, UserProfile user, LabSlotState state) {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() => _selectedIndex = idx);
    final controller = ref.read(labSlotProvider.notifier);
    if (user.role == UserRole.custodian &&
        idx == 2 &&
        state.selectedInboxTicketId != null) {
      controller.markTicketViewed(state.selectedInboxTicketId!);
    } else if (user.role == UserRole.student && idx == 1) {
      controller.markStudentBookingPassViewed();
    } else if (user.role == UserRole.student &&
        idx == 2 &&
        state.selectedStudentTicketId != null) {
      controller.markTicketViewed(state.selectedStudentTicketId!);
    }
  }

  Future<void> _openNotificationsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final st = sheetRef.watch(labSlotProvider);
          final ctrl = sheetRef.read(labSlotProvider.notifier);
          final viewer = st.currentUser;
          if (viewer == null) return const SizedBox.shrink();

          final notices = _buildNotificationItems(st, viewer, ctx);
          final timeFmt = DateFormat('h:mm a');

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.68,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notifications & Live Sync',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Real-time updates for your bookings and workspace.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('sync-data-button'),
                          tooltip: 'Refresh Live Data',
                          onPressed: (!SupabaseConfig.isLiveConnected ||
                                  st.isSyncing)
                              ? null
                              : () async {
                                  final res = await ctrl.syncFromSupabase();
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(res.message),
                                      backgroundColor: res.success
                                          ? AppTheme.availableGreen
                                          : AppTheme.reservedRed,
                                    ),
                                  );
                                },
                          icon: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.violetSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: st.isSyncing
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  )
                                : const Icon(
                                    Icons.sync_rounded,
                                    size: 18,
                                    color: AppTheme.primaryBlue,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (notices.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppTheme.cardElevated,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.notifications_none_rounded,
                              size: 36,
                              color: AppTheme.primaryBlue,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'All caught up',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Last checked at ${timeFmt.format(DateTime.now())}. New session reminders and ticket replies appear here.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.2,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: notices.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final item = notices[i];
                            return InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: item.onTap,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: item.bgColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: item.accentColor.withValues(
                                      alpha: 0.22,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        item.icon,
                                        size: 19,
                                        color: item.accentColor,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.subtitle,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: item.accentColor,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<_ShellNotificationItem> _buildNotificationItems(
    LabSlotState st,
    UserProfile viewer,
    BuildContext sheetCtx,
  ) {
    final items = <_ShellNotificationItem>[];
    final timeFmt = DateFormat('h:mm a');

    if (viewer.role == UserRole.student) {
      final active = st.activeBookingForCurrentUser;
      if (active != null) {
        final isReserved = active.status == BookingStatus.reserved;
        items.add(
          _ShellNotificationItem(
            icon: isReserved
                ? Icons.qr_code_2_rounded
                : Icons.desktop_windows_rounded,
            title: isReserved
                ? 'Check-in pass ready · ${active.stationNumber}'
                : 'Active session · ${active.stationNumber}',
            subtitle: isReserved
                ? 'Present QR pass ${active.qrAuthCode} before ${timeFmt.format(active.gracePeriodDeadline)}.'
                : '${active.roomName} · Ends at ${timeFmt.format(active.scheduledEnd)}.',
            accentColor: AppTheme.primaryBlue,
            bgColor: AppTheme.violetSoft,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(1, viewer, st);
            },
          ),
        );
      }
      if (st.unreadStudentChatCount > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.mark_chat_unread_outlined,
            title:
                '${st.unreadStudentChatCount} unread support ${st.unreadStudentChatCount == 1 ? 'reply' : 'replies'}',
            subtitle: 'A Laboratory Custodian replied to your support ticket.',
            accentColor: AppTheme.availableGreen,
            bgColor: AppTheme.availableBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(2, viewer, st);
            },
          ),
        );
      }
      if (viewer.strikeCount > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.warning_amber_rounded,
            title: 'Fair-use standing: ${viewer.strikeCount}/3 strikes',
            subtitle: viewer.isSuspended
                ? 'Bookings are currently paused until reset by an Admin.'
                : 'Check in within 10 minutes of reserving a workstation.',
            accentColor: viewer.isSuspended
                ? AppTheme.reservedRed
                : AppTheme.warningAmber,
            bgColor: viewer.isSuspended
                ? AppTheme.reservedBg
                : AppTheme.warningBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(3, viewer, st);
            },
          ),
        );
      }
    } else if (viewer.role == UserRole.custodian) {
      if (st.pendingCheckInBookings.isNotEmpty) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.qr_code_scanner_rounded,
            title:
                '${st.pendingCheckInBookings.length} pending student check-in(s)',
            subtitle: 'Awaiting QR pass verification at the counter.',
            accentColor: AppTheme.primaryBlue,
            bgColor: AppTheme.violetSoft,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(0, viewer, st);
            },
          ),
        );
      }
      if (st.overstayCheckedInBookings.isNotEmpty) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.timer_off_outlined,
            title:
                '${st.overstayCheckedInBookings.length} seated session(s) past end time',
            subtitle: 'Review OVERSTAY workstations under Seated check-ins.',
            accentColor: AppTheme.reservedRed,
            bgColor: AppTheme.reservedBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(0, viewer, st);
            },
          ),
        );
      }
      final openMaint = st.maintenanceTickets
          .where((t) => !t.isResolved)
          .length;
      if (openMaint > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.build_circle_outlined,
            title: '$openMaint workstation(s) under maintenance',
            subtitle: 'Review quarantined PCs and log repair completion.',
            accentColor: AppTheme.warningAmber,
            bgColor: AppTheme.warningBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(1, viewer, st);
            },
          ),
        );
      }
      if (st.unreadCustodianThreadsCount > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.forum_outlined,
            title:
                '${st.unreadCustodianThreadsCount} unread student inquiry(s)',
            subtitle: 'Open Help Inbox to assist students in the lab.',
            accentColor: AppTheme.accentTeal,
            bgColor: AppTheme.availableBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(2, viewer, st);
            },
          ),
        );
      }
    } else {
      final openMaint = st.maintenanceTickets
          .where((t) => !t.isResolved)
          .length;
      if (openMaint > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.dns_outlined,
            title: '$openMaint flagged hardware ticket(s)',
            subtitle: 'Inspect quarantined PCs under Lab Inventory.',
            accentColor: AppTheme.warningAmber,
            bgColor: AppTheme.warningBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(0, viewer, st);
            },
          ),
        );
      }
      final suspendedUsers = st.users
          .where((u) => u.role == UserRole.student && u.isSuspended)
          .length;
      if (suspendedUsers > 0) {
        items.add(
          _ShellNotificationItem(
            icon: Icons.admin_panel_settings_outlined,
            title: '$suspendedUsers student account(s) at 3/3 strikes',
            subtitle: 'Review fair-use restrictions under Users.',
            accentColor: AppTheme.reservedRed,
            bgColor: AppTheme.reservedBg,
            onTap: () {
              Navigator.of(sheetCtx).pop();
              _selectTab(1, viewer, st);
            },
          ),
        );
      }
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final user = state.currentUser;

    if (user == null) {
      return const SizedBox.shrink();
    }

    ref.listen<LabSlotState>(labSlotProvider, (prev, next) {
      final syncErr = next.lastSyncError;
      if (syncErr != null && syncErr != prev?.lastSyncError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(syncErr),
            backgroundColor: AppTheme.reservedRed,
          ),
        );
        Future.microtask(controller.clearSyncError);
      }

      final viewer = next.currentUser;
      if (viewer == null) return;
      if (prev?.currentUser != null &&
          (prev!.currentUser!.id != viewer.id ||
              prev.currentUser!.role != viewer.role) &&
          _selectedIndex != 0 &&
          mounted) {
        setState(() => _selectedIndex = 0);
      }
      if (viewer.role == UserRole.student &&
          _selectedIndex == 1 &&
          next.unreadBookingPassCount > 0) {
        Future.microtask(controller.markStudentBookingPassViewed);
      }
      if (_selectedIndex != 2) return;
      final chatsChanged =
          (prev?.chatMessages.length ?? -1) != next.chatMessages.length;
      if (!chatsChanged) return;
      if (viewer.role == UserRole.custodian &&
          next.selectedInboxTicketId != null) {
        Future.microtask(
          () => controller.markTicketViewed(next.selectedInboxTicketId!),
        );
      } else if (viewer.role == UserRole.student &&
          next.selectedStudentTicketId != null) {
        Future.microtask(
          () => controller.markTicketViewed(next.selectedStudentTicketId!),
        );
      }
    });

    final navItems = _buildNavItemsForRole(user.role, state);
    final safeIndex = _selectedIndex >= navItems.length ? 0 : _selectedIndex;
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final hasNotificationDot = state.notificationBadgeCount > 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceSlate,
      appBar: AppBar(
        toolbarHeight: isPhone ? 62 : 68,
        titleSpacing: isPhone ? 16 : 22,
        backgroundColor: Colors.white,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSubtle),
        ),
        title: Row(
          children: [
            LabSlotBrandMark(size: isPhone ? 36 : 39, showShadow: false),
            const SizedBox(width: 10),
            const Text(
              'LabSlot',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 19,
                letterSpacing: -0.5,
                color: AppTheme.textPrimary,
              ),
            ),
            if (user.role != UserRole.student) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9.5,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: user.role == UserRole.custodian
                        ? AppTheme.custodianSoft
                        : AppTheme.violetSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _shortRoleLabel(user.role),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: user.role == UserRole.custodian
                          ? AppTheme.custodianTeal
                          : AppTheme.primaryBlue,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          // Notification Bell Squircle Button
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              key: const Key('notifications-bell-button'),
              borderRadius: BorderRadius.circular(13),
              onTap: _openNotificationsSheet,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (state.isSyncing)
                      const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryBlue,
                        ),
                      )
                    else
                      const Icon(
                        Icons.notifications_none_rounded,
                        size: 20,
                        color: AppTheme.textPrimary,
                      ),
                    if (hasNotificationDot && !state.isSyncing)
                      Positioned(
                        top: 9,
                        right: 9,
                        child: Container(
                          width: 7.5,
                          height: 7.5,
                          decoration: BoxDecoration(
                            color: AppTheme.reservedRed,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Initials Avatar Squircle Button -> opens Profile tab
          Padding(
            padding: EdgeInsets.only(right: isPhone ? 16 : 22),
            child: InkWell(
              key: const Key('header-profile-avatar-button'),
              borderRadius: BorderRadius.circular(13),
              onTap: () => _selectTab(navItems.length - 1, user, state),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.violetSoft,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: safeIndex == navItems.length - 1
                        ? AppTheme.primaryBlue
                        : AppTheme.violetBorder.withValues(alpha: 0.65),
                  ),
                ),
                child: Text(
                  user.initials,
                  style: const TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryBlue,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: state.isInitialLoading
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  key: const Key('initial-sync-loading-card'),
                  constraints: const BoxConstraints(maxWidth: 340),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  decoration: AppTheme.bentoCard(radius: 24),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.8,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Loading Laboratory Data...',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Synchronizing rooms, workstations, and active sessions.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : KeyedSubtree(
              key: ValueKey('tab-$safeIndex-${user.role.dbValue}'),
              child: navItems[safeIndex].page,
            ),
      bottomNavigationBar: _SquircleBottomNavBar(
        items: navItems,
        selectedIndex: safeIndex,
        isCustodian: user.role == UserRole.custodian,
        onSelected: (idx) => _selectTab(idx, user, state),
      ),
    );
  }

  String _shortRoleLabel(UserRole role) {
    switch (role) {
      case UserRole.student:
        return 'Student';
      case UserRole.custodian:
        return 'Custodian';
      case UserRole.admin:
        return 'Admin';
    }
  }

  List<_RoleNavItem> _buildNavItemsForRole(UserRole role, LabSlotState state) {
    switch (role) {
      case UserRole.student:
        return [
          _RoleNavItem(
            label: 'Labs',
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            page: StudentLabsTab(
              onBookedNavigateToPass: () {
                setState(() => _selectedIndex = 1);
                ref
                    .read(labSlotProvider.notifier)
                    .markStudentBookingPassViewed();
              },
            ),
          ),
          _RoleNavItem(
            label: 'Bookings',
            icon: Icons.calendar_today_outlined,
            selectedIcon: Icons.calendar_today_rounded,
            badgeCount: state.unreadBookingPassCount,
            page: const StudentBookingPassTab(),
          ),
          _RoleNavItem(
            label: 'Support',
            icon: Icons.chat_bubble_outline_rounded,
            selectedIcon: Icons.chat_bubble_outline_rounded,
            badgeCount: state.unreadStudentChatCount,
            page: const StudentHelpDeskChatTab(),
          ),
          const _RoleNavItem(
            label: 'Profile',
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_outline_rounded,
            page: ProfileTab(),
          ),
        ];

      case UserRole.custodian:
        final pendingQueueCount = state.pendingCheckInBookings.length;
        final openTicketsCount = state.maintenanceTickets
            .where((t) => !t.isResolved)
            .length;

        return [
          _RoleNavItem(
            label: 'Check-in',
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            badgeCount: pendingQueueCount,
            page: const CustodianDeskTab(),
          ),
          _RoleNavItem(
            label: 'Maintenance',
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_outlined,
            badgeCount: openTicketsCount,
            page: const CustodianRoomsAndMaintenanceTab(),
          ),
          _RoleNavItem(
            label: 'Inbox',
            icon: Icons.chat_bubble_outline_rounded,
            selectedIcon: Icons.chat_bubble_outline_rounded,
            badgeCount: state.unreadCustodianThreadsCount,
            page: const CustodianHelpDeskInboxTab(),
          ),
          const _RoleNavItem(
            label: 'Profile',
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_outline_rounded,
            page: ProfileTab(),
          ),
        ];

      case UserRole.admin:
        final flaggedStudents = state.users
            .where((u) => u.role == UserRole.student && u.isSuspended)
            .length;
        final openTicketsCount = state.maintenanceTickets
            .where((t) => !t.isResolved)
            .length;
        return [
          _RoleNavItem(
            label: 'Inventory',
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            badgeCount: openTicketsCount,
            page: const AdminInventoryTab(),
          ),
          _RoleNavItem(
            label: 'Users',
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_outline_rounded,
            badgeCount: flaggedStudents,
            page: const AdminRolesAndStrikesTab(),
          ),
          const _RoleNavItem(
            label: 'Reports',
            icon: Icons.calendar_today_outlined,
            selectedIcon: Icons.calendar_today_rounded,
            page: AdminAccreditationReportsTab(),
          ),
          const _RoleNavItem(
            label: 'Profile',
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_outlined,
            page: ProfileTab(),
          ),
        ];
    }
  }
}

class _SquircleBottomNavBar extends StatelessWidget {
  final List<_RoleNavItem> items;
  final int selectedIndex;
  final bool isCustodian;
  final ValueChanged<int> onSelected;

  const _SquircleBottomNavBar({
    required this.items,
    required this.selectedIndex,
    this.isCustodian = false,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppTheme.borderSubtle)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: isPhone ? 66 : 70,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isPhone ? 6 : 24,
              vertical: 6,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (int i = 0; i < items.length; i++)
                  Expanded(
                    child: Align(
                      heightFactor: 1.0,
                      child: _SquircleNavTile(
                        item: items[i],
                        isSelected: i == selectedIndex,
                        isPhone: isPhone,
                        isCustodian: isCustodian,
                        onTap: () => onSelected(i),
                      ),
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

class _SquircleNavTile extends StatelessWidget {
  final _RoleNavItem item;
  final bool isSelected;
  final bool isPhone;
  final bool isCustodian;
  final VoidCallback onTap;

  const _SquircleNavTile({
    required this.item,
    required this.isSelected,
    required this.isPhone,
    this.isCustodian = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = isCustodian
        ? AppTheme.custodianTeal
        : AppTheme.primaryBlue;
    final activeBg = isCustodian
        ? AppTheme.custodianSoft
        : AppTheme.violetSoft;
    final fg = isSelected ? activeColor : AppTheme.textSecondary;

    return InkWell(
      key: Key('nav-tab-${item.label.toLowerCase().replaceAll(' ', '-')}'),
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(minWidth: isPhone ? 56 : 70),
        padding: EdgeInsets.symmetric(
          horizontal: isPhone ? 8 : 14,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: isSelected ? AppTheme.violetBorder : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: item.badgeCount > 0,
              backgroundColor: AppTheme.reservedRed,
              label: Text('${item.badgeCount}'),
              child: Icon(
                isSelected ? item.selectedIcon : item.icon,
                size: 20,
                color: fg,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isPhone ? 10.6 : 11.2,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleNavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  final int badgeCount;

  const _RoleNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
    this.badgeCount = 0,
  });
}

class _ShellNotificationItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _ShellNotificationItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.bgColor,
    required this.onTap,
  });
}
