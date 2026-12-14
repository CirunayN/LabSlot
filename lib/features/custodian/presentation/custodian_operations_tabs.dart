import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/support_ticket_widgets.dart';

class CustodianRoomsAndMaintenanceTab extends ConsumerWidget {
  const CustodianRoomsAndMaintenanceTab({super.key});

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

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: EdgeInsets.all(isPhone ? 18 : 22),
            decoration: AppTheme.bentoCard(radius: 22),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.violetSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.build_circle_outlined,
                    color: AppTheme.primaryBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Laboratory Room Availability',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${state.rooms.length} Rooms · ${operationalStations.length} Operational PCs · ${openTickets.length} In Repair',
                        style: const TextStyle(
                          fontSize: 12.3,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Text(
            'Switch room state between Open Lab, Class in Session, and Closed. Pending walk-in bookings are automatically cancelled without penalty if a room closes.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),

          if (state.rooms.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.bentoCard(radius: 20),
              child: const Center(
                child: Text(
                  'No laboratory rooms added yet. Ask a System Administrator to create rooms in Lab Inventory.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            for (final room in state.rooms)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.bentoCard(radius: 20),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${room.code} - ${room.name}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${room.buildingFloor} • Note: ${room.currentSubjectNote}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (isPhone)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final statusOption in RoomStatus.values)
                                ChoiceChip(
                                  label: Text(statusOption.label),
                                  selected: room.status == statusOption,
                                  onSelected: (selected) {
                                    if (!selected) return;
                                    final note = statusOption == RoomStatus.open
                                        ? 'Open Lab for Vacant Period Coding'
                                        : statusOption ==
                                              RoomStatus.classInSession
                                        ? 'Scheduled Lecture in Session'
                                        : 'Closed for Scheduled Maintenance';
                                    final res = controller
                                        .updateRoomAvailability(
                                          roomId: room.id,
                                          newStatus: statusOption,
                                          subjectNote: note,
                                        );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res.message)),
                                    );
                                  },
                                ),
                            ],
                          )
                        else
                          SegmentedButton<RoomStatus>(
                            segments: const [
                              ButtonSegment(
                                value: RoomStatus.open,
                                label: Text(
                                  'Open Lab',
                                  style: TextStyle(fontSize: 12),
                                ),
                                icon: Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                ),
                              ),
                              ButtonSegment(
                                value: RoomStatus.classInSession,
                                label: Text(
                                  'Class in Session',
                                  style: TextStyle(fontSize: 12),
                                ),
                                icon: Icon(Icons.school_outlined, size: 16),
                              ),
                              ButtonSegment(
                                value: RoomStatus.closed,
                                label: Text(
                                  'Closed',
                                  style: TextStyle(fontSize: 12),
                                ),
                                icon: Icon(Icons.lock_outline, size: 16),
                              ),
                            ],
                            selected: {room.status},
                            onSelectionChanged: (selection) {
                              final chosen = selection.first;
                              final note = chosen == RoomStatus.open
                                  ? 'Open Lab for Vacant Period Coding'
                                  : chosen == RoomStatus.classInSession
                                  ? 'Scheduled Lecture in Session'
                                  : 'Closed for Scheduled Maintenance';
                              final res = controller.updateRoomAvailability(
                                roomId: room.id,
                                newStatus: chosen,
                                subjectNote: note,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                          ),
                        OutlinedButton.icon(
                          key: Key('edit-room-note-${room.id}'),
                          onPressed: () =>
                              _showCustomNoteDialog(context, ref, room),
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: const Text('Edit Note'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

          const SizedBox(height: 26),

          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Maintenance Queue (${openTickets.length} Quarantined)',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tracks Last Logged Station User for accountability. Flag faulty units or log repair notes to restore them.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                key: const Key('custodian-flag-defect-button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.warningAmber,
                  foregroundColor: Colors.white,
                ),
                onPressed: operationalStations.isEmpty
                    ? null
                    : () => _showFlagDefectDialog(
                        context,
                        ref,
                        state.rooms,
                        operationalStations,
                      ),
                icon: const Icon(Icons.report_problem_outlined, size: 18),
                label: const Text('Flag Defective PC'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (openTickets.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.bentoCard(radius: 20),
              child: const Center(
                child: Text(
                  'All workstations are operational. Zero unresolved maintenance tickets.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            for (final ticket in openTickets)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: AppTheme.bentoCard(
                  borderColor: AppTheme.warningAmber.withValues(alpha: 0.45),
                  radius: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${ticket.roomName} • ${ticket.stationNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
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
                            ticket.issueCategory,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.warningAmber,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Issue Details: ${ticket.description}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Reported by: ${ticket.reportedByName}  •  Last Logged Station User: ${ticket.lastUserName ?? "N/A"}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton.icon(
                        key: Key('resolve-ticket-${ticket.id}'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.availableGreen,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () =>
                            _showResolveDialog(context, ref, ticket),
                        icon: const Icon(Icons.build_circle_outlined),
                        label: const Text('Resolve Ticket'),
                      ),
                    ),
                  ],
                ),
              ),

          if (resolvedTickets.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Recently Resolved Maintenance Logs',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            for (final t in resolvedTickets)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: AppTheme.bentoCard(radius: 18),
                child: ListTile(
                  leading: const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.availableGreen,
                  ),
                  title: Text(
                    '${t.roomName} • ${t.stationNumber} (${t.issueCategory})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      fontSize: 13.5,
                    ),
                  ),
                  subtitle: Text(
                    'Repair Note: ${t.repairNotes ?? "Repaired"} • By ${t.resolvedByName ?? "Custodian"}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _showCustomNoteDialog(
    BuildContext context,
    WidgetRef ref,
    LabRoom room,
  ) {
    final noteController = TextEditingController(text: room.currentSubjectNote);
    RoomStatus selectedStatus = room.status;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Update ${room.code} Status Note'),
          content: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<RoomStatus>(
                    initialValue: selectedStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Room Status'),
                    items: [
                      for (final s in RoomStatus.values)
                        DropdownMenuItem(value: s, child: Text(s.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedStatus = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'Custom Room Note',
                      hintText: 'Enter subject, class, or maintenance note (e.g., IT-302 Make-up Class)',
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
              onPressed: () {
                final res = ref
                    .read(labSlotProvider.notifier)
                    .updateRoomAvailability(
                      roomId: room.id,
                      newStatus: selectedStatus,
                      subjectNote: noteController.text,
                    );
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(res.message)));
              },
              child: const Text('Save Room Status'),
            ),
          ],
        ),
      ),
    );
  }

  void _showFlagDefectDialog(
    BuildContext context,
    WidgetRef ref,
    List<LabRoom> rooms,
    List<PcStation> operationalStations,
  ) {
    String selectedStationId = operationalStations.first.id;
    String selectedCategory = 'Broken Mouse / Peripheral';
    final notesController = TextEditingController();

    String roomCodeFor(String roomId) {
      final match = rooms.where((r) => r.id == roomId);
      return match.isNotEmpty ? match.first.code : 'LAB';
    }

    showDialog(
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
                      hintText: 'Enter hardware fault details to quarantine this unit...',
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

  void _showResolveDialog(
    BuildContext context,
    WidgetRef ref,
    MaintenanceTicket ticket,
  ) {
    final repairController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Restore ${ticket.stationNumber} to Available'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: TextField(
              key: const Key('repair-notes-field'),
              controller: repairController,
              maxLines: 3,
              autofillHints: const [],
              decoration: const InputDecoration(
                labelText: 'Technician Repair Notes',
                hintText: 'Describe the repair or replacement done before restoring this PC...',
              ),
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 720;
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
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Row(
              children: [
                SizedBox(
                  width: 360,
                  child: _buildMessengerListPanel(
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
                const SizedBox(width: 14),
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

    // Mobile Messenger Flow: Inbox List -> Ticket Conversation View
    return Padding(
      padding: EdgeInsets.all(isPhone ? 12 : 16),
      child: selectedThread != null
          ? _buildTicketDetailPanel(
              thread: selectedThread,
              stations: state.stations,
              isPhone: isPhone,
              showBackButton: true,
            )
          : _buildMessengerListPanel(
              activeThreads: activeThreads,
              historyThreads: historyThreads,
              segmentThreads: segmentThreads,
              filteredThreads: filteredThreads,
              selectedTicketId: null,
              isPhone: isPhone,
              onSelect: (t) => controller.selectCustodianTicket(t.ticketId),
            ),
    );
  }

  Widget _buildMessengerListPanel({
    required List<SupportTicketThread> activeThreads,
    required List<SupportTicketThread> historyThreads,
    required List<SupportTicketThread> segmentThreads,
    required List<SupportTicketThread> filteredThreads,
    required String? selectedTicketId,
    required bool isPhone,
    required ValueChanged<SupportTicketThread> onSelect,
  }) {
    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Bar (matching sketched Messenger layout)
          TextField(
            key: const Key('custodian-inbox-search-field'),
            controller: _searchController,
            autofillHints: const [],
            decoration: InputDecoration(
              hintText: 'Search student, topic, PC, or message...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.primaryBlue,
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
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
          ),
          const SizedBox(height: 12),

          // Active vs Full Resolved History switcher
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const Key('custodian-inbox-segment-toggle'),
              segments: [
                ButtonSegment<int>(
                  value: 0,
                  icon: const Icon(Icons.inbox_rounded, size: 16),
                  label: Text('Active (${activeThreads.length})'),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: const Icon(Icons.history_rounded, size: 16),
                  label: Text('History (${historyThreads.length})'),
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
          const SizedBox(height: 10),

          // Problem Category Filter Strip
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _topicFilterChip(
                  key: const Key('custodian-topic-filter-all'),
                  label: 'All (${segmentThreads.length})',
                  selected: _topicFilter == null,
                  color: AppTheme.primaryBlue,
                  onTap: () => setState(() => _topicFilter = null),
                ),
                for (final topic in SupportTicketTopic.values) ...[
                  const SizedBox(width: 6),
                  Builder(
                    builder: (_) {
                      final count = segmentThreads
                          .where((t) => t.topic == topic)
                          .length;
                      return _topicFilterChip(
                        key: Key('custodian-topic-filter-${topic.dbValue}'),
                        label: count > 0
                            ? '${topic.shortLabel} ($count)'
                            : topic.shortLabel,
                        selected: _topicFilter == topic,
                        color: ticketTopicColor(topic),
                        onTap: () => setState(() {
                          _topicFilter = _topicFilter == topic ? null : topic;
                        }),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Messenger Ticket List
          Expanded(
            child: filteredThreads.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _segmentIndex == 0
                                ? Icons.mark_chat_read_outlined
                                : Icons.history_toggle_off_rounded,
                            size: 42,
                            color: AppTheme.borderSubtle,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _searchQuery.isNotEmpty || _topicFilter != null
                                ? 'No tickets match your current search or problem filter.'
                                : (_segmentIndex == 0
                                      ? 'No active student support tickets right now.'
                                      : 'No resolved support tickets in history yet.'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: filteredThreads.length,
                    itemBuilder: (context, idx) {
                      final thread = filteredThreads[idx];
                      return SupportTicketListTile(
                        key: Key('custodian-ticket-tile-${thread.ticketId}'),
                        thread: thread,
                        isSelected: thread.ticketId == selectedTicketId,
                        showStudentHeader: true,
                        onTap: () => onSelect(thread),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _topicFilterChip({
    Key? key,
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? color : AppTheme.borderSubtle),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? color : AppTheme.textSecondary,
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
                    color: AppTheme.availableGreen,
                  ),
                  label: const Text('Mark Resolved'),
                )
              else
                OutlinedButton.icon(
                  key: const Key('custodian-reopen-ticket-button'),
                  onPressed: () {
                    final res = controller.reopenSupportTicket(thread.ticketId);
                    setState(() => _segmentIndex = 0);
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(res.message)));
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
                                ? AppTheme.availableBg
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
                                            ? AppTheme.availableGreen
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
