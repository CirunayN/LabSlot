import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/labslot_models.dart';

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
  final bool isSyncing;
  final String? lastSyncError;
  final Map<String, DateTime> viewedChatThreadsAt;
  final Map<String, String> viewedBookingPassByUser;
  final String? selectedInboxTicketId;
  final String? selectedStudentTicketId;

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
    this.isSyncing = false,
    this.lastSyncError,
    this.viewedChatThreadsAt = const {},
    this.viewedBookingPassByUser = const {},
    this.selectedInboxTicketId,
    this.selectedStudentTicketId,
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
    bool? isSyncing,
    String? lastSyncError,
    bool clearLastSyncError = false,
    Map<String, DateTime>? viewedChatThreadsAt,
    Map<String, String>? viewedBookingPassByUser,
    String? selectedInboxTicketId,
    bool clearSelectedInboxTicket = false,
    String? selectedStudentTicketId,
    bool clearSelectedStudentTicket = false,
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
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncError: clearLastSyncError
          ? null
          : (lastSyncError ?? this.lastSyncError),
      viewedChatThreadsAt: viewedChatThreadsAt ?? this.viewedChatThreadsAt,
      viewedBookingPassByUser:
          viewedBookingPassByUser ?? this.viewedBookingPassByUser,
      selectedInboxTicketId: clearSelectedInboxTicket
          ? null
          : (selectedInboxTicketId ?? this.selectedInboxTicketId),
      selectedStudentTicketId: clearSelectedStudentTicket
          ? null
          : (selectedStudentTicketId ?? this.selectedStudentTicketId),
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
      ..sort((a, b) => a.stationNumber.compareTo(b.stationNumber));
    if (!applyFilters) return list;

    return list.where((station) {
      if (onlyAvailableFilter && station.status != PcStatus.available) {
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
}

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

  static const String _viewedChatsStorageKey =
      'labslot_viewed_chat_threads_v1';
  static const String _viewedBookingStorageKey =
      'labslot_viewed_booking_pass_v1';

  static final RegExp _sixDigitStudentIdRegex = RegExp(r'^\d{6}$');

  // Used strictly when running offline unit/widget tests without Supabase
  final Map<String, String> _offlinePasswords = {};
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

  /// Loads cached seen-thread timestamps so unread chat badges stay cleared
  /// across app restarts until a newer message arrives.
  Future<void> _ensureLocalChatCacheLoaded() async {
    if (!SupabaseConfig.isLiveConnected || _localCacheLoaded) return;
    _localCacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawViewed = prefs.getString(_viewedChatsStorageKey);
      if (rawViewed != null && rawViewed.isNotEmpty) {
        final decodedMap = jsonDecode(rawViewed) as Map;
        final parsed = <String, DateTime>{};
        decodedMap.forEach((k, v) {
          final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
          if (dt != null) {
            parsed[k.toString()] = dt;
          }
        });
        if (parsed.isNotEmpty) {
          state = state.copyWith(
            viewedChatThreadsAt: {...parsed, ...state.viewedChatThreadsAt},
          );
        }
      }

      final rawBookingViewed = prefs.getString(_viewedBookingStorageKey);
      if (rawBookingViewed != null && rawBookingViewed.isNotEmpty) {
        final decodedBookings = jsonDecode(rawBookingViewed) as Map;
        final parsedBookings = <String, String>{};
        decodedBookings.forEach((k, v) {
          final sig = v?.toString();
          if (sig != null && sig.isNotEmpty) {
            parsedBookings[k.toString()] = sig;
          }
        });
        if (parsedBookings.isNotEmpty) {
          state = state.copyWith(
            viewedBookingPassByUser: {
              ...parsedBookings,
              ...state.viewedBookingPassByUser,
            },
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _persistViewedChatThreads(Map<String, DateTime> map) async {
    if (!SupabaseConfig.isLiveConnected) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final serialized = map.map(
        (k, v) => MapEntry(k, v.toUtc().toIso8601String()),
      );
      await prefs.setString(_viewedChatsStorageKey, jsonEncode(serialized));
    } catch (_) {}
  }

  Future<void> _persistViewedBookingPass(Map<String, String> map) async {
    if (!SupabaseConfig.isLiveConnected) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_viewedBookingStorageKey, jsonEncode(map));
    } catch (_) {}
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
              now.isAfter(b.gracePeriodDeadline),
        )
        .map((b) => b.id)
        .toList();
    for (final bookingId in expiredIds) {
      triggerGhostSlotAutoRelease(bookingId);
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
      final client = SupabaseConfig.clientOrNull;
      if (_realtimeChannel != null && client != null) {
        unawaited(client.removeChannel(_realtimeChannel!));
        _realtimeChannel = null;
      }
    });

    if (SupabaseConfig.isLiveConnected) {
      Future.microtask(_bootstrapSupabaseSessionAndRealtime);
    }

    return const LabSlotState(
      currentUser: null,
      users: [],
      rooms: [],
      stations: [],
      bookings: [],
      maintenanceTickets: [],
      chatMessages: [],
      auditLogs: [],
      selectedRoomId: '',
      selectedSoftwareFilters: {},
    );
  }

  Future<void> _bootstrapSupabaseSessionAndRealtime() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || !SupabaseConfig.isLiveConnected) return;

    await _ensureLocalChatCacheLoaded();

    _authSubscription ??= client.auth.onAuthStateChange.listen((authState) {
      final event = authState.event;
      final token = authState.session?.accessToken;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.tokenRefreshed) {
        if (token != null) {
          unawaited(
            _activateLiveSyncForSession(
              client,
              token,
              resubscribe: event == AuthChangeEvent.signedIn,
            ),
          );
        }
      } else if (event == AuthChangeEvent.signedOut) {
        unawaited(_teardownRealtimeSubscriptions(client));
        _liveSyncTimer?.cancel();
        _liveSyncTimer = null;
      }
    });

    // Restore persisted Supabase Auth session if a user is already logged in
    final session = client.auth.currentSession;
    final authUser = session?.user ?? client.auth.currentUser;
    if (authUser != null && state.currentUser == null) {
      try {
        final profileMap = await client
            .from('profiles')
            .select()
            .eq('id', authUser.id)
            .maybeSingle();
        if (profileMap != null) {
          final profile = UserProfile.fromMap(profileMap);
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
        client,
        session.accessToken,
        resubscribe: true,
      );
      await syncFromSupabase();
    }
  }

  Future<void> _activateLiveSyncForSession(
    SupabaseClient client,
    String? accessToken, {
    required bool resubscribe,
  }) async {
    if (accessToken != null && accessToken.isNotEmpty) {
      try {
        await client.realtime.setAuth(accessToken);
      } catch (_) {}
    }
    if (resubscribe || _realtimeChannel == null) {
      await _teardownRealtimeSubscriptions(client);
      _setupRealtimeSubscriptions(client);
    }
    _startLiveSyncPolling();
  }

  Future<void> _teardownRealtimeSubscriptions(SupabaseClient client) async {
    final existing = _realtimeChannel;
    _realtimeChannel = null;
    if (existing != null) {
      try {
        await client.removeChannel(existing);
      } catch (_) {}
    }
  }

  void _startLiveSyncPolling() {
    if (!SupabaseConfig.isLiveConnected) return;
    _liveSyncTimer?.cancel();
    _liveSyncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (state.currentUser != null && !_syncInFlight) {
        unawaited(syncFromSupabase(silent: true));
      }
    });
  }

  void _setupRealtimeSubscriptions(SupabaseClient client) {
    if (_realtimeChannel != null) return;
    final channelName =
        'labslot-realtime-${DateTime.now().millisecondsSinceEpoch}';
    final channel = client.channel(channelName);
    const tables = [
      'profiles',
      'lab_rooms',
      'pc_stations',
      'bookings',
      'maintenance_tickets',
      'chat_messages',
      'audit_logs',
    ];
    for (final table in tables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => _scheduleRealtimeSync(),
      );
    }
    _realtimeChannel = channel.subscribe();
  }

  void _scheduleRealtimeSync() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 280), () {
      unawaited(syncFromSupabase(silent: true));
    });
  }

  void _syncToCloud(
    Future<void> Function(SupabaseClient client) task, {
    String actionLabel = 'Cloud sync',
  }) {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || !SupabaseConfig.isLiveConnected) return;
    unawaited(
      task(client).catchError((Object error) {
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
      (client) async {
        await client.from('audit_logs').insert(entry.toMap());
      },
      actionLabel: 'Audit log',
    );
  }

  Future<ActionResult> syncFromSupabase({bool silent = false}) async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || !SupabaseConfig.isLiveConnected) {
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
          await client.rpc('release_expired_ghost_slots');
        } catch (_) {}
      }

      final results = await Future.wait([
        client.from('profiles').select().order('created_at', ascending: true),
        client.from('lab_rooms').select().order('code', ascending: true),
        client
            .from('pc_stations')
            .select()
            .order('station_number', ascending: true),
        client
            .from('bookings')
            .select()
            .order('scheduled_start', ascending: false),
        client
            .from('maintenance_tickets')
            .select()
            .order('created_at', ascending: false),
        client
            .from('chat_messages')
            .select()
            .order('created_at', ascending: true),
        client
            .from('audit_logs')
            .select()
            .order('created_at', ascending: false)
            .limit(100),
      ]);

      final loadedUsers = (results[0] as List)
          .map((m) => UserProfile.fromMap(m))
          .toList();
      final loadedRooms = (results[1] as List)
          .map((m) => LabRoom.fromMap(m))
          .toList();
      final loadedStations = (results[2] as List)
          .map((m) => PcStation.fromMap(m))
          .toList();
      final loadedBookings = (results[3] as List)
          .map((m) => Booking.fromMap(m))
          .toList();
      final loadedTickets = (results[4] as List)
          .map((m) => MaintenanceTicket.fromMap(m))
          .toList();
      final loadedChats = (results[5] as List)
          .map((m) => ChatMessage.fromMap(m))
          .toList();
      final loadedAudits = (results[6] as List)
          .map((m) => AuditLog.fromMap(m))
          .toList();

      final currentId = state.currentUser?.id;
      UserProfile? updatedCurrent = state.currentUser;
      if (currentId != null) {
        final match = loadedUsers.where((u) => u.id == currentId);
        if (match.isNotEmpty) {
          updatedCurrent = match.first;
        }
      }

      String nextSelectedRoomId = state.selectedRoomId;
      if (loadedRooms.isEmpty) {
        nextSelectedRoomId = '';
      } else if (!loadedRooms.any((r) => r.id == nextSelectedRoomId)) {
        nextSelectedRoomId = loadedRooms.first.id;
      }

      state = state.copyWith(
        users: loadedUsers,
        rooms: loadedRooms,
        stations: loadedStations,
        bookings: loadedBookings,
        maintenanceTickets: loadedTickets,
        chatMessages: loadedChats,
        auditLogs: loadedAudits,
        currentUser: updatedCurrent,
        selectedRoomId: nextSelectedRoomId,
        isSyncing: false,
      );

      return const ActionResult.ok('Synced live data from Supabase.');
    } catch (e) {
      state = state.copyWith(isSyncing: false);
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
    if (SupabaseConfig.isLiveConnected) return;
    final match = state.users.where((u) => u.id == userId);
    if (match.isEmpty) return;
    state = state.copyWith(currentUser: match.first);
  }

  /// Resolves a 6-digit student ID to its registered email via the public RPC,
  /// falling back to a direct query only if the RPC is unavailable on older schemas.
  Future<String?> _resolveEmailByStudentId(
    SupabaseClient client,
    String studentId,
  ) async {
    try {
      final rpcRes = await client.rpc(
        'resolve_student_email_by_id',
        params: {'p_student_id': studentId},
      );
      final resolved = rpcRes?.toString().trim();
      return (resolved == null || resolved.isEmpty) ? null : resolved;
    } on PostgrestException {
      final profileById = await client
          .from('profiles')
          .select('email')
          .eq('student_id_number', studentId)
          .maybeSingle();
      final fallback = profileById?['email']?.toString().trim();
      return (fallback == null || fallback.isEmpty) ? null : fallback;
    }
  }

  ActionResult _mapCloudAuthError(
    Object error, {
    required String fallbackPrefix,
  }) {
    final raw = error is AuthException ? error.message : error.toString();
    if (raw.toLowerCase().contains('email not confirmed')) {
      return const ActionResult.err(
        'Email not confirmed yet. Check your inbox for the verification link, or disable "Confirm email" in Supabase Auth settings.',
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

    if (SupabaseConfig.isLiveConnected) {
      final client = SupabaseConfig.clientOrNull!;
      try {
        if (isSixDigitId) {
          final lookedUpEmail = await _resolveEmailByStudentId(
            client,
            trimmedInput,
          );
          if (lookedUpEmail == null) {
            return ActionResult.err(
              'No student account found with Student ID "$trimmedInput".',
            );
          }
          resolvedEmail = lookedUpEmail.toLowerCase();
        }

        final res = await client.auth.signInWithPassword(
          email: resolvedEmail,
          password: password,
        );
        if (res.user == null) {
          return const ActionResult.err('Invalid login credentials.');
        }

        final profileMap = await client
            .from('profiles')
            .select()
            .eq('id', res.user!.id)
            .maybeSingle();

        final UserProfile profile;
        if (profileMap != null) {
          profile = UserProfile.fromMap(profileMap);
        } else {
          final meta = res.user!.userMetadata ?? const <String, dynamic>{};
          final metaRole = UserRole.fromString(
            meta['role']?.toString() ?? 'student',
          );
          profile = UserProfile(
            id: res.user!.id,
            studentIdNumber: metaRole == UserRole.student
                ? meta['student_id_number']?.toString()
                : null,
            email: resolvedEmail,
            fullName:
                meta['full_name']?.toString() ?? resolvedEmail.split('@').first,
            role: metaRole,
            courseDepartment:
                meta['course_department']?.toString() ?? 'Campus Department',
          );
          await client.from('profiles').upsert(profile.toMap());
        }

        state = state.copyWith(
          currentUser: profile,
          users: state.users.any((u) => u.id == profile.id)
              ? state.users
              : [profile, ...state.users],
          clearLastSyncError: true,
        );
        await _activateLiveSyncForSession(
          client,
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

    if (SupabaseConfig.isLiveConnected) {
      final client = SupabaseConfig.clientOrNull!;
      try {
        if (effectiveStudentId != null) {
          final existingEmail = await _resolveEmailByStudentId(
            client,
            effectiveStudentId,
          );
          if (existingEmail != null) {
            return ActionResult.err(
              'Student ID "$effectiveStudentId" is already registered.',
            );
          }
        }

        final authRes = await client.auth.signUp(
          email: cleanEmail,
          password: password,
          data: {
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
        // calling client.from('profiles').upsert(...) as anon would trigger RLS 42501.
        if (authRes.session == null) {
          return ActionResult.ok(
            'Account created for $cleanName! Please check $cleanEmail and confirm your email before signing in.',
          );
        }

        // Fetch profile auto-provisioned by `on_auth_user_created` trigger;
        // only insert from client if trigger row is absent.
        final existingProfileMap = await client
            .from('profiles')
            .select()
            .eq('id', newUserId)
            .maybeSingle();

        final UserProfile newProfile;
        if (existingProfileMap != null) {
          newProfile = UserProfile.fromMap(existingProfileMap);
        } else {
          newProfile = UserProfile(
            id: newUserId,
            studentIdNumber: effectiveStudentId,
            email: cleanEmail,
            fullName: cleanName,
            role: role,
            courseDepartment: cleanDept,
          );
          await client.from('profiles').insert(newProfile.toMap());
        }

        state = state.copyWith(
          users: [
            newProfile,
            ...state.users.where((u) => u.id != newProfile.id),
          ],
          currentUser: newProfile,
          clearLastSyncError: true,
        );
        await _activateLiveSyncForSession(
          client,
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
    if (SupabaseConfig.isLiveConnected) {
      final client = SupabaseConfig.clientOrNull;
      if (client != null) {
        unawaited(_teardownRealtimeSubscriptions(client));
        unawaited(client.auth.signOut());
      }
    }
    state = state.copyWith(
      clearCurrentUser: true,
      clearLastSyncError: true,
      clearSelectedInboxTicket: true,
      clearSelectedStudentTicket: true,
    );
  }

  // ===========================================================================
  // STUDENT USE CASE 1: Retrieve Live Lab and PC Availability (Filters)
  // ===========================================================================
  void selectRoom(String roomId) {
    state = state.copyWith(selectedRoomId: roomId);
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
    state = state.copyWith(onlyAvailableFilter: value);
  }

  void clearAllFilters() {
    state = state.copyWith(
      selectedSoftwareFilters: const {},
      minimumRamFilterGb: 0,
      onlyAvailableFilter: false,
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
    _syncToCloud((client) async {
      await client.from('bookings').insert(newBooking.toMap());
      await client
          .from('pc_stations')
          .update({'status': updatedStation.status.dbValue})
          .eq('id', updatedStation.id);
    }, actionLabel: 'Reservation');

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
    _syncToCloud((client) async {
      await client
          .from('bookings')
          .update({'status': updatedBooking.status.dbValue})
          .eq('id', updatedBooking.id);
      if (targetStation.isNotEmpty) {
        await client
            .from('pc_stations')
            .update({'status': targetStation.first.status.dbValue})
            .eq('id', targetStation.first.id);
      }
    }, actionLabel: 'Cancel booking');

    return ActionResult.ok(
      'Reservation for ${booking.stationNumber} has been cancelled and released.',
    );
  }

  ActionResult triggerGhostSlotAutoRelease(String bookingId) {
    final idx = state.bookings.indexWhere((b) => b.id == bookingId);
    if (idx == -1) {
      return const ActionResult.err('Booking not found.');
    }
    final booking = state.bookings[idx];
    if (booking.status != BookingStatus.reserved) {
      return const ActionResult.err('Booking is already checked in or closed.');
    }

    final updatedBookings = List<Booking>.from(state.bookings);
    updatedBookings[idx] = booking.copyWith(
      status: BookingStatus.noShowCancelled,
      gracePeriodDeadline: DateTime.now().subtract(const Duration(minutes: 1)),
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
    _syncToCloud((client) async {
      await client
          .from('bookings')
          .update({'status': expiredBooking.status.dbValue})
          .eq('id', expiredBooking.id);
      if (releasedStation.isNotEmpty) {
        await client
            .from('pc_stations')
            .update({'status': releasedStation.first.status.dbValue})
            .eq('id', releasedStation.first.id);
      }
      if (penalizedUser.isNotEmpty) {
        await client
            .from('profiles')
            .update({
              'strike_count': penalizedUser.first.strikeCount,
              'is_suspended': penalizedUser.first.isSuspended,
            })
            .eq('id', penalizedUser.first.id);
      }
    }, actionLabel: 'Grace period expiry');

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

    state = state.copyWith(
      stations: updatedStations,
      maintenanceTickets: [ticket, ...state.maintenanceTickets],
    );

    final quarantinedStation = updatedStations[stationIdx];
    _syncToCloud((client) async {
      await client.from('maintenance_tickets').insert(ticket.toMap());
      await client
          .from('pc_stations')
          .update({
            'status': quarantinedStation.status.dbValue,
            'is_defective': quarantinedStation.isDefective,
            'defect_category': quarantinedStation.defectCategory,
            'defect_notes': quarantinedStation.defectNotes,
          })
          .eq('id', quarantinedStation.id);
    }, actionLabel: 'Defect report');
    _recordAuditLog(
      action: 'PC_QUARANTINED',
      details:
          '${station.stationNumber} in ${room.code} flagged for ${ticket.issueCategory}',
    );

    return ActionResult.ok(
      '${station.stationNumber} quarantined as Under Maintenance and queued for custodian inspection.',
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

    _syncToCloud((client) async {
      await client.from('chat_messages').insert(msg.toMap());
    }, actionLabel: 'Create ticket');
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

    _syncToCloud((client) async {
      await client
          .from('chat_messages')
          .update({
            'is_resolved': false,
            'resolved_at': null,
            'resolved_by_name': null,
          })
          .eq('ticket_id', effectiveTicketId)
          .eq('is_resolved', true);
      await client.from('chat_messages').insert(msg.toMap());
    }, actionLabel: 'Send message');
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

    _syncToCloud((client) async {
      await client
          .from('chat_messages')
          .update({
            'is_resolved': true,
            'resolved_at': now.toUtc().toIso8601String(),
            'resolved_by_name': resolverName,
          })
          .eq('ticket_id', ticketId);
    }, actionLabel: 'Resolve ticket');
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

    _syncToCloud((client) async {
      await client
          .from('chat_messages')
          .update({
            'is_resolved': false,
            'resolved_at': null,
            'resolved_by_name': null,
          })
          .eq('ticket_id', ticketId);
    }, actionLabel: 'Reopen ticket');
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
    _syncToCloud((client) async {
      await client
          .from('bookings')
          .update({
            'status': checkedInBooking.status.dbValue,
            'check_in_time': checkedInBooking.checkInTime
                ?.toUtc()
                .toIso8601String(),
          })
          .eq('id', checkedInBooking.id);
      if (stationIdx != -1) {
        await client
            .from('pc_stations')
            .update({'status': updatedStations[stationIdx].status.dbValue})
            .eq('id', updatedStations[stationIdx].id);
      }
    }, actionLabel: 'Check-in');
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
    _syncToCloud((client) async {
      await client
          .from('bookings')
          .update({
            'status': completedBooking.status.dbValue,
            'check_out_time': completedBooking.checkOutTime
                ?.toUtc()
                .toIso8601String(),
          })
          .eq('id', completedBooking.id);
      if (freedStation.isNotEmpty) {
        await client
            .from('pc_stations')
            .update({'status': freedStation.first.status.dbValue})
            .eq('id', freedStation.first.id);
      }
    }, actionLabel: 'Check-out');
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
    _syncToCloud((client) async {
      await client
          .from('lab_rooms')
          .update({
            'code': updatedRoom.code,
            'name': updatedRoom.name,
            'building_floor': updatedRoom.buildingFloor,
            'status': updatedRoom.status.dbValue,
            'total_capacity': updatedRoom.totalCapacity,
            'open_time': updatedRoom.openTime,
            'close_time': updatedRoom.closeTime,
            'current_subject_note': updatedRoom.currentSubjectNote,
          })
          .eq('id', updatedRoom.id);
      for (final cancelled in cancelledBookings) {
        await client
            .from('bookings')
            .update({'status': cancelled.status.dbValue})
            .eq('id', cancelled.id);
      }
      for (final station in releasedStations) {
        await client
            .from('pc_stations')
            .update({'status': station.status.dbValue})
            .eq('id', station.id);
      }
    }, actionLabel: 'Room update');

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

    final updatedStations = state.stations.map((s) {
      if (s.id == ticket.stationId) {
        return PcStation(
          id: s.id,
          roomId: s.roomId,
          stationNumber: s.stationNumber,
          status: PcStatus.available,
          cpu: s.cpu,
          ramGb: s.ramGb,
          gpu: s.gpu,
          installedSoftware: s.installedSoftware,
          isDefective: false,
          defectCategory: null,
          defectNotes: null,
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
    _syncToCloud((client) async {
      await client
          .from('maintenance_tickets')
          .update({
            'is_resolved': true,
            'repair_notes': resolvedTicket.repairNotes,
            'resolved_by_name': resolvedTicket.resolvedByName,
            'resolved_at': resolvedTicket.resolvedAt?.toUtc().toIso8601String(),
          })
          .eq('id', resolvedTicket.id);
      if (restoredStation.isNotEmpty) {
        await client
            .from('pc_stations')
            .update({
              'status': restoredStation.first.status.dbValue,
              'is_defective': false,
              'defect_category': null,
              'defect_notes': null,
            })
            .eq('id', restoredStation.first.id);
      }
    }, actionLabel: 'Resolve maintenance');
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

    _syncToCloud((client) async {
      await client.from('lab_rooms').insert(newRoom.toMap());
      await client
          .from('pc_stations')
          .insert(newStations.map((s) => s.toMap()).toList());
    }, actionLabel: 'Create lab room');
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
    final cleanNote = currentSubjectNote?.trim();
    final updatedRoom = existing.copyWith(
      code: cleanCode,
      name: cleanName,
      buildingFloor: buildingFloor.trim().isEmpty
          ? existing.buildingFloor
          : buildingFloor.trim(),
      status: status,
      openTime: (openTime != null && openTime.trim().isNotEmpty)
          ? openTime.trim()
          : existing.openTime,
      closeTime: (closeTime != null && closeTime.trim().isNotEmpty)
          ? closeTime.trim()
          : existing.closeTime,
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

    _syncToCloud((client) async {
      await client.from('lab_rooms').delete().eq('id', roomId);
    });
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

    _syncToCloud((client) async {
      await client.from('pc_stations').delete().eq('id', stationId);
      if (updatedRoom != null) {
        await client
            .from('lab_rooms')
            .update({'total_capacity': updatedRoom!.totalCapacity})
            .eq('id', updatedRoom!.id);
      }
    }, actionLabel: 'Delete PC station');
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
      _syncToCloud((client) async {
        await client
            .from('pc_stations')
            .update({
              'cpu': target.cpu,
              'ram_gb': target.ramGb,
              'gpu': target.gpu,
              'installed_software': target.installedSoftware,
            })
            .eq('id', target.id);
      }, actionLabel: 'Update workstation');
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
      _syncToCloud((client) async {
        await client.from('pc_stations').insert(newStation.toMap());
        if (updatedRoom != null) {
          await client
              .from('lab_rooms')
              .update({'total_capacity': updatedRoom!.totalCapacity})
              .eq('id', updatedRoom!.id);
        }
      }, actionLabel: 'Add workstation');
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
    _syncToCloud((client) async {
      await client
          .from('profiles')
          .update({
            'role': targetUser.role.dbValue,
            'student_id_number': targetUser.studentIdNumber,
          })
          .eq('id', targetUser.id);
    }, actionLabel: 'Update user role');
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
    _syncToCloud((client) async {
      await client
          .from('profiles')
          .update({
            'strike_count': targetUser.strikeCount,
            'is_suspended': targetUser.isSuspended,
          })
          .eq('id', targetUser.id);
    }, actionLabel: 'Update strikes');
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
    final totalStationsCount = targetRooms.fold<int>(
      0,
      (sum, r) => sum + state.stations.where((s) => s.roomId == r.id).length,
    );
    final availableRoomHours = totalStationsCount * 8 * daysCount;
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
