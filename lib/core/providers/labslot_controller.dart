import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/labslot_models.dart';
import '../repositories/labslot_repository.dart';
import '../repositories/local_preferences_repository.dart';

class ActionResult {
  final bool success;
  final String message;

  const ActionResult.ok(this.message) : success = true;
  const ActionResult.err(this.message) : success = false;
}

class LabSlotState {
  final UserProfile? currentUser;
  final List<UserProfile> users;
  final List<LabRoom> rooms;
  final List<PcStation> stations;
  final List<Booking> bookings;
  final List<MaintenanceTicket> maintenanceTickets;
  final List<ChatMessage> chatMessages;
  final List<AuditLog> auditLogs;
  final String selectedRoomId;
  final Set<String> selectedSoftwareFilters;
  final int minimumRamFilterGb;
  final bool onlyAvailableFilter;
  final PcStatus? stationStatusTabFilter;
  final String globalSearchQuery;
  final bool isSyncing;
  final bool hasCompletedInitialSync;
  final String? lastSyncError;
  final Map<String, DateTime> viewedChatThreadsAt;
  final Map<String, String> viewedBookingPassByUser;
  final Map<String, bool> bookingRemindersByUser;
  final String? selectedInboxTicketId;
  final String? selectedStudentTicketId;
  final bool isPasswordRecoveryMode;
  final String? passwordRecoveryEmail;
  final String? pendingAuthNotice;
  final bool pendingAuthNoticeIsError;

  const LabSlotState({
    required this.currentUser,
    required this.users,
    required this.rooms,
    required this.stations,
    required this.bookings,
    required this.maintenanceTickets,
    required this.chatMessages,
    required this.auditLogs,
    required this.selectedRoomId,
    required this.selectedSoftwareFilters,
    this.minimumRamFilterGb = 0,
    this.onlyAvailableFilter = false,
    this.stationStatusTabFilter,
    this.globalSearchQuery = '',
    this.isSyncing = false,
    this.hasCompletedInitialSync = true,
    this.lastSyncError,
    this.viewedChatThreadsAt = const {},
    this.viewedBookingPassByUser = const {},
    this.bookingRemindersByUser = const {},
    this.selectedInboxTicketId,
    this.selectedStudentTicketId,
    this.isPasswordRecoveryMode = false,
    this.passwordRecoveryEmail,
    this.pendingAuthNotice,
    this.pendingAuthNoticeIsError = true,
  });

  LabSlotState copyWith({
    UserProfile? currentUser,
    bool clearCurrentUser = false,
    List<UserProfile>? users,
    List<LabRoom>? rooms,
    List<PcStation>? stations,
    List<Booking>? bookings,
    List<MaintenanceTicket>? maintenanceTickets,
    List<ChatMessage>? chatMessages,
    List<AuditLog>? auditLogs,
    String? selectedRoomId,
    Set<String>? selectedSoftwareFilters,
    int? minimumRamFilterGb,
    bool? onlyAvailableFilter,
    PcStatus? stationStatusTabFilter,
    bool clearStationStatusTabFilter = false,
    String? globalSearchQuery,
    bool? isSyncing,
    bool? hasCompletedInitialSync,
    String? lastSyncError,
    bool clearLastSyncError = false,
    Map<String, DateTime>? viewedChatThreadsAt,
    Map<String, String>? viewedBookingPassByUser,
    Map<String, bool>? bookingRemindersByUser,
    String? selectedInboxTicketId,
    bool clearSelectedInboxTicket = false,
    String? selectedStudentTicketId,
    bool clearSelectedStudentTicket = false,
    bool? isPasswordRecoveryMode,
    String? passwordRecoveryEmail,
    bool clearPasswordRecoveryEmail = false,
    String? pendingAuthNotice,
    bool? pendingAuthNoticeIsError,
    bool clearPendingAuthNotice = false,
  }) {
    return LabSlotState(
      currentUser: clearCurrentUser ? null : (currentUser ?? this.currentUser),
      users: users ?? this.users,
      rooms: rooms ?? this.rooms,
      stations: stations ?? this.stations,
      bookings: bookings ?? this.bookings,
      maintenanceTickets: maintenanceTickets ?? this.maintenanceTickets,
      chatMessages: chatMessages ?? this.chatMessages,
      auditLogs: auditLogs ?? this.auditLogs,
      selectedRoomId: selectedRoomId ?? this.selectedRoomId,
      selectedSoftwareFilters:
          selectedSoftwareFilters ?? this.selectedSoftwareFilters,
      minimumRamFilterGb: minimumRamFilterGb ?? this.minimumRamFilterGb,
      onlyAvailableFilter: onlyAvailableFilter ?? this.onlyAvailableFilter,
      stationStatusTabFilter: clearStationStatusTabFilter
          ? null
          : (stationStatusTabFilter ?? this.stationStatusTabFilter),
      globalSearchQuery: globalSearchQuery ?? this.globalSearchQuery,
      isSyncing: isSyncing ?? this.isSyncing,
      hasCompletedInitialSync:
          hasCompletedInitialSync ?? this.hasCompletedInitialSync,
      lastSyncError: clearLastSyncError
          ? null
          : (lastSyncError ?? this.lastSyncError),
      viewedChatThreadsAt: viewedChatThreadsAt ?? this.viewedChatThreadsAt,
      viewedBookingPassByUser:
          viewedBookingPassByUser ?? this.viewedBookingPassByUser,
      bookingRemindersByUser:
          bookingRemindersByUser ?? this.bookingRemindersByUser,
      selectedInboxTicketId: clearSelectedInboxTicket
          ? null
          : (selectedInboxTicketId ?? this.selectedInboxTicketId),
      selectedStudentTicketId: clearSelectedStudentTicket
          ? null
          : (selectedStudentTicketId ?? this.selectedStudentTicketId),
      isPasswordRecoveryMode:
          isPasswordRecoveryMode ?? this.isPasswordRecoveryMode,
      passwordRecoveryEmail: clearPasswordRecoveryEmail
          ? null
          : (passwordRecoveryEmail ?? this.passwordRecoveryEmail),
      pendingAuthNotice: clearPendingAuthNotice
          ? null
          : (pendingAuthNotice ?? this.pendingAuthNotice),
      pendingAuthNoticeIsError: clearPendingAuthNotice
          ? true
          : (pendingAuthNoticeIsError ?? this.pendingAuthNoticeIsError),
    );
  }

  LabRoom? get selectedRoom {
    if (rooms.isEmpty) return null;
    for (final r in rooms) {
      if (r.id == selectedRoomId) return r;
    }
    return rooms.first;
  }

  List<PcStation> stationsForRoom(String roomId, {bool applyFilters = true}) {
    final list = stations.where((s) => s.roomId == roomId).toList()
      ..sort(PcStation.compareNatural);
    if (!applyFilters) return list;

    final query = globalSearchQuery.trim().toLowerCase();
    final room = rooms.where((r) => r.id == roomId).firstOrNull;

    return list.where((station) {
      if (onlyAvailableFilter && station.status != PcStatus.available) {
        return false;
      }
      if (stationStatusTabFilter != null &&
          station.status != stationStatusTabFilter) {
        return false;
      }
      if (minimumRamFilterGb > 0 && station.ramGb < minimumRamFilterGb) {
        return false;
      }
      if (selectedSoftwareFilters.isNotEmpty) {
        final hasAll = selectedSoftwareFilters.every(
          (tag) => station.installedSoftware.any(
            (s) => s.toLowerCase() == tag.toLowerCase(),
          ),
        );
        if (!hasAll) return false;
      }
      if (query.isNotEmpty) {
        final roomMatches = room != null &&
            (room.code.toLowerCase().contains(query) ||
                room.name.toLowerCase().contains(query) ||
                room.buildingFloor.toLowerCase().contains(query));
        final stationMatches =
            station.stationNumber.toLowerCase().contains(query) ||
            station.cpu.toLowerCase().contains(query) ||
            station.gpu.toLowerCase().contains(query) ||
            '${station.ramGb} gb'.contains(query) ||
            '${station.ramGb}gb'.contains(query) ||
            station.installedSoftware.any(
              (s) => s.toLowerCase().contains(query),
            );
        if (!roomMatches && !stationMatches) return false;
      }
      return true;
    }).toList();
  }

  Booking? get activeBookingForCurrentUser {
    if (currentUser == null) return null;
    for (final b in bookings) {
      if (b.studentId == currentUser!.id && b.isActive) {
        return b;
      }
    }
    return null;
  }

  List<Booking> get pendingCheckInBookings =>
      bookings.where((b) => b.status == BookingStatus.reserved).toList();

  List<Booking> get activeCheckedInBookings =>
      bookings.where((b) => b.status == BookingStatus.checkedIn).toList();

  List<Booking> get overstayCheckedInBookings {
    final now = DateTime.now();
    return bookings.where((b) => b.isOverstay(now)).toList();
  }

  List<SupportTicketThread> buildTicketThreads({
    String? onlyForStudentId,
    bool? isResolved,
  }) {
    final viewer = currentUser;
    final Map<String, List<ChatMessage>> byTicket = {};
    for (final m in chatMessages) {
      if (onlyForStudentId != null && m.studentId != onlyForStudentId) {
        continue;
      }
      byTicket.putIfAbsent(m.ticketId, () => []).add(m);
    }

    final threads = <SupportTicketThread>[];
    for (final entry in byTicket.entries) {
      final msgs = List<ChatMessage>.from(entry.value)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final first = msgs.first;
      final latest = msgs.last;
      final threadResolved = msgs.every((m) => m.isResolved);

      if (isResolved != null && threadResolved != isResolved) {
        continue;
      }

      DateTime? resolvedAt;
      String? resolvedByName;
      if (threadResolved) {
        for (final m in msgs.reversed) {
          resolvedAt ??= m.resolvedAt;
          if (resolvedByName == null &&
              m.resolvedByName != null &&
              m.resolvedByName!.trim().isNotEmpty) {
            resolvedByName = m.resolvedByName;
          }
        }
        resolvedAt ??= latest.createdAt;
      }

      bool isUnread = false;
      if (viewer != null && !threadResolved) {
        final seenAt = viewedChatThreadsAt['${viewer.id}::${entry.key}'];
        if (viewer.role == UserRole.student) {
          final staffReplies = msgs.where(
            (m) => !m.isResolved && m.senderRole != UserRole.student,
          );
          if (staffReplies.isNotEmpty) {
            final latestReplyAt = staffReplies
                .map((m) => m.createdAt)
                .reduce((a, b) => a.isAfter(b) ? a : b);
            isUnread = seenAt == null || latestReplyAt.isAfter(seenAt);
          }
        } else {
          final studentMsgs = msgs.where(
            (m) => !m.isResolved && m.senderRole == UserRole.student,
          );
          if (studentMsgs.isNotEmpty) {
            final latestStudentAt = studentMsgs
                .map((m) => m.createdAt)
                .reduce((a, b) => a.isAfter(b) ? a : b);
            isUnread = seenAt == null || latestStudentAt.isAfter(seenAt);
          }
        }
      }

      threads.add(
        SupportTicketThread(
          ticketId: entry.key,
          studentId: first.studentId,
          studentName: first.studentName,
          roomId: first.roomId,
          roomName: first.roomName,
          stationNumber: first.stationNumber,
          topic: first.ticketTopic,
          title: first.ticketTitle,
          isResolved: threadResolved,
          resolvedAt: resolvedAt,
          resolvedByName: resolvedByName,
          messages: msgs,
          isUnread: isUnread,
        ),
      );
    }

    threads.sort((a, b) {
      final aTime = a.isResolved ? (a.resolvedAt ?? a.lastActivityAt) : a.lastActivityAt;
      final bTime = b.isResolved ? (b.resolvedAt ?? b.lastActivityAt) : b.lastActivityAt;
      return bTime.compareTo(aTime);
    });
    return threads;
  }

  int get unreadCustodianThreadsCount {
    final viewer = currentUser;
    if (viewer == null || viewer.role == UserRole.student) return 0;
    return buildTicketThreads(isResolved: false).where((t) => t.isUnread).length;
  }

  int get unreadStudentChatCount {
    final viewer = currentUser;
    if (viewer == null || viewer.role != UserRole.student) return 0;
    return buildTicketThreads(
      onlyForStudentId: viewer.id,
      isResolved: false,
    ).where((t) => t.isUnread).length;
  }

  int get unreadBookingPassCount {
    final viewer = currentUser;
    if (viewer == null || viewer.role != UserRole.student) return 0;
    final active = activeBookingForCurrentUser;
    if (active == null) return 0;
    final signature = '${active.id}:${active.status.dbValue}';
    return viewedBookingPassByUser[viewer.id] == signature ? 0 : 1;
  }

  bool get bookingRemindersEnabled {
    final viewer = currentUser;
    if (viewer == null) return true;
    return bookingRemindersByUser[viewer.id] ?? true;
  }

  int get availableStationsNowCount {
    final openRoomIds = rooms
        .where((r) => r.status == RoomStatus.open)
        .map((r) => r.id)
        .toSet();
    return stations
        .where(
          (s) =>
              openRoomIds.contains(s.roomId) &&
              s.status == PcStatus.available &&
              !s.isDefective,
        )
        .length;
  }

  int get checkedInSessionsCount => bookings
      .where(
        (b) =>
            b.status == BookingStatus.checkedIn ||
            b.status == BookingStatus.completed,
      )
      .length;

  int get operationalStationsCount => stations
      .where((s) => !s.isDefective && s.status != PcStatus.maintenance)
      .length;

  int get currentUserBookingsThisWeek {
    final viewer = currentUser;
    if (viewer == null) return 0;
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return bookings
        .where(
          (b) =>
              b.studentId == viewer.id &&
              b.status != BookingStatus.cancelled &&
              b.scheduledStart.isAfter(cutoff),
        )
        .length;
  }

  int get currentUserSemesterBookingsCount {
    final viewer = currentUser;
    if (viewer == null) return 0;
    return bookings
        .where(
          (b) =>
              b.studentId == viewer.id && b.status != BookingStatus.cancelled,
        )
        .length;
  }

  double get currentUserSemesterHours {
    final viewer = currentUser;
    if (viewer == null) return 0.0;
    return bookings
        .where(
          (b) =>
              b.studentId == viewer.id &&
              (b.status == BookingStatus.completed ||
                  b.status == BookingStatus.checkedIn),
        )
        .fold<double>(0.0, (sum, b) => sum + b.durationHours.toDouble());
  }

  int get notificationBadgeCount {
    final viewer = currentUser;
    if (viewer == null) return 0;
    switch (viewer.role) {
      case UserRole.student:
        return unreadBookingPassCount +
            unreadStudentChatCount +
            (viewer.strikeCount > 0 ? 1 : 0);
      case UserRole.custodian:
        return pendingCheckInBookings.length +
            overstayCheckedInBookings.length +
            unreadCustodianThreadsCount +
            maintenanceTickets.where((t) => !t.isResolved).length;
      case UserRole.admin:
        return maintenanceTickets.where((t) => !t.isResolved).length +
            users
                .where((u) => u.role == UserRole.student && u.isSuspended)
                .length;
    }
  }

  /// True while the initial post-authentication snapshot fetch from the remote
  /// repository is still in flight and no cached rooms exist yet.
  bool get isInitialLoading => !hasCompletedInitialSync && rooms.isEmpty;
}

/// Application state & business-rule controller enforcing LabSlot use cases
/// (booking limits, 10-minute grace deadlines, 3-strike fair-use suspension,
/// room-closure penalty exemption, defect accountability, and report metrics)
/// while delegating all remote and local persistence to [LabSlotRepository]
/// and [LocalPreferencesRepository].
class LabSlotController extends Notifier<LabSlotState> {
  static const List<String> allSoftwareTags = [
    'Flutter',
    'Android Studio',
    'VS Code',
    'Cisco Packet Tracer',
    'AutoCAD 2025',
    'Blender 3D',
    'Docker',
  ];

  static final RegExp _sixDigitStudentIdRegex = RegExp(r'^\d{6}$');

  LabSlotRepository get _repo => ref.read(labSlotRepositoryProvider);
  LocalPreferencesRepository get _localPrefs =>
      ref.read(localPreferencesRepositoryProvider);

  // Used strictly when running offline unit/widget tests without Supabase
  @visibleForTesting
  static const String offlineTestResetCode = '654321';
  static final RegExp _otpCodeRegex = RegExp(r'^\d{6,8}$');

  final Map<String, String> _offlinePasswords = {};
  final Set<String> _expiringBookingIds = {};
  String? _offlinePendingRecoveryEmail;
  String? _offlinePendingOtpCode;
  String? _pendingOtpTargetEmail;
  String? _pendingOtpIdentifier;
  bool _localCacheLoaded = false;
  bool _syncInFlight = false;
  DateTime? _lastGhostRpcAt;
  final Random _rng = Random();
  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _realtimeChannel;
  Timer? _syncDebounce;
  Timer? _liveSyncTimer;
  Timer? _ghostSweepTimer;

  String _nextId(String _) {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int start, int end) => bytes
        .sublist(start, end)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  void clearSyncError() {
    if (state.lastSyncError != null) {
      state = state.copyWith(clearLastSyncError: true);
    }
  }

  void clearPendingAuthNotice() {
    if (state.pendingAuthNotice != null) {
      state = state.copyWith(clearPendingAuthNotice: true);
    }
  }

  void clearPasswordRecoveryEmail() {
    if (state.passwordRecoveryEmail != null) {
      state = state.copyWith(clearPasswordRecoveryEmail: true);
    }
  }

  /// Loads cached seen-thread timestamps via [LocalPreferencesRepository] so
  /// unread badges stay cleared across restarts until a newer message arrives.
  Future<void> _ensureLocalChatCacheLoaded() async {
    if (!_repo.isLiveConnected || _localCacheLoaded) return;
    _localCacheLoaded = true;
    final parsedChats = await _localPrefs.loadViewedChatThreads();
    if (parsedChats.isNotEmpty) {
      state = state.copyWith(
        viewedChatThreadsAt: {...parsedChats, ...state.viewedChatThreadsAt},
      );
    }
    final parsedBookings = await _localPrefs.loadViewedBookingPasses();
    if (parsedBookings.isNotEmpty) {
      state = state.copyWith(
        viewedBookingPassByUser: {
          ...parsedBookings,
          ...state.viewedBookingPassByUser,
        },
      );
    }
    final parsedReminders = await _localPrefs.loadBookingReminders();
    if (parsedReminders.isNotEmpty) {
      state = state.copyWith(
        bookingRemindersByUser: {
          ...parsedReminders,
          ...state.bookingRemindersByUser,
        },
      );
    }
  }

  Future<void> _persistBookingReminders(Map<String, bool> map) async {
    if (!_repo.isLiveConnected) return;
    await _localPrefs.saveBookingReminders(map);
  }

  Future<void> _persistViewedChatThreads(Map<String, DateTime> map) async {
    if (!_repo.isLiveConnected) return;
    await _localPrefs.saveViewedChatThreads(map);
  }

  Future<void> _persistViewedBookingPass(Map<String, String> map) async {
    if (!_repo.isLiveConnected) return;
    await _localPrefs.saveViewedBookingPasses(map);
  }

  void markStudentBookingPassViewed() {
    final viewer = state.currentUser;
    if (viewer == null || viewer.role != UserRole.student) return;
    final active = state.activeBookingForCurrentUser;
    if (active == null) return;
    final signature = '${active.id}:${active.status.dbValue}';
    if (state.viewedBookingPassByUser[viewer.id] == signature) return;
    final nextMap = {...state.viewedBookingPassByUser, viewer.id: signature};
    state = state.copyWith(viewedBookingPassByUser: nextMap);
    unawaited(_persistViewedBookingPass(nextMap));
  }

  /// Background sweep so expired 10-minute grace bookings auto-release even when
  /// Custodian or Admin (rather than StudentBookingPassTab) is viewing the app.
  void _sweepExpiredGhostSlots() {
    final now = DateTime.now();
    final expiredIds = state.bookings
        .where(
          (b) =>
              b.status == BookingStatus.reserved &&
              !_expiringBookingIds.contains(b.id) &&
              now.isAfter(b.gracePeriodDeadline),
        )
        .map((b) => b.id)
        .toList();
    for (final bookingId in expiredIds) {
      triggerGhostSlotAutoRelease(bookingId, force: false);
    }
  }

  @override
  LabSlotState build() {
    _ghostSweepTimer?.cancel();
    _ghostSweepTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _sweepExpiredGhostSlots(),
    );

    ref.onDispose(() {
      _syncDebounce?.cancel();
      _liveSyncTimer?.cancel();
      _ghostSweepTimer?.cancel();
      unawaited(_authSubscription?.cancel());
      if (_realtimeChannel != null) {
        unawaited(_repo.unsubscribeChannel(_realtimeChannel));
        _realtimeChannel = null;
      }
    });

    final live = _repo.isLiveConnected;
    if (live) {
      Future.microtask(_bootstrapSupabaseSessionAndRealtime);
    }

    return LabSlotState(
      currentUser: null,
      users: const [],
      rooms: const [],
      stations: const [],
      bookings: const [],
      maintenanceTickets: const [],
      chatMessages: const [],
      auditLogs: const [],
      selectedRoomId: '',
      selectedSoftwareFilters: const {},
      hasCompletedInitialSync: !live,
    );
  }

  Future<void> _bootstrapSupabaseSessionAndRealtime() async {
    if (!_repo.isLiveConnected) return;

    await _ensureLocalChatCacheLoaded();

    final coldStartRecovery = SupabaseConfig.consumePendingPasswordRecovery();
    final coldStartLinkError = SupabaseConfig.consumePendingAuthLinkError();
    SupabaseConfig.detachEarlyAuthListener();

    if (coldStartLinkError != null) {
      state = state.copyWith(pendingAuthNotice: coldStartLinkError);
    }

    if (coldStartRecovery) {
      final recoveryEmail = _repo.currentAuthUser?.email;
      state = state.copyWith(
        isPasswordRecoveryMode: true,
        passwordRecoveryEmail: recoveryEmail,
        clearCurrentUser: true,
      );
    }

    _authSubscription ??= _repo.onAuthStateChange?.listen(
      (authState) {
        final event = authState.event;
        final token = authState.session?.accessToken;
        if (event == AuthChangeEvent.passwordRecovery) {
          unawaited(_teardownRealtimeSubscriptions());
          _liveSyncTimer?.cancel();
          _liveSyncTimer = null;
          state = state.copyWith(
            isPasswordRecoveryMode: true,
            passwordRecoveryEmail:
                authState.session?.user.email ?? _repo.currentAuthUser?.email,
            clearCurrentUser: true,
            clearPendingAuthNotice: true,
          );
          return;
        }
        if (event == AuthChangeEvent.signedIn ||
            event == AuthChangeEvent.tokenRefreshed) {
          if (state.isPasswordRecoveryMode) return;
          if (token != null) {
            unawaited(
              _activateLiveSyncForSession(
                token,
                resubscribe: event == AuthChangeEvent.signedIn,
              ),
            );
          }
        } else if (event == AuthChangeEvent.signedOut) {
          unawaited(_teardownRealtimeSubscriptions());
          _liveSyncTimer?.cancel();
          _liveSyncTimer = null;
        }
      },
      onError: (Object error, StackTrace _) {
        state = state.copyWith(
          pendingAuthNotice: SupabaseConfig.formatAuthLinkError(error),
        );
      },
    );

    // Do not auto-restore into LabSlotShell while awaiting new password entry
    if (state.isPasswordRecoveryMode) {
      return;
    }

    // Restore persisted Supabase Auth session if a user is already logged in
    final session = _repo.currentSession;
    final authUser = session?.user ?? _repo.currentAuthUser;
    if (authUser != null && state.currentUser == null) {
      try {
        final profile = await _repo.fetchProfileById(authUser.id);
        if (profile != null) {
          state = state.copyWith(
            currentUser: profile,
            users: state.users.any((u) => u.id == profile.id)
                ? state.users
                : [profile, ...state.users],
          );
        }
      } catch (_) {
        // Stay on login screen if profile fetch fails
      }
    }

    if (session != null) {
      await _activateLiveSyncForSession(
        session.accessToken,
        resubscribe: true,
      );
      await syncFromSupabase();
    }
  }

  Future<void> _activateLiveSyncForSession(
    String? accessToken, {
    required bool resubscribe,
  }) async {
    if (accessToken != null && accessToken.isNotEmpty) {
      try {
        await _repo.setRealtimeAuth(accessToken);
      } catch (_) {}
    }
    if (resubscribe || _realtimeChannel == null) {
      await _teardownRealtimeSubscriptions();
      _setupRealtimeSubscriptions();
    }
    _startLiveSyncPolling();
  }

  Future<void> _teardownRealtimeSubscriptions() async {
    final existing = _realtimeChannel;
    _realtimeChannel = null;
    if (existing != null) {
      await _repo.unsubscribeChannel(existing);
    }
  }

  void _startLiveSyncPolling() {
    if (!_repo.isLiveConnected) return;
    _liveSyncTimer?.cancel();
    _liveSyncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (state.currentUser != null && !_syncInFlight) {
        unawaited(syncFromSupabase(silent: true));
      }
    });
  }

  void _setupRealtimeSubscriptions() {
    if (_realtimeChannel != null || !_repo.isLiveConnected) return;
    _realtimeChannel = _repo.subscribeToOperationalTables(
      _scheduleRealtimeSync,
    );
  }

  void _scheduleRealtimeSync() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 280), () {
      unawaited(syncFromSupabase(silent: true));
    });
  }

  void _syncToCloud(
    Future<void> Function(LabSlotRepository repo) task, {
    String actionLabel = 'Cloud sync',
  }) {
    if (!_repo.isLiveConnected) return;
    final repo = _repo;
    unawaited(
      task(repo).catchError((Object error) {
        final detail = error is PostgrestException
            ? error.message
            : error.toString();
        state = state.copyWith(lastSyncError: '$actionLabel failed: $detail');
        _scheduleRealtimeSync();
      }),
    );
  }

  void _recordAuditLog({
    required String action,
    required String details,
    UserProfile? explicitActor,
  }) {
    final actor = explicitActor ?? state.currentUser;
    final entry = AuditLog(
      id: _nextId('aud'),
      actorId: actor?.id,
      actorName: actor?.fullName ?? 'System',
      actorRole: actor?.role.dbValue ?? 'system',
      action: action,
      details: details,
      createdAt: DateTime.now(),
    );

    state = state.copyWith(auditLogs: [entry, ...state.auditLogs]);
    _syncToCloud(
      (repo) => repo.insertAuditLog(entry),
      actionLabel: 'Audit log',
    );
  }

  Future<ActionResult> syncFromSupabase({bool silent = false}) async {
    if (!_repo.isLiveConnected) {
      return const ActionResult.err('Supabase client is not initialized.');
    }
    if (_syncInFlight) {
      return const ActionResult.ok('Sync already in progress.');
    }

    _syncInFlight = true;
    await _ensureLocalChatCacheLoaded();
    if (!silent) {
      state = state.copyWith(isSyncing: true);
    }
    try {
      // Trigger server-side 10-minute ghost-slot auto-release RPC periodically
      final now = DateTime.now();
      if (_lastGhostRpcAt == null ||
          now.difference(_lastGhostRpcAt!) >= const Duration(seconds: 30)) {
        _lastGhostRpcAt = now;
        try {
          await _repo.releaseExpiredGhostSlotsRpc();
        } catch (_) {}
      }

      final snapshot = await _repo.fetchFullSnapshot();

      final currentId = state.currentUser?.id;
      UserProfile? updatedCurrent = state.currentUser;
      if (currentId != null) {
        final match = snapshot.users.where((u) => u.id == currentId);
        if (match.isNotEmpty) {
          updatedCurrent = match.first;
        }
      }

      String nextSelectedRoomId = state.selectedRoomId;
      if (snapshot.rooms.isEmpty) {
        nextSelectedRoomId = '';
      } else if (!snapshot.rooms.any((r) => r.id == nextSelectedRoomId)) {
        nextSelectedRoomId = snapshot.rooms.first.id;
      }

      state = state.copyWith(
        users: snapshot.users,
        rooms: snapshot.rooms,
        stations: snapshot.stations,
        bookings: snapshot.bookings,
        maintenanceTickets: snapshot.maintenanceTickets,
        chatMessages: snapshot.chatMessages,
        auditLogs: snapshot.auditLogs,
        currentUser: updatedCurrent,
        selectedRoomId: nextSelectedRoomId,
        isSyncing: false,
        hasCompletedInitialSync: true,
      );

      return const ActionResult.ok('Synced live data from Supabase.');
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        hasCompletedInitialSync: true,
      );
      return ActionResult.err('Sync failed: $e');
    } finally {
      _syncInFlight = false;
    }
  }

  // ===========================================================================
  // AUTH (Real Supabase Auth + 6-Digit Student ID Support)
  // ===========================================================================
  @visibleForTesting
  void switchActiveAccount(String userId) {
    if (_repo.isLiveConnected) return;
    final match = state.users.where((u) => u.id == userId);
    if (match.isEmpty) return;
    state = state.copyWith(currentUser: match.first);
  }

  ActionResult _mapCloudAuthError(
    Object error, {
    required String fallbackPrefix,
  }) {
    final raw = error is AuthException ? error.message : error.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('email not confirmed')) {
      return const ActionResult.err(
        'Email not confirmed yet. Check your inbox for the verification link, or disable "Confirm email" in Supabase Auth settings.',
      );
    }
    if (lower.contains('rate limit') ||
        lower.contains('over_email_send_rate_limit') ||
        lower.contains('for security purposes, you can only request this after')) {
      return const ActionResult.err(
        'Too many reset code requests. Please wait a minute before requesting another code.',
      );
    }
    if (lower.contains('token has expired') ||
        lower.contains('otp_expired') ||
        lower.contains('token is invalid') ||
        (lower.contains('invalid') && lower.contains('token'))) {
      return const ActionResult.err(
        'Invalid or expired verification code. Please check the code in your email or request a new one.',
      );
    }
    if (lower.contains('new password should be different')) {
      return const ActionResult.err(
        'Please choose a new password that is different from your previous password.',
      );
    }
    if (raw.contains('Failed to fetch') ||
        raw.contains('SocketException') ||
        raw.contains('ClientException')) {
      return const ActionResult.err(
        'Cannot reach Supabase server. Your current ISP/IPv6 DNS failed to resolve Supabase — enable Browser Secure DNS (Cloudflare 1.1.1.1 / Google) or switch Windows DNS to 1.1.1.1.',
      );
    }
    if (error is AuthException) {
      return ActionResult.err(error.message);
    }
    return ActionResult.err('$fallbackPrefix: $error');
  }

  String _maskEmailForDisplay(String email) {
    final parts = email.split('@');
    if (parts.length != 2 || parts.first.isEmpty) return email;
    final local = parts.first;
    final domain = parts.last;
    if (local.length <= 2) {
      return '${local[0]}***@$domain';
    }
    return '${local.substring(0, 2)}***@$domain';
  }

  Future<ActionResult> requestPasswordReset({
    required String identifier,
  }) async {
    final trimmedInput = identifier.trim();
    if (trimmedInput.isEmpty) {
      return const ActionResult.err(
        'Please enter your registered Email or 6-Digit Student ID.',
      );
    }

    final isSixDigitId = _sixDigitStudentIdRegex.hasMatch(trimmedInput);
    String resolvedEmail = trimmedInput.toLowerCase();

    if (!isSixDigitId &&
        (!resolvedEmail.contains('@') || !resolvedEmail.contains('.'))) {
      return const ActionResult.err(
        'Please enter a valid email address or a 6-digit Student ID.',
      );
    }

    if (_repo.isLiveConnected) {
      try {
        if (isSixDigitId) {
          final lookedUpEmail = await _repo.resolveEmailByStudentId(
            trimmedInput,
          );
          if (lookedUpEmail == null) {
            return ActionResult.err(
              'No student account found with Student ID "$trimmedInput".',
            );
          }
          resolvedEmail = lookedUpEmail.toLowerCase();
        }

        await _repo.requestPasswordResetEmail(
          email: resolvedEmail,
          redirectTo: SupabaseConfig.passwordResetRedirectUrl,
        );

        _pendingOtpTargetEmail = resolvedEmail;
        _pendingOtpIdentifier = trimmedInput.toLowerCase();

        if (isSixDigitId) {
          return ActionResult.ok(
            'Verification code sent to ${_maskEmailForDisplay(resolvedEmail)}. Enter the code from your email to reset your password.',
          );
        }
        return ActionResult.ok(
          'If an account exists for $resolvedEmail, a verification code has been sent. Enter the code below to reset your password.',
        );
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Password reset failed');
      }
    }

    // Offline unit-test mode
    if (isSixDigitId) {
      final byId = state.users.where((u) => u.studentIdNumber == trimmedInput);
      if (byId.isEmpty) {
        return ActionResult.err(
          'No student account found with Student ID "$trimmedInput".',
        );
      }
      resolvedEmail = byId.first.email.toLowerCase();
    } else {
      final byEmail = state.users.where(
        (u) => u.email.toLowerCase() == resolvedEmail,
      );
      if (byEmail.isEmpty) {
        return ActionResult.err(
          'No account found with email "$resolvedEmail".',
        );
      }
    }

    _pendingOtpTargetEmail = resolvedEmail;
    _pendingOtpIdentifier = trimmedInput.toLowerCase();
    _offlinePendingRecoveryEmail = resolvedEmail;
    _offlinePendingOtpCode = offlineTestResetCode;
    if (isSixDigitId) {
      return ActionResult.ok(
        'Verification code sent to ${_maskEmailForDisplay(resolvedEmail)}. Enter the code from your email to reset your password.',
      );
    }
    return ActionResult.ok(
      'If an account exists for $resolvedEmail, a verification code has been sent. Enter the code below to reset your password.',
    );
  }

  /// Verifies the 6-to-8 digit email recovery OTP code (`OtpType.recovery`) and
  /// transitions the app into `isPasswordRecoveryMode` (`ResetPasswordScreen`).
  Future<ActionResult> verifyPasswordResetCode({
    required String identifier,
    required String code,
  }) async {
    final cleanCode = code.trim().replaceAll(RegExp(r'\s+'), '');
    if (!_otpCodeRegex.hasMatch(cleanCode)) {
      return const ActionResult.err(
        'Please enter the 6-digit verification code sent to your email.',
      );
    }

    final trimmedInput = identifier.trim();
    if (trimmedInput.isEmpty &&
        (_pendingOtpTargetEmail == null || _pendingOtpTargetEmail!.isEmpty)) {
      return const ActionResult.err(
        'Please enter your registered Email or 6-Digit Student ID.',
      );
    }

    String resolvedEmail = trimmedInput.toLowerCase();
    final isSixDigitId = _sixDigitStudentIdRegex.hasMatch(trimmedInput);

    if (trimmedInput.isEmpty && _pendingOtpTargetEmail != null) {
      resolvedEmail = _pendingOtpTargetEmail!;
    } else if (_pendingOtpTargetEmail != null &&
        _pendingOtpIdentifier == trimmedInput.toLowerCase()) {
      resolvedEmail = _pendingOtpTargetEmail!;
    } else if (!isSixDigitId &&
        (!resolvedEmail.contains('@') || !resolvedEmail.contains('.'))) {
      return const ActionResult.err(
        'Please enter a valid email address or a 6-digit Student ID.',
      );
    }

    if (_repo.isLiveConnected) {
      try {
        if (isSixDigitId && !resolvedEmail.contains('@')) {
          final lookedUpEmail = await _repo.resolveEmailByStudentId(
            trimmedInput,
          );
          if (lookedUpEmail == null) {
            return ActionResult.err(
              'No student account found with Student ID "$trimmedInput".',
            );
          }
          resolvedEmail = lookedUpEmail.toLowerCase();
        }

        final authRes = await _repo.verifyPasswordResetOtp(
          email: resolvedEmail,
          token: cleanCode,
        );
        if (authRes.session == null && _repo.currentSession == null) {
          return const ActionResult.err(
            'Invalid or expired verification code. Please request a new code.',
          );
        }

        await _teardownRealtimeSubscriptions();
        _liveSyncTimer?.cancel();
        _liveSyncTimer = null;
        _pendingOtpTargetEmail = null;
        _pendingOtpIdentifier = null;

        state = state.copyWith(
          isPasswordRecoveryMode: true,
          passwordRecoveryEmail: authRes.user?.email ?? resolvedEmail,
          clearCurrentUser: true,
          clearPendingAuthNotice: true,
        );
        return const ActionResult.ok(
          'Code verified! Please set your new password.',
        );
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Code verification failed');
      }
    }

    // Offline unit-test mode
    if (isSixDigitId && !resolvedEmail.contains('@')) {
      final byId = state.users.where((u) => u.studentIdNumber == trimmedInput);
      if (byId.isEmpty) {
        return ActionResult.err(
          'No student account found with Student ID "$trimmedInput".',
        );
      }
      resolvedEmail = byId.first.email.toLowerCase();
    }

    final matchingUser = state.users.where(
      (u) => u.email.toLowerCase() == resolvedEmail,
    );
    if (matchingUser.isEmpty) {
      return ActionResult.err('No account found for "$trimmedInput".');
    }
    if (_offlinePendingOtpCode == null ||
        _offlinePendingRecoveryEmail != resolvedEmail ||
        cleanCode != _offlinePendingOtpCode) {
      return const ActionResult.err(
        'Invalid or expired verification code. Please check the code in your email or request a new one.',
      );
    }

    _offlinePendingOtpCode = null;
    _pendingOtpTargetEmail = null;
    _pendingOtpIdentifier = null;
    state = state.copyWith(
      isPasswordRecoveryMode: true,
      passwordRecoveryEmail: resolvedEmail,
      clearCurrentUser: true,
      clearPendingAuthNotice: true,
    );
    return const ActionResult.ok('Code verified! Please set your new password.');
  }

  @visibleForTesting
  void enterPasswordRecoveryForTesting(String email) {
    if (_repo.isLiveConnected) return;
    final clean = email.trim().toLowerCase();
    _offlinePendingRecoveryEmail = clean;
    state = state.copyWith(
      isPasswordRecoveryMode: true,
      passwordRecoveryEmail: clean,
      clearCurrentUser: true,
      clearPendingAuthNotice: true,
    );
  }

  Future<ActionResult> completePasswordReset({
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword.length < 6) {
      return const ActionResult.err(
        'New password must be at least 6 characters long.',
      );
    }
    if (confirmPassword.isEmpty) {
      return const ActionResult.err('Please confirm your new password.');
    }
    if (newPassword != confirmPassword) {
      return const ActionResult.err('Passwords do not match.');
    }

    if (_repo.isLiveConnected) {
      if (_repo.currentSession == null) {
        state = state.copyWith(
          isPasswordRecoveryMode: false,
          clearCurrentUser: true,
        );
        return const ActionResult.err(
          'Your password recovery session expired. Please request a new reset code.',
        );
      }

      try {
        final recoveredEmail =
            _repo.currentAuthUser?.email ?? state.passwordRecoveryEmail;
        await _repo.updateCurrentUserPassword(newPassword);
        await _teardownRealtimeSubscriptions();
        _liveSyncTimer?.cancel();
        _liveSyncTimer = null;
        await _repo.signOut();

        state = state.copyWith(
          isPasswordRecoveryMode: false,
          passwordRecoveryEmail: recoveredEmail,
          pendingAuthNotice:
              'Password updated successfully! Please sign in with your new password.',
          pendingAuthNoticeIsError: false,
          clearCurrentUser: true,
          clearLastSyncError: true,
          clearSelectedInboxTicket: true,
          clearSelectedStudentTicket: true,
        );
        return const ActionResult.ok(
          'Password updated successfully! Please sign in with your new password.',
        );
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Password update failed');
      }
    }

    // Offline unit-test mode
    final targetEmail =
        state.passwordRecoveryEmail ?? _offlinePendingRecoveryEmail;
    if (targetEmail == null || targetEmail.isEmpty) {
      return const ActionResult.err(
        'No active password recovery session found.',
      );
    }
    final matchingUsers = state.users.where(
      (u) => u.email.toLowerCase() == targetEmail.toLowerCase(),
    );
    if (matchingUsers.isEmpty) {
      return const ActionResult.err('Account no longer exists.');
    }

    _offlinePasswords[targetEmail.toLowerCase()] = newPassword;
    _offlinePendingRecoveryEmail = null;
    state = state.copyWith(
      isPasswordRecoveryMode: false,
      passwordRecoveryEmail: targetEmail.toLowerCase(),
      pendingAuthNotice:
          'Password updated successfully! Please sign in with your new password.',
      pendingAuthNoticeIsError: false,
      clearCurrentUser: true,
      clearLastSyncError: true,
    );
    return const ActionResult.ok(
      'Password updated successfully! Please sign in with your new password.',
    );
  }

  Future<void> cancelPasswordRecovery() async {
    _liveSyncTimer?.cancel();
    _liveSyncTimer = null;
    _offlinePendingRecoveryEmail = null;
    _offlinePendingOtpCode = null;
    _pendingOtpTargetEmail = null;
    _pendingOtpIdentifier = null;
    if (_repo.isLiveConnected) {
      await _teardownRealtimeSubscriptions();
      try {
        await _repo.signOut();
      } catch (_) {}
    }
    state = state.copyWith(
      isPasswordRecoveryMode: false,
      clearPasswordRecoveryEmail: true,
      clearCurrentUser: true,
      clearLastSyncError: true,
    );
  }

  Future<ActionResult> signInWithCredentials({
    required String identifier,
    required String password,
  }) async {
    final trimmedInput = identifier.trim();
    if (trimmedInput.isEmpty || password.isEmpty) {
      return const ActionResult.err(
        'Please enter your Email or 6-Digit Student ID and password.',
      );
    }

    String resolvedEmail = trimmedInput.toLowerCase();
    final isSixDigitId = _sixDigitStudentIdRegex.hasMatch(trimmedInput);

    if (_repo.isLiveConnected) {
      try {
        if (isSixDigitId) {
          final lookedUpEmail = await _repo.resolveEmailByStudentId(
            trimmedInput,
          );
          if (lookedUpEmail == null) {
            return ActionResult.err(
              'No student account found with Student ID "$trimmedInput".',
            );
          }
          resolvedEmail = lookedUpEmail.toLowerCase();
        }

        final res = await _repo.signInWithPassword(
          email: resolvedEmail,
          password: password,
        );
        if (res.user == null) {
          return const ActionResult.err('Invalid login credentials.');
        }

        final existingProfile = await _repo.fetchProfileById(res.user!.id);

        final UserProfile profile;
        if (existingProfile != null) {
          profile = existingProfile;
        } else {
          // Never trust user_metadata['role'] for authorization; always default to student
          final meta = res.user!.userMetadata ?? const <String, dynamic>{};
          profile = UserProfile(
            id: res.user!.id,
            studentIdNumber: meta['student_id_number']?.toString(),
            email: resolvedEmail,
            fullName:
                meta['full_name']?.toString() ?? resolvedEmail.split('@').first,
            role: UserRole.student,
            courseDepartment:
                meta['course_department']?.toString() ??
                'BS Information Technology',
          );
          await _repo.upsertProfile(profile);
        }

        state = state.copyWith(
          currentUser: profile,
          users: state.users.any((u) => u.id == profile.id)
              ? state.users
              : [profile, ...state.users],
          hasCompletedInitialSync: state.rooms.isNotEmpty,
          clearLastSyncError: true,
        );
        await _activateLiveSyncForSession(
          res.session?.accessToken,
          resubscribe: true,
        );
        await syncFromSupabase();
        return ActionResult.ok('Welcome back, ${profile.fullName}!');
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Login failed');
      }
    }

    // Offline unit-test mode (verifies real matching password)
    if (isSixDigitId) {
      final byId = state.users.where((u) => u.studentIdNumber == trimmedInput);
      if (byId.isEmpty) {
        return ActionResult.err(
          'No student account found with Student ID "$trimmedInput".',
        );
      }
      resolvedEmail = byId.first.email.toLowerCase();
    }

    final match = state.users.where(
      (u) => u.email.toLowerCase() == resolvedEmail,
    );
    if (match.isEmpty) {
      return const ActionResult.err('Invalid email/Student ID or password.');
    }
    final expectedPassword = _offlinePasswords[resolvedEmail];
    if (expectedPassword == null || expectedPassword != password) {
      return const ActionResult.err('Invalid email/Student ID or password.');
    }

    state = state.copyWith(currentUser: match.first);
    return ActionResult.ok('Welcome back, ${match.first.fullName}!');
  }

  Future<ActionResult> signUpWithCredentials({
    required String email,
    required String password,
    required String fullName,
    String? studentIdNumber,
    required String courseDepartment,
    UserRole role = UserRole.student,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = fullName.trim();
    final cleanIdNum = studentIdNumber?.trim();

    if (cleanName.isEmpty || cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      return const ActionResult.err(
        'Please enter a valid full name and email address.',
      );
    }
    if (password.length < 6) {
      return const ActionResult.err(
        'Password must be at least 6 characters long.',
      );
    }

    final hasStudentId = cleanIdNum != null && cleanIdNum.isNotEmpty;
    if (role == UserRole.student && hasStudentId) {
      if (!_sixDigitStudentIdRegex.hasMatch(cleanIdNum)) {
        return const ActionResult.err(
          'Student ID must be exactly 6 numeric digits (e.g., 123456) or left blank.',
        );
      }
    }

    final effectiveStudentId = (role == UserRole.student && hasStudentId)
        ? cleanIdNum
        : null;
    final cleanDept = courseDepartment.trim().isEmpty
        ? (role == UserRole.student
              ? 'BS Information Technology'
              : role == UserRole.custodian
              ? 'Campus Laboratory Services'
              : 'ITS Administration')
        : courseDepartment.trim();

    String newUserId = _nextId('usr');

    if (_repo.isLiveConnected) {
      try {
        if (effectiveStudentId != null) {
          final existingEmail = await _repo.resolveEmailByStudentId(
            effectiveStudentId,
          );
          if (existingEmail != null) {
            return ActionResult.err(
              'Student ID "$effectiveStudentId" is already registered.',
            );
          }
        }

        final authRes = await _repo.signUp(
          email: cleanEmail,
          password: password,
          metadata: {
            'full_name': cleanName,
            'student_id_number': ?effectiveStudentId,
            'course_department': cleanDept,
            'role': role.dbValue,
          },
        );
        if (authRes.user == null) {
          return const ActionResult.err(
            'Could not complete registration. Please check your details.',
          );
        }
        // When Confirm Email is enabled, Supabase returns an empty identities list
        // for already-registered emails instead of throwing an error.
        if (authRes.session == null &&
            authRes.user!.identities != null &&
            authRes.user!.identities!.isEmpty) {
          return ActionResult.err(
            'Email "$cleanEmail" is already registered. Please sign in or check your email.',
          );
        }

        newUserId = authRes.user!.id;

        // If Confirm Email is ON in Supabase Auth, session is null until verified.
        // The database trigger `handle_new_user` has already created the profile row;
        // calling upsert as anon would trigger RLS 42501.
        if (authRes.session == null) {
          return ActionResult.ok(
            'Account created for $cleanName! Please check $cleanEmail and confirm your email before signing in.',
          );
        }

        // Fetch profile auto-provisioned by `on_auth_user_created` trigger;
        // only insert from client if trigger row is absent.
        final existingProfile = await _repo.fetchProfileById(newUserId);

        final UserProfile newProfile;
        if (existingProfile != null) {
          newProfile = existingProfile;
        } else {
          newProfile = UserProfile(
            id: newUserId,
            studentIdNumber: effectiveStudentId,
            email: cleanEmail,
            fullName: cleanName,
            role: role,
            courseDepartment: cleanDept,
          );
          await _repo.insertProfile(newProfile);
        }

        state = state.copyWith(
          users: [
            newProfile,
            ...state.users.where((u) => u.id != newProfile.id),
          ],
          currentUser: newProfile,
          hasCompletedInitialSync: state.rooms.isNotEmpty,
          clearLastSyncError: true,
        );
        await _activateLiveSyncForSession(
          authRes.session?.accessToken,
          resubscribe: true,
        );
        _recordAuditLog(
          action: 'USER_REGISTERED',
          details:
              'Registered ${newProfile.fullName} (${newProfile.role.label})',
          explicitActor: newProfile,
        );
        await syncFromSupabase();
        return ActionResult.ok(
          'Account created for ${newProfile.fullName} (${newProfile.role.label}).',
        );
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Registration failed');
      }
    }

    // Offline unit-test mode
    if (state.users.any((u) => u.email.toLowerCase() == cleanEmail)) {
      return const ActionResult.err('Email address is already registered.');
    }
    if (effectiveStudentId != null &&
        state.users.any((u) => u.studentIdNumber == effectiveStudentId)) {
      return ActionResult.err(
        'Student ID "$effectiveStudentId" is already registered.',
      );
    }

    final newProfile = UserProfile(
      id: newUserId,
      studentIdNumber: effectiveStudentId,
      email: cleanEmail,
      fullName: cleanName,
      role: role,
      courseDepartment: cleanDept,
    );

    _offlinePasswords[cleanEmail] = password;
    state = state.copyWith(
      users: [newProfile, ...state.users],
      currentUser: newProfile,
    );
    _recordAuditLog(
      action: 'USER_REGISTERED',
      details: 'Registered ${newProfile.fullName} (${newProfile.role.label})',
      explicitActor: newProfile,
    );

    return ActionResult.ok(
      'Account created for ${newProfile.fullName} (${newProfile.role.label}).',
    );
  }

  void signOut() {
    _liveSyncTimer?.cancel();
    _liveSyncTimer = null;
    if (_repo.isLiveConnected) {
      unawaited(_teardownRealtimeSubscriptions());
      unawaited(_repo.signOut());
    }
    state = state.copyWith(
      clearCurrentUser: true,
      clearLastSyncError: true,
      clearSelectedInboxTicket: true,
      clearSelectedStudentTicket: true,
      clearStationStatusTabFilter: true,
      globalSearchQuery: '',
      isPasswordRecoveryMode: false,
      clearPasswordRecoveryEmail: true,
    );
  }

  void toggleBookingReminders(bool enabled) {
    final viewer = state.currentUser;
    if (viewer == null) return;
    final nextMap = {...state.bookingRemindersByUser, viewer.id: enabled};
    state = state.copyWith(bookingRemindersByUser: nextMap);
    unawaited(_persistBookingReminders(nextMap));
  }

  Future<ActionResult> updateCurrentUserProfile({
    required String fullName,
    String? studentIdNumber,
    required String programOrDepartment,
    String? yearLevel,
    String? staffId,
  }) async {
    final viewer = state.currentUser;
    if (viewer == null) {
      return const ActionResult.err('Authentication required.');
    }

    final cleanName = fullName.trim();
    if (cleanName.isEmpty) {
      return const ActionResult.err('Full name cannot be empty.');
    }

    final cleanId = studentIdNumber?.trim();
    final hasId = cleanId != null && cleanId.isNotEmpty;
    if (viewer.role == UserRole.student && hasId) {
      if (!_sixDigitStudentIdRegex.hasMatch(cleanId)) {
        return const ActionResult.err(
          'Student ID must be exactly 6 numeric digits (e.g., 556466) or left blank.',
        );
      }
      final duplicateLocal = state.users.any(
        (u) => u.id != viewer.id && u.studentIdNumber == cleanId,
      );
      if (duplicateLocal) {
        return ActionResult.err(
          'Student ID "$cleanId" is already assigned to another account.',
        );
      }
      if (_repo.isLiveConnected && cleanId != viewer.studentIdNumber) {
        try {
          final existingEmail = await _repo.resolveEmailByStudentId(cleanId);
          if (existingEmail != null &&
              existingEmail.toLowerCase() != viewer.email.toLowerCase()) {
            return ActionResult.err(
              'Student ID "$cleanId" is already assigned to another account.',
            );
          }
        } catch (_) {}
      }
    }

    final effectiveStudentId = (viewer.role == UserRole.student && hasId)
        ? cleanId
        : null;
    final baseProg = programOrDepartment.trim().isEmpty
        ? (viewer.role == UserRole.student
              ? viewer.parsedProgram
              : viewer.parsedDepartment)
        : programOrDepartment.trim();
    final cleanYear = yearLevel?.trim();
    final cleanStaffId = staffId?.trim().toUpperCase();
    if (viewer.role != UserRole.student &&
        cleanStaffId != null &&
        cleanStaffId.isNotEmpty &&
        !RegExp(r'^[A-Z]{2,4}-?\d{2,6}$').hasMatch(cleanStaffId)) {
      return const ActionResult.err(
        'Staff ID should follow campus format (e.g., LC-2048).',
      );
    }
    final String combinedCourseDept;
    if (viewer.role == UserRole.student &&
        cleanYear != null &&
        cleanYear.isNotEmpty) {
      combinedCourseDept = '$baseProg · $cleanYear';
    } else if (viewer.role != UserRole.student &&
        cleanStaffId != null &&
        cleanStaffId.isNotEmpty) {
      combinedCourseDept = '$baseProg · $cleanStaffId';
    } else {
      combinedCourseDept = baseProg;
    }

    final updatedProfile = UserProfile(
      id: viewer.id,
      studentIdNumber: effectiveStudentId,
      email: viewer.email,
      fullName: cleanName,
      role: viewer.role,
      courseDepartment: combinedCourseDept,
      strikeCount: viewer.strikeCount,
      isSuspended: viewer.isSuspended,
    );

    if (_repo.isLiveConnected) {
      try {
        await _repo.updateUserProfileDetails(updatedProfile);
      } catch (e) {
        final msg = e is PostgrestException ? e.message : e.toString();
        return ActionResult.err('Could not save profile changes: $msg');
      }
    }

    final updatedUsers = state.users
        .map((u) => u.id == updatedProfile.id ? updatedProfile : u)
        .toList();
    if (!updatedUsers.any((u) => u.id == updatedProfile.id)) {
      updatedUsers.insert(0, updatedProfile);
    }

    final updatedBookings = state.bookings.map((b) {
      if (b.studentId == updatedProfile.id) {
        return Booking(
          id: b.id,
          studentId: b.studentId,
          studentName: updatedProfile.fullName,
          studentIdNumber: updatedProfile.displayIdOrRole,
          roomId: b.roomId,
          roomName: b.roomName,
          stationId: b.stationId,
          stationNumber: b.stationNumber,
          courseworkTag: b.courseworkTag,
          scheduledStart: b.scheduledStart,
          scheduledEnd: b.scheduledEnd,
          durationHours: b.durationHours,
          gracePeriodDeadline: b.gracePeriodDeadline,
          checkInTime: b.checkInTime,
          checkOutTime: b.checkOutTime,
          status: b.status,
          qrAuthCode: b.qrAuthCode,
        );
      }
      return b;
    }).toList();

    state = state.copyWith(
      currentUser: updatedProfile,
      users: updatedUsers,
      bookings: updatedBookings,
    );

    _recordAuditLog(
      action: 'PROFILE_UPDATED',
      details:
          'Updated profile details for ${updatedProfile.fullName} (${updatedProfile.courseDepartment})',
      explicitActor: updatedProfile,
    );

    return const ActionResult.ok('Profile updated successfully.');
  }

  Future<ActionResult> changeCurrentUserPassword({
    required String newPassword,
    required String confirmPassword,
  }) async {
    final viewer = state.currentUser;
    if (viewer == null) {
      return const ActionResult.err('Authentication required.');
    }
    if (newPassword.length < 6) {
      return const ActionResult.err(
        'New password must be at least 6 characters long.',
      );
    }
    if (confirmPassword.isEmpty) {
      return const ActionResult.err('Please confirm your new password.');
    }
    if (newPassword != confirmPassword) {
      return const ActionResult.err('Passwords do not match.');
    }

    if (_repo.isLiveConnected) {
      try {
        await _repo.updateCurrentUserPassword(newPassword);
      } catch (e) {
        return _mapCloudAuthError(e, fallbackPrefix: 'Password change failed');
      }
    } else {
      _offlinePasswords[viewer.email.toLowerCase()] = newPassword;
    }

    _recordAuditLog(
      action: 'PASSWORD_CHANGED',
      details: 'Updated account password for ${viewer.email}',
    );

    return const ActionResult.ok('Account password updated successfully.');
  }

  // ===========================================================================
  // STUDENT USE CASE 1: Retrieve Live Lab and PC Availability (Filters)
  // ===========================================================================
  void selectRoom(String roomId) {
    state = state.copyWith(selectedRoomId: roomId);
  }

  void setGlobalSearchQuery(String query) {
    state = state.copyWith(globalSearchQuery: query);
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return;
    // If query directly matches another room's code or name, auto-focus that room
    final currentRoom = state.selectedRoom;
    final currentMatches = currentRoom != null &&
        (currentRoom.code.toLowerCase().contains(trimmed) ||
            currentRoom.name.toLowerCase().contains(trimmed));
    if (!currentMatches) {
      final matchingRoom = state.rooms.where(
        (r) =>
            r.code.toLowerCase().contains(trimmed) ||
            r.name.toLowerCase().contains(trimmed),
      );
      if (matchingRoom.isNotEmpty) {
        state = state.copyWith(selectedRoomId: matchingRoom.first.id);
      }
    }
  }

  void setStationStatusTabFilter(PcStatus? status) {
    if (status == null) {
      state = state.copyWith(
        clearStationStatusTabFilter: true,
        onlyAvailableFilter: false,
      );
    } else {
      state = state.copyWith(
        stationStatusTabFilter: status,
        onlyAvailableFilter: status == PcStatus.available,
      );
    }
  }

  void toggleSoftwareFilter(String tag) {
    final updated = Set<String>.from(state.selectedSoftwareFilters);
    if (updated.contains(tag)) {
      updated.remove(tag);
    } else {
      updated.add(tag);
    }
    state = state.copyWith(selectedSoftwareFilters: updated);
  }

  void setMinimumRamFilter(int ramGb) {
    state = state.copyWith(minimumRamFilterGb: ramGb);
  }

  void toggleOnlyAvailableFilter(bool value) {
    state = state.copyWith(
      onlyAvailableFilter: value,
      stationStatusTabFilter: value ? PcStatus.available : null,
      clearStationStatusTabFilter: !value,
    );
  }

  void clearAllFilters() {
    state = state.copyWith(
      selectedSoftwareFilters: const {},
      minimumRamFilterGb: 0,
      onlyAvailableFilter: false,
      clearStationStatusTabFilter: true,
      globalSearchQuery: '',
    );
  }

  // ===========================================================================
  // STUDENT USE CASE 2: Process PC Station Slot Reservation
  // ===========================================================================
  ActionResult reservePcStationSlot({
    required String stationId,
    required int durationHours,
    required String courseworkTag,
  }) {
    final user = state.currentUser;
    if (user == null) {
      return const ActionResult.err('Authentication required.');
    }

    // Validation 1: Fair-use 3-strike check
    if (user.isSuspended || user.strikeCount >= 3) {
      return const ActionResult.err(
        'Reservation could not be processed: Your account has an active 3-strike no-show restriction.',
      );
    }

    // Validation 2: Duration 1-2 hours check
    if (durationHours < 1 || durationHours > 2) {
      return const ActionResult.err(
        'Invalid slot duration: Bookings must be between 1 and 2 hours.',
      );
    }

    // Validation 3: Overlapping active reservation check
    if (state.activeBookingForCurrentUser != null) {
      return const ActionResult.err(
        'Reservation could not be processed: You already have an active booking pass.',
      );
    }

    final stationIndex = state.stations.indexWhere((s) => s.id == stationId);
    if (stationIndex == -1) {
      return const ActionResult.err('Selected PC station does not exist.');
    }
    final station = state.stations[stationIndex];
    final roomMatch = state.rooms.where((r) => r.id == station.roomId);
    if (roomMatch.isEmpty) {
      return const ActionResult.err('Laboratory room not found.');
    }
    final room = roomMatch.first;

    // Validation 4: Room open check
    if (room.status != RoomStatus.open) {
      return ActionResult.err(
        'Cannot book in ${room.name}: Room status is currently "${room.status.label}".',
      );
    }

    // Validation 5: PC station availability check
    if (station.status != PcStatus.available || station.isDefective) {
      return ActionResult.err(
        'Reservation could not be processed: ${station.stationNumber} is currently ${station.status.label}.',
      );
    }

    final now = DateTime.now();
    final codeSuffix = (1000 + now.microsecondsSinceEpoch % 8999)
        .toString()
        .padLeft(4, '0');
    final qrCode =
        'LS-$codeSuffix-${station.stationNumber.replaceAll('-', '')}';

    final newBooking = Booking(
      id: _nextId('bk'),
      studentId: user.id,
      studentName: user.fullName,
      studentIdNumber: user.displayIdOrRole,
      roomId: room.id,
      roomName: room.name,
      stationId: station.id,
      stationNumber: station.stationNumber,
      courseworkTag: courseworkTag,
      scheduledStart: now,
      scheduledEnd: now.add(Duration(hours: durationHours)),
      durationHours: durationHours,
      gracePeriodDeadline: now.add(const Duration(minutes: 10)),
      status: BookingStatus.reserved,
      qrAuthCode: qrCode,
    );

    final updatedStations = List<PcStation>.from(state.stations);
    updatedStations[stationIndex] = station.copyWith(status: PcStatus.reserved);

    state = state.copyWith(
      stations: updatedStations,
      bookings: [newBooking, ...state.bookings],
    );

    final updatedStation = updatedStations[stationIndex];
    _syncToCloud(
      (repo) => repo.insertBookingAndUpdateStation(newBooking, updatedStation),
      actionLabel: 'Reservation',
    );

    return ActionResult.ok(
      'Reserved ${station.stationNumber} in ${room.code}! Present QR pass ($qrCode) within 10 minutes.',
    );
  }

  // ===========================================================================
  // STUDENT USE CASE 3: Manage Active Booking Pass and Grace Period
  // ===========================================================================
  ActionResult cancelPendingBooking(String bookingId) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) {
      return const ActionResult.err('Booking record not found.');
    }
    final booking = state.bookings[idx];
    if (booking.status != BookingStatus.reserved) {
      return const ActionResult.err(
        'Only pending reservations can be cancelled directly by the student.',
      );
    }

    final updatedBookings = List<Booking>.from(state.bookings);
    updatedBookings[idx] = booking.copyWith(status: BookingStatus.cancelled);

    final updatedStations = state.stations.map((s) {
      if (s.id == booking.stationId) {
        return s.copyWith(
          status: s.isDefective ? PcStatus.maintenance : PcStatus.available,
        );
      }
      return s;
    }).toList();

    state = state.copyWith(
      bookings: updatedBookings,
      stations: updatedStations,
    );

    final updatedBooking = updatedBookings[idx];
    final targetStation = updatedStations.where(
      (s) => s.id == booking.stationId,
    );
    _syncToCloud(
      (repo) => repo.updateBookingAndStationStatus(
        updatedBooking,
        targetStation.isEmpty ? null : targetStation.first,
      ),
      actionLabel: 'Cancel booking',
    );

    return ActionResult.ok(
      'Reservation for ${booking.stationNumber} has been cancelled and released.',
    );
  }

  ActionResult triggerGhostSlotAutoRelease(
    String bookingId, {
    bool force = true,
  }) {
    if (_expiringBookingIds.contains(bookingId)) {
      return const ActionResult.err('Booking expiry is already processing.');
    }
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) {
      return const ActionResult.err('Booking not found.');
    }
    final booking = state.bookings[idx];
    if (booking.status != BookingStatus.reserved) {
      return const ActionResult.err('Booking is already checked in or closed.');
    }
    if (!force && !DateTime.now().isAfter(booking.gracePeriodDeadline)) {
      return const ActionResult.err('Grace period has not expired yet.');
    }

    _expiringBookingIds.add(bookingId);

    final updatedBookings = List<Booking>.from(state.bookings);
    updatedBookings[idx] = booking.copyWith(
      status: BookingStatus.noShowCancelled,
      gracePeriodDeadline: force
          ? DateTime.now().subtract(const Duration(minutes: 1))
          : booking.gracePeriodDeadline,
    );

    final updatedStations = state.stations.map((s) {
      if (s.id == booking.stationId) {
        return s.copyWith(
          status: s.isDefective ? PcStatus.maintenance : PcStatus.available,
        );
      }
      return s;
    }).toList();

    final updatedUsers = state.users.map((u) {
      if (u.id == booking.studentId) {
        final newStrikes = u.strikeCount + 1;
        return u.copyWith(
          strikeCount: newStrikes,
          isSuspended: newStrikes >= 3,
        );
      }
      return u;
    }).toList();

    final current = state.currentUser;
    final updatedCurrent = current != null && current.id == booking.studentId
        ? updatedUsers.firstWhere(
            (u) => u.id == current.id,
            orElse: () => current,
          )
        : current;

    state = state.copyWith(
      bookings: updatedBookings,
      stations: updatedStations,
      users: updatedUsers,
      currentUser: updatedCurrent,
    );

    final expiredBooking = updatedBookings[idx];
    final releasedStation = updatedStations.where(
      (s) => s.id == booking.stationId,
    );
    final penalizedUser = updatedUsers.where((u) => u.id == booking.studentId);
    if (_repo.isLiveConnected) {
      final repo = _repo;
      unawaited(
        repo
            .expireBookingWithStrike(
              booking: expiredBooking,
              station: releasedStation.isEmpty ? null : releasedStation.first,
              penalizedUser: penalizedUser.isEmpty ? null : penalizedUser.first,
              force: force,
            )
            .catchError((Object error) {
              final detail = error is PostgrestException
                  ? error.message
                  : error.toString();
              state = state.copyWith(
                lastSyncError: 'Grace period expiry failed: $detail',
              );
              _scheduleRealtimeSync();
            })
            .whenComplete(() => _expiringBookingIds.remove(bookingId)),
      );
    } else {
      _expiringBookingIds.remove(bookingId);
    }

    return ActionResult.ok(
      '10-minute grace period expired: ${booking.stationNumber} auto-released to Available and +1 no-show strike recorded.',
    );
  }

  // ===========================================================================
  // STUDENT USE CASE 4 AND CUSTODIAN UC 9: Process Defective PC Station Report
  // ===========================================================================
  ActionResult reportDefectivePcStation({
    required String stationId,
    required String issueCategory,
    required String description,
  }) {
    final reporter = state.currentUser;
    if (reporter == null) {
      return const ActionResult.err('Authentication required.');
    }
    if (issueCategory.trim().isEmpty || description.trim().isEmpty) {
      return const ActionResult.err(
        'Report not submitted: Please select a defect category and provide details.',
      );
    }

    final stationIdx = state.stations.indexWhere((s) => s.id == stationId);
    if (stationIdx == -1) {
      return const ActionResult.err('Invalid PC station ID.');
    }
    final station = state.stations[stationIdx];
    if (station.isDefective || station.status == PcStatus.maintenance) {
      return ActionResult.err(
        'Report not submitted: ${station.stationNumber} is already quarantined Under Maintenance.',
      );
    }

    // Protect another student's active Occupied session from unauthorized quarantine
    final activeOccupancy = state.bookings.where(
      (b) => b.stationId == stationId && b.status == BookingStatus.checkedIn,
    );
    if (activeOccupancy.isNotEmpty &&
        reporter.role == UserRole.student &&
        activeOccupancy.first.studentId != reporter.id) {
      return ActionResult.err(
        'Cannot quarantine ${station.stationNumber}: Another student is currently checked into this workstation.',
      );
    }

    final room = state.rooms.firstWhere((r) => r.id == station.roomId);

    // Trace the last student who used this station for hardware accountability
    Booking? lastSession;
    for (final b in state.bookings) {
      if (b.stationId == stationId &&
          (b.status == BookingStatus.completed ||
              b.status == BookingStatus.checkedIn)) {
        lastSession = b;
        break;
      }
    }

    final ticket = MaintenanceTicket(
      id: _nextId('mt'),
      roomId: room.id,
      roomName: room.name,
      stationId: station.id,
      stationNumber: station.stationNumber,
      reportedById: reporter.id,
      reportedByName: reporter.fullName,
      lastUserId: lastSession?.studentId,
      lastUserName: lastSession != null
          ? '${lastSession.studentName} (${lastSession.studentIdNumber})'
          : 'No recent logged user',
      issueCategory: issueCategory.trim(),
      description: description.trim(),
      createdAt: DateTime.now(),
    );

    final updatedStations = List<PcStation>.from(state.stations);
    updatedStations[stationIdx] = station.copyWith(
      status: PcStatus.maintenance,
      isDefective: true,
      defectCategory: issueCategory.trim(),
      defectNotes: description.trim(),
    );

    // Release any pending (unclaimed) reservations on this defective station
    // with ZERO strike penalty so the student is not unfairly penalized.
    final cancelledPendingBookings = <Booking>[];
    final updatedBookings = state.bookings.map((b) {
      if (b.stationId == stationId && b.status == BookingStatus.reserved) {
        final cancelled = b.copyWith(status: BookingStatus.cancelled);
        cancelledPendingBookings.add(cancelled);
        return cancelled;
      }
      return b;
    }).toList();

    state = state.copyWith(
      stations: updatedStations,
      bookings: updatedBookings,
      maintenanceTickets: [ticket, ...state.maintenanceTickets],
    );

    final quarantinedStation = updatedStations[stationIdx];
    _syncToCloud(
      (repo) => repo.insertMaintenanceTicketAndQuarantineStation(
        ticket,
        quarantinedStation,
        cancelledPendingBookings: cancelledPendingBookings,
      ),
      actionLabel: 'Defect report',
    );
    final releasedSuffix = cancelledPendingBookings.isEmpty
        ? ''
        : ' (${cancelledPendingBookings.length} pending reservation released without strike penalty)';
    _recordAuditLog(
      action: 'PC_QUARANTINED',
      details:
          '${station.stationNumber} in ${room.code} flagged for ${ticket.issueCategory}$releasedSuffix',
    );

    return ActionResult.ok(
      '${station.stationNumber} quarantined as Under Maintenance and queued for custodian inspection.$releasedSuffix',
    );
  }

  // ===========================================================================
  // STUDENT UC 5 AND CUSTODIAN UC 10: Ticket-Based Help Desk Messaging
  // ===========================================================================
  void _markTicketViewedInternal({
    required String viewerId,
    required String ticketId,
    DateTime? latestAt,
  }) {
    final now = DateTime.now();
    final markAt =
        (latestAt != null && latestAt.isAfter(now)) ? latestAt : now;
    final key = '$viewerId::$ticketId';
    final nextMap = {...state.viewedChatThreadsAt, key: markAt};
    state = state.copyWith(viewedChatThreadsAt: nextMap);
    unawaited(_persistViewedChatThreads(nextMap));
  }

  void markTicketViewed(String ticketId) {
    final viewer = state.currentUser;
    if (viewer == null) return;
    final thread = state.chatMessages.where((m) => m.ticketId == ticketId);
    if (thread.isEmpty) return;

    final maxCreated = thread
        .map((m) => m.createdAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    _markTicketViewedInternal(
      viewerId: viewer.id,
      ticketId: ticketId,
      latestAt: maxCreated,
    );
  }

  void selectCustodianTicket(String? ticketId) {
    if (ticketId == null) {
      state = state.copyWith(clearSelectedInboxTicket: true);
      return;
    }
    state = state.copyWith(selectedInboxTicketId: ticketId);
    markTicketViewed(ticketId);
  }

  void selectStudentTicket(String? ticketId) {
    if (ticketId == null) {
      state = state.copyWith(clearSelectedStudentTicket: true);
      return;
    }
    state = state.copyWith(selectedStudentTicketId: ticketId);
    markTicketViewed(ticketId);
  }

  void selectCustodianChatThread(String studentId) {
    final threads = state.buildTicketThreads(onlyForStudentId: studentId);
    if (threads.isEmpty) return;
    selectCustodianTicket(threads.first.ticketId);
  }

  void markActiveCustodianChatViewed() {
    final selected = state.selectedInboxTicketId;
    if (selected != null &&
        state.chatMessages.any((m) => m.ticketId == selected)) {
      markTicketViewed(selected);
      return;
    }
    final activeThreads = state.buildTicketThreads(isResolved: false);
    if (activeThreads.isEmpty) return;
    selectCustodianTicket(activeThreads.first.ticketId);
  }

  void markStudentChatViewed() {
    final viewer = state.currentUser;
    if (viewer == null || viewer.role != UserRole.student) return;
    final selected = state.selectedStudentTicketId;
    if (selected != null &&
        state.chatMessages.any(
          (m) => m.ticketId == selected && m.studentId == viewer.id,
        )) {
      markTicketViewed(selected);
      return;
    }
    final activeThreads = state.buildTicketThreads(
      onlyForStudentId: viewer.id,
      isResolved: false,
    );
    if (activeThreads.isEmpty) return;
    markTicketViewed(activeThreads.first.ticketId);
  }

  ActionResult createSupportTicket({
    required SupportTicketTopic topic,
    required String title,
    required String messageText,
    String? roomId,
    String? stationNumber,
  }) {
    final sender = state.currentUser;
    if (sender == null) {
      return const ActionResult.err('Authentication required.');
    }
    final trimmedMessage = messageText.trim();
    if (trimmedMessage.isEmpty) {
      return const ActionResult.err(
        'Please describe your question or issue before starting the ticket.',
      );
    }
    if (state.rooms.isEmpty) {
      return const ActionResult.err(
        'No computer laboratories exist yet. Please ask an Admin to create a lab room first.',
      );
    }

    final cleanTitle = title.trim().isEmpty ? topic.label : title.trim();
    final activeBooking = state.activeBookingForCurrentUser;
    final room = roomId != null
        ? state.rooms.firstWhere(
            (r) => r.id == roomId,
            orElse: () => state.selectedRoom ?? state.rooms.first,
          )
        : (activeBooking != null
              ? state.rooms.firstWhere(
                  (r) => r.id == activeBooking.roomId,
                  orElse: () => state.rooms.first,
                )
              : (state.selectedRoom ?? state.rooms.first));

    final effectiveStation = (stationNumber != null &&
            stationNumber.trim().isNotEmpty)
        ? stationNumber.trim()
        : (activeBooking?.stationNumber ?? 'Desk Inquiry');

    final ticketId = _nextId('tkt');
    final msg = ChatMessage(
      id: _nextId('msg'),
      ticketId: ticketId,
      ticketTopic: topic,
      ticketTitle: cleanTitle,
      bookingId: activeBooking?.id,
      roomId: room.id,
      roomName: room.name,
      stationNumber: effectiveStation,
      studentId: sender.id,
      studentName: sender.fullName,
      senderId: sender.id,
      senderName: sender.fullName,
      senderRole: sender.role,
      message: trimmedMessage,
      isResolved: false,
      createdAt: DateTime.now(),
    );

    state = state.copyWith(
      chatMessages: [...state.chatMessages, msg],
      selectedStudentTicketId: ticketId,
    );

    _markTicketViewedInternal(
      viewerId: sender.id,
      ticketId: ticketId,
      latestAt: msg.createdAt,
    );

    _syncToCloud(
      (repo) => repo.insertSupportTicketMessage(msg),
      actionLabel: 'Create ticket',
    );
    _recordAuditLog(
      action: 'SUPPORT_TICKET_CREATED',
      details: '[${topic.shortLabel}] "$cleanTitle" (${room.code} • $effectiveStation)',
    );
    return ActionResult.ok('Support ticket "$cleanTitle" created.');
  }

  ActionResult sendHelpDeskMessage({
    required String messageText,
    String? ticketId,
    String? targetStudentId,
    String? targetRoomId,
    String? targetStationNumber,
    SupportTicketTopic? topic,
    String? title,
  }) {
    final sender = state.currentUser;
    if (sender == null) {
      return const ActionResult.err('Authentication required.');
    }
    final trimmed = messageText.trim();
    if (trimmed.isEmpty) {
      return const ActionResult.err('Please enter a message before sending.');
    }
    if (state.rooms.isEmpty) {
      return const ActionResult.err(
        'No computer laboratories exist yet. Please ask an Admin to create a lab room first.',
      );
    }

    ChatMessage? existingAnchor;
    if (ticketId != null && ticketId.isNotEmpty) {
      final matches = state.chatMessages.where((m) => m.ticketId == ticketId);
      if (matches.isNotEmpty) {
        existingAnchor = matches.first;
      }
    }

    final activeBooking = state.activeBookingForCurrentUser;
    final String effectiveStudentId =
        existingAnchor?.studentId ?? targetStudentId ?? sender.id;
    final studentProfile = state.users.firstWhere(
      (u) => u.id == effectiveStudentId,
      orElse: () => sender,
    );

    if (existingAnchor == null && ticketId == null) {
      final openForStudent = state.buildTicketThreads(
        onlyForStudentId: studentProfile.id,
        isResolved: false,
      );
      if (openForStudent.isNotEmpty) {
        existingAnchor = openForStudent.first.firstMessage;
      }
    }

    final effectiveTicketId =
        existingAnchor?.ticketId ?? ticketId ?? _nextId('tkt');
    final effectiveTopic =
        existingAnchor?.ticketTopic ?? topic ?? SupportTicketTopic.generalQuestion;
    final effectiveTitle =
        existingAnchor?.ticketTitle ??
        ((title != null && title.trim().isNotEmpty)
            ? title.trim()
            : effectiveTopic.label);

    final effectiveRoomId = existingAnchor?.roomId ?? targetRoomId;
    final room = effectiveRoomId != null
        ? state.rooms.firstWhere(
            (r) => r.id == effectiveRoomId,
            orElse: () => state.selectedRoom ?? state.rooms.first,
          )
        : (activeBooking != null
              ? state.rooms.firstWhere(
                  (r) => r.id == activeBooking.roomId,
                  orElse: () => state.rooms.first,
                )
              : (state.selectedRoom ?? state.rooms.first));

    final stationNum =
        existingAnchor?.stationNumber ??
        targetStationNumber ??
        activeBooking?.stationNumber ??
        'Desk Inquiry';

    final msg = ChatMessage(
      id: _nextId('msg'),
      ticketId: effectiveTicketId,
      ticketTopic: effectiveTopic,
      ticketTitle: effectiveTitle,
      bookingId: existingAnchor?.bookingId ?? activeBooking?.id,
      roomId: room.id,
      roomName: existingAnchor?.roomName ?? room.name,
      stationNumber: stationNum,
      studentId: studentProfile.id,
      studentName: existingAnchor?.studentName ?? studentProfile.fullName,
      senderId: sender.id,
      senderName: sender.fullName,
      senderRole: sender.role,
      message: trimmed,
      isResolved: false,
      createdAt: DateTime.now(),
    );

    final updatedChats = state.chatMessages.map((m) {
      if (m.ticketId == effectiveTicketId && m.isResolved) {
        return m.copyWith(isResolved: false, clearResolution: true);
      }
      return m;
    }).toList();

    state = state.copyWith(
      chatMessages: [...updatedChats, msg],
      selectedInboxTicketId: sender.role != UserRole.student
          ? effectiveTicketId
          : state.selectedInboxTicketId,
      selectedStudentTicketId: sender.role == UserRole.student
          ? effectiveTicketId
          : state.selectedStudentTicketId,
    );

    _markTicketViewedInternal(
      viewerId: sender.id,
      ticketId: effectiveTicketId,
      latestAt: msg.createdAt,
    );

    _syncToCloud(
      (repo) => repo.reopenAndInsertSupportMessage(effectiveTicketId, msg),
      actionLabel: 'Send message',
    );
    return const ActionResult.ok('Support message sent.');
  }

  ActionResult resolveSupportTicket(String ticketId) {
    final matches = state.chatMessages.where((m) => m.ticketId == ticketId);
    if (matches.isEmpty) {
      return const ActionResult.err('Support ticket not found.');
    }
    final now = DateTime.now();
    final resolverName = state.currentUser?.fullName ?? 'Laboratory Custodian';
    final anchor = matches.first;

    final updated = state.chatMessages.map((m) {
      if (m.ticketId == ticketId) {
        return m.copyWith(
          isResolved: true,
          resolvedAt: now,
          resolvedByName: resolverName,
        );
      }
      return m;
    }).toList();

    state = state.copyWith(chatMessages: updated);
    if (state.currentUser != null) {
      markTicketViewed(ticketId);
    }

    _syncToCloud(
      (repo) => repo.setSupportTicketResolution(
        ticketId: ticketId,
        isResolved: true,
        resolvedAt: now,
        resolvedByName: resolverName,
      ),
      actionLabel: 'Resolve ticket',
    );
    _recordAuditLog(
      action: 'CHAT_RESOLVED',
      details:
          'Resolved ticket "${anchor.ticketTitle}" for ${anchor.studentName}',
    );
    return ActionResult.ok('Ticket "${anchor.ticketTitle}" marked as resolved.');
  }

  ActionResult reopenSupportTicket(String ticketId) {
    final matches = state.chatMessages.where((m) => m.ticketId == ticketId);
    if (matches.isEmpty) {
      return const ActionResult.err('Support ticket not found.');
    }
    final anchor = matches.first;
    final updated = state.chatMessages.map((m) {
      if (m.ticketId == ticketId) {
        return m.copyWith(isResolved: false, clearResolution: true);
      }
      return m;
    }).toList();

    state = state.copyWith(chatMessages: updated);

    _syncToCloud(
      (repo) => repo.setSupportTicketResolution(
        ticketId: ticketId,
        isResolved: false,
      ),
      actionLabel: 'Reopen ticket',
    );
    _recordAuditLog(
      action: 'CHAT_REOPENED',
      details:
          'Reopened ticket "${anchor.ticketTitle}" for ${anchor.studentName}',
    );
    return ActionResult.ok('Reopened ticket "${anchor.ticketTitle}".');
  }

  ActionResult resolveHelpDeskThread(String studentId) {
    final openTickets = state.buildTicketThreads(
      onlyForStudentId: studentId,
      isResolved: false,
    );
    if (openTickets.isEmpty) {
      return const ActionResult.ok('Help desk thread marked as resolved.');
    }
    for (final t in openTickets) {
      resolveSupportTicket(t.ticketId);
    }
    return const ActionResult.ok('Help desk thread marked as resolved.');
  }

  // ===========================================================================
  // CUSTODIAN USE CASE 6: Process Student Check-In
  // ===========================================================================
  ActionResult processStudentCheckIn({required String bookingId}) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) {
      return const ActionResult.err('Reservation record not found.');
    }
    final booking = state.bookings[idx];

    if (booking.status != BookingStatus.reserved) {
      return ActionResult.err(
        'Check-in denied: Booking status is currently "${booking.status.label}".',
      );
    }

    // Validate 10-minute grace period
    if (booking.isGracePeriodExpired(DateTime.now())) {
      triggerGhostSlotAutoRelease(bookingId);
      return const ActionResult.err(
        'Check-in denied: Reservation expired past the 10-minute grace period and the station was automatically released.',
      );
    }

    // Verify target PC is not under maintenance
    final stationIdx = state.stations.indexWhere(
      (s) => s.id == booking.stationId,
    );
    if (stationIdx != -1 && state.stations[stationIdx].isDefective) {
      return ActionResult.err(
        'Check-in blocked: ${booking.stationNumber} is flagged Under Maintenance. Please assign an alternative working PC.',
      );
    }

    final updatedBookings = List<Booking>.from(state.bookings);
    updatedBookings[idx] = booking.copyWith(
      status: BookingStatus.checkedIn,
      checkInTime: DateTime.now(),
    );

    final updatedStations = List<PcStation>.from(state.stations);
    if (stationIdx != -1) {
      updatedStations[stationIdx] = updatedStations[stationIdx].copyWith(
        status: PcStatus.occupied,
      );
    }

    state = state.copyWith(
      bookings: updatedBookings,
      stations: updatedStations,
    );

    final checkedInBooking = updatedBookings[idx];
    final occupiedStation =
        stationIdx != -1 ? updatedStations[stationIdx] : null;
    _syncToCloud(
      (repo) => repo.checkInBooking(
        booking: checkedInBooking,
        station: occupiedStation,
      ),
      actionLabel: 'Check-in',
    );
    _recordAuditLog(
      action: 'STUDENT_CHECK_IN',
      details: 'Checked in ${booking.studentName} at ${booking.stationNumber}',
    );

    return ActionResult.ok(
      'Checked in ${booking.studentName} at ${booking.stationNumber}.',
    );
  }

  // ===========================================================================
  // CUSTODIAN USE CASE 7: Process Student Check-Out and Station Release
  // ===========================================================================
  ActionResult processStudentCheckOut(String bookingId) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) {
      return const ActionResult.err('Active session record not found.');
    }
    final booking = state.bookings[idx];
    if (booking.status != BookingStatus.checkedIn) {
      return const ActionResult.err(
        'Only Checked-In sessions can be checked out.',
      );
    }

    final updatedBookings = List<Booking>.from(state.bookings);
    updatedBookings[idx] = booking.copyWith(
      status: BookingStatus.completed,
      checkOutTime: DateTime.now(),
    );

    final updatedStations = state.stations.map((s) {
      if (s.id == booking.stationId) {
        return s.copyWith(
          status: s.isDefective ? PcStatus.maintenance : PcStatus.available,
        );
      }
      return s;
    }).toList();

    state = state.copyWith(
      bookings: updatedBookings,
      stations: updatedStations,
    );

    final completedBooking = updatedBookings[idx];
    final freedStation = updatedStations.where(
      (s) => s.id == booking.stationId,
    );
    _syncToCloud(
      (repo) => repo.checkOutBooking(
        booking: completedBooking,
        station: freedStation.isEmpty ? null : freedStation.first,
      ),
      actionLabel: 'Check-out',
    );
    _recordAuditLog(
      action: 'STUDENT_CHECK_OUT',
      details:
          'Checked out ${booking.studentName} from ${booking.stationNumber}',
    );

    return ActionResult.ok(
      'Checked out ${booking.studentName} and restored ${booking.stationNumber} to Available.',
    );
  }

  /// Applies a room update and releases any pending reservations without strike
  /// penalty when the room is not in `open` mode.
  int _commitRoomUpdate(LabRoom updatedRoom) {
    final updatedRooms = state.rooms
        .map((r) => r.id == updatedRoom.id ? updatedRoom : r)
        .toList();

    final cancelledBookings = <Booking>[];
    final affectedStationIds = <String>{};
    List<Booking> updatedBookings = state.bookings;
    List<PcStation> updatedStations = state.stations;

    if (updatedRoom.status != RoomStatus.open) {
      updatedBookings = state.bookings.map((b) {
        if (b.roomId == updatedRoom.id && b.status == BookingStatus.reserved) {
          final cancelled = b.copyWith(status: BookingStatus.cancelled);
          cancelledBookings.add(cancelled);
          affectedStationIds.add(b.stationId);
          return cancelled;
        }
        return b;
      }).toList();

      if (affectedStationIds.isNotEmpty) {
        updatedStations = state.stations.map((s) {
          if (affectedStationIds.contains(s.id)) {
            return s.copyWith(
              status: s.isDefective ? PcStatus.maintenance : PcStatus.available,
            );
          }
          return s;
        }).toList();
      }
    }

    state = state.copyWith(
      rooms: updatedRooms,
      bookings: updatedBookings,
      stations: updatedStations,
    );

    final releasedStations = updatedStations
        .where((s) => affectedStationIds.contains(s.id))
        .toList();
    _syncToCloud(
      (repo) => repo.updateRoomAndReleaseBookings(
        room: updatedRoom,
        cancelledBookings: cancelledBookings,
        releasedStations: releasedStations,
      ),
      actionLabel: 'Room update',
    );

    return cancelledBookings.length;
  }

  // ===========================================================================
  // CUSTODIAN USE CASE 8: Manage Laboratory Room Availability
  // Automatically cancels pending reservations (no strike) when closing room
  // ===========================================================================
  ActionResult updateRoomAvailability({
    required String roomId,
    required RoomStatus newStatus,
    required String subjectNote,
  }) {
    final idx = state.rooms.indexWhere((r) => r.id == roomId);
    if (idx == -1) {
      return const ActionResult.err('Laboratory room not found.');
    }

    final updatedRoom = state.rooms[idx].copyWith(
      status: newStatus,
      currentSubjectNote: subjectNote.trim().isEmpty
          ? newStatus.label
          : subjectNote.trim(),
    );
    final releasedCount = _commitRoomUpdate(updatedRoom);

    _recordAuditLog(
      action: 'ROOM_STATUS_CHANGED',
      details:
          '${updatedRoom.code} set to ${newStatus.label} (${updatedRoom.currentSubjectNote}); $releasedCount pending bookings released without penalty',
    );

    final suffix = releasedCount == 0
        ? ''
        : ' Released $releasedCount pending reservation(s) with zero strike penalty.';
    return ActionResult.ok(
      'Updated ${updatedRoom.code} status to "${newStatus.label}".$suffix',
    );
  }

  // ===========================================================================
  // CUSTODIAN USE CASE 9: Manage PC Station Maintenance Queue (Resolve)
  // ===========================================================================
  ActionResult resolveMaintenanceTicket({
    required String ticketId,
    required String repairNotes,
  }) {
    if (repairNotes.trim().isEmpty) {
      return const ActionResult.err(
        'Please enter repair notes before restoring the PC station to Available.',
      );
    }

    final idx = state.maintenanceTickets.indexWhere((t) => t.id == ticketId);
    if (idx == -1) {
      return const ActionResult.err('Maintenance ticket not found.');
    }
    final ticket = state.maintenanceTickets[idx];
    final resolverName = state.currentUser?.fullName ?? 'Laboratory Custodian';

    final updatedTickets = List<MaintenanceTicket>.from(
      state.maintenanceTickets,
    );
    updatedTickets[idx] = ticket.copyWith(
      isResolved: true,
      repairNotes: repairNotes.trim(),
      resolvedByName: resolverName,
      resolvedAt: DateTime.now(),
    );

    final remainingOpenForStation = updatedTickets
        .where((t) => !t.isResolved && t.stationId == ticket.stationId)
        .toList();
    final hasActiveOccupancy = state.bookings.any(
      (b) =>
          b.stationId == ticket.stationId &&
          b.status == BookingStatus.checkedIn,
    );

    final updatedStations = state.stations.map((s) {
      if (s.id == ticket.stationId) {
        if (remainingOpenForStation.isNotEmpty) {
          final nextOpen = remainingOpenForStation.first;
          return s.copyWith(
            status: PcStatus.maintenance,
            isDefective: true,
            defectCategory: nextOpen.issueCategory,
            defectNotes: nextOpen.description,
          );
        }
        return s.copyWith(
          status: hasActiveOccupancy ? PcStatus.occupied : PcStatus.available,
          clearDefect: true,
        );
      }
      return s;
    }).toList();

    state = state.copyWith(
      maintenanceTickets: updatedTickets,
      stations: updatedStations,
    );

    final resolvedTicket = updatedTickets[idx];
    final restoredStation = updatedStations.where(
      (s) => s.id == ticket.stationId,
    );
    _syncToCloud(
      (repo) => repo.resolveMaintenanceTicketAndRestoreStation(
        resolvedTicket,
        restoredStation.isEmpty ? null : restoredStation.first,
      ),
      actionLabel: 'Resolve maintenance',
    );
    _recordAuditLog(
      action: 'MAINTENANCE_RESOLVED',
      details:
          'Restored ${ticket.stationNumber} (${ticket.roomName}): ${repairNotes.trim()}',
    );

    return ActionResult.ok(
      'Restored ${ticket.stationNumber} (${ticket.roomName}) to Available.',
    );
  }

  // ===========================================================================
  // ADMIN USE CASE 11: Manage Lab Room and PC Inventory
  // ===========================================================================
  ActionResult addLabRoom({
    required String code,
    required String name,
    required String buildingFloor,
    required int initialStationsCount,
  }) {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty || name.trim().isEmpty) {
      return const ActionResult.err(
        'Validation failed: Room code and name are required.',
      );
    }
    if (initialStationsCount < 1 || initialStationsCount > 60) {
      return const ActionResult.err(
        'Validation failed: Room capacity must be between 1 and 60 stations.',
      );
    }
    if (state.rooms.any((r) => r.code.toUpperCase() == cleanCode)) {
      return ActionResult.err('Room code "$cleanCode" already exists.');
    }

    final newRoomId = _nextId('room');
    final newRoom = LabRoom(
      id: newRoomId,
      code: cleanCode,
      name: name.trim(),
      buildingFloor: buildingFloor.trim().isEmpty
          ? 'IT Building'
          : buildingFloor.trim(),
      status: RoomStatus.open,
      totalCapacity: initialStationsCount,
    );

    final newStations = <PcStation>[
      for (int i = 1; i <= initialStationsCount; i++)
        PcStation(
          id: _nextId('pc'),
          roomId: newRoomId,
          stationNumber: 'PC-${i.toString().padLeft(2, '0')}',
          status: PcStatus.available,
          installedSoftware: const ['Flutter', 'VS Code'],
        ),
    ];

    state = state.copyWith(
      rooms: [...state.rooms, newRoom],
      stations: [...state.stations, ...newStations],
      selectedRoomId: state.selectedRoomId.isEmpty
          ? newRoomId
          : state.selectedRoomId,
    );

    _syncToCloud(
      (repo) => repo.createRoomWithStations(newRoom, newStations),
      actionLabel: 'Create lab room',
    );
    _recordAuditLog(
      action: 'ROOM_CREATED',
      details:
          'Created $cleanCode (${newRoom.name}) with $initialStationsCount stations',
    );

    return ActionResult.ok(
      'Created $cleanCode with $initialStationsCount PC stations.',
    );
  }

  ActionResult updateLabRoom({
    required String roomId,
    required String code,
    required String name,
    required String buildingFloor,
    required RoomStatus status,
    String? openTime,
    String? closeTime,
    String? currentSubjectNote,
  }) {
    final idx = state.rooms.indexWhere((r) => r.id == roomId);
    if (idx == -1) {
      return const ActionResult.err('Laboratory room not found.');
    }

    final cleanCode = code.trim().toUpperCase();
    final cleanName = name.trim();
    if (cleanCode.isEmpty || cleanName.isEmpty) {
      return const ActionResult.err(
        'Validation failed: Room code and title are required.',
      );
    }
    if (state.rooms.any(
      (r) => r.id != roomId && r.code.toUpperCase() == cleanCode,
    )) {
      return ActionResult.err('Room code "$cleanCode" already exists.');
    }

    final existing = state.rooms[idx];
    final nextOpenTime = (openTime != null && openTime.trim().isNotEmpty)
        ? openTime.trim()
        : existing.openTime;
    final nextCloseTime = (closeTime != null && closeTime.trim().isNotEmpty)
        ? closeTime.trim()
        : existing.closeTime;
    final openMins = LabRoom.tryParseHhMmToMinutes(nextOpenTime);
    final closeMins = LabRoom.tryParseHhMmToMinutes(nextCloseTime);
    if (openMins == null || closeMins == null) {
      return const ActionResult.err(
        'Validation failed: Operating hours must use 24-hour HH:mm format (e.g., 07:30 and 19:00).',
      );
    }
    if (closeMins <= openMins) {
      return const ActionResult.err(
        'Validation failed: Close time must be later than open time.',
      );
    }

    final cleanNote = currentSubjectNote?.trim();
    final updatedRoom = existing.copyWith(
      code: cleanCode,
      name: cleanName,
      buildingFloor: buildingFloor.trim().isEmpty
          ? existing.buildingFloor
          : buildingFloor.trim(),
      status: status,
      openTime: nextOpenTime,
      closeTime: nextCloseTime,
      currentSubjectNote: (cleanNote != null && cleanNote.isNotEmpty)
          ? cleanNote
          : status.label,
    );

    final releasedCount = _commitRoomUpdate(updatedRoom);
    _recordAuditLog(
      action: 'ROOM_UPDATED',
      details: 'Updated $cleanCode (${updatedRoom.name}) [${status.label}]',
    );

    final suffix = releasedCount == 0
        ? ''
        : ' Released $releasedCount pending reservation(s).';
    return ActionResult.ok('Updated $cleanCode details.$suffix');
  }

  ActionResult deleteLabRoom(String roomId) {
    final idx = state.rooms.indexWhere((r) => r.id == roomId);
    if (idx == -1) {
      return const ActionResult.err('Laboratory room not found.');
    }
    final room = state.rooms[idx];

    final activeCheckedIn = state.bookings
        .where((b) => b.roomId == roomId && b.status == BookingStatus.checkedIn)
        .length;
    if (activeCheckedIn > 0) {
      return ActionResult.err(
        'Cannot remove ${room.code}: $activeCheckedIn student(s) are currently checked in.',
      );
    }

    final remainingRooms = state.rooms.where((r) => r.id != roomId).toList();
    final remainingStations = state.stations
        .where((s) => s.roomId != roomId)
        .toList();
    final remainingBookings = state.bookings
        .where((b) => b.roomId != roomId)
        .toList();
    final remainingTickets = state.maintenanceTickets
        .where((t) => t.roomId != roomId)
        .toList();
    final remainingChats = state.chatMessages
        .where((m) => m.roomId != roomId)
        .toList();

    final nextSelected = state.selectedRoomId == roomId
        ? (remainingRooms.isEmpty ? '' : remainingRooms.first.id)
        : state.selectedRoomId;

    state = state.copyWith(
      rooms: remainingRooms,
      stations: remainingStations,
      bookings: remainingBookings,
      maintenanceTickets: remainingTickets,
      chatMessages: remainingChats,
      selectedRoomId: nextSelected,
    );

    _syncToCloud(
      (repo) => repo.deleteRoom(roomId),
      actionLabel: 'Delete lab room',
    );
    _recordAuditLog(
      action: 'ROOM_DELETED',
      details: 'Removed laboratory ${room.code} (${room.name})',
    );

    return ActionResult.ok('Removed laboratory ${room.code}.');
  }

  ActionResult deletePcStation(String stationId) {
    final idx = state.stations.indexWhere((s) => s.id == stationId);
    if (idx == -1) {
      return const ActionResult.err('Workstation not found.');
    }
    final station = state.stations[idx];
    if (station.status == PcStatus.occupied ||
        station.status == PcStatus.reserved) {
      return ActionResult.err(
        'Cannot remove ${station.stationNumber} while it is ${station.status.label}.',
      );
    }

    final updatedStations = state.stations
        .where((s) => s.id != stationId)
        .toList();
    final remainingTickets = state.maintenanceTickets
        .where((t) => t.stationId != stationId)
        .toList();
    final remainingBookings = state.bookings
        .where((b) => b.stationId != stationId)
        .toList();

    final roomStationsCount = updatedStations
        .where((s) => s.roomId == station.roomId)
        .length;
    LabRoom? updatedRoom;
    final updatedRooms = state.rooms.map((r) {
      if (r.id == station.roomId) {
        // Keep DB constraint `total_capacity > 0` satisfied even if 0 PCs remain temporarily
        updatedRoom = r.copyWith(
          totalCapacity: roomStationsCount > 0 ? roomStationsCount : 1,
        );
        return updatedRoom!;
      }
      return r;
    }).toList();

    state = state.copyWith(
      rooms: updatedRooms,
      stations: updatedStations,
      maintenanceTickets: remainingTickets,
      bookings: remainingBookings,
    );

    _syncToCloud(
      (repo) => repo.deleteStationAndSyncRoomCapacity(stationId, updatedRoom),
      actionLabel: 'Delete PC station',
    );
    _recordAuditLog(
      action: 'PC_DELETED',
      details: 'Removed ${station.stationNumber} from ${updatedRoom?.code ?? station.roomId}',
    );

    return ActionResult.ok('Removed workstation ${station.stationNumber}.');
  }

  ActionResult addOrUpdatePcStation({
    required String roomId,
    required String stationNumber,
    required String cpu,
    required int ramGb,
    required String gpu,
    required List<String> installedSoftware,
  }) {
    final cleanNumber = stationNumber.trim().toUpperCase();
    if (cleanNumber.isEmpty) {
      return const ActionResult.err('PC station identifier is required.');
    }
    if (cpu.trim().isEmpty || gpu.trim().isEmpty) {
      return const ActionResult.err(
        'Please specify both CPU and GPU workstation specifications.',
      );
    }
    if (installedSoftware.isEmpty) {
      return const ActionResult.err(
        'Please assign at least one coursework software tag.',
      );
    }

    final existingIdx = state.stations.indexWhere(
      (s) => s.roomId == roomId && s.stationNumber.toUpperCase() == cleanNumber,
    );

    final updatedStations = List<PcStation>.from(state.stations);
    if (existingIdx != -1) {
      updatedStations[existingIdx] = updatedStations[existingIdx].copyWith(
        cpu: cpu.trim(),
        ramGb: ramGb,
        gpu: gpu.trim(),
        installedSoftware: installedSoftware,
      );
      state = state.copyWith(stations: updatedStations);
      final target = updatedStations[existingIdx];
      _syncToCloud(
        (repo) => repo.updateStationSpecs(target),
        actionLabel: 'Update workstation',
      );
      _recordAuditLog(
        action: 'PC_UPDATED',
        details: 'Updated specs for $cleanNumber in room $roomId',
      );
      return ActionResult.ok('Updated workstation specs for $cleanNumber.');
    } else {
      final newStation = PcStation(
        id: _nextId('st'),
        roomId: roomId,
        stationNumber: cleanNumber,
        status: PcStatus.available,
        cpu: cpu.trim(),
        ramGb: ramGb,
        gpu: gpu.trim(),
        installedSoftware: installedSoftware,
      );
      updatedStations.add(newStation);

      // Keep lab_rooms.totalCapacity synced with actual station count
      final roomStationsCount = updatedStations
          .where((s) => s.roomId == roomId)
          .length;
      LabRoom? updatedRoom;
      final updatedRooms = state.rooms.map((r) {
        if (r.id == roomId) {
          updatedRoom = r.copyWith(totalCapacity: roomStationsCount);
          return updatedRoom!;
        }
        return r;
      }).toList();

      state = state.copyWith(rooms: updatedRooms, stations: updatedStations);
      _syncToCloud(
        (repo) => repo.insertStationAndSyncRoomCapacity(
          newStation,
          updatedRoom,
        ),
        actionLabel: 'Add workstation',
      );
      _recordAuditLog(
        action: 'PC_ADDED',
        details: 'Added workstation $cleanNumber to room $roomId',
      );
      return ActionResult.ok('Added new workstation $cleanNumber.');
    }
  }

  // ===========================================================================
  // ADMIN USE CASE 12: Manage User Roles and Fair-Use Strikes
  // ===========================================================================
  ActionResult updateUserRole(String userId, UserRole newRole) {
    final idx = state.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return const ActionResult.err('User not found.');

    final existingUser = state.users[idx];
    if (existingUser.role == UserRole.admin && newRole != UserRole.admin) {
      if (state.currentUser?.id == userId) {
        return const ActionResult.err(
          'Administrators cannot demote their own active account.',
        );
      }
      final otherAdminsCount = state.users
          .where((u) => u.role == UserRole.admin && u.id != userId)
          .length;
      if (otherAdminsCount == 0) {
        return const ActionResult.err(
          'Cannot remove the last System Administrator account.',
        );
      }
    }

    final updatedUsers = List<UserProfile>.from(state.users);
    updatedUsers[idx] = updatedUsers[idx].copyWith(
      role: newRole,
      clearStudentId: newRole != UserRole.student,
    );

    final current = state.currentUser;
    final updatedCurrent = current != null && current.id == userId
        ? updatedUsers[idx]
        : current;

    state = state.copyWith(users: updatedUsers, currentUser: updatedCurrent);
    final targetUser = updatedUsers[idx];
    _syncToCloud(
      (repo) => repo.updateUserRole(targetUser),
      actionLabel: 'Update user role',
    );
    _recordAuditLog(
      action: 'ROLE_UPDATED',
      details: 'Assigned role "${newRole.label}" to ${targetUser.fullName}',
    );
    return ActionResult.ok(
      'Assigned role "${newRole.label}" to ${updatedUsers[idx].fullName}.',
    );
  }

  ActionResult resetOrAdjustStudentStrikes(String userId, int newStrikeCount) {
    final idx = state.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return const ActionResult.err('User not found.');

    final clamped = newStrikeCount.clamp(0, 10);
    final suspended = clamped >= 3;
    final updatedUsers = List<UserProfile>.from(state.users);
    updatedUsers[idx] = updatedUsers[idx].copyWith(
      strikeCount: clamped,
      isSuspended: suspended,
    );

    final current = state.currentUser;
    final updatedCurrent = current != null && current.id == userId
        ? updatedUsers[idx]
        : current;

    state = state.copyWith(users: updatedUsers, currentUser: updatedCurrent);
    final targetUser = updatedUsers[idx];
    _syncToCloud(
      (repo) => repo.updateUserStrikes(targetUser),
      actionLabel: 'Update strikes',
    );
    _recordAuditLog(
      action: 'STRIKES_UPDATED',
      details:
          'Set ${targetUser.fullName} strikes to $clamped (${suspended ? "Suspended" : "Active"})',
    );
    return ActionResult.ok(
      suspended
          ? '${updatedUsers[idx].fullName} now has $clamped strikes (Booking Suspended).'
          : 'Updated ${updatedUsers[idx].fullName} to $clamped strikes (Active).',
    );
  }

  // ===========================================================================
  // ADMIN USE CASE 13: Generate Accreditation Utilization Reports
  // ===========================================================================
  AccreditationReport generateAccreditationReport({
    String? roomId,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final normalizedStart = DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );
    final normalizedEnd = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
    );

    if (normalizedStart.isAfter(normalizedEnd)) {
      throw ArgumentError(
        'Cannot generate report: Invalid date range or zero laboratory utilization records found for the selected period.',
      );
    }

    final targetRooms = roomId == null || roomId == 'ALL'
        ? state.rooms
        : state.rooms.where((r) => r.id == roomId).toList();

    final relevantBookings = state.bookings.where((b) {
      final matchesRoom =
          roomId == null || roomId == 'ALL' || b.roomId == roomId;
      final inRange =
          !b.scheduledStart.isBefore(normalizedStart) &&
          !b.scheduledStart.isAfter(normalizedEnd);
      return matchesRoom && inRange;
    }).toList();

    final relevantTickets = state.maintenanceTickets.where((t) {
      final matchesRoom =
          roomId == null || roomId == 'ALL' || t.roomId == roomId;
      final inRange =
          !t.createdAt.isBefore(normalizedStart) &&
          !t.createdAt.isAfter(normalizedEnd);
      return matchesRoom && inRange;
    }).toList();

    int completedSessions = 0;
    int seatedHours = 0;
    int noShows = 0;
    final softwareDemand = <String, int>{};
    final roomBreakdown = <String, int>{for (final r in targetRooms) r.code: 0};

    for (final b in relevantBookings) {
      if (b.status == BookingStatus.completed ||
          b.status == BookingStatus.checkedIn) {
        completedSessions++;
        seatedHours += b.durationHours;
        softwareDemand[b.courseworkTag] =
            (softwareDemand[b.courseworkTag] ?? 0) + 1;
        final roomMatch = state.rooms.where((r) => r.id == b.roomId);
        if (roomMatch.isNotEmpty) {
          final roomCode = roomMatch.first.code;
          roomBreakdown[roomCode] =
              (roomBreakdown[roomCode] ?? 0) + b.durationHours;
        }
      } else if (b.status == BookingStatus.noShowCancelled) {
        noShows++;
      }
    }

    final daysCount =
        (DateTime(
                  endDate.year,
                  endDate.month,
                  endDate.day,
                ).difference(normalizedStart).inDays +
                1)
            .clamp(1, 3650);
    final totalDailyStationHours = targetRooms.fold<double>(
      0.0,
      (sum, r) =>
          sum +
          (state.stations.where((s) => s.roomId == r.id).length *
              r.dailyOperatingHours),
    );
    final availableRoomHours = (totalDailyStationHours * daysCount).round();
    final utilizationPercent = availableRoomHours == 0
        ? 0.0
        : ((seatedHours / availableRoomHours) * 100).clamp(0.0, 100.0);

    final resolvedTickets = relevantTickets.where((t) => t.isResolved).toList();
    double avgRepairHours = 0.0;
    if (resolvedTickets.isNotEmpty) {
      final totalMinutes = resolvedTickets.fold<int>(0, (sum, t) {
        final end = t.resolvedAt ?? DateTime.now();
        return sum + end.difference(t.createdAt).inMinutes.abs();
      });
      avgRepairHours = (totalMinutes / resolvedTickets.length) / 60.0;
    }

    final scopeTitle = roomId == null || roomId == 'ALL'
        ? 'All Campus Computer Laboratories'
        : (targetRooms.isNotEmpty ? targetRooms.first.name : 'Selected Lab');

    return AccreditationReport(
      scopeTitle: scopeTitle,
      startDate: normalizedStart,
      endDate: normalizedEnd,
      totalSessionsCompleted: completedSessions,
      totalSeatedHours: seatedHours,
      totalAvailableRoomHours: availableRoomHours,
      utilizationRatePercent: utilizationPercent,
      totalNoShowsAutoReleased: noShows,
      totalDefectsReported: relevantTickets.length,
      totalDefectsResolved: resolvedTickets.length,
      averageRepairTurnaroundHours: avgRepairHours,
      softwareDemandCounts: softwareDemand,
      roomSessionBreakdown: roomBreakdown,
      totalRecordsEvaluated:
          completedSessions + noShows + relevantTickets.length,
    );
  }

  void logReportExport(String format, AccreditationReport report) {
    _recordAuditLog(
      action: 'REPORT_EXPORTED_$format',
      details:
          'Exported $format utilization report for ${report.scopeTitle} (${report.totalSessionsCompleted} sessions, ${report.totalSeatedHours} hrs)',
    );
  }
}

final labSlotProvider = NotifierProvider<LabSlotController, LabSlotState>(
  LabSlotController.new,
);
