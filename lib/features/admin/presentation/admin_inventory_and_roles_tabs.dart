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
  final _scrollController = ScrollController();
  final _workstationsKey = GlobalKey();
  RoomStatus? _roomStatusFilter;
  bool _showAllWorkstations = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToWorkstations() {
    final ctx = _workstationsKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  int _uniqueFloorCount(List<LabRoom> rooms) {
    if (rooms.isEmpty) return 0;
    return rooms
        .map((r) => r.buildingFloor.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .length;
  }

  Future<void> _showAddLabSheet() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final floorCtrl = TextEditingController();
    final capCtrl = TextEditingController(text: '12');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          4,
          22,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Add campus laboratory',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Provision a new computer laboratory room and auto-seed its workstations.',
                  style: TextStyle(fontSize: 12.6, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        key: const Key('admin-room-code-field'),
                        controller: codeCtrl,
                        textCapitalization: TextCapitalization.characters,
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
                        controller: capCtrl,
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
                  controller: nameCtrl,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Room Title',
                    hintText: 'e.g., Google Lab',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('admin-room-floor-field'),
                  controller: floorCtrl,
                  autofillHints: const [],
                  decoration: const InputDecoration(
                    labelText: 'Building Location',
                    hintText: 'e.g., 3rd Floor, DPT Building',
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('admin-create-room-button'),
                    onPressed: () {
                      final cap = int.tryParse(capCtrl.text.trim()) ?? 0;
                      final res = ref
                          .read(labSlotProvider.notifier)
                          .addLabRoom(
                            code: codeCtrl.text,
                            name: nameCtrl.text,
                            buildingFloor: floorCtrl.text,
                            initialStationsCount: cap,
                          );
                      if (res.success) {
                        Navigator.of(ctx).pop();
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
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Create laboratory room'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPcProfilerSheet(
    LabRoom selectedRoom, {
    PcStation? existing,
  }) async {
    final pcNumberCtrl = TextEditingController(
      text: existing?.stationNumber ?? '',
    );
    final pcCpuCtrl = TextEditingController(
      text: existing?.cpu ?? 'Intel Core i7-13700',
    );
    final pcGpuCtrl = TextEditingController(
      text: existing?.gpu ?? 'NVIDIA RTX 3060 12GB',
    );
    int selectedRamGb =
        (existing != null && [16, 32, 64].contains(existing.ramGb))
        ? existing.ramGb
        : 32;
    final selectedSoftware = <String>{
      ...(existing?.installedSoftware ??
          const ['Flutter', 'Android Studio', 'VS Code']),
    };

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            4,
            22,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    existing == null
                        ? 'Add workstation to ${selectedRoom.code}'
                        : 'Edit ${existing.stationNumber} · ${selectedRoom.code}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Configure CPU, RAM, GPU, and installed coursework tools.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          key: const Key('admin-pc-number-field'),
                          controller: pcNumberCtrl,
                          readOnly: existing != null,
                          textCapitalization: TextCapitalization.characters,
                          autofillHints: const [],
                          decoration: const InputDecoration(
                            labelText: 'Station ID',
                            hintText: 'e.g., PC-13',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<int>(
                          initialValue: selectedRamGb,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'RAM'),
                          items: const [
                            DropdownMenuItem(value: 16, child: Text('16 GB')),
                            DropdownMenuItem(value: 32, child: Text('32 GB')),
                            DropdownMenuItem(value: 64, child: Text('64 GB')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() => selectedRamGb = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pcCpuCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'CPU Model',
                      hintText: 'Intel Core i7-13700',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pcGpuCtrl,
                    autofillHints: const [],
                    decoration: const InputDecoration(
                      labelText: 'GPU Specification',
                      hintText: 'NVIDIA RTX 3060 12GB',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Installed Coursework Software',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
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
                          selected: selectedSoftware.contains(tag),
                          onSelected: (sel) {
                            setSheetState(() {
                              if (sel) {
                                selectedSoftware.add(tag);
                              } else {
                                selectedSoftware.remove(tag);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (existing != null) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.reservedRed,
                            side: BorderSide(
                              color: AppTheme.reservedRed.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _confirmDeleteStation(existing);
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                          ),
                          label: const Text('Remove'),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          key: const Key('admin-save-pc-button'),
                          onPressed: () {
                            final res = ref
                                .read(labSlotProvider.notifier)
                                .addOrUpdatePcStation(
                                  roomId: selectedRoom.id,
                                  stationNumber: pcNumberCtrl.text,
                                  cpu: pcCpuCtrl.text,
                                  ramGb: selectedRamGb,
                                  gpu: pcGpuCtrl.text,
                                  installedSoftware: selectedSoftware.toList(),
                                );
                            if (res.success) {
                              Navigator.of(ctx).pop();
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
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Save workstation specs'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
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

    showDialog<void>(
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
                if (res.success) {
                  Navigator.of(ctx).pop();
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
    showDialog<void>(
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
    showDialog<void>(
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
    showDialog<void>(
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

  Future<void> _showRoomFilterSheet() async {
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
                'Filter configured laboratories',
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
                title: const Text(
                  'All statuses',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: _roomStatusFilter == null
                    ? const Icon(
                        Icons.check_rounded,
                        color: AppTheme.primaryBlue,
                      )
                    : null,
                onTap: () {
                  setState(() => _roomStatusFilter = null);
                  Navigator.of(ctx).pop();
                },
              ),
              for (final s in RoomStatus.values)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(
                    s.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: _roomStatusFilter == s
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppTheme.primaryBlue,
                        )
                      : null,
                  onTap: () {
                    setState(() => _roomStatusFilter = s);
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
    final controller = ref.read(labSlotProvider.notifier);
    final selectedRoom = state.selectedRoom;
    final openTickets = state.maintenanceTickets
        .where((t) => !t.isResolved)
        .toList();
    final selectedRoomStations = selectedRoom == null
        ? const <PcStation>[]
        : state.stationsForRoom(selectedRoom.id, applyFilters: false);
    final visibleRooms = _roomStatusFilter == null
        ? state.rooms
        : state.rooms.where((r) => r.status == _roomStatusFilter).toList();
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;
    final timeFmt = DateFormat('MMM d, h:mm a');
    final floorCount = _uniqueFloorCount(state.rooms);

    final displayedWorkstations =
        (!_showAllWorkstations && selectedRoomStations.length > 6)
        ? selectedRoomStations.take(6).toList()
        : selectedRoomStations;

    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        isPhone ? 14 : 20,
        horizontalPad,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Admin Lab Inventory Header + "+ Add lab" Button
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.violetSoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.grid_view_outlined,
                      color: AppTheme.primaryBlue,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAMPUS RESOURCES',
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Lab inventory',
                          style: TextStyle(
                            fontSize: isPhone ? 25 : 29,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Configure laboratories and manage workstation specifications.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    key: const Key('admin-open-add-lab-button'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _showAddLabSheet,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text(
                      'Add lab',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 2. 3-Column KPI Strip (LABORATORIES | WORKSTATIONS | FLAGGED)
              Row(
                children: [
                  Expanded(
                    child: _AdminStatTile(
                      eyebrow: 'LABORATORIES',
                      value: '${state.rooms.length}',
                      subtitle: floorCount > 0
                          ? 'Across $floorCount ${floorCount == 1 ? 'floor' : 'floors'}'
                          : 'No labs yet',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminStatTile(
                      eyebrow: 'WORKSTATIONS',
                      value: '${state.stations.length}',
                      subtitle: '${state.operationalStationsCount} operational',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AdminStatTile(
                      eyebrow: 'FLAGGED',
                      value: '${openTickets.length}',
                      valueColor: openTickets.isNotEmpty
                          ? AppTheme.reservedRed
                          : AppTheme.availableGreen,
                      subtitle: openTickets.isNotEmpty
                          ? 'Needs attention'
                          : 'All healthy',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // Alert Section: Flagged / Quarantined PCs
              if (openTickets.isNotEmpty) ...[
                Container(
                  key: const Key('admin-flagged-pcs-panel'),
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: EdgeInsets.all(isPhone ? 16 : 20),
                  decoration: AppTheme.bentoCard(
                    borderColor: AppTheme.warningAmber.withValues(alpha: 0.55),
                    backgroundColor: AppTheme.warningBg.withValues(alpha: 0.45),
                    radius: 22,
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
                              'Flagged workstations (${openTickets.length})',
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
                          padding: const EdgeInsets.all(13),
                          decoration: AppTheme.bentoCard(
                            radius: 15,
                            elevated: false,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${ticket.roomName} · ${ticket.stationNumber}',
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
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      ticket.issueCategory,
                                      style: const TextStyle(
                                        fontSize: 10.2,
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
                                  fontSize: 12.4,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Flagged by ${ticket.reportedByName} · Last user: ${ticket.lastUserName ?? "N/A"} · ${timeFmt.format(ticket.createdAt)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton(
                                    onPressed: () {
                                      controller.selectRoom(ticket.roomId);
                                      _scrollToWorkstations();
                                    },
                                    child: const Text('Inspect lab'),
                                  ),
                                  ElevatedButton.icon(
                                    key: Key(
                                      'admin-restore-ticket-${ticket.id}',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.availableGreen,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        _showResolveTicketDialog(ticket),
                                    icon: const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Resolve & restore'),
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

              // 3. Configured laboratories Header + Filter Icon
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Configured laboratories',
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Select a room to manage its workstations.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: _showRoomFilterSheet,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _roomStatusFilter != null
                            ? AppTheme.violetSoft
                            : Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: _roomStatusFilter != null
                              ? AppTheme.primaryBlue
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      child: Icon(
                        Icons.filter_list_rounded,
                        size: 19,
                        color: _roomStatusFilter != null
                            ? AppTheme.primaryBlue
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              if (visibleRooms.isEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(26),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: Column(
                    children: [
                      const Text(
                        'No laboratory rooms configured yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _showAddLabSheet,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Create your first laboratory'),
                      ),
                    ],
                  ),
                )
              else
                for (final room in visibleRooms)
                  _buildAdminRoomCard(
                    room: room,
                    isSelected: selectedRoom?.id == room.id,
                    roomStations: state.stationsForRoom(
                      room.id,
                      applyFilters: false,
                    ),
                    onSelect: () => controller.selectRoom(room.id),
                    onViewPcs: () {
                      controller.selectRoom(room.id);
                      Future.microtask(_scrollToWorkstations);
                    },
                    onEdit: () => _showEditRoomDialog(room),
                    onDelete: () => _confirmDeleteRoom(room),
                  ),

              // 4. Selected Room Workstations Card (matching Admin Image 2)
              if (selectedRoom != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: _workstationsKey,
                  width: double.infinity,
                  padding: EdgeInsets.all(isPhone ? 18 : 22),
                  decoration: AppTheme.bentoCard(radius: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${selectedRoom.code} workstations',
                                  style: const TextStyle(
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${selectedRoom.name} · ${selectedRoomStations.length} configured PCs',
                                  style: const TextStyle(
                                    fontSize: 12.3,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            key: const Key('admin-open-pc-profiler-button'),
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => _showPcProfilerSheet(selectedRoom),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: AppTheme.borderSubtle,
                                ),
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (selectedRoomStations.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'No PC workstations left in this laboratory.',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _showPcProfilerSheet(selectedRoom),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Add PC'),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: isPhone
                              ? const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisExtent: 112,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                )
                              : const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 280,
                                  mainAxisExtent: 112,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                ),
                          itemCount: displayedWorkstations.length,
                          itemBuilder: (context, index) {
                            final pc = displayedWorkstations[index];
                            return _buildAdminPcTile(selectedRoom, pc);
                          },
                        ),
                        if (selectedRoomStations.length > 6) ...[
                          const SizedBox(height: 14),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(
                              () => _showAllWorkstations =
                                  !_showAllWorkstations,
                            ),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                color: AppTheme.violetSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _showAllWorkstations
                                        ? 'Show fewer workstations'
                                        : 'View all ${selectedRoomStations.length} workstations',
                                    style: const TextStyle(
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    _showAllWorkstations
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: 16,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminRoomCard({
    required LabRoom room,
    required bool isSelected,
    required List<PcStation> roomStations,
    required VoidCallback onSelect,
    required VoidCallback onViewPcs,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    final freeCount = roomStations
        .where((s) => s.status == PcStatus.available && !s.isDefective)
        .length;
    final ratio = roomStations.isEmpty ? 0.0 : freeCount / roomStations.length;
    final (statusColor, statusBg) = switch (room.status) {
      RoomStatus.open => (AppTheme.custodianTeal, AppTheme.custodianSoft),
      RoomStatus.classInSession => (AppTheme.warningAmber, AppTheme.warningBg),
      RoomStatus.closed => (
        AppTheme.maintenanceSlate,
        AppTheme.maintenanceBg,
      ),
    };

    return InkWell(
      key: Key('admin-room-tile-${room.code}'),
      borderRadius: BorderRadius.circular(24),
      onTap: onSelect,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: AppTheme.bentoCard(
          borderColor: isSelected ? AppTheme.primaryBlue : null,
          radius: 24,
        ),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${room.code} · ${room.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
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
                    horizontal: 9.5,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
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
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  '${roomStations.length} PCs · ${room.status == RoomStatus.open ? freeCount : 0} available',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: room.status == RoomStatus.open ? ratio : 0.0,
                      minHeight: 5.5,
                      backgroundColor: AppTheme.cardElevated,
                      valueColor: const AlwaysStoppedAnimation(
                        AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: onViewPcs,
                        icon: const Icon(
                          Icons.desktop_windows_outlined,
                          size: 15,
                        ),
                        label: const Text(
                          'View PCs',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        key: Key('admin-edit-room-${room.code}'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 15),
                        label: const Text(
                          'Edit lab',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton(
                    key: Key('admin-delete-room-${room.code}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.reservedRed,
                      side: BorderSide(
                        color: AppTheme.reservedRed.withValues(alpha: 0.25),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    onPressed: onDelete,
                    child: const Text(
                      'Remove',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _shortCpu(String cpu) {
    return cpu
        .replaceAll('-13700K', '')
        .replaceAll('-13700', '')
        .replaceAll('-12700', '');
  }

  Widget _buildAdminPcTile(LabRoom room, PcStation pc) {
    final (statusColor, statusText) = switch (pc.status) {
      PcStatus.available => (AppTheme.availableGreen, 'Available'),
      PcStatus.reserved => (AppTheme.warningAmber, 'Reserved'),
      PcStatus.occupied => (AppTheme.reservedRed, 'Occupied'),
      PcStatus.maintenance => (AppTheme.maintenanceSlate, 'Repair'),
    };

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _showPcProfilerSheet(room, existing: pc),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: pc.isDefective
                ? AppTheme.warningAmber.withValues(alpha: 0.65)
                : AppTheme.borderSubtle,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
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
                const SizedBox(width: 4),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 10.2,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ],
            ),
            Text(
              pc.isDefective
                  ? 'Fault: ${pc.defectCategory ?? 'Defective'}'
                  : '${pc.ramGb}GB · ${_shortCpu(pc.cpu)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.2,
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
                      fontSize: 10.2,
                      color: AppTheme.primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                InkWell(
                  key: Key('admin-edit-pc-${pc.stationNumber}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _showPcProfilerSheet(room, existing: pc),
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(
                      Icons.edit_outlined,
                      size: 15.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
                InkWell(
                  key: Key('admin-delete-pc-${pc.stationNumber}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _confirmDeleteStation(pc),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 15.5,
                      color: AppTheme.reservedRed.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminStatTile extends StatelessWidget {
  final String eyebrow;
  final String value;
  final String subtitle;
  final Color? valueColor;

  const _AdminStatTile({
    required this.eyebrow,
    required this.value,
    required this.subtitle,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 390;
    return Container(
      padding: EdgeInsets.all(isNarrow ? 12 : 15),
      decoration: AppTheme.bentoCard(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: isNarrow ? 22 : 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.8,
              color: AppTheme.textSecondary,
            ),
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
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  UserRole? _roleFilter;
  int _roleDropdownNonce = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showInviteGuideDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Provision campus user'),
        content: const Text(
          'Campus users register via the LabSlot Create Account screen using their institutional email (and optional 6-digit Student ID). Once registered, assign Custodian or System Administrator RBAC privileges directly from this directory.',
          style: TextStyle(
            fontSize: 13.2,
            height: 1.45,
            color: AppTheme.textSecondary,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showSetStrikesDialog(UserProfile user) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set strikes · ${user.fullName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select the no-show strike count (3 strikes suspends new workstation reservations):',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final count in [0, 1, 2, 3])
                  ChoiceChip(
                    label: Text(
                      count == 3 ? '3 / 3 (Suspend)' : '$count / 3',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    selected: user.strikeCount == count,
                    onSelected: (_) {
                      final res = ref
                          .read(labSlotProvider.notifier)
                          .resetOrAdjustStudentStrikes(user.id, count);
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(res.message)));
                    },
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  bool _matchesUser(UserProfile u) {
    if (_roleFilter != null && u.role != _roleFilter) return false;
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    return u.fullName.toLowerCase().contains(q) ||
        u.email.toLowerCase().contains(q) ||
        (u.studentIdNumber ?? '').toLowerCase().contains(q) ||
        u.courseDepartment.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;

    final filteredUsers = state.users.where(_matchesUser).toList();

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
              // 1. Header + "+ Invite" Button
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.violetSoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: AppTheme.primaryBlue,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ACCESS CONTROL',
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'User management',
                          style: TextStyle(
                            fontSize: isPhone ? 25 : 29,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Assign system roles and manage account access.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    key: const Key('admin-invite-user-button'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _showInviteGuideDialog,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text(
                      'Invite',
                      style: TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 2. Search Bar Pill
              Container(
                decoration: AppTheme.bentoCard(radius: 18),
                child: TextField(
                  key: const Key('admin-users-search-field'),
                  controller: _searchCtrl,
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
                    hintText: 'Search name, email, or student ID...',
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppTheme.textMuted,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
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
                        color: AppTheme.primaryBlue,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 3. Role Filter Pills (All | Student | Custodian | Admin)
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _roleFilterPill(
                      label: 'All',
                      selected: _roleFilter == null,
                      onTap: () => setState(() => _roleFilter = null),
                    ),
                    const SizedBox(width: 8),
                    _roleFilterPill(
                      label: 'Student',
                      selected: _roleFilter == UserRole.student,
                      onTap: () =>
                          setState(() => _roleFilter = UserRole.student),
                    ),
                    const SizedBox(width: 8),
                    _roleFilterPill(
                      label: 'Custodian',
                      selected: _roleFilter == UserRole.custodian,
                      onTap: () =>
                          setState(() => _roleFilter = UserRole.custodian),
                    ),
                    const SizedBox(width: 8),
                    _roleFilterPill(
                      label: 'Admin',
                      selected: _roleFilter == UserRole.admin,
                      onTap: () => setState(() => _roleFilter = UserRole.admin),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 4. User Directory Cards
              if (filteredUsers.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: AppTheme.bentoCard(radius: 22),
                  child: const Center(
                    child: Text(
                      'No matching user accounts found.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                for (final u in filteredUsers)
                  Builder(
                    builder: (_) {
                      final isCustodian = u.role == UserRole.custodian;
                      final avatarBg = isCustodian
                          ? AppTheme.custodianSoft
                          : AppTheme.violetSoft;
                      final avatarFg = isCustodian
                          ? AppTheme.custodianTeal
                          : AppTheme.primaryBlue;
                      final detailLine = u.role == UserRole.student
                          ? '${(u.studentIdNumber != null && u.studentIdNumber!.isNotEmpty) ? 'ID ${u.studentIdNumber} · ' : ''}${u.parsedProgram}'
                          : u.parsedDepartment;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: AppTheme.bentoCard(
                          borderColor: u.isSuspended
                              ? AppTheme.reservedRed.withValues(alpha: 0.45)
                              : null,
                          radius: 24,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: avatarBg,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: Text(
                                    u.initials,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: avatarFg,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            u.fullName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15.5,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: u.isSuspended
                                                  ? AppTheme.reservedBg
                                                  : AppTheme.custodianSoft,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              u.isSuspended
                                                  ? 'SUSPENDED'
                                                  : 'ACTIVE',
                                              style: TextStyle(
                                                fontSize: 9.8,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.3,
                                                color: u.isSuspended
                                                    ? AppTheme.reservedRed
                                                    : AppTheme.custodianTeal,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        u.email,
                                        style: const TextStyle(
                                          fontSize: 12.2,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        detailLine,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: u.role == UserRole.student
                                      ? () => _showSetStrikesDialog(u)
                                      : null,
                                  icon: const Icon(
                                    Icons.more_horiz_rounded,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'RBAC ROLE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<UserRole>(
                              key: ValueKey(
                                'role-${u.id}-${u.role.dbValue}-$_roleDropdownNonce',
                              ),
                              initialValue: u.role,
                              isExpanded: true,
                              items: [
                                for (final role in UserRole.values)
                                  DropdownMenuItem(
                                    value: role,
                                    child: Text(
                                      role.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                              onChanged: (newRole) {
                                if (newRole != null) {
                                  final res = controller.updateUserRole(
                                    u.id,
                                    newRole,
                                  );
                                  if (!res.success) {
                                    setState(() => _roleDropdownNonce++);
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(res.message),
                                      backgroundColor: res.success
                                          ? AppTheme.availableGreen
                                          : AppTheme.reservedRed,
                                    ),
                                  );
                                }
                              },
                            ),
                            if (u.role == UserRole.student) ...[
                              const SizedBox(height: 14),
                              const Divider(height: 1),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        children: [
                                          const TextSpan(
                                            text: 'No-show strikes  ',
                                            style: TextStyle(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w500,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                          TextSpan(
                                            text: '${u.strikeCount} / 3',
                                            style: TextStyle(
                                              fontSize: 12.8,
                                              fontWeight: FontWeight.w800,
                                              color: u.isSuspended
                                                  ? AppTheme.reservedRed
                                                  : (u.strikeCount > 0
                                                        ? AppTheme.warningAmber
                                                        : AppTheme
                                                              .availableGreen),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  OutlinedButton(
                                    key: Key('reset-strikes-${u.id}'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                    onPressed: () {
                                      final res = controller
                                          .resetOrAdjustStudentStrikes(u.id, 0);
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(res.message)),
                                      );
                                    },
                                    child: const Text(
                                      'Reset',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    key: Key('enforce-suspension-${u.id}'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.reservedRed,
                                      side: BorderSide(
                                        color: AppTheme.reservedRed.withValues(
                                          alpha: 0.28,
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                        vertical: 9,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                    ),
                                    onPressed: () {
                                      final targetStrikes = u.isSuspended
                                          ? 1
                                          : 3;
                                      final res = controller
                                          .resetOrAdjustStudentStrikes(
                                            u.id,
                                            targetStrikes,
                                          );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(content: Text(res.message)),
                                      );
                                    },
                                    child: const Text(
                                      'Set strikes',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleFilterPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.violetSoft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.primaryBlue : AppTheme.borderSubtle,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.2,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppTheme.primaryBlue : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
