import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class StudentLabsTab extends ConsumerWidget {
  final VoidCallback onBookedNavigateToPass;

  const StudentLabsTab({super.key, required this.onBookedNavigateToPass});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final selectedRoom = state.selectedRoom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isPhone = screenWidth < 600;

    if (selectedRoom == null) {
      return SingleChildScrollView(
        padding: EdgeInsets.all(isPhone ? 16 : 24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: AppTheme.bentoCard(radius: 22),
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.desktop_windows_outlined,
                  size: 46,
                  color: AppTheme.primaryBlue,
                ),
                SizedBox(height: 14),
                Text(
                  'No Computer Laboratories Yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Ask a System Administrator to add laboratory rooms and PC stations under Lab Inventory.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final filteredStations = state.stationsForRoom(selectedRoom.id);
    final allRoomStations = state.stationsForRoom(
      selectedRoom.id,
      applyFilters: false,
    );
    final availableCount = allRoomStations
        .where((s) => s.status == PcStatus.available)
        .length;
    final selectedRatio = allRoomStations.isEmpty
        ? 0.0
        : availableCount / allRoomStations.length;
    final strikes = state.currentUser?.strikeCount ?? 0;
    final isSuspended = state.currentUser?.isSuspended ?? false;
    final hasActiveFilters =
        state.selectedSoftwareFilters.isNotEmpty ||
        state.minimumRamFilterGb > 0 ||
        state.onlyAvailableFilter;
    final horizontalPad = isPhone ? 14.0 : 20.0;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(vertical: isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Conditional Fair-Use Strike Warning Banner (only shown if strikes > 0)
          if (strikes > 0)
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                0,
                horizontalPad,
                14,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSuspended ? AppTheme.reservedBg : AppTheme.warningBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSuspended
                        ? AppTheme.reservedRed.withValues(alpha: 0.35)
                        : AppTheme.warningAmber.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: isSuspended
                          ? AppTheme.reservedRed
                          : AppTheme.warningAmber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isSuspended
                            ? 'Fair-Use Restriction: $strikes/3 no-show strikes. Bookings blocked until reset by an Admin.'
                            : 'Fair-Use Notice: $strikes/3 no-show strikes. Check in within 10 minutes of booking.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Section 1: Computer Laboratories Selector
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Computer Laboratories',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${state.rooms.length} Rooms',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (isPhone) ...[
            // Mobile: Sleek edge-to-edge room selector pills + full-width selected room card (zero clipping!)
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                itemCount: state.rooms.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final room = state.rooms[index];
                  final isSelected = room.id == selectedRoom.id;
                  final dotColor = _roomStatusColor(room.status);

                  return InkWell(
                    key: Key('room-card-${room.code}'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => controller.selectRoom(room.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? AppTheme.primaryBlue : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primaryBlue
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.white : dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            room.code,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            // Full-width active room summary card
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: AppTheme.bentoCard(
                  backgroundColor: Colors.white,
                  borderColor: AppTheme.primaryBlue.withValues(alpha: 0.35),
                  radius: 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            selectedRoom.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildRoomStatusBadge(selectedRoom.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${selectedRoom.buildingFloor} • ${selectedRoom.currentSubjectNote}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          selectedRoom.status == RoomStatus.open
                              ? '$availableCount of ${allRoomStations.length} PCs Free'
                              : selectedRoom.status.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selectedRoom.status == RoomStatus.open
                                ? AppTheme.availableGreen
                                : AppTheme.textSecondary,
                          ),
                        ),
                        Text(
                          '${(selectedRatio * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: selectedRoom.status == RoomStatus.open
                            ? selectedRatio
                            : 0.0,
                        minHeight: 5,
                        backgroundColor: AppTheme.borderSubtle,
                        valueColor: const AlwaysStoppedAnimation(
                          AppTheme.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else
            // Tablet / Desktop: Responsive clean Bento room grid (zero clipped edges)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 310,
                  mainAxisExtent: 132,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: state.rooms.length,
                itemBuilder: (context, index) {
                  final room = state.rooms[index];
                  final isSelected = room.id == selectedRoom.id;
                  final roomStations = state.stationsForRoom(
                    room.id,
                    applyFilters: false,
                  );
                  final freeCount = roomStations
                      .where((s) => s.status == PcStatus.available)
                      .length;
                  final ratio = roomStations.isEmpty
                      ? 0.0
                      : freeCount / roomStations.length;

                  return InkWell(
                    key: Key('room-card-${room.code}'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => controller.selectRoom(room.id),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: AppTheme.bentoCard(
                        backgroundColor: isSelected
                            ? const Color(0xFFF5F9FF)
                            : Colors.white,
                        borderColor: isSelected ? AppTheme.primaryBlue : null,
                        radius: 18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  room.code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _buildRoomStatusBadge(room.status),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                room.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                room.buildingFloor,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      room.status == RoomStatus.open
                                          ? '$freeCount of ${roomStations.length} PCs Free'
                                          : room.status.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: room.status == RoomStatus.open
                                            ? AppTheme.availableGreen
                                            : AppTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${(ratio * 100).round()}%',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: room.status == RoomStatus.open
                                      ? ratio
                                      : 0.0,
                                  minHeight: 5,
                                  backgroundColor: AppTheme.borderSubtle,
                                  valueColor: AlwaysStoppedAnimation(
                                    isSelected
                                        ? AppTheme.primaryBlue
                                        : AppTheme.availableGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 14),

          // Section 2: Minimal Single-Row Horizontal Filter Strip (no outer box)
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: horizontalPad),
              children: [
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                ),
                _minimalFilterPill(
                  label: 'Available',
                  selected: state.onlyAvailableFilter,
                  onTap: () => controller.toggleOnlyAvailableFilter(
                    !state.onlyAvailableFilter,
                  ),
                ),
                const SizedBox(width: 6),
                _minimalFilterPill(
                  label: '32GB RAM',
                  selected: state.minimumRamFilterGb == 32,
                  onTap: () => controller.setMinimumRamFilter(
                    state.minimumRamFilterGb == 32 ? 0 : 32,
                  ),
                ),
                for (final tag in LabSlotController.allSoftwareTags) ...[
                  const SizedBox(width: 6),
                  _minimalFilterPill(
                    key: Key('filter-chip-$tag'),
                    label: tag,
                    selected: state.selectedSoftwareFilters.contains(tag),
                    onTap: () => controller.toggleSoftwareFilter(tag),
                  ),
                ],
                if (hasActiveFilters) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: controller.clearAllFilters,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.reservedBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.reservedRed,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Section 3: Workstation Grid Header + Legend
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isPhone
                            ? 'Workstations (${filteredStations.length})'
                            : '${selectedRoom.name} • Workstation Grid',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$availableCount/${allRoomStations.length} free',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.availableGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildLegendRow(),
                const SizedBox(height: 12),
                if (filteredStations.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: AppTheme.bentoCard(radius: 18),
                    child: const Center(
                      child: Text(
                        'No PC stations match the selected filters.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: isPhone
                        ? const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisExtent: 136,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          )
                        : const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 235,
                            mainAxisExtent: 156,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                    itemCount: filteredStations.length,
                    itemBuilder: (context, index) {
                      final pc = filteredStations[index];
                      return _PcStationCard(
                        station: pc,
                        room: selectedRoom,
                        isPhone: isPhone,
                        onTapBook: () => _showBookingOrDefectModal(
                          context,
                          ref,
                          selectedRoom,
                          pc,
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _minimalFilterPill({
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primaryBlue.withValues(alpha: 0.12)
              : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppTheme.primaryBlue : AppTheme.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? AppTheme.primaryBlue : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Color _roomStatusColor(RoomStatus status) {
    switch (status) {
      case RoomStatus.open:
        return AppTheme.availableGreen;
      case RoomStatus.classInSession:
        return AppTheme.warningAmber;
      case RoomStatus.closed:
        return AppTheme.maintenanceSlate;
    }
  }

  Widget _buildRoomStatusBadge(RoomStatus status) {
    final Color bg;
    final Color fg;
    switch (status) {
      case RoomStatus.open:
        bg = AppTheme.availableBg;
        fg = AppTheme.availableGreen;
      case RoomStatus.classInSession:
        bg = AppTheme.warningBg;
        fg = AppTheme.warningAmber;
      case RoomStatus.closed:
        bg = AppTheme.maintenanceBg;
        fg = AppTheme.maintenanceSlate;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _buildLegendRow() {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        _legendDot(AppTheme.availableGreen, 'Available'),
        _legendDot(AppTheme.warningAmber, 'Reserved'),
        _legendDot(AppTheme.reservedRed, 'Occupied'),
        _legendDot(AppTheme.maintenanceSlate, 'Maintenance'),
      ],
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  void _showBookingOrDefectModal(
    BuildContext context,
    WidgetRef ref,
    LabRoom room,
    PcStation station,
  ) {
    final state = ref.read(labSlotProvider);
    int selectedDuration = 1;

    String selectedCoursework = station.installedSoftware.isNotEmpty
        ? station.installedSoftware.first
        : 'Flutter';
    for (final filterTag in state.selectedSoftwareFilters) {
      final match = station.installedSoftware.where(
        (sw) => sw.toLowerCase() == filterTag.toLowerCase(),
      );
      if (match.isNotEmpty) {
        selectedCoursework = match.first;
        break;
      }
    }

    final occupiedByOtherStudent = state.bookings.any(
      (b) =>
          b.stationId == station.id &&
          b.status == BookingStatus.checkedIn &&
          b.studentId != state.currentUser?.id,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final isPhone = MediaQuery.sizeOf(ctx).width < 520;
            final canBook =
                station.status == PcStatus.available &&
                room.status == RoomStatus.open &&
                !station.isDefective;

            return SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppTheme.borderSubtle,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${room.code} • ${station.stationNumber}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(
                            station.status.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.cardElevated,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.memory_rounded,
                            size: 18,
                            color: AppTheme.primaryBlue,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${station.cpu} • ${station.ramGb}GB RAM • ${station.gpu}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final sw in station.installedSoftware)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              sw,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    if (canBook) ...[
                      Builder(
                        builder: (ctx) {
                          final now = DateTime.now();
                          final timeFmt = DateFormat('h:mm a');
                          final startStr = timeFmt.format(now);
                          final end1Str = timeFmt.format(
                            now.add(const Duration(hours: 1)),
                          );
                          final end2Str = timeFmt.format(
                            now.add(const Duration(hours: 2)),
                          );
                          final selectedEndStr =
                              selectedDuration == 1 ? end1Str : end2Str;
                          final slotLabel =
                              '${selectedDuration == 1 ? '1 Hour' : '2 Hours'} ($startStr - $selectedEndStr)';

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Reserve PC Station Slot (1 to 2 Hours)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (isPhone) ...[
                                DropdownButtonFormField<int>(
                                  initialValue: selectedDuration,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Slot Duration & Window',
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 1,
                                      child: Text(
                                        '1 Hour ($startStr - $end1Str)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 2,
                                      child: Text(
                                        '2 Hours ($startStr - $end2Str)',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setModalState(() => selectedDuration = v);
                                    }
                                  },
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  initialValue: selectedCoursework,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Primary Coursework Tool',
                                  ),
                                  items: [
                                    for (final sw in station.installedSoftware)
                                      DropdownMenuItem(
                                        value: sw,
                                        child: Text(sw),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setModalState(
                                        () => selectedCoursework = v,
                                      );
                                    }
                                  },
                                ),
                              ] else
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<int>(
                                        initialValue: selectedDuration,
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Slot Duration & Window',
                                        ),
                                        items: [
                                          DropdownMenuItem(
                                            value: 1,
                                            child: Text(
                                              '1 Hour ($startStr - $end1Str)',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          DropdownMenuItem(
                                            value: 2,
                                            child: Text(
                                              '2 Hours ($startStr - $end2Str)',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            setModalState(
                                              () => selectedDuration = v,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        initialValue: selectedCoursework,
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Primary Coursework Tool',
                                        ),
                                        items: [
                                          for (final sw
                                              in station.installedSoftware)
                                            DropdownMenuItem(
                                              value: sw,
                                              child: Text(
                                                sw,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            setModalState(
                                              () => selectedCoursework = v,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 12),
                              Container(
                                key: const Key('booking-grace-reminder-banner'),
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppTheme.warningAmber.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.timer_outlined,
                                      size: 16,
                                      color: AppTheme.warningAmber,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '$slotLabel • Present your QR Booking Pass within 10 minutes or the slot releases automatically.',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  key: const Key('confirm-booking-button'),
                                  onPressed: () {
                                    final res = ref
                                        .read(labSlotProvider.notifier)
                                        .reservePcStationSlot(
                                          stationId: station.id,
                                          durationHours: selectedDuration,
                                          courseworkTag: selectedCoursework,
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
                                    if (res.success) {
                                      onBookedNavigateToPass();
                                    }
                                  },
                                  icon: const Icon(Icons.qr_code_2_rounded),
                                  label: const Text('Confirm Reservation'),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ] else if (!station.isDefective) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.warningBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          room.status != RoomStatus.open
                              ? 'Reservations unavailable: ${room.code} is currently "${room.status.label}" (${room.currentSubjectNote}).'
                              : 'Reservations unavailable: ${station.stationNumber} is currently "${station.status.label}".',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                    if (!station.isDefective && !occupiedByOtherStudent)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const Key('open-defect-report-button'),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _showDefectReportDialog(context, ref, room, station);
                          },
                          icon: const Icon(
                            Icons.report_problem_outlined,
                            color: AppTheme.warningAmber,
                          ),
                          label: const Text('Report Defective Workstation'),
                        ),
                      )
                    else if (station.isDefective)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.maintenanceBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Quarantined Under Maintenance: ${station.defectCategory ?? 'Hardware Defect'} - ${station.defectNotes ?? ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDefectReportDialog(
    BuildContext context,
    WidgetRef ref,
    LabRoom room,
    PcStation station,
  ) {
    String selectedCategory = 'Broken Mouse / Peripheral';
    final notesController = TextEditingController();

    const categories = [
      (
        'Broken Mouse / Peripheral',
        'Broken Mouse / Keyboard Peripheral',
        'Unresponsive mouse, keyboard, or USB port',
        Icons.mouse_outlined,
      ),
      (
        'No Network / Internet',
        'No Network / Internet Connection',
        'Ethernet disconnected or campus network offline',
        Icons.wifi_off_rounded,
      ),
      (
        'Missing Required IDE / Software',
        'Missing Required Coursework IDE',
        'Flutter, VS Code, Android Studio, or tool unavailable',
        Icons.developer_board_off_rounded,
      ),
      (
        'Monitor / Boot Failure',
        'Monitor Blank / System Boot Failure',
        'No display signal, BSOD, or power boot error',
        Icons.desktop_access_disabled_rounded,
      ),
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text('Report Defective PC (${station.stationNumber})'),
              content: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppTheme.reservedBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.reservedRed.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.report_problem_rounded,
                              color: AppTheme.reservedRed,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${room.code} • ${station.stationNumber}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const Text(
                                    'Submitting places this PC under maintenance.',
                                    style: TextStyle(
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
                      const SizedBox(height: 12),
                      const Text(
                        'Issue Category',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final cat in categories)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () =>
                                setDialogState(() => selectedCategory = cat.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: selectedCategory == cat.$1
                                    ? const Color(0xFFEFF6FF)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selectedCategory == cat.$1
                                      ? AppTheme.primaryBlue
                                      : AppTheme.borderSubtle,
                                  width: selectedCategory == cat.$1 ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selectedCategory == cat.$1
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    size: 18,
                                    color: selectedCategory == cat.$1
                                        ? AppTheme.primaryBlue
                                        : AppTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          cat.$2,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          cat.$3,
                                          style: const TextStyle(
                                            fontSize: 10.5,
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
                        ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('defect-description-field'),
                        controller: notesController,
                        maxLines: 3,
                        autofillHints: const [],
                        decoration: const InputDecoration(
                          labelText: 'Problem Details',
                          hintText:
                              'Describe the broken hardware or missing software...',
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
                  key: const Key('submit-defect-button'),
                  onPressed: () {
                    final res = ref
                        .read(labSlotProvider.notifier)
                        .reportDefectivePcStation(
                          stationId: station.id,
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
                  child: const Text('Submit Defect Report'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PcStationCard extends StatelessWidget {
  final PcStation station;
  final LabRoom room;
  final bool isPhone;
  final VoidCallback onTapBook;

  const _PcStationCard({
    required this.station,
    required this.room,
    required this.isPhone,
    required this.onTapBook,
  });

  String _compactStatusLabel(PcStatus status) {
    switch (status) {
      case PcStatus.available:
        return 'Free';
      case PcStatus.reserved:
        return 'Held';
      case PcStatus.occupied:
        return 'In Use';
      case PcStatus.maintenance:
        return 'Repair';
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    final Color badgeBg;

    switch (station.status) {
      case PcStatus.available:
        statusColor = AppTheme.availableGreen;
        badgeBg = AppTheme.availableBg;
      case PcStatus.reserved:
        statusColor = AppTheme.warningAmber;
        badgeBg = AppTheme.warningBg;
      case PcStatus.occupied:
        statusColor = AppTheme.reservedRed;
        badgeBg = AppTheme.reservedBg;
      case PcStatus.maintenance:
        statusColor = AppTheme.maintenanceSlate;
        badgeBg = AppTheme.maintenanceBg;
    }

    final maxChips = isPhone ? 2 : 3;
    final visibleSoftware = station.installedSoftware.take(maxChips).toList();
    final extraCount = station.installedSoftware.length - visibleSoftware.length;

    return InkWell(
      key: Key('station-card-${station.id}'),
      borderRadius: BorderRadius.circular(18),
      onTap: onTapBook,
      child: Container(
        decoration: AppTheme.bentoCard(radius: 18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Row(
            children: [
              Container(width: 4.5, color: statusColor),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(isPhone ? 10 : 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.desktop_windows_rounded,
                            size: isPhone ? 14 : 15,
                            color: statusColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              station.stationNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: isPhone ? 13 : 13.5,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isPhone
                                  ? _compactStatusLabel(station.status)
                                  : station.status.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${station.ramGb}GB • ${station.gpu}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (station.status == PcStatus.maintenance)
                        Row(
                          children: [
                            const Icon(
                              Icons.build_circle_outlined,
                              size: 13,
                              color: AppTheme.reservedRed,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                station.defectCategory ?? 'Under Maintenance',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.reservedRed,
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final sw in visibleSoftware)
                                      Container(
                                        margin: const EdgeInsets.only(right: 4),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6.5,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.cardElevated,
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                        ),
                                        child: Text(
                                          sw,
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.primaryBlue,
                                          ),
                                        ),
                                      ),
                                    if (extraCount > 0)
                                      Text(
                                        '+$extraCount',
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (station.status == PcStatus.available &&
                                room.status == RoomStatus.open &&
                                !station.isDefective) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryBlue,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Book',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
