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
          PopupMenuButton<String>(
            key: const Key('actor-switcher-menu'),
            tooltip: 'Switch Account',
            icon: Container(
              padding: const EdgeInsets.all(7.5),
              decoration: BoxDecoration(
                color: AppTheme.cardElevated,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.switch_account_rounded,
                size: 18,
                color: AppTheme.textPrimary,
              ),
            ),
            onSelected: (userId) {
              setState(() => _selectedIndex = 0);
              controller.switchActiveAccount(userId);
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                enabled: false,
                child: Text(
                  'REGISTERED ACCOUNTS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
              const PopupMenuDivider(),
              ...state.users.map(
                (u) => PopupMenuItem<String>(
                  value: u.id,
                  child: Row(
                    children: [
                      Icon(
                        u.id == user.id
                            ? Icons.radio_button_checked
                            : Icons.person_outline,
                        size: 18,
                        color: _roleColor(u.role),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.fullName,
                              style: TextStyle(
                                fontWeight: u.id == user.id
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              u.role == UserRole.student
                                  ? '${u.role.label} • ID: ${u.studentIdNumber ?? "None"} • Strikes: ${u.strikeCount}/3'
                                  : u.role.label,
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
                ),
              ),
            ],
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
      body: IndexedStack(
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
        final hasActivePass = state.activeBookingForCurrentUser != null;
        return [
          _RoleNavItem(
            label: 'Labs',
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            page: StudentLabsTab(
              onBookedNavigateToPass: () => setState(() => _selectedIndex = 1),
            ),
          ),
          _RoleNavItem(
            label: 'Booking Pass',
            icon: Icons.qr_code_2_outlined,
            selectedIcon: Icons.qr_code_2_rounded,
            badgeCount: hasActivePass ? 1 : 0,
            page: const StudentBookingPassTab(),
          ),
          const _RoleNavItem(
            label: 'Help Chat',
            icon: Icons.support_agent_outlined,
            selectedIcon: Icons.support_agent_rounded,
            page: StudentHelpDeskChatTab(),
          ),
        ];

      case UserRole.custodian:
        final pendingQueueCount = state.pendingCheckInBookings.length;
        final openTicketsCount = state.maintenanceTickets
            .where((t) => !t.isResolved)
            .length;
        final unresolvedThreadsCount = state.chatMessages
            .where((m) => !m.isResolved)
            .map((m) => m.studentId)
            .toSet()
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
            badgeCount: unresolvedThreadsCount,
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
