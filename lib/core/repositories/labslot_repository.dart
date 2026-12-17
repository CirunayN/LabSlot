import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/labslot_models.dart';

/// Immutable snapshot of all seven operational PostgreSQL tables fetched
/// from Supabase in parallel.
class LabSlotCloudSnapshot {
  final List<UserProfile> users;
  final List<LabRoom> rooms;
  final List<PcStation> stations;
  final List<Booking> bookings;
  final List<MaintenanceTicket> maintenanceTickets;
  final List<ChatMessage> chatMessages;
  final List<AuditLog> auditLogs;

  const LabSlotCloudSnapshot({
    required this.users,
    required this.rooms,
    required this.stations,
    required this.bookings,
    required this.maintenanceTickets,
    required this.chatMessages,
    required this.auditLogs,
  });
}

/// Remote data-access repository isolating all Supabase Auth, PostgreSQL CRUD,
/// RPC stored-procedure calls, and Realtime WebSocket subscriptions from
/// UI widgets and business-rule state controllers.
class LabSlotRepository {
  const LabSlotRepository();

  static const List<String> operationalTables = [
    'profiles',
    'lab_rooms',
    'pc_stations',
    'bookings',
    'maintenance_tickets',
    'chat_messages',
    'audit_logs',
  ];

  SupabaseClient? get _client => SupabaseConfig.clientOrNull;

  bool get isLiveConnected =>
      SupabaseConfig.isLiveConnected && _client != null;

  User? get currentAuthUser => _client?.auth.currentUser;

  Session? get currentSession => _client?.auth.currentSession;

  Stream<AuthState>? get onAuthStateChange => _client?.auth.onAuthStateChange;

  // ===========================================================================
  // AUTHENTICATION & USER PROFILE DATA ACCESS
  // ===========================================================================

  /// Resolves a 6-digit student ID to its registered email via the
  /// `resolve_student_email_by_id` SECURITY DEFINER RPC (usable before login),
  /// falling back to a direct `profiles` query only on older schemas.
  Future<String?> resolveEmailByStudentId(String studentId) async {
    final client = _client!;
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

  Future<void> requestPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {
    await _client!.auth.resetPasswordForEmail(email, redirectTo: redirectTo);
  }

  Future<AuthResponse> verifyPasswordResetOtp({
    required String email,
    required String token,
  }) async {
    return _client!.auth.verifyOTP(
      email: email,
      token: token,
      type: OtpType.recovery,
    );
  }

  Future<void> updateCurrentUserPassword(String newPassword) async {
    await _client!.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    return _client!.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required Map<String, dynamic> metadata,
  }) async {
    return _client!.auth.signUp(
      email: email,
      password: password,
      data: metadata,
    );
  }

  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }

  Future<UserProfile?> fetchProfileById(String userId) async {
    final map = await _client!
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    return map == null ? null : UserProfile.fromMap(map);
  }

  Future<void> upsertProfile(UserProfile profile) async {
    await _client!.from('profiles').upsert(profile.toMap());
  }

  Future<void> insertProfile(UserProfile profile) async {
    await _client!.from('profiles').insert(profile.toMap());
  }

  Future<void> updateUserProfileDetails(UserProfile profile) async {
    await _client!
        .from('profiles')
        .update({
          'full_name': profile.fullName,
          'student_id_number':
              (profile.role == UserRole.student &&
                      profile.studentIdNumber != null &&
                      profile.studentIdNumber!.trim().isNotEmpty)
                  ? profile.studentIdNumber!.trim()
                  : null,
          'course_department': profile.courseDepartment,
        })
        .eq('id', profile.id);
  }

  // ===========================================================================
  // REALTIME SUBSCRIPTIONS & FULL SNAPSHOT FETCH
  // ===========================================================================

  Future<void> setRealtimeAuth(String accessToken) async {
    await _client!.realtime.setAuth(accessToken);
  }

  RealtimeChannel subscribeToOperationalTables(
    void Function() onTableChanged,
  ) {
    final client = _client!;
    final channelName =
        'labslot-realtime-${DateTime.now().millisecondsSinceEpoch}';
    final channel = client.channel(channelName);
    for (final table in operationalTables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onTableChanged(),
      );
    }
    return channel.subscribe();
  }

  Future<void> unsubscribeChannel(RealtimeChannel? channel) async {
    final client = _client;
    if (channel == null || client == null) return;
    try {
      await client.removeChannel(channel);
    } catch (_) {}
  }

  /// Invokes the atomic server-side `release_expired_ghost_slots` PostgreSQL
  /// RPC to cancel reservations past their 10-minute grace deadline and record
  /// no-show strikes using row-level `FOR UPDATE` locks.
  Future<void> releaseExpiredGhostSlotsRpc() async {
    await _client!.rpc('release_expired_ghost_slots');
  }

  Future<LabSlotCloudSnapshot> fetchFullSnapshot() async {
    final client = _client!;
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
          .order('scheduled_start', ascending: false)
          .limit(500),
      client
          .from('maintenance_tickets')
          .select()
          .order('created_at', ascending: false)
          .limit(300),
      client
          .from('chat_messages')
          .select()
          .order('created_at', ascending: false)
          .limit(800),
      client
          .from('audit_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(100),
    ]);

    return LabSlotCloudSnapshot(
      users: (results[0] as List).map((m) => UserProfile.fromMap(m)).toList(),
      rooms: (results[1] as List).map((m) => LabRoom.fromMap(m)).toList(),
      stations: (results[2] as List).map((m) => PcStation.fromMap(m)).toList(),
      bookings: (results[3] as List).map((m) => Booking.fromMap(m)).toList(),
      maintenanceTickets: (results[4] as List)
          .map((m) => MaintenanceTicket.fromMap(m))
          .toList(),
      chatMessages: (results[5] as List)
          .map((m) => ChatMessage.fromMap(m))
          .toList()
          .reversed
          .toList(),
      auditLogs: (results[6] as List).map((m) => AuditLog.fromMap(m)).toList(),
    );
  }

  // ===========================================================================
  // BOOKINGS & COUNTER CHECK-IN / CHECK-OUT PERSISTENCE
  // ===========================================================================

  Future<void> insertBookingAndUpdateStation(
    Booking booking,
    PcStation station,
  ) async {
    final client = _client!;
    try {
      await client.rpc(
        'reserve_pc_station',
        params: {
          'p_booking_id': booking.id,
          'p_student_id': booking.studentId,
          'p_student_name': booking.studentName,
          'p_student_id_number': booking.studentIdNumber,
          'p_room_id': booking.roomId,
          'p_room_name': booking.roomName,
          'p_station_id': booking.stationId,
          'p_station_number': booking.stationNumber,
          'p_coursework_tag': booking.courseworkTag,
          'p_scheduled_start': booking.scheduledStart.toUtc().toIso8601String(),
          'p_scheduled_end': booking.scheduledEnd.toUtc().toIso8601String(),
          'p_duration_hours': booking.durationHours,
          'p_grace_period_deadline':
              booking.gracePeriodDeadline.toUtc().toIso8601String(),
          'p_qr_auth_code': booking.qrAuthCode,
        },
      );
      return;
    } on PostgrestException catch (e) {
      // Only fall back on older un-migrated schemas where RPC is absent (PGRST202 / 42883)
      if (e.code != 'PGRST202' && e.code != '42883') {
        rethrow;
      }
    }
    await client.from('bookings').insert(booking.toMap());
    await client
        .from('pc_stations')
        .update({'status': station.status.dbValue})
        .eq('id', station.id);
  }

  Future<void> updateBookingAndStationStatus(
    Booking booking,
    PcStation? station,
  ) async {
    final client = _client!;
    await client
        .from('bookings')
        .update({'status': booking.status.dbValue})
        .eq('id', booking.id);
    if (station != null) {
      await client
          .from('pc_stations')
          .update({'status': station.status.dbValue})
          .eq('id', station.id);
    }
  }

  Future<void> expireBookingWithStrike({
    required Booking booking,
    PcStation? station,
    UserProfile? penalizedUser,
    bool force = false,
  }) async {
    final client = _client!;
    try {
      await client.rpc(
        'expire_single_ghost_slot',
        params: {
          'p_booking_id': booking.id,
          'p_force': force,
        },
      );
      return;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202' && e.code != '42883') {
        rethrow;
      }
    }
    await client
        .from('bookings')
        .update({'status': booking.status.dbValue})
        .eq('id', booking.id);
    if (station != null) {
      await client
          .from('pc_stations')
          .update({'status': station.status.dbValue})
          .eq('id', station.id);
    }
    if (penalizedUser != null) {
      await client
          .from('profiles')
          .update({
            'strike_count': penalizedUser.strikeCount,
            'is_suspended': penalizedUser.isSuspended,
          })
          .eq('id', penalizedUser.id);
    }
  }

  Future<void> checkInBooking({
    required Booking booking,
    PcStation? station,
  }) async {
    final client = _client!;
    await client
        .from('bookings')
        .update({
          'status': booking.status.dbValue,
          'check_in_time': booking.checkInTime?.toUtc().toIso8601String(),
        })
        .eq('id', booking.id);
    if (station != null) {
      await client
          .from('pc_stations')
          .update({'status': station.status.dbValue})
          .eq('id', station.id);
    }
  }

  Future<void> checkOutBooking({
    required Booking booking,
    PcStation? station,
  }) async {
    final client = _client!;
    await client
        .from('bookings')
        .update({
          'status': booking.status.dbValue,
          'check_out_time': booking.checkOutTime?.toUtc().toIso8601String(),
        })
        .eq('id', booking.id);
    if (station != null) {
      await client
          .from('pc_stations')
          .update({'status': station.status.dbValue})
          .eq('id', station.id);
    }
  }

  // ===========================================================================
  // MAINTENANCE QUARANTINE & SUPPORT TICKET CHAT PERSISTENCE
  // ===========================================================================

  Future<void> insertMaintenanceTicketAndQuarantineStation(
    MaintenanceTicket ticket,
    PcStation station, {
    List<Booking> cancelledPendingBookings = const [],
  }) async {
    final client = _client!;
    await client.from('maintenance_tickets').insert(ticket.toMap());
    await client
        .from('pc_stations')
        .update({
          'status': station.status.dbValue,
          'is_defective': station.isDefective,
          'defect_category': station.defectCategory,
          'defect_notes': station.defectNotes,
        })
        .eq('id', station.id);
    for (final cancelled in cancelledPendingBookings) {
      await client
          .from('bookings')
          .update({'status': cancelled.status.dbValue})
          .eq('id', cancelled.id);
    }
  }

  Future<void> resolveMaintenanceTicketAndRestoreStation(
    MaintenanceTicket ticket,
    PcStation? restoredStation,
  ) async {
    final client = _client!;
    await client
        .from('maintenance_tickets')
        .update({
          'is_resolved': true,
          'repair_notes': ticket.repairNotes,
          'resolved_by_name': ticket.resolvedByName,
          'resolved_at': ticket.resolvedAt?.toUtc().toIso8601String(),
        })
        .eq('id', ticket.id);
    if (restoredStation != null) {
      await client
          .from('pc_stations')
          .update({
            'status': restoredStation.status.dbValue,
            'is_defective': restoredStation.isDefective,
            'defect_category': restoredStation.defectCategory,
            'defect_notes': restoredStation.defectNotes,
          })
          .eq('id', restoredStation.id);
    }
  }

  Future<void> insertSupportTicketMessage(ChatMessage message) async {
    await _client!.from('chat_messages').insert(message.toMap());
  }

  Future<void> reopenAndInsertSupportMessage(
    String ticketId,
    ChatMessage message,
  ) async {
    final client = _client!;
    await client
        .from('chat_messages')
        .update({
          'is_resolved': false,
          'resolved_at': null,
          'resolved_by_name': null,
        })
        .eq('ticket_id', ticketId)
        .eq('is_resolved', true);
    await client.from('chat_messages').insert(message.toMap());
  }

  Future<void> setSupportTicketResolution({
    required String ticketId,
    required bool isResolved,
    DateTime? resolvedAt,
    String? resolvedByName,
  }) async {
    await _client!
        .from('chat_messages')
        .update({
          'is_resolved': isResolved,
          'resolved_at': resolvedAt?.toUtc().toIso8601String(),
          'resolved_by_name': resolvedByName,
        })
        .eq('ticket_id', ticketId);
  }

  // ===========================================================================
  // LAB INVENTORY, USER RBAC GOVERNANCE & AUDIT LOG PERSISTENCE
  // ===========================================================================

  Future<void> createRoomWithStations(
    LabRoom room,
    List<PcStation> stations,
  ) async {
    final client = _client!;
    await client.from('lab_rooms').insert(room.toMap());
    if (stations.isNotEmpty) {
      await client
          .from('pc_stations')
          .insert(stations.map((s) => s.toMap()).toList());
    }
  }

  Future<void> updateRoomAndReleaseBookings({
    required LabRoom room,
    required List<Booking> cancelledBookings,
    required List<PcStation> releasedStations,
  }) async {
    final client = _client!;
    await client
        .from('lab_rooms')
        .update({
          'code': room.code,
          'name': room.name,
          'building_floor': room.buildingFloor,
          'status': room.status.dbValue,
          'total_capacity': room.totalCapacity,
          'open_time': room.openTime,
          'close_time': room.closeTime,
          'current_subject_note': room.currentSubjectNote,
        })
        .eq('id', room.id);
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
  }

  Future<void> deleteRoom(String roomId) async {
    await _client!.from('lab_rooms').delete().eq('id', roomId);
  }

  Future<void> updateStationSpecs(PcStation station) async {
    await _client!
        .from('pc_stations')
        .update({
          'cpu': station.cpu,
          'ram_gb': station.ramGb,
          'gpu': station.gpu,
          'installed_software': station.installedSoftware,
        })
        .eq('id', station.id);
  }

  Future<void> insertStationAndSyncRoomCapacity(
    PcStation station,
    LabRoom? updatedRoom,
  ) async {
    final client = _client!;
    await client.from('pc_stations').insert(station.toMap());
    if (updatedRoom != null) {
      await client
          .from('lab_rooms')
          .update({'total_capacity': updatedRoom.totalCapacity})
          .eq('id', updatedRoom.id);
    }
  }

  Future<void> deleteStationAndSyncRoomCapacity(
    String stationId,
    LabRoom? updatedRoom,
  ) async {
    final client = _client!;
    await client.from('pc_stations').delete().eq('id', stationId);
    if (updatedRoom != null) {
      await client
          .from('lab_rooms')
          .update({'total_capacity': updatedRoom.totalCapacity})
          .eq('id', updatedRoom.id);
    }
  }

  Future<void> updateUserRole(UserProfile user) async {
    await _client!
        .from('profiles')
        .update({
          'role': user.role.dbValue,
          'student_id_number': user.studentIdNumber,
        })
        .eq('id', user.id);
  }

  Future<void> updateUserStrikes(UserProfile user) async {
    await _client!
        .from('profiles')
        .update({
          'strike_count': user.strikeCount,
          'is_suspended': user.isSuspended,
        })
        .eq('id', user.id);
  }

  Future<void> insertAuditLog(AuditLog entry) async {
    await _client!.from('audit_logs').insert(entry.toMap());
  }
}

final labSlotRepositoryProvider = Provider<LabSlotRepository>(
  (_) => const LabSlotRepository(),
);
