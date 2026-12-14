import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class AdminInventoryTab extends ConsumerStatefulWidget {
  const AdminInventoryTab({super.key});

  @override
  ConsumerState<AdminInventoryTab> createState() => _AdminInventoryTabState();
}

class _AdminInventoryTabState extends ConsumerState<AdminInventoryTab> {
  final _roomCodeController = TextEditingController();
  final _roomNameController = TextEditingController();
  final _roomFloorController = TextEditingController();
  final _roomCapacityController = TextEditingController();

  final _pcNumberController = TextEditingController();
  final _pcCpuController = TextEditingController();
  final _pcGpuController = TextEditingController();
  int _selectedRamGb = 32;
  final Set<String> _selectedSoftware = {
    'Flutter',
    'Android Studio',
    'VS Code',
  };

  @override
  void dispose() {
    _roomCodeController.dispose();
    _roomNameController.dispose();
    _roomFloorController.dispose();
    _roomCapacityController.dispose();
    _pcNumberController.dispose();
    _pcCpuController.dispose();
    _pcGpuController.dispose();
    super.dispose();
  }

  void _loadPcIntoProfiler(PcStation station) {
    setState(() {
      _pcNumberController.text = station.stationNumber;
      _pcCpuController.text = station.cpu;
      _pcGpuController.text = station.gpu;
      _selectedRamGb = [16, 32, 64].contains(station.ramGb)
          ? station.ramGb
          : 32;
      _selectedSoftware
        ..clear()
        ..addAll(station.installedSoftware);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Loaded ${station.stationNumber} into PC Workstation Profiler for editing.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showEditRoomDialog(LabRoom room) {
    final codeCtrl = TextEditingController(text: room.code);
    final nameCtrl = TextEditingController(text: room.name);
    final floorCtrl = TextEditingController(text: room.buildingFloor);
    final openCtrl = TextEditingController(text: room.openTime);
    final closeCtrl = TextEditingController(text: room.closeTime);
    final noteCtrl = TextEditingController(text: room.currentSubjectNote);
    RoomStatus selectedStatus = room.status;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Edit ${room.code}'),
          content: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('admin-edit-room-code-field'),
                    controller: codeCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(labelText: 'Room Code'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin-edit-room-name-field'),
                    controller: nameCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(labelText: 'Room Title'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('admin-edit-room-floor-field'),
                    controller: floorCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'Building Location',
                    ),
                  ),
                  const SizedBox(height: 12),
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: openCtrl,
                          autofillHints: const [],
                          decoration: const InputDecoration(
                            labelText: 'Open Time',
                            hintText: '07:30',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: closeCtrl,
                          autofillHints: const [],
                          decoration: const InputDecoration(
                            labelText: 'Close Time',
                            hintText: '19:00',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'Schedule / Status Note',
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
              key: const Key('admin-save-room-edit-button'),
              onPressed: () {
                final res = ref
                    .read(labSlotProvider.notifier)
                    .updateLabRoom(
                      roomId: room.id,
                      code: codeCtrl.text,
                      name: nameCtrl.text,
                      buildingFloor: floorCtrl.text,
                      status: selectedStatus,
                      openTime: openCtrl.text,
                      closeTime: closeCtrl.text,
                      currentSubjectNote: noteCtrl.text,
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
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteRoom(LabRoom room) {
    final stationCount = ref
        .read(labSlotProvider)
        .stations
        .where((s) => s.roomId == room.id)
        .length;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${room.code}?'),
        content: Text(
          'This will permanently remove "${room.name}" and its $stationCount PC station(s) and records. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm-delete-room-button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.reservedRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .deleteLabRoom(room.id);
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
            child: const Text('Remove Lab'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteStation(PcStation station) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${station.stationNumber}?'),
        content: Text(
          'Are you sure you want to delete workstation ${station.stationNumber} from this laboratory?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('confirm-delete-pc-button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.reservedRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final res = ref
                  .read(labSlotProvider.notifier)
                  .deletePcStation(station.id);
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
            child: const Text('Remove PC'),
          ),
        ],
      ),
    );
  }

  void _showResolveTicketDialog(MaintenanceTicket ticket) {
    final repairController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Restore ${ticket.stationNumber}'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ticket.roomName} • ${ticket.issueCategory}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: repairController,
                  maxLines: 3,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Repair / Resolution Notes',
                    hintText: 'Describe repair or action taken...',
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
            child: const Text('Restore PC'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final selectedRoom = state.selectedRoom;
    final openTickets = state.maintenanceTickets
        .where((t) => !t.isResolved)
        .toList();
    final selectedRoomStations = selectedRoom == null
        ? const <PcStation>[]
        : state.stationsForRoom(selectedRoom.id, applyFilters: false);
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final timeFmt = DateFormat('MMM d, h:mm a');

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Admin Overview Hero Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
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
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.dns_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Campus Lab & Hardware Inventory',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${state.rooms.length} Laboratories  •  ${state.stations.length} PC Stations  •  ${openTickets.length} Flagged',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.86),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Alert Section: Flagged / Quarantined PCs (visible immediately to Admin)
          if (openTickets.isNotEmpty) ...[
            Container(
              key: const Key('admin-flagged-pcs-panel'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 18),
              padding: EdgeInsets.all(isPhone ? 14 : 18),
              decoration: AppTheme.bentoCard(
                borderColor: AppTheme.warningAmber.withValues(alpha: 0.6),
                backgroundColor: AppTheme.warningBg.withValues(alpha: 0.5),
                radius: 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: AppTheme.warningAmber,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Flagged / Quarantined PCs (${openTickets.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final ticket in openTickets)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: AppTheme.bentoCard(
                        borderColor: AppTheme.warningAmber.withValues(
                          alpha: 0.35,
                        ),
                        radius: 14,
                        elevated: false,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${ticket.roomName} • ${ticket.stationNumber}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  ticket.issueCategory,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.warningAmber,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ticket.description,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Flagged by ${ticket.reportedByName} • Last user: ${ticket.lastUserName ?? "N/A"} • ${timeFmt.format(ticket.createdAt)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    controller.selectRoom(ticket.roomId),
                                icon: const Icon(
                                  Icons.visibility_outlined,
                                  size: 16,
                                ),
                                label: const Text('Inspect Lab'),
                              ),
                              ElevatedButton.icon(
                                key: Key('admin-restore-ticket-${ticket.id}'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.availableGreen,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _showResolveTicketDialog(ticket),
                                icon: const Icon(
                                  Icons.build_circle_outlined,
                                  size: 16,
                                ),
                                label: const Text('Resolve & Restore'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          // Section 1: Manage Configured Laboratory Rooms (View, Select, Edit, Remove)
          Text(
            'Configured Laboratories (${state.rooms.length})',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Tap a lab to inspect, edit specs, or remove workstations',
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 10),
          if (state.rooms.isEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.bentoCard(radius: 18),
              child: const Center(
                child: Text(
                  'No laboratory rooms configured yet. Create your first lab room below.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else ...[
            for (final room in state.rooms)
              _buildAdminRoomCard(
                room: room,
                isSelected: selectedRoom?.id == room.id,
                roomStations: state.stationsForRoom(
                  room.id,
                  applyFilters: false,
                ),
                onSelect: () => controller.selectRoom(room.id),
                onEdit: () => _showEditRoomDialog(room),
                onDelete: () => _confirmDeleteRoom(room),
              ),
            const SizedBox(height: 8),
          ],

          // Section 2: View, Edit & Remove Workstations Inside Selected Lab
          if (selectedRoom != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 20),
              padding: EdgeInsets.all(isPhone ? 15 : 20),
              decoration: AppTheme.bentoCard(radius: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.desktop_windows_rounded,
                        color: AppTheme.primaryBlue,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${selectedRoom.code} Workstations (${selectedRoomStations.length} PCs)',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${selectedRoom.name} • Tap Edit to load specs into the Profiler below, or Remove to delete a unit.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (selectedRoomStations.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No PC workstations left in this lab. Add one using PC Workstation Profiler below.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: isPhone ? 360 : 300,
                        mainAxisExtent: isPhone ? 132 : 126,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: selectedRoomStations.length,
                      itemBuilder: (context, index) {
                        final pc = selectedRoomStations[index];
                        return _buildAdminPcTile(pc);
                      },
                    ),
                ],
              ),
            ),
          ],

          // Section 3: Add Lab Form & PC Workstation Profiler Form
          Wrap(
            spacing: 20,
            runSpacing: 20,
            children: [
              // Panel 1: Create New Laboratory Room
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isPhone ? double.infinity : 460,
                ),
                child: Container(
                  padding: EdgeInsets.all(isPhone ? 16 : 22),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.add_business_rounded,
                            color: AppTheme.primaryBlue,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Add Campus Laboratory Room',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              key: const Key('admin-room-code-field'),
                              controller: _roomCodeController,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'Room Code',
                                hintText: 'e.g., COMLAB-1',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              key: const Key('admin-room-capacity-field'),
                              controller: _roomCapacityController,
                              keyboardType: TextInputType.number,
                              autofillHints: const [],
                              decoration: const InputDecoration(
                                labelText: 'PC Capacity',
                                hintText: '1-60',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('admin-room-name-field'),
                        controller: _roomNameController,
                        autofillHints: const [],
                        decoration: const InputDecoration(
                          labelText: 'Room Title',
                          hintText:
                              'Enter room name (e.g., ComLab 1 - Programming Lab)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _roomFloorController,
                        autofillHints: const [],
                        decoration: const InputDecoration(
                          labelText: 'Building Location',
                          hintText:
                              'Enter floor and building (e.g., 3rd Floor, IT Building)',
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          key: const Key('admin-create-room-button'),
                          onPressed: () {
                            final cap =
                                int.tryParse(
                                  _roomCapacityController.text.trim(),
                                ) ??
                                0;
                            final res = controller.addLabRoom(
                              code: _roomCodeController.text,
                              name: _roomNameController.text,
                              buildingFloor: _roomFloorController.text,
                              initialStationsCount: cap,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(res.message),
                                backgroundColor: res.success
                                    ? AppTheme.availableGreen
                                    : AppTheme.reservedRed,
                              ),
                            );
                            if (res.success) {
                              _roomCodeController.clear();
                              _roomNameController.clear();
                              _roomFloorController.clear();
                              _roomCapacityController.clear();
                            }
                          },
                          icon: const Icon(Icons.add_business_rounded),
                          label: const Text('Create Laboratory Room'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Panel 2: PC Inventory & Toolchain Profiler
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isPhone ? double.infinity : 480,
                ),
                child: Container(
                  padding: EdgeInsets.all(isPhone ? 16 : 22),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.memory_rounded,
                            color: AppTheme.primaryIndigo,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'PC Workstation Profiler',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (_pcNumberController.text.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _pcNumberController.clear();
                                  _pcCpuController.clear();
                                  _pcGpuController.clear();
                                  _selectedRamGb = 32;
                                });
                              },
                              child: const Text('Clear'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (selectedRoom == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'Create a laboratory room first before configuring PC stations.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        )
                      else ...[
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<String>(
                                key: ValueKey('inv-room-${selectedRoom.id}'),
                                initialValue: selectedRoom.id,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Target Laboratory',
                                ),
                                items: [
                                  for (final r in state.rooms)
                                    DropdownMenuItem(
                                      value: r.id,
                                      child: Text(
                                        r.code,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) controller.selectRoom(v);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                key: const Key('admin-pc-number-field'),
                                controller: _pcNumberController,
                                autofillHints: const [],
                                decoration: const InputDecoration(
                                  labelText: 'Station ID',
                                  hintText: 'PC-13',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _pcCpuController,
                                autofillHints: const [],
                                decoration: const InputDecoration(
                                  labelText: 'CPU Model',
                                  hintText: 'Core i7-13700',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: DropdownButtonFormField<int>(
                                initialValue: _selectedRamGb,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'RAM',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 16,
                                    child: Text('16 GB'),
                                  ),
                                  DropdownMenuItem(
                                    value: 32,
                                    child: Text('32 GB'),
                                  ),
                                  DropdownMenuItem(
                                    value: 64,
                                    child: Text('64 GB'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedRamGb = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _pcGpuController,
                          autofillHints: const [],
                          decoration: const InputDecoration(
                            labelText: 'GPU Specification',
                            hintText:
                                'Enter GPU model (e.g., NVIDIA RTX 3060 12GB)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final tag in LabSlotController.allSoftwareTags)
                              FilterChip(
                                label: Text(
                                  tag,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: _selectedSoftware.contains(tag),
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedSoftware.add(tag);
                                    } else {
                                      _selectedSoftware.remove(tag);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const Key('admin-save-pc-button'),
                            onPressed: () {
                              final res = controller.addOrUpdatePcStation(
                                roomId: selectedRoom.id,
                                stationNumber: _pcNumberController.text,
                                cpu: _pcCpuController.text,
                                ramGb: _selectedRamGb,
                                gpu: _pcGpuController.text,
                                installedSoftware: _selectedSoftware.toList(),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(res.message),
                                  backgroundColor: res.success
                                      ? AppTheme.availableGreen
                                      : AppTheme.reservedRed,
                                ),
                              );
                              if (res.success) {
                                _pcNumberController.clear();
                                _pcCpuController.clear();
                                _pcGpuController.clear();
                              }
                            },
                            icon: const Icon(Icons.save_rounded),
                            label: const Text('Save Workstation Specs'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdminRoomCard({
    required LabRoom room,
    required bool isSelected,
    required List<PcStation> roomStations,
    required VoidCallback onSelect,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    final freeCount = roomStations
        .where((s) => s.status == PcStatus.available)
        .length;
    final flaggedCount = roomStations
        .where((s) => s.isDefective || s.status == PcStatus.maintenance)
        .length;
    final statusColor = room.status == RoomStatus.open
        ? AppTheme.availableGreen
        : room.status == RoomStatus.classInSession
        ? AppTheme.warningAmber
        : AppTheme.maintenanceSlate;
    final statusBg = room.status == RoomStatus.open
        ? AppTheme.availableBg
        : room.status == RoomStatus.classInSession
        ? AppTheme.warningBg
        : AppTheme.maintenanceBg;

    return InkWell(
      key: Key('admin-room-tile-${room.code}'),
      borderRadius: BorderRadius.circular(18),
      onTap: onSelect,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: AppTheme.bentoCard(
          backgroundColor: isSelected ? AppTheme.violetSoft : Colors.white,
          borderColor: isSelected ? AppTheme.primaryBlue : null,
          radius: 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${room.code} • ${room.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    room.status.label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${room.buildingFloor} • ${room.openTime}–${room.closeTime} • ${roomStations.length} PCs ($freeCount free${flaggedCount > 0 ? ', $flaggedCount flagged' : ''})',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: onSelect,
                  icon: Icon(
                    isSelected ? Icons.visibility : Icons.visibility_outlined,
                    size: 16,
                  ),
                  label: Text(isSelected ? 'Viewing PCs' : 'View PCs'),
                ),
                OutlinedButton.icon(
                  key: Key('admin-edit-room-${room.code}'),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit Lab'),
                ),
                OutlinedButton.icon(
                  key: Key('admin-delete-room-${room.code}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.reservedRed,
                  ),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Remove'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminPcTile(PcStation pc) {
    final Color statusColor;
    final Color statusBg;
    switch (pc.status) {
      case PcStatus.available:
        statusColor = AppTheme.availableGreen;
        statusBg = AppTheme.availableBg;
      case PcStatus.reserved:
        statusColor = AppTheme.warningAmber;
        statusBg = AppTheme.warningBg;
      case PcStatus.occupied:
        statusColor = AppTheme.reservedRed;
        statusBg = AppTheme.reservedBg;
      case PcStatus.maintenance:
        statusColor = AppTheme.maintenanceSlate;
        statusBg = AppTheme.maintenanceBg;
    }

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: AppTheme.bentoCard(
        borderColor: pc.isDefective
            ? AppTheme.warningAmber.withValues(alpha: 0.65)
            : null,
        radius: 15,
        elevated: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pc.stationNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  pc.status.label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          Text(
            pc.isDefective
                ? 'Fault: ${pc.defectCategory ?? 'Defective'}'
                : '${pc.ramGb}GB • ${pc.cpu}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: pc.isDefective
                  ? AppTheme.warningAmber
                  : AppTheme.textSecondary,
              fontWeight: pc.isDefective ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  pc.installedSoftware.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.primaryBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                key: Key('admin-edit-pc-${pc.stationNumber}'),
                tooltip: 'Edit ${pc.stationNumber}',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 17,
                  color: AppTheme.primaryBlue,
                ),
                onPressed: () => _loadPcIntoProfiler(pc),
              ),
              IconButton(
                key: Key('admin-delete-pc-${pc.stationNumber}'),
                tooltip: 'Remove ${pc.stationNumber}',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: AppTheme.reservedRed,
                ),
                onPressed: () => _confirmDeleteStation(pc),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AdminRolesAndStrikesTab extends ConsumerStatefulWidget {
  const AdminRolesAndStrikesTab({super.key});

  @override
  ConsumerState<AdminRolesAndStrikesTab> createState() =>
      _AdminRolesAndStrikesTabState();
}

class _AdminRolesAndStrikesTabState
    extends ConsumerState<AdminRolesAndStrikesTab> {
  UserRole? _roleFilter;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    final filteredUsers = _roleFilter == null
        ? state.users
        : state.users.where((u) => u.role == _roleFilter).toList();

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'User Management & RBAC Roles',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Assign system roles (Student, Laboratory Custodian, System Administrator) and manage 3-strike no-show booking suspensions.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: Text('All (${state.users.length})'),
                  selected: _roleFilter == null,
                  onSelected: (_) => setState(() => _roleFilter = null),
                ),
                const SizedBox(width: 8),
                for (final role in UserRole.values) ...[
                  FilterChip(
                    label: Text(
                      '${role.label} (${state.users.where((u) => u.role == role).length})',
                    ),
                    selected: _roleFilter == role,
                    onSelected: (_) => setState(() => _roleFilter = role),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (filteredUsers.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.bentoCard(radius: 20),
              child: const Center(
                child: Text(
                  'No matching user accounts found.',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            for (final u in filteredUsers)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: AppTheme.bentoCard(
                  borderColor: u.isSuspended
                      ? AppTheme.reservedRed.withValues(alpha: 0.45)
                      : null,
                  radius: 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: _roleColor(
                            u.role,
                          ).withValues(alpha: 0.12),
                          child: Text(
                            u.fullName.isNotEmpty
                                ? u.fullName[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _roleColor(u.role),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    u.fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: u.isSuspended
                                          ? AppTheme.reservedBg
                                          : AppTheme.availableBg,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      u.isSuspended
                                          ? 'SUSPENDED (3+ Strikes)'
                                          : 'ACTIVE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: u.isSuspended
                                            ? AppTheme.reservedRed
                                            : AppTheme.availableGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                u.role == UserRole.student &&
                                        u.studentIdNumber != null
                                    ? '${u.email} • ID: ${u.studentIdNumber} • ${u.courseDepartment}'
                                    : '${u.email} • ${u.courseDepartment}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              if (u.role == UserRole.student) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'No-Show Strikes: ${u.strikeCount} / 3',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: u.isSuspended
                                        ? AppTheme.reservedRed
                                        : AppTheme.availableGreen,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: isPhone ? double.infinity : 215,
                          child: DropdownButtonFormField<UserRole>(
                            key: ValueKey('role-${u.id}-${u.role.dbValue}'),
                            initialValue: u.role,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'RBAC Role',
                            ),
                            items: [
                              for (final role in UserRole.values)
                                DropdownMenuItem(
                                  value: role,
                                  child: Text(
                                    role.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                            ],
                            onChanged: (newRole) {
                              if (newRole != null) {
                                final res = controller.updateUserRole(
                                  u.id,
                                  newRole,
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res.message)),
                                );
                              }
                            },
                          ),
                        ),
                        if (u.role == UserRole.student) ...[
                          OutlinedButton.icon(
                            key: Key('reset-strikes-${u.id}'),
                            onPressed: () {
                              final res = controller
                                  .resetOrAdjustStudentStrikes(u.id, 0);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                            icon: const Icon(Icons.restore_rounded, size: 17),
                            label: const Text('Reset Strikes (0)'),
                          ),
                          OutlinedButton.icon(
                            key: Key('enforce-suspension-${u.id}'),
                            onPressed: () {
                              final res = controller
                                  .resetOrAdjustStudentStrikes(u.id, 3);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                            icon: const Icon(
                              Icons.gavel_rounded,
                              size: 17,
                              color: AppTheme.reservedRed,
                            ),
                            label: const Text('Set 3 Strikes'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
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
