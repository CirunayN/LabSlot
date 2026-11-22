import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final selectedRoom = state.selectedRoom;
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Clean Bento Admin Header Tile
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 18),
            padding: EdgeInsets.all(isPhone ? 16 : 20),
            decoration: AppTheme.bentoCard(radius: 22),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryIndigo.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.dns_rounded,
                    color: AppTheme.primaryIndigo,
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
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${state.rooms.length} Laboratories Configured  •  ${state.stations.length} Total PC Stations',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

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
                            final cap = int.tryParse(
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
                      const Row(
                        children: [
                          Icon(
                            Icons.memory_rounded,
                            color: AppTheme.primaryIndigo,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'PC Workstation Profiler',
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
}

class AdminRolesAndStrikesTab extends ConsumerWidget {
  const AdminRolesAndStrikesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final isPhone = MediaQuery.sizeOf(context).width < 600;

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
          const SizedBox(height: 16),

          if (state.users.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: AppTheme.bentoCard(radius: 20),
              child: const Center(
                child: Text(
                  'No registered user accounts found.',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            for (final u in state.users)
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
                          backgroundColor: _roleColor(u.role)
                              .withValues(alpha: 0.12),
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
                                  if (u.isSuspended)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.reservedBg,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Text(
                                        'SUSPENDED (3+ Strikes)',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.reservedRed,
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
