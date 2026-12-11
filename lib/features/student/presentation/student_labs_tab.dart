import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class StudentLabsTab extends ConsumerStatefulWidget {
  final VoidCallback onBookedNavigateToPass;

  const StudentLabsTab({super.key, required this.onBookedNavigateToPass});

  @override
  ConsumerState<StudentLabsTab> createState() => _StudentLabsTabState();
}

class _StudentLabsTabState extends ConsumerState<StudentLabsTab> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _workstationsSectionKey = GlobalKey();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToWorkstations() {
    final ctx = _workstationsSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _roomCodeForId(List<LabRoom> rooms, String roomId, String fallback) {
    for (final r in rooms) {
      if (r.id == roomId) return r.code;
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final selectedRoom = state.selectedRoom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isPhone = screenWidth < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;

    if (_searchController.text != state.globalSearchQuery) {
      _searchController.value = TextEditingValue(
        text: state.globalSearchQuery,
        selection: TextSelection.collapsed(
          offset: state.globalSearchQuery.length,
        ),
      );
    }

    if (selectedRoom == null) {
      return SingleChildScrollView(
        padding: EdgeInsets.all(isPhone ? 16 : 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: AppTheme.bentoCard(radius: 24),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.desktop_windows_outlined,
                    size: 48,
                    color: AppTheme.primaryBlue,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'No Computer Laboratories Yet',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Ask a System Administrator to add laboratory rooms and PC stations under Lab Inventory.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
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
    final availableInRoomCount = allRoomStations
        .where((s) => s.status == PcStatus.available && !s.isDefective)
        .length;
    final selectedRatio = allRoomStations.isEmpty
        ? 0.0
        : availableInRoomCount / allRoomStations.length;

    final strikes = state.currentUser?.strikeCount ?? 0;
    final isSuspended = state.currentUser?.isSuspended ?? false;
    final hasActiveFilters =
        state.selectedSoftwareFilters.isNotEmpty ||
        state.minimumRamFilterGb > 0 ||
        state.onlyAvailableFilter ||
        state.stationStatusTabFilter != null ||
        state.globalSearchQuery.trim().isNotEmpty;

    final dateEyebrow = DateFormat(
      'EEEE, MMMM d',
    ).format(DateTime.now()).toUpperCase();
    final activeBooking = state.activeBookingForCurrentUser;
    final myBookings = state.bookings
        .where((b) => b.studentId == state.currentUser?.id)
        .toList();

    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.only(top: isPhone ? 12 : 18, bottom: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Global Search Bar Pill
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Container(
                  decoration: AppTheme.bentoCard(radius: 18),
                  child: TextField(
                    key: const Key('student-global-search-field'),
                    controller: _searchController,
                    autofillHints: const [],
                    onChanged: controller.setGlobalSearchQuery,
                    style: const TextStyle(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textPrimary,
                    ),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Search labs, software, or PC...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppTheme.textMuted,
                      ),
                      suffixIcon: state.globalSearchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () =>
                                  controller.setGlobalSearchQuery(''),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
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
              ),

              const SizedBox(height: 18),

              // Conditional Fair-Use Strike Banner
              if (strikes > 0)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    0,
                    horizontalPad,
                    16,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: isSuspended
                          ? AppTheme.reservedBg
                          : AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(16),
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
                              fontSize: 12.2,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 2. Hero Eyebrow + Headline + Quick Jump Button
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 14,
                                    color: AppTheme.primaryBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      dateEyebrow,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.7,
                                        color: AppTheme.primaryBlue,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Find your perfect workspace.',
                                style: TextStyle(
                                  fontSize: isPhone ? 26 : 31,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                  height: 1.12,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        InkWell(
                          key: const Key('quick-jump-workstations-button'),
                          borderRadius: BorderRadius.circular(15),
                          onTap: _scrollToWorkstations,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: AppTheme.primaryGradient,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryBlue.withValues(
                                    alpha: 0.28,
                                  ),
                                  blurRadius: 14,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Explore available labs, compare specs, and reserve a station in a few clicks.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 3. Bento KPI Stats Grid (Available now + Your bookings + Hours logged)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: AppTheme.bentoCard(radius: 22),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppTheme.violetSoft,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.desktop_windows_outlined,
                              color: AppTheme.primaryBlue,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Available now',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${state.availableStationsNowCount}',
                                        style: const TextStyle(
                                          fontSize: 23,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      TextSpan(
                                        text:
                                            '  of ${state.stations.length} workstations',
                                        style: const TextStyle(
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _MiniAvailabilityBars(
                            rooms: state.rooms,
                            stations: state.stations,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: AppTheme.bentoCard(radius: 22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: AppTheme.violetSoft,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 18,
                                        color: AppTheme.primaryBlue,
                                      ),
                                    ),
                                    if (activeBooking != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.violetSoft,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: const Text(
                                          '+1',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.primaryBlue,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Your bookings',
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${state.currentUserBookingsThisWeek}',
                                        style: const TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '  this week',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: AppTheme.availableBg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.schedule_rounded,
                                        size: 19,
                                        color: AppTheme.availableGreen,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.availableBg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        state.currentUserSemesterHours > 0
                                            ? 'Live'
                                            : '0h',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.availableGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Hours logged',
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: state.currentUserSemesterHours
                                            .toStringAsFixed(1),
                                        style: const TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '  this semester',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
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
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 4. Computer Laboratories Header + View floor map
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Computer laboratories',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        InkWell(
                          key: const Key('view-floor-map-button'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _showClassroomFloorMapSheet(
                            context,
                            selectedRoom,
                            allRoomStations,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'View floor map',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 15,
                                  color: AppTheme.primaryBlue,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Choose a room to view available workstations.',
                      style: TextStyle(
                        fontSize: 12.6,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Horizontal Room Selector Cards (matching Image 1)
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                  itemCount: state.rooms.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final room = state.rooms[index];
                    final isSelected = room.id == selectedRoom.id;
                    final dotColor = _roomStatusColor(room.status);
                    final roomPcs = state.stationsForRoom(
                      room.id,
                      applyFilters: false,
                    );
                    final freeCount = roomPcs
                        .where(
                          (s) => s.status == PcStatus.available && !s.isDefective,
                        )
                        .length;

                    return InkWell(
                      key: Key('room-card-${room.code}'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => controller.selectRoom(room.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        constraints: const BoxConstraints(minWidth: 132),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFF5F4FF)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? AppTheme.primaryBlue
                                : AppTheme.borderSubtle,
                            width: isSelected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  room.code,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  room.status == RoomStatus.open
                                      ? '$freeCount stations free'
                                      : room.status.label,
                                  style: const TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textSecondary,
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

              const SizedBox(height: 12),

              // Featured Selected Room Hero Banner (matching Image 1's purple gradient banner)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isPhone ? 18 : 22),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryBlue.withValues(alpha: 0.24),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedRoom.status.label.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              selectedRoom.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    selectedRoom.buildingFloor,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 56,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                      SizedBox(
                        width: isPhone ? 96 : 118,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$availableInRoomCount',
                                    style: const TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' / ${allRoomStations.length}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white.withValues(
                                        alpha: 0.82,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'stations available',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: selectedRoom.status == RoomStatus.open
                                    ? selectedRatio
                                    : 0.0,
                                minHeight: 5,
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.24,
                                ),
                                valueColor: const AlwaysStoppedAnimation(
                                  Color(0xFF7CF5C8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // 5. Workstations Header + All / Available / Reserved Tabs (matching Image 2)
              Padding(
                key: _workstationsSectionKey,
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Workstations',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${filteredStations.length} ${filteredStations.length == 1 ? 'result' : 'results'}',
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _StatusFilterTab(
                          label: 'All',
                          selected:
                              state.stationStatusTabFilter == null &&
                              !state.onlyAvailableFilter,
                          onTap: () => controller.setStationStatusTabFilter(
                            null,
                          ),
                        ),
                        const SizedBox(width: 4),
                        _StatusFilterTab(
                          label: 'Available',
                          selected:
                              state.stationStatusTabFilter ==
                                  PcStatus.available ||
                              state.onlyAvailableFilter,
                          onTap: () => controller.setStationStatusTabFilter(
                            PcStatus.available,
                          ),
                        ),
                        const SizedBox(width: 4),
                        _StatusFilterTab(
                          label: 'Reserved',
                          selected:
                              state.stationStatusTabFilter == PcStatus.reserved,
                          onTap: () => controller.setStationStatusTabFilter(
                            PcStatus.reserved,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Compact Toolchain & RAM Filter Strip
              SizedBox(
                height: 33,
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

              const SizedBox(height: 14),

              // 2-Column Workstation Bento Cards Grid (matching Image 2)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                child: filteredStations.isEmpty
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(26),
                        decoration: AppTheme.bentoCard(radius: 22),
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
                    : GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: isPhone
                            ? const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisExtent: 204,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              )
                            : const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 260,
                                mainAxisExtent: 208,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                              ),
                        itemCount: filteredStations.length,
                        itemBuilder: (context, index) {
                          final pc = filteredStations[index];
                          return _PcStationCard(
                            station: pc,
                            room: selectedRoom,
                            onTapBook: () => _showBookingOrDefectModal(
                              context,
                              ref,
                              selectedRoom,
                              pc,
                            ),
                          );
                        },
                      ),
              ),

              // 6. Bottom Summary Cards: Upcoming Booking & Recent Activity (matching Image 3)
              if (activeBooking != null) ...[
                const SizedBox(height: 22),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                  child: _UpcomingBookingCard(
                    booking: activeBooking,
                    roomCode: _roomCodeForId(
                      state.rooms,
                      activeBooking.roomId,
                      activeBooking.roomName,
                    ),
                    onViewPass: widget.onBookedNavigateToPass,
                  ),
                ),
              ],

              if (myBookings.isNotEmpty) ...[
                const SizedBox(height: 18),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                  child: _RecentActivityCard(
                    bookings: myBookings.take(3).toList(),
                    rooms: state.rooms,
                    onViewAll: widget.onBookedNavigateToPass,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showClassroomFloorMapSheet(
    BuildContext context,
    LabRoom room,
    List<PcStation> stations,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final isPhone = MediaQuery.sizeOf(ctx).width < 600;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${room.code} · Floor Seat Map',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${room.name} (${room.buildingFloor}) — Tap any desk to reserve or inspect.',
                              style: const TextStyle(
                                fontSize: 12.2,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildLegendRow(),
                  const SizedBox(height: 14),
                  // Front Instructor Whiteboard / Custodian Desk Indicator
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.violetSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.violetBorder),
                    ),
                    child: const Text(
                      'FRONT WHITEBOARD & CUSTODIAN COUNTER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: GridView.builder(
                      shrinkWrap: true,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isPhone ? 4 : 6,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.05,
                      ),
                      itemCount: stations.length,
                      itemBuilder: (_, idx) {
                        final pc = stations[idx];
                        final (fg, bg) = _stationColors(pc.status);
                        return InkWell(
                          key: Key('floor-map-seat-${pc.stationNumber}'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _showBookingOrDefectModal(context, ref, room, pc);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: fg.withValues(alpha: 0.45),
                                width: 1.4,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.desktop_windows_rounded,
                                  size: 18,
                                  color: fg,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  pc.stationNumber,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: fg,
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
              ),
            ),
          ),
        );
      },
    );
  }

  (Color, Color) _stationColors(PcStatus status) {
    switch (status) {
      case PcStatus.available:
        return (AppTheme.availableGreen, AppTheme.availableBg);
      case PcStatus.reserved:
        return (AppTheme.warningAmber, AppTheme.warningBg);
      case PcStatus.occupied:
        return (AppTheme.reservedRed, AppTheme.reservedBg);
      case PcStatus.maintenance:
        return (AppTheme.maintenanceSlate, AppTheme.maintenanceBg);
    }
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
          color: selected ? AppTheme.violetSoft : Colors.white,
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
                              color: AppTheme.violetSoft,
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
                          final selectedEndStr = selectedDuration == 1
                              ? end1Str
                              : end2Str;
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
                                      widget.onBookedNavigateToPass();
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
                                    ? AppTheme.violetSoft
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

class _StatusFilterTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusFilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? AppTheme.violetSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? AppTheme.primaryBlue : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MiniAvailabilityBars extends StatelessWidget {
  final List<LabRoom> rooms;
  final List<PcStation> stations;

  const _MiniAvailabilityBars({required this.rooms, required this.stations});

  @override
  Widget build(BuildContext context) {
    const fallbackHeights = [0.38, 0.56, 0.45, 0.88, 0.65, 0.80, 0.52];
    final ratios = <double>[];
    for (int i = 0; i < 7; i++) {
      if (i < rooms.length) {
        final roomPcs = stations.where((s) => s.roomId == rooms[i].id).toList();
        if (roomPcs.isNotEmpty) {
          final free = roomPcs
              .where((s) => s.status == PcStatus.available && !s.isDefective)
              .length;
          ratios.add((free / roomPcs.length).clamp(0.24, 1.0));
          continue;
        }
      }
      ratios.add(fallbackHeights[i]);
    }

    return SizedBox(
      height: 36,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < ratios.length; i++)
            Container(
              width: 5,
              height: 36 * ratios[i],
              margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
              decoration: BoxDecoration(
                color: i.isOdd
                    ? AppTheme.primaryBlue.withValues(alpha: 0.72)
                    : AppTheme.violetBorder,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

class _PcStationCard extends StatelessWidget {
  final PcStation station;
  final LabRoom room;
  final VoidCallback onTapBook;

  const _PcStationCard({
    required this.station,
    required this.room,
    required this.onTapBook,
  });

  String _statusBadgeText(PcStatus status) {
    switch (status) {
      case PcStatus.available:
        return 'Available';
      case PcStatus.reserved:
        return 'Reserved';
      case PcStatus.occupied:
        return 'Occupied';
      case PcStatus.maintenance:
        return 'Repair';
    }
  }

  String _shortGpu(String gpu) {
    return gpu
        .replaceAll('NVIDIA GeForce ', '')
        .replaceAll('NVIDIA ', '')
        .replaceAll(' Graphics', '');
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

    final canReserve =
        station.status == PcStatus.available &&
        room.status == RoomStatus.open &&
        !station.isDefective;

    final visibleSoftware = station.installedSoftware.take(2).toList();
    final extraCount = station.installedSoftware.length - visibleSoftware.length;

    return InkWell(
      key: Key('station-card-${station.id}'),
      borderRadius: BorderRadius.circular(22),
      onTap: onTapBook,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: AppTheme.bentoCard(
          radius: 22,
          borderColor: canReserve
              ? AppTheme.violetBorder.withValues(alpha: 0.85)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Row: Monitor Icon Square + Status Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.violetSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    station.isDefective
                        ? Icons.build_circle_outlined
                        : Icons.desktop_windows_outlined,
                    size: 18,
                    color: station.isDefective
                        ? AppTheme.maintenanceSlate
                        : AppTheme.primaryBlue,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusBadgeText(station.status),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Middle: PC-01 + 32 GB · RTX 3060 + Software Chips
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  station.stationNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${station.ramGb} GB · ${_shortGpu(station.gpu)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                if (station.status == PcStatus.maintenance)
                  Text(
                    station.defectCategory ?? 'Under Maintenance',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.8,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.reservedRed,
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final sw in visibleSoftware)
                          Container(
                            margin: const EdgeInsets.only(right: 5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.cardElevated,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              sw,
                              style: const TextStyle(
                                fontSize: 10.2,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        if (extraCount > 0)
                          Text(
                            '+$extraCount',
                            style: const TextStyle(
                              fontSize: 10.2,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),

            // Footer Action Box: "Reserve station ->" or "Unavailable"
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8.5),
              decoration: BoxDecoration(
                color: canReserve ? Colors.white : AppTheme.cardElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: canReserve
                      ? AppTheme.violetBorder
                      : Colors.transparent,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      canReserve ? 'Reserve station' : 'Unavailable',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: canReserve
                            ? AppTheme.primaryBlue
                            : AppTheme.textMuted,
                      ),
                    ),
                  ),
                  if (canReserve)
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 14.5,
                      color: AppTheme.primaryBlue,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingBookingCard extends StatelessWidget {
  final Booking booking;
  final String roomCode;
  final VoidCallback onViewPass;

  const _UpcomingBookingCard({
    required this.booking,
    required this.roomCode,
    required this.onViewPass,
  });

  @override
  Widget build(BuildContext context) {
    final monthStr = DateFormat('MMM').format(booking.scheduledStart).toUpperCase();
    final dayStr = DateFormat('d').format(booking.scheduledStart);
    final timeFmt = DateFormat('h:mm a');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                booking.status == BookingStatus.checkedIn
                    ? 'Active lab session'
                    : 'Upcoming booking',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: AppTheme.textPrimary,
                ),
              ),
              Icon(
                Icons.more_horiz_rounded,
                color: AppTheme.textMuted.withValues(alpha: 0.9),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 54,
                height: 58,
                decoration: BoxDecoration(
                  color: AppTheme.violetSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      monthStr,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                    Text(
                      dayStr,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryBlue,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$roomCode · ${booking.stationNumber}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      booking.courseworkTag,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 13.5,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${timeFmt.format(booking.scheduledStart)} – ${timeFmt.format(booking.scheduledEnd)}',
                          style: const TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          InkWell(
            key: const Key('home-view-booking-pass-button'),
            borderRadius: BorderRadius.circular(14),
            onTap: onViewPass,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: AppTheme.violetSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'View booking pass',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 17,
                    color: AppTheme.primaryBlue,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  final List<Booking> bookings;
  final List<LabRoom> rooms;
  final VoidCallback onViewAll;

  const _RecentActivityCard({
    required this.bookings,
    required this.rooms,
    required this.onViewAll,
  });

  String _roomCode(Booking b) {
    for (final r in rooms) {
      if (r.id == b.roomId) return r.code;
    }
    return b.roomName;
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('MMM d · h:mm a');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.bentoCard(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent activity',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: AppTheme.textPrimary,
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onViewAll,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'View all',
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < bookings.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Builder(
              builder: (_) {
                final b = bookings[i];
                final isDone = b.status == BookingStatus.completed;
                final isExpired =
                    b.status == BookingStatus.noShowCancelled ||
                    b.status == BookingStatus.cancelled;
                final bg = isDone
                    ? AppTheme.availableBg
                    : (isExpired ? AppTheme.warningBg : AppTheme.violetSoft);
                final fg = isDone
                    ? AppTheme.availableGreen
                    : (isExpired
                          ? AppTheme.warningAmber
                          : AppTheme.primaryBlue);
                final icon = isDone
                    ? Icons.check_rounded
                    : (isExpired
                          ? Icons.history_toggle_off_rounded
                          : Icons.calendar_today_outlined);
                final title = isDone
                    ? 'Session completed'
                    : (b.status == BookingStatus.checkedIn
                          ? 'Checked in at workstation'
                          : b.status == BookingStatus.noShowCancelled
                          ? 'Grace window expired'
                          : b.status == BookingStatus.cancelled
                          ? 'Booking cancelled'
                          : 'Booking created');

                return Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, size: 19, color: fg),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13.8,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_roomCode(b)} · ${b.stationNumber}',
                            style: const TextStyle(
                              fontSize: 12.2,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${dateFmt.format(b.scheduledStart)} · ${b.durationHours} ${b.durationHours == 1 ? 'hour' : 'hours'}',
                            style: const TextStyle(
                              fontSize: 11.2,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
