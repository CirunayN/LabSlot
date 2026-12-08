import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/admin/presentation/admin_inventory_and_roles_tabs.dart';
import '../../features/admin/presentation/admin_reports_tab.dart';
import '../../features/custodian/presentation/custodian_desk_tab.dart';
import '../../features/custodian/presentation/custodian_operations_tabs.dart';
import '../../features/student/presentation/student_labs_tab.dart';
import '../../features/student/presentation/student_pass_and_chat_tabs.dart';
import '../models/labslot_models.dart';
import '../providers/labslot_controller.dart';
import '../theme/app_theme.dart';

class LabSlotShell extends ConsumerStatefulWidget {
  const LabSlotShell({super.key});

  @override
  ConsumerState<LabSlotShell> createState() => _LabSlotShellState();
}

class _LabSlotShellState extends ConsumerState<LabSlotShell> {
  int _selectedIndex = 0;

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
    final roleAccent = _roleColor(user.role);
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return Scaffold(
      backgroundColor: AppTheme.surfaceSlate,
      appBar: AppBar(
        toolbarHeight: isPhone ? 58 : 64,
        titleSpacing: isPhone ? 14 : 18,
        backgroundColor: Colors.white,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppTheme.borderSubtle),
        ),
        title: Row(
          children: [
            Container(
              width: isPhone ? 34 : 38,
              height: isPhone ? 34 : 38,
              decoration: BoxDecoration(
                color: roleAccent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: roleAccent.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                Icons.grid_view_rounded,
                color: Colors.white,
                size: isPhone ? 18 : 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'LabSlot',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17.5,
                letterSpacing: -0.4,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: roleAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _shortRoleLabel(user.role),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: roleAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('sync-data-button'),
            tooltip: 'Refresh Live Data',
            onPressed: state.isSyncing
                ? null
                : () async {
                    final res = await controller.syncFromSupabase();
                    if (!context.mounted) return;
                    if (!res.success) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          backgroundColor: AppTheme.reservedRed,
                        ),
                      );
                    }
                  },
            icon: Container(
              padding: const EdgeInsets.all(7.5),
              decoration: BoxDecoration(
                color: AppTheme.cardElevated,
                borderRadius: BorderRadius.circular(11),
              ),
              child: state.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: AppTheme.textPrimary,
                    ),
            ),
          ),
          IconButton(
            key: const Key('sign-out-button'),
            tooltip: 'Sign Out',
            onPressed: () {
              setState(() => _selectedIndex = 0);
              controller.signOut();
            },
            icon: Container(
              padding: const EdgeInsets.all(7.5),
              decoration: BoxDecoration(
                color: AppTheme.reservedBg,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.logout_rounded,
                size: 18,
                color: AppTheme.reservedRed,
              ),
            ),
          ),
          const SizedBox(width: 6),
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
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.8,
                          color: roleAccent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Loading Laboratory Data...',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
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
          : IndexedStack(
              index: safeIndex,
              children: navItems.map((item) => item.page).toList(),
            ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: AppTheme.borderSubtle)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          height: isPhone ? 64 : 68,
          selectedIndex: safeIndex,
          onDestinationSelected: (idx) {
            ScaffoldMessenger.of(context).clearSnackBars();
            setState(() => _selectedIndex = idx);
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
          },
          destinations: navItems
              .map(
                (item) => NavigationDestination(
                  icon: Badge(
                    isLabelVisible: item.badgeCount > 0,
                    backgroundColor: AppTheme.reservedRed,
                    label: Text('${item.badgeCount}'),
                    child: Icon(item.icon),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: item.badgeCount > 0,
                    backgroundColor: AppTheme.reservedRed,
                    label: Text('${item.badgeCount}'),
                    child: Icon(item.selectedIcon, color: roleAccent),
                  ),
                  label: item.label,
                ),
              )
              .toList(),
        ),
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
                ref.read(labSlotProvider.notifier).markStudentBookingPassViewed();
              },
            ),
          ),
          _RoleNavItem(
            label: 'Booking Pass',
            icon: Icons.qr_code_2_outlined,
            selectedIcon: Icons.qr_code_2_rounded,
            badgeCount: state.unreadBookingPassCount,
            page: const StudentBookingPassTab(),
          ),
          _RoleNavItem(
            label: 'Help Chat',
            icon: Icons.support_agent_outlined,
            selectedIcon: Icons.support_agent_rounded,
            badgeCount: state.unreadStudentChatCount,
            page: const StudentHelpDeskChatTab(),
          ),
        ];

      case UserRole.custodian:
        final pendingQueueCount = state.pendingCheckInBookings.length;
        final openTicketsCount = state.maintenanceTickets
            .where((t) => !t.isResolved)
            .length;

        return [
          _RoleNavItem(
            label: 'Check-In',
            icon: Icons.qr_code_scanner_outlined,
            selectedIcon: Icons.qr_code_scanner_rounded,
            badgeCount: pendingQueueCount,
            page: const CustodianDeskTab(),
          ),
          _RoleNavItem(
            label: 'Maintenance',
            icon: Icons.build_circle_outlined,
            selectedIcon: Icons.build_circle_rounded,
            badgeCount: openTicketsCount,
            page: const CustodianRoomsAndMaintenanceTab(),
          ),
          _RoleNavItem(
            label: 'Help Inbox',
            icon: Icons.forum_outlined,
            selectedIcon: Icons.forum_rounded,
            badgeCount: state.unreadCustodianThreadsCount,
            page: const CustodianHelpDeskInboxTab(),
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
            label: 'Lab Inventory',
            icon: Icons.dns_outlined,
            selectedIcon: Icons.dns_rounded,
            badgeCount: openTicketsCount,
            page: const AdminInventoryTab(),
          ),
          _RoleNavItem(
            label: 'Users',
            icon: Icons.admin_panel_settings_outlined,
            selectedIcon: Icons.admin_panel_settings_rounded,
            badgeCount: flaggedStudents,
            page: const AdminRolesAndStrikesTab(),
          ),
          const _RoleNavItem(
            label: 'Reports',
            icon: Icons.analytics_outlined,
            selectedIcon: Icons.analytics_rounded,
            page: AdminAccreditationReportsTab(),
          ),
        ];
    }
  }

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.student:
        return AppTheme.primaryBlue;
      case UserRole.custodian:
        return AppTheme.accentTeal;
      case UserRole.admin:
        return AppTheme.primaryIndigo;
    }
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
