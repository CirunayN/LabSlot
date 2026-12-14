import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/support_ticket_widgets.dart';

String _formatRelativeTime(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) {
    return '${diff.inHours} ${diff.inHours == 1 ? 'hr' : 'hrs'} ago';
  }
  return formatTicketTimestamp(dt);
}

void _showFlagWorkstationDialog(
  BuildContext context,
  WidgetRef ref,
  List<PcStation> operationalStations,
  List<LabRoom> rooms,
) {
  if (operationalStations.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No operational workstations available to flag.'),
      ),
    );
    return;
  }

  String selectedStationId = operationalStations.first.id;
  String selectedCategory = 'Broken Mouse / Peripheral';
  final notesController = TextEditingController();

  String roomCodeFor(String roomId) {
    for (final r in rooms) {
      if (r.id == roomId) return r.code;
    }
    return 'LAB';
  }

  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: const Text('Flag Defective PC Station'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  key: const Key('custodian-flag-station-dropdown'),
                  initialValue: selectedStationId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select PC Station',
                  ),
                  items: [
                    for (final st in operationalStations)
                      DropdownMenuItem(
                        value: st.id,
                        child: Text(
                          '${roomCodeFor(st.roomId)} • ${st.stationNumber} (${st.status.label})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selectedStationId = v);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Issue Category',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Broken Mouse / Peripheral',
                      child: Text('Broken Mouse / Keyboard Peripheral'),
                    ),
                    DropdownMenuItem(
                      value: 'No Network / Internet',
                      child: Text('No Network / Internet Connection'),
                    ),
                    DropdownMenuItem(
                      value: 'Missing Required IDE / Software',
                      child: Text('Missing Required Coursework IDE'),
                    ),
                    DropdownMenuItem(
                      value: 'Monitor / Boot Failure',
                      child: Text('Monitor Blank / System Boot Failure'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selectedCategory = v);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('custodian-flag-notes-field'),
                  controller: notesController,
                  maxLines: 3,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Defect Description',
                    hintText:
                        'Enter hardware fault details to quarantine this unit...',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('custodian-confirm-flag-button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.warningAmber,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .reportDefectivePcStation(
                    stationId: selectedStationId,
                    issueCategory: selectedCategory,
                    description: notesController.text,
                  );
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
            child: const Text('Quarantine PC'),
          ),
        ],
      ),
    ),
  );
}

class CustodianRoomsAndMaintenanceTab extends ConsumerWidget {
  const CustodianRoomsAndMaintenanceTab({super.key});

  String _roomCodeFor(String roomId, List<LabRoom> rooms, String fallback) {
    for (final r in rooms) {
      if (r.id == roomId) return r.code;
    }
    return fallback;
  }

  bool _isHighPriority(MaintenanceTicket t) {
    final cat = t.issueCategory.toLowerCase();
    return cat.contains('boot') ||
        cat.contains('monitor') ||
        cat.contains('network') ||
        cat.contains('mouse');
  }

  void _showEditRoomNoteDialog(
    BuildContext context,
    WidgetRef ref,
    LabRoom room,
  ) {
    final noteCtrl = TextEditingController(text: room.currentSubjectNote);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${room.code} · Room Note'),
        content: TextField(
          controller: noteCtrl,
          autofocus: true,
          maxLines: 2,
          autofillHints: const [],
          decoration: const InputDecoration(
            labelText: 'Schedule or access note',
            hintText: 'e.g., IT-302 Networking class until 3:00 PM',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.custodianTeal,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .updateRoomAvailability(
                    roomId: room.id,
                    newStatus: room.status,
                    subjectNote: noteCtrl.text.trim().isEmpty
                        ? room.currentSubjectNote
                        : noteCtrl.text.trim(),
                  );
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor: AppTheme.availableGreen,
                ),
              );
            },
            child: const Text('Save note'),
          ),
        ],
      ),
    );
  }

  void _showResolveTicketModal(
    BuildContext context,
    WidgetRef ref,
    MaintenanceTicket ticket,
    String roomCode,
  ) {
    final repairController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${ticket.stationNumber} · Maintenance Ticket'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$roomCode · ${ticket.issueCategory}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.warningAmber,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ticket.description,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Reported by ${ticket.reportedByName} (${_formatRelativeTime(ticket.createdAt)})',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      if (ticket.lastUserName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Last seated user: ${ticket.lastUserName}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('repair-notes-field'),
                  controller: repairController,
                  maxLines: 3,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Technician Repair Notes',
                    hintText:
                        'Describe the repair or replacement done before restoring this PC...',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm-restore-pc-button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.custodianTeal,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .resolveMaintenanceTicket(
                    ticketId: ticket.id,
                    repairNotes: repairController.text,
                  );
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
            child: const Text('Confirm Repair'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);

    final openTickets = state.maintenanceTickets
        .where((t) => !t.isResolved)
        .toList();
    final resolvedTickets = state.maintenanceTickets
        .where((t) => t.isResolved)
        .toList();
    final operationalStations = state.stations
        .where((s) => !s.isDefective && s.status != PcStatus.maintenance)
        .toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        isPhone ? 14 : 20,
        horizontalPad,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header
              const Text(
                'FACILITY OPERATIONS',
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppTheme.primaryBlue,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Rooms & maintenance',
                style: TextStyle(
                  fontSize: isPhone ? 26 : 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Manage room availability and resolve workstation issues.',
                style: TextStyle(
                  fontSize: 13.3,
                  color: AppTheme.textSecondary,
                ),
              ),

              const SizedBox(height: 18),

              // 2. 2-Column KPI Strip (Managed rooms | Open issues)
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: AppTheme.bentoCard(radius: 22),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.custodianSoft,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.grid_view_outlined,
                              color: AppTheme.custodianTeal,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${state.rooms.length}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const Text(
                                  'Managed rooms',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: AppTheme.bentoCard(radius: 22),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.settings_outlined,
                              color: AppTheme.warningAmber,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${openTickets.length}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const Text(
                                  'Open issues',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    color: AppTheme.textMuted,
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

              const SizedBox(height: 24),

              // 3. Room availability Section
              const Text(
                'Room availability',
                style: TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Tap a status to update student access.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 14),

              if (state.rooms.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: const Center(
                    child: Text(
                      'No laboratory rooms added yet. Ask a System Administrator to create rooms in Inventory.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                for (final room in state.rooms)
                  Builder(
                    builder: (_) {
                      final roomStations = state.stationsForRoom(
                        room.id,
                        applyFilters: false,
                      );
                      final freeCount = roomStations
                          .where(
                            (s) =>
                                s.status == PcStatus.available &&
                                !s.isDefective,
                          )
                          .length;
                      final (badgeBg, badgeFg, badgeText) = switch (room.status) {
                        RoomStatus.open => (
                          AppTheme.custodianSoft,
                          AppTheme.custodianTeal,
                          'Open Lab',
                        ),
                        RoomStatus.classInSession => (
                          AppTheme.warningBg,
                          AppTheme.warningAmber,
                          'Class',
                        ),
                        RoomStatus.closed => (
                          AppTheme.maintenanceBg,
                          AppTheme.maintenanceSlate,
                          'Closed',
                        ),
                      };

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: AppTheme.bentoCard(radius: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: AppTheme.custodianSoft,
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: const Icon(
                                    Icons.desktop_windows_outlined,
                                    color: AppTheme.custodianTeal,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${room.code} · ${room.name}',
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
                                        room.buildingFloor,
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
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      fontSize: 10.8,
                                      fontWeight: FontWeight.w800,
                                      color: badgeFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // 3-Button Status Row: Open Lab | Class | Closed
                            Row(
                              children: [
                                for (int idx = 0;
                                    idx < RoomStatus.values.length;
                                    idx++) ...[
                                  if (idx > 0) const SizedBox(width: 8),
                                  Expanded(
                                    child: Builder(
                                      builder: (_) {
                                        final opt = RoomStatus.values[idx];
                                        final selected = room.status == opt;
                                        final shortTitle = switch (opt) {
                                          RoomStatus.open => 'Open Lab',
                                          RoomStatus.classInSession => 'Class',
                                          RoomStatus.closed => 'Closed',
                                        };
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(
                                            13,
                                          ),
                                          onTap: () {
                                            if (selected) return;
                                            final note = opt == RoomStatus.open
                                                ? 'Open Lab for Vacant Period Coding'
                                                : opt ==
                                                      RoomStatus.classInSession
                                                ? 'Scheduled Lecture in Session'
                                                : 'Closed for Scheduled Maintenance';
                                            final res = controller
                                                .updateRoomAvailability(
                                                  roomId: room.id,
                                                  newStatus: opt,
                                                  subjectNote: note,
                                                );
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(res.message),
                                              ),
                                            );
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 150,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 11,
                                              horizontal: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? AppTheme.custodianSoft
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                              border: Border.all(
                                                color: selected
                                                    ? AppTheme.custodianBorder
                                                    : AppTheme.borderSubtle,
                                                width: selected ? 1.4 : 1.0,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                if (selected) ...[
                                                  const Icon(
                                                    Icons.check_rounded,
                                                    size: 14,
                                                    color:
                                                        AppTheme.custodianTeal,
                                                  ),
                                                  const SizedBox(width: 4),
                                                ],
                                                Flexible(
                                                  child: Text(
                                                    shortTitle,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12.2,
                                                      fontWeight: selected
                                                          ? FontWeight.w800
                                                          : FontWeight.w600,
                                                      color: selected
                                                          ? AppTheme
                                                                .custodianTeal
                                                          : AppTheme
                                                                .textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7.5,
                                        height: 7.5,
                                        decoration: BoxDecoration(
                                          color:
                                              room.status == RoomStatus.closed
                                              ? AppTheme.textMuted
                                              : AppTheme.custodianTeal,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: Text(
                                          room.status == RoomStatus.closed
                                              ? 'Access paused'
                                              : '$freeCount stations free',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  key: Key('custodian-room-note-${room.code}'),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => _showEditRoomNoteDialog(
                                    context,
                                    ref,
                                    room,
                                  ),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.edit_outlined,
                                          size: 14,
                                          color: AppTheme.textSecondary,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Add note',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

              const SizedBox(height: 18),

              // 4. Maintenance queue Section
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Maintenance queue',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          openTickets.isEmpty
                              ? 'All workstations are healthy and operational.'
                              : '${openTickets.length} ${openTickets.length == 1 ? 'workstation needs' : 'workstations need'} attention.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    key: const Key('custodian-flag-defect-button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.warningAmber,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    onPressed: () => _showFlagWorkstationDialog(
                      context,
                      ref,
                      operationalStations,
                      state.rooms,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text(
                      'Flag issue',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              if (openTickets.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: const Center(
                    child: Text(
                      'Zero quarantined PCs right now.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                for (final t in openTickets)
                  Builder(
                    builder: (_) {
                      final high = _isHighPriority(t);
                      final rCode = _roomCodeFor(
                        t.roomId,
                        state.rooms,
                        t.roomName,
                      );
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(18),
                        decoration: AppTheme.bentoCard(radius: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.5,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: high
                                    ? AppTheme.reservedBg
                                    : AppTheme.warningBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                high ? 'HIGH' : 'NORMAL',
                                style: TextStyle(
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: high
                                      ? AppTheme.reservedRed
                                      : AppTheme.warningAmber,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${t.stationNumber} · ${t.description}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '$rCode · Reported ${_formatRelativeTime(t.createdAt)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  key: Key('resolve-ticket-${t.id}'),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => _showResolveTicketModal(
                                    context,
                                    ref,
                                    t,
                                    rCode,
                                  ),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Open ticket',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.custodianTeal,
                                          ),
                                        ),
                                        SizedBox(width: 2),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 17,
                                          color: AppTheme.custodianTeal,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

              if (resolvedTickets.isNotEmpty) ...[
                const SizedBox(height: 14),
                ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(
                    'Resolved repair history (${resolvedTickets.length})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  children: [
                    for (final rt in resolvedTickets.take(8))
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: AppTheme.bentoCard(radius: 18),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: AppTheme.custodianTeal,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rt.stationNumber} · ${rt.issueCategory}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  if (rt.repairNotes != null)
                                    Text(
                                      'Repair: ${rt.repairNotes}',
                                      style: const TextStyle(
                                        fontSize: 11.8,
                                        color: AppTheme.textSecondary,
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
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CustodianHelpDeskInboxTab extends ConsumerStatefulWidget {
  const CustodianHelpDeskInboxTab({super.key});

  @override
  ConsumerState<CustodianHelpDeskInboxTab> createState() =>
      _CustodianHelpDeskInboxTabState();
}

class _CustodianHelpDeskInboxTabState
    extends ConsumerState<CustodianHelpDeskInboxTab> {
  final _replyController = TextEditingController();
  final _searchController = TextEditingController();
  String _searchQuery = '';
  int _segmentIndex = 0; // 0 = Active, 1 = History
  SupportTicketTopic? _topicFilter;

  @override
  void dispose() {
    _replyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _sendReply(SupportTicketThread thread) {
    final res = ref
        .read(labSlotProvider.notifier)
        .sendHelpDeskMessage(
          messageText: _replyController.text,
          ticketId: thread.ticketId,
        );
    if (res.success) {
      _replyController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppTheme.reservedRed,
        ),
      );
    }
  }

  bool _matchesFilters(SupportTicketThread thread, List<UserProfile> users) {
    if (_topicFilter != null && thread.topic != _topicFilter) {
      return false;
    }
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    final studentMatches = users.where((u) => u.id == thread.studentId);
    final studentIdNum = studentMatches.isNotEmpty
        ? (studentMatches.first.studentIdNumber ?? '').toLowerCase()
        : '';

    return thread.studentName.toLowerCase().contains(q) ||
        studentIdNum.contains(q) ||
        thread.title.toLowerCase().contains(q) ||
        thread.topic.label.toLowerCase().contains(q) ||
        thread.stationNumber.toLowerCase().contains(q) ||
        thread.roomName.toLowerCase().contains(q) ||
        thread.messages.any((m) => m.message.toLowerCase().contains(q));
  }

  PcStation? _findFlagableStation(
    SupportTicketThread thread,
    List<PcStation> stations,
  ) {
    if (thread.topic != SupportTicketTopic.technicalIssue) return null;
    if (thread.stationNumber == 'Desk Inquiry') return null;
    for (final s in stations) {
      if (s.roomId == thread.roomId &&
          s.stationNumber.toUpperCase() == thread.stationNumber.toUpperCase() &&
          !s.isDefective &&
          s.status != PcStatus.maintenance) {
        return s;
      }
    }
    return null;
  }

  void _showQuickFlagPcDialog(SupportTicketThread thread, PcStation station) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _QuickFlagPcDialog(
        thread: thread,
        station: station,
        parentContext: context,
      ),
    );
  }

  Future<void> _showInboxQuickActionsSheet(LabSlotState state) async {
    final operationalStations = state.stations
        .where((s) => !s.isDefective && s.status != PcStatus.maintenance)
        .toList();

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
                'Support actions',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.build_circle_outlined,
                    color: AppTheme.warningAmber,
                  ),
                ),
                title: const Text(
                  'Flag defective workstation',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Quarantine a reported PC for repair'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showFlagWorkstationDialog(
                    context,
                    ref,
                    operationalStations,
                    state.rooms,
                  );
                },
              ),
              if (SupabaseConfig.isLiveConnected)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.custodianSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.sync_rounded,
                      color: AppTheme.custodianTeal,
                    ),
                  ),
                  title: const Text(
                    'Refresh live support inbox',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Fetch latest student ticket messages'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final res = await ref
                        .read(labSlotProvider.notifier)
                        .syncFromSupabase();
                    if (!mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(res.message)));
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
    final controller = ref.read(labSlotProvider.notifier);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 760;
    final isPhone = screenWidth < 600;

    final activeThreads = state.buildTicketThreads(isResolved: false);
    final historyThreads = state.buildTicketThreads(isResolved: true);
    final allThreads = [...activeThreads, ...historyThreads];

    final segmentThreads = _segmentIndex == 0 ? activeThreads : historyThreads;
    final filteredThreads = segmentThreads
        .where((t) => _matchesFilters(t, state.users))
        .toList();

    SupportTicketThread? selectedThread;
    if (state.selectedInboxTicketId != null) {
      for (final t in allThreads) {
        if (t.ticketId == state.selectedInboxTicketId) {
          selectedThread = t;
          break;
        }
      }
    }

    if (isWide) {
      final displayedThread =
          selectedThread ??
          (filteredThreads.isNotEmpty ? filteredThreads.first : null);
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 390,
                  child: SingleChildScrollView(
                    child: _buildInboxOverviewColumn(
                      state: state,
                      activeThreads: activeThreads,
                      historyThreads: historyThreads,
                      segmentThreads: segmentThreads,
                      filteredThreads: filteredThreads,
                      selectedTicketId: displayedThread?.ticketId,
                      isPhone: false,
                      onSelect: (t) =>
                          controller.selectCustodianTicket(t.ticketId),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: displayedThread != null
                      ? _buildTicketDetailPanel(
                          thread: displayedThread,
                          stations: state.stations,
                          isPhone: false,
                          showBackButton: false,
                        )
                      : _buildEmptyDetailCard(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (selectedThread != null) {
      return Padding(
        padding: EdgeInsets.all(isPhone ? 12 : 16),
        child: _buildTicketDetailPanel(
          thread: selectedThread,
          stations: state.stations,
          isPhone: isPhone,
          showBackButton: true,
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isPhone ? 16 : 24,
        isPhone ? 14 : 20,
        isPhone ? 16 : 24,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _buildInboxOverviewColumn(
            state: state,
            activeThreads: activeThreads,
            historyThreads: historyThreads,
            segmentThreads: segmentThreads,
            filteredThreads: filteredThreads,
            selectedTicketId: null,
            isPhone: isPhone,
            onSelect: (t) => controller.selectCustodianTicket(t.ticketId),
          ),
        ),
      ),
    );
  }

  Widget _buildInboxOverviewColumn({
    required LabSlotState state,
    required List<SupportTicketThread> activeThreads,
    required List<SupportTicketThread> historyThreads,
    required List<SupportTicketThread> segmentThreads,
    required List<SupportTicketThread> filteredThreads,
    required String? selectedTicketId,
    required bool isPhone,
    required ValueChanged<SupportTicketThread> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Header + Teal '+' Action Button
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'STUDENT SUPPORT',
                    style: TextStyle(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Help inbox',
                    style: TextStyle(
                      fontSize: isPhone ? 26 : 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Review questions and resolve active student concerns.',
                    style: TextStyle(
                      fontSize: 13.3,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            InkWell(
              key: const Key('custodian-inbox-plus-button'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => _showInboxQuickActionsSheet(state),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.custodianTeal,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        // 2. Combined Search + Active/History Bento Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.bentoCard(radius: 22),
          child: Column(
            children: [
              TextField(
                key: const Key('custodian-inbox-search-field'),
                controller: _searchController,
                autofillHints: const [],
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search student, topic, or PC...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppTheme.textMuted,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                key: const Key('custodian-inbox-segment-toggle'),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF0F5),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _InboxSegmentButton(
                        buttonKey: const Key('custodian-inbox-active-tab'),
                        icon: Icons.check_rounded,
                        label: 'Active',
                        count: activeThreads.length,
                        selected: _segmentIndex == 0,
                        onTap: () => setState(() => _segmentIndex = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _InboxSegmentButton(
                        buttonKey: const Key('custodian-inbox-history-tab'),
                        icon: Icons.history_rounded,
                        label: 'History',
                        count: historyThreads.length,
                        selected: _segmentIndex == 1,
                        onTap: () => setState(() => _segmentIndex = 1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Topic Filter Pills
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _topicFilterChip(
                key: const Key('custodian-topic-filter-all'),
                label: 'All',
                selected: _topicFilter == null,
                onTap: () => setState(() => _topicFilter = null),
              ),
              for (final topic in SupportTicketTopic.values) ...[
                const SizedBox(width: 8),
                _topicFilterChip(
                  key: Key('custodian-topic-filter-${topic.dbValue}'),
                  label: topic.shortLabel,
                  selected: _topicFilter == topic,
                  onTap: () => setState(() {
                    _topicFilter = _topicFilter == topic ? null : topic;
                  }),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 4. Ticket Cards or Resolved Conversations Empty Card
        if (filteredThreads.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.borderSubtle,
                width: 1.3,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppTheme.custodianSoft,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    _segmentIndex == 1
                        ? Icons.schedule_rounded
                        : Icons.chat_bubble_outline_rounded,
                    color: AppTheme.custodianTeal,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _segmentIndex == 1
                      ? 'Resolved conversations'
                      : 'No active student inquiries',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _searchQuery.isNotEmpty || _topicFilter != null
                      ? 'No tickets match your active search or topic filter.'
                      : (_segmentIndex == 1
                            ? 'Your completed support tickets are safely archived here.'
                            : 'New student support questions appear here in real time.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          )
        else
          for (final thread in filteredThreads)
            _CustodianInboxTicketCard(
              key: Key('custodian-ticket-tile-${thread.ticketId}'),
              thread: thread,
              isSelected: thread.ticketId == selectedTicketId,
              onTap: () => onSelect(thread),
            ),

        const SizedBox(height: 8),

        // 5. Bottom Toggle Pill Button
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _segmentIndex = _segmentIndex == 0 ? 1 : 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: AppTheme.bentoCard(radius: 16, elevated: false),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _segmentIndex == 0
                      ? Icons.schedule_rounded
                      : Icons.mark_chat_unread_outlined,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _segmentIndex == 0
                        ? 'View resolved ticket history'
                        : 'Back to active support tickets',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _topicFilterChip({
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.custodianSoft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.custodianBorder : AppTheme.borderSubtle,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppTheme.custodianTeal : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyDetailCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: AppTheme.bentoCard(radius: 24),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 48, color: AppTheme.borderSubtle),
            SizedBox(height: 12),
            Text(
              'Select a student ticket from the inbox',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Active inquiries and resolved ticket history appear on the left.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketDetailPanel({
    required SupportTicketThread thread,
    required List<PcStation> stations,
    required bool isPhone,
    required bool showBackButton,
  }) {
    final controller = ref.read(labSlotProvider.notifier);
    final flagableStation = _findFlagableStation(thread, stations);

    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showBackButton) ...[
                IconButton(
                  key: const Key('custodian-chat-back-button'),
                  tooltip: 'Back to Inbox',
                  onPressed: () => controller.selectCustodianTicket(null),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ],
              UserInitialAvatar(name: thread.studentName, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      thread.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      thread.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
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
                            '${thread.roomName} • ${thread.stationNumber}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!thread.isResolved)
                OutlinedButton.icon(
                  key: const Key('resolve-chat-thread-button'),
                  onPressed: () {
                    final res = controller.resolveSupportTicket(
                      thread.ticketId,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.message),
                        backgroundColor: AppTheme.availableGreen,
                      ),
                    );
                  },
                  icon: const Icon(
                    Icons.check_circle_outline,
                    size: 17,
                    color: AppTheme.custodianTeal,
                  ),
                  label: const Text('Mark Resolved'),
                )
              else
                OutlinedButton.icon(
                  key: const Key('custodian-reopen-ticket-button'),
                  onPressed: () {
                    final res = controller.reopenSupportTicket(thread.ticketId);
                    setState(() => _segmentIndex = 0);
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(res.message)));
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Reopen Ticket'),
                ),
              if (flagableStation != null)
                OutlinedButton.icon(
                  key: const Key('custodian-ticket-flag-pc-button'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.warningAmber,
                  ),
                  onPressed: () =>
                      _showQuickFlagPcDialog(thread, flagableStation),
                  icon: const Icon(Icons.warning_amber_rounded, size: 17),
                  label: Text('Flag ${flagableStation.stationNumber}'),
                ),
            ],
          ),
          const Divider(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: thread.messages.length,
              itemBuilder: (context, index) {
                final msg = thread.messages[index];
                final isStaff = msg.senderRole != UserRole.student;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: isStaff
                        ? MainAxisAlignment.end
                        : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (!isStaff) ...[
                        UserInitialAvatar(name: msg.senderName, size: 28),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          constraints: const BoxConstraints(maxWidth: 520),
                          decoration: BoxDecoration(
                            color: isStaff
                                ? AppTheme.custodianSoft
                                : AppTheme.cardElevated,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isStaff ? 16 : 4),
                              bottomRight: Radius.circular(isStaff ? 4 : 16),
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
                                      msg.senderName,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isStaff
                                            ? AppTheme.custodianTeal
                                            : AppTheme.primaryBlue,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatTicketTimestamp(msg.createdAt),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                msg.message,
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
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
                color: AppTheme.custodianSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.custodianBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.custodianTeal,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Resolved${thread.resolvedByName != null ? ' by ${thread.resolvedByName}' : ''}${thread.resolvedAt != null ? ' • ${formatTicketTimestamp(thread.resolvedAt!)}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.custodianTeal,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('custodian-chat-reply-field'),
                    controller: _replyController,
                    autofillHints: const [],
                    decoration: InputDecoration(
                      labelText: 'Help Desk Reply',
                      hintText:
                          'Reply to ${thread.studentName} (${thread.stationNumber})...',
                    ),
                    onSubmitted: (_) => _sendReply(thread),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  key: const Key('custodian-chat-reply-button'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.custodianTeal,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _sendReply(thread),
                  icon: const Icon(Icons.reply_rounded, size: 18),
                  label: Text(isPhone ? 'Reply' : 'Send Reply'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _InboxSegmentButton extends StatelessWidget {
  final Key? buttonKey;
  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _InboxSegmentButton({
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppTheme.textSecondary;

    return InkWell(
      key: buttonKey,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.custodianTeal : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15.5, color: fg),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '$label $count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustodianInboxTicketCard extends StatelessWidget {
  final SupportTicketThread thread;
  final bool isSelected;
  final VoidCallback onTap;

  const _CustodianInboxTicketCard({
    super.key,
    required this.thread,
    required this.isSelected,
    required this.onTap,
  });

  String _initials(String name) {
    final parts = name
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
  Widget build(BuildContext context) {
    final latest = thread.latestMessage;
    final displayTime = formatTicketTimestamp(
      thread.isResolved
          ? (thread.resolvedAt ?? thread.lastActivityAt)
          : thread.lastActivityAt,
    );
    final previewPrefix = latest.senderRole != UserRole.student ? 'Staff: ' : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.bentoCard(
            radius: 22,
            backgroundColor: isSelected ? AppTheme.custodianSoft : Colors.white,
            borderColor: isSelected
                ? AppTheme.custodianTeal
                : (thread.isUnread ? AppTheme.custodianBorder : null),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.custodianSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _initials(thread.studentName),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.custodianTeal,
                                ),
                              ),
                            ),
                            if (thread.isUnread)
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: AppTheme.reservedRed,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      thread.studentName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    displayTime,
                                    style: const TextStyle(
                                      fontSize: 10.8,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  TicketTopicPill(
                                    topic: thread.topic,
                                    compact: true,
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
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
                                      horizontal: 8,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: thread.isResolved
                                          ? AppTheme.maintenanceBg
                                          : AppTheme.custodianSoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      thread.isResolved ? 'Resolved' : 'Open',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: thread.isResolved
                                            ? AppTheme.maintenanceSlate
                                            : AppTheme.custodianTeal,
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
                    const SizedBox(height: 10),
                    Text(
                      thread.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$previewPrefix${latest.message}',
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
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickFlagPcDialog extends ConsumerStatefulWidget {
  const _QuickFlagPcDialog({
    required this.thread,
    required this.station,
    required this.parentContext,
  });

  final SupportTicketThread thread;
  final PcStation station;
  final BuildContext parentContext;

  @override
  ConsumerState<_QuickFlagPcDialog> createState() => _QuickFlagPcDialogState();
}

class _QuickFlagPcDialogState extends ConsumerState<_QuickFlagPcDialog> {
  late final TextEditingController _descCtrl;
  String _selectedCategory = 'Broken Mouse / Peripheral';

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(
      text: '${widget.thread.title}: ${widget.thread.firstMessage.message}',
    );
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Quarantine ${widget.station.stationNumber}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Issue Category'),
              items: const [
                DropdownMenuItem(
                  value: 'Broken Mouse / Peripheral',
                  child: Text('Broken Mouse / Keyboard Peripheral'),
                ),
                DropdownMenuItem(
                  value: 'No Network / Internet',
                  child: Text('No Network / Internet Connection'),
                ),
                DropdownMenuItem(
                  value: 'Missing Required IDE / Software',
                  child: Text('Missing Required Coursework IDE'),
                ),
                DropdownMenuItem(
                  value: 'Monitor / Boot Failure',
                  child: Text('Monitor Blank / System Boot Failure'),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => _selectedCategory = v);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              autofillHints: const [],
              decoration: const InputDecoration(
                labelText: 'Defect Description',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.warningAmber,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            final res = ref
                .read(labSlotProvider.notifier)
                .reportDefectivePcStation(
                  stationId: widget.station.id,
                  issueCategory: _selectedCategory,
                  description: _descCtrl.text,
                );
            Navigator.of(context).pop();
            if (widget.parentContext.mounted) {
              ScaffoldMessenger.of(widget.parentContext).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor: res.success
                      ? AppTheme.availableGreen
                      : AppTheme.reservedRed,
                ),
              );
            }
          },
          child: const Text('Quarantine PC'),
        ),
      ],
    );
  }
}
