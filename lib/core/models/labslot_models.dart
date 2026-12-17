enum UserRole {
  student('student', 'Student'),
  custodian('custodian', 'Laboratory Custodian'),
  admin('admin', 'System Administrator');

  final String dbValue;
  final String label;
  const UserRole(this.dbValue, this.label);

  static UserRole fromString(String value) {
    return UserRole.values.firstWhere(
      (r) => r.dbValue == value.toLowerCase(),
      orElse: () => UserRole.student,
    );
  }
}

enum RoomStatus {
  open('open', 'Open Lab'),
  classInSession('class_in_session', 'Class in Session'),
  closed('closed', 'Closed');

  final String dbValue;
  final String label;
  const RoomStatus(this.dbValue, this.label);

  static RoomStatus fromString(String value) {
    return RoomStatus.values.firstWhere(
      (s) => s.dbValue == value.toLowerCase(),
      orElse: () => RoomStatus.open,
    );
  }
}

enum PcStatus {
  available('available', 'Available'),
  reserved('reserved', 'Reserved'),
  occupied('occupied', 'Occupied'),
  maintenance('maintenance', 'Under Maintenance');

  final String dbValue;
  final String label;
  const PcStatus(this.dbValue, this.label);

  static PcStatus fromString(String value) {
    return PcStatus.values.firstWhere(
      (s) => s.dbValue == value.toLowerCase(),
      orElse: () => PcStatus.available,
    );
  }
}

enum BookingStatus {
  reserved('reserved', 'Reserved (Pending Check-In)'),
  checkedIn('checked_in', 'Checked In (Active)'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled'),
  noShowCancelled('no_show_cancelled', 'Expired (No-Show Auto-Released)');

  final String dbValue;
  final String label;
  const BookingStatus(this.dbValue, this.label);

  static BookingStatus fromString(String value) {
    return BookingStatus.values.firstWhere(
      (s) => s.dbValue == value.toLowerCase(),
      orElse: () => BookingStatus.reserved,
    );
  }
}

enum SupportTicketTopic {
  technicalIssue(
    'technical_issue',
    'Technical / PC Issue',
    'Technical',
    'Frozen PC, broken mouse/keyboard, display, or network fault',
  ),
  softwareAccess(
    'software_access',
    'Software / Admin Access',
    'Software',
    'Android Emulator, Docker, IDE setup, or admin privileges',
  ),
  bookingHelp(
    'booking_help',
    'Booking / Check-In Help',
    'Booking',
    'QR pass scanning, grace period, or station transfer help',
  ),
  generalQuestion(
    'general_question',
    'General Question',
    'Question',
    'Lab schedules, room availability, or campus lab rules',
  ),
  other(
    'other',
    'Other Concern',
    'Other',
    'Any other laboratory support inquiry',
  );

  final String dbValue;
  final String label;
  final String shortLabel;
  final String subtitle;
  const SupportTicketTopic(
    this.dbValue,
    this.label,
    this.shortLabel,
    this.subtitle,
  );

  static SupportTicketTopic fromString(String value) {
    return SupportTicketTopic.values.firstWhere(
      (t) => t.dbValue == value.toLowerCase(),
      orElse: () => SupportTicketTopic.generalQuestion,
    );
  }
}

class UserProfile {
  final String id;
  final String? studentIdNumber;
  final String email;
  final String fullName;
  final UserRole role;
  final String courseDepartment;
  final int strikeCount;
  final bool isSuspended;

  const UserProfile({
    required this.id,
    this.studentIdNumber,
    required this.email,
    required this.fullName,
    required this.role,
    required this.courseDepartment,
    this.strikeCount = 0,
    this.isSuspended = false,
  });

  static const List<String> supportedYearLevels = [
    '1st Year',
    '2nd Year',
    '3rd Year',
    '4th Year',
    '5th Year',
  ];

  static const List<String> supportedStaffDepartments = [
    'DPT Laboratories',
    'Campus IT Services',
    'Campus Laboratory Services',
    'College of Computing Education',
    'ITS Technical Support',
    'ITS Administration',
  ];

  String get displayIdOrRole =>
      (studentIdNumber != null && studentIdNumber!.trim().isNotEmpty)
          ? studentIdNumber!
          : role.label;

  /// Two-letter uppercase avatar initials (e.g. "Nico Cirunay" -> "NC",
  /// "Dr. Elena Villanueva" -> "EV").
  String get initials {
    final cleaned = fullName.trim();
    if (cleaned.isEmpty) return 'LS';
    final rawParts = cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final filtered = rawParts
        .where(
          (w) => !const {
            'dr.',
            'dr',
            'engr.',
            'engr',
            'prof.',
            'prof',
            'mr.',
            'mr',
            'ms.',
            'ms',
            'mrs.',
            'mrs',
          }.contains(w.toLowerCase()),
        )
        .toList();
    final parts = filtered.isNotEmpty ? filtered : rawParts;
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    final single = parts.first;
    return single.length >= 2
        ? single.substring(0, 2).toUpperCase()
        : single.toUpperCase();
  }

  /// Extracts the program or department title without trailing year-level suffix.
  String get parsedProgram {
    final raw = courseDepartment.trim();
    if (raw.isEmpty) {
      return role == UserRole.student
          ? 'BS Information Technology'
          : 'Campus Laboratory Services';
    }
    for (final sep in [' · ', ' • ', ' - ']) {
      final idx = raw.lastIndexOf(sep);
      if (idx > 0) {
        final tail = raw.substring(idx + sep.length).trim();
        if (supportedYearLevels.any(
          (yl) => yl.toLowerCase() == tail.toLowerCase(),
        )) {
          return raw.substring(0, idx).trim();
        }
      }
    }
    return raw;
  }

  /// Extracts the student year level from [courseDepartment], defaulting to
  /// `3rd Year` when none is explicitly encoded.
  String get parsedYearLevel {
    final raw = courseDepartment.trim();
    for (final yl in supportedYearLevels) {
      if (raw.toLowerCase().endsWith(yl.toLowerCase())) {
        return yl;
      }
    }
    return '3rd Year';
  }

  /// Extracts the staff department without trailing ` · StaffID` suffix.
  String get parsedDepartment {
    final raw = courseDepartment.trim();
    if (raw.isEmpty) {
      return role == UserRole.custodian
          ? 'DPT Laboratories'
          : 'Campus IT Services';
    }
    for (final sep in [' · ', ' • ']) {
      final idx = raw.lastIndexOf(sep);
      if (idx > 0) {
        final tail = raw.substring(idx + sep.length).trim();
        if (!supportedYearLevels.any(
              (yl) => yl.toLowerCase() == tail.toLowerCase(),
            ) &&
            RegExp(r'^[A-Za-z]{2,4}-?\d{2,6}$').hasMatch(tail)) {
          return raw.substring(0, idx).trim();
        }
      }
    }
    return raw;
  }

  /// Extracts or derives a clean Staff ID badge (e.g., `LC-2048`) for
  /// Custodian and Admin accounts without touching `student_id_number`.
  String get parsedStaffId {
    final raw = courseDepartment.trim();
    for (final sep in [' · ', ' • ']) {
      final idx = raw.lastIndexOf(sep);
      if (idx > 0) {
        final tail = raw.substring(idx + sep.length).trim();
        if (RegExp(r'^[A-Za-z]{2,4}-?\d{2,6}$').hasMatch(tail)) {
          return tail.toUpperCase();
        }
      }
    }
    final prefix = role == UserRole.custodian ? 'LC' : 'ADM';
    if (id.toLowerCase().startsWith('ef7a')) return 'LC-2048';
    if (id.toLowerCase().startsWith('62de') || role == UserRole.admin) {
      return 'ADM-001';
    }
    final numeric = (1000 + (id.hashCode.abs() % 8999)).toString();
    return '$prefix-$numeric';
  }

  UserProfile copyWith({
    String? id,
    String? studentIdNumber,
    bool clearStudentId = false,
    String? email,
    String? fullName,
    UserRole? role,
    String? courseDepartment,
    int? strikeCount,
    bool? isSuspended,
  }) {
    return UserProfile(
      id: id ?? this.id,
      studentIdNumber:
          clearStudentId ? null : (studentIdNumber ?? this.studentIdNumber),
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      courseDepartment: courseDepartment ?? this.courseDepartment,
      strikeCount: strikeCount ?? this.strikeCount,
      isSuspended: isSuspended ?? this.isSuspended,
    );
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final strikes = (map['strike_count'] as num?)?.toInt() ?? 0;
    final rawIdNum = map['student_id_number']?.toString().trim();
    return UserProfile(
      id: map['id']?.toString() ?? '',
      studentIdNumber:
          (rawIdNum == null || rawIdNum.isEmpty) ? null : rawIdNum,
      email: map['email']?.toString() ?? '',
      fullName: map['full_name']?.toString() ?? 'LabSlot User',
      role: UserRole.fromString(map['role']?.toString() ?? 'student'),
      courseDepartment:
          map['course_department']?.toString() ?? 'Campus Department',
      strikeCount: strikes,
      isSuspended: (map['is_suspended'] as bool?) ?? (strikes >= 3),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'student_id_number':
            (role == UserRole.student &&
                    studentIdNumber != null &&
                    studentIdNumber!.trim().isNotEmpty)
                ? studentIdNumber!.trim()
                : null,
        'email': email,
        'full_name': fullName,
        'role': role.dbValue,
        'course_department': courseDepartment,
        'strike_count': strikeCount,
        'is_suspended': isSuspended,
      };
}

class LabRoom {
  final String id;
  final String code;
  final String name;
  final String buildingFloor;
  final RoomStatus status;
  final int totalCapacity;
  final String openTime;
  final String closeTime;
  final String currentSubjectNote;

  const LabRoom({
    required this.id,
    required this.code,
    required this.name,
    required this.buildingFloor,
    required this.status,
    required this.totalCapacity,
    this.openTime = '07:30',
    this.closeTime = '19:00',
    this.currentSubjectNote = 'Open for student reservations',
  });

  /// Computes the daily operating window in hours from [openTime] (`HH:mm`) to
  /// [closeTime] (`HH:mm`), falling back to `8.0` hours if unparseable.
  double get dailyOperatingHours {
    final openMins = tryParseHhMmToMinutes(openTime);
    final closeMins = tryParseHhMmToMinutes(closeTime);
    if (openMins == null || closeMins == null || closeMins <= openMins) {
      return 8.0;
    }
    return (closeMins - openMins) / 60.0;
  }

  static int? tryParseHhMmToMinutes(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(trimmed);
    if (match == null) return null;
    final hours = int.parse(match.group(1)!);
    final mins = int.parse(match.group(2)!);
    return hours * 60 + mins;
  }

  LabRoom copyWith({
    String? id,
    String? code,
    String? name,
    String? buildingFloor,
    RoomStatus? status,
    int? totalCapacity,
    String? openTime,
    String? closeTime,
    String? currentSubjectNote,
  }) {
    return LabRoom(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      buildingFloor: buildingFloor ?? this.buildingFloor,
      status: status ?? this.status,
      totalCapacity: totalCapacity ?? this.totalCapacity,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
      currentSubjectNote: currentSubjectNote ?? this.currentSubjectNote,
    );
  }

  factory LabRoom.fromMap(Map<String, dynamic> map) {
    return LabRoom(
      id: map['id']?.toString() ?? '',
      code: map['code']?.toString() ?? 'COMLAB',
      name: map['name']?.toString() ?? 'Computer Lab',
      buildingFloor: map['building_floor']?.toString() ?? 'IT Building',
      status: RoomStatus.fromString(map['status']?.toString() ?? 'open'),
      totalCapacity: (map['total_capacity'] as num?)?.toInt() ?? 12,
      openTime: map['open_time']?.toString() ?? '07:30',
      closeTime: map['close_time']?.toString() ?? '19:00',
      currentSubjectNote:
          map['current_subject_note']?.toString() ?? 'Open Lab Session',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'name': name,
        'building_floor': buildingFloor,
        'status': status.dbValue,
        'total_capacity': totalCapacity,
        'open_time': openTime,
        'close_time': closeTime,
        'current_subject_note': currentSubjectNote,
      };
}

class PcStation {
  final String id;
  final String roomId;
  final String stationNumber;
  final PcStatus status;
  final String cpu;
  final int ramGb;
  final String gpu;
  final List<String> installedSoftware;
  final bool isDefective;
  final String? defectCategory;
  final String? defectNotes;

  const PcStation({
    required this.id,
    required this.roomId,
    required this.stationNumber,
    required this.status,
    this.cpu = 'Intel Core i7-13700',
    this.ramGb = 16,
    this.gpu = 'NVIDIA RTX 3060 12GB',
    required this.installedSoftware,
    this.isDefective = false,
    this.defectCategory,
    this.defectNotes,
  });

  static int compareNatural(PcStation a, PcStation b) {
    final reg = RegExp(r'(\d+)');
    final aMatches = reg.allMatches(a.stationNumber).toList();
    final bMatches = reg.allMatches(b.stationNumber).toList();
    if (aMatches.isNotEmpty && bMatches.isNotEmpty) {
      final aPrefix = a.stationNumber
          .substring(0, aMatches.first.start)
          .toUpperCase();
      final bPrefix = b.stationNumber
          .substring(0, bMatches.first.start)
          .toUpperCase();
      final prefixCmp = aPrefix.compareTo(bPrefix);
      if (prefixCmp != 0) return prefixCmp;
      final aNum = int.tryParse(aMatches.last.group(1)!);
      final bNum = int.tryParse(bMatches.last.group(1)!);
      if (aNum != null && bNum != null && aNum != bNum) {
        return aNum.compareTo(bNum);
      }
    }
    return a.stationNumber.toUpperCase().compareTo(
      b.stationNumber.toUpperCase(),
    );
  }

  PcStation copyWith({
    String? id,
    String? roomId,
    String? stationNumber,
    PcStatus? status,
    String? cpu,
    int? ramGb,
    String? gpu,
    List<String>? installedSoftware,
    bool? isDefective,
    String? defectCategory,
    String? defectNotes,
    bool clearDefect = false,
  }) {
    return PcStation(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      stationNumber: stationNumber ?? this.stationNumber,
      status: status ?? this.status,
      cpu: cpu ?? this.cpu,
      ramGb: ramGb ?? this.ramGb,
      gpu: gpu ?? this.gpu,
      installedSoftware: installedSoftware ?? this.installedSoftware,
      isDefective: clearDefect ? false : (isDefective ?? this.isDefective),
      defectCategory: clearDefect
          ? null
          : (defectCategory ?? this.defectCategory),
      defectNotes: clearDefect ? null : (defectNotes ?? this.defectNotes),
    );
  }

  factory PcStation.fromMap(Map<String, dynamic> map) {
    final rawSoftware = map['installed_software'];
    final softwareList = rawSoftware is List
        ? rawSoftware.map((e) => e.toString()).toList()
        : <String>['Flutter', 'VS Code'];
    return PcStation(
      id: map['id']?.toString() ?? '',
      roomId: map['room_id']?.toString() ?? '',
      stationNumber: map['station_number']?.toString() ?? 'PC-01',
      status: PcStatus.fromString(map['status']?.toString() ?? 'available'),
      cpu: map['cpu']?.toString() ?? 'Intel Core i7-13700',
      ramGb: (map['ram_gb'] as num?)?.toInt() ?? 16,
      gpu: map['gpu']?.toString() ?? 'NVIDIA RTX 3060',
      installedSoftware: softwareList,
      isDefective: (map['is_defective'] as bool?) ?? false,
      defectCategory: map['defect_category']?.toString(),
      defectNotes: map['defect_notes']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'room_id': roomId,
        'station_number': stationNumber,
        'status': status.dbValue,
        'cpu': cpu,
        'ram_gb': ramGb,
        'gpu': gpu,
        'installed_software': installedSoftware,
        'is_defective': isDefective,
        'defect_category': defectCategory,
        'defect_notes': defectNotes,
      };
}

class Booking {
  final String id;
  final String studentId;
  final String studentName;
  final String studentIdNumber;
  final String roomId;
  final String roomName;
  final String stationId;
  final String stationNumber;
  final String courseworkTag;
  final DateTime scheduledStart;
  final DateTime scheduledEnd;
  final int durationHours;
  final DateTime gracePeriodDeadline;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final BookingStatus status;
  final String qrAuthCode;

  const Booking({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentIdNumber,
    required this.roomId,
    required this.roomName,
    required this.stationId,
    required this.stationNumber,
    required this.courseworkTag,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.durationHours,
    required this.gracePeriodDeadline,
    this.checkInTime,
    this.checkOutTime,
    required this.status,
    required this.qrAuthCode,
  });

  bool get isActive =>
      status == BookingStatus.reserved || status == BookingStatus.checkedIn;

  bool isGracePeriodExpired(DateTime now) =>
      status == BookingStatus.reserved && now.isAfter(gracePeriodDeadline);

  bool isOverstay(DateTime now) =>
      status == BookingStatus.checkedIn && now.isAfter(scheduledEnd);

  Booking copyWith({
    DateTime? gracePeriodDeadline,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    BookingStatus? status,
  }) {
    return Booking(
      id: id,
      studentId: studentId,
      studentName: studentName,
      studentIdNumber: studentIdNumber,
      roomId: roomId,
      roomName: roomName,
      stationId: stationId,
      stationNumber: stationNumber,
      courseworkTag: courseworkTag,
      scheduledStart: scheduledStart,
      scheduledEnd: scheduledEnd,
      durationHours: durationHours,
      gracePeriodDeadline: gracePeriodDeadline ?? this.gracePeriodDeadline,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      status: status ?? this.status,
      qrAuthCode: qrAuthCode,
    );
  }

  factory Booking.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    return Booking(
      id: map['id']?.toString() ?? '',
      studentId: map['student_id']?.toString() ?? '',
      studentName: map['student_name']?.toString() ?? 'Student',
      studentIdNumber: map['student_id_number']?.toString() ?? 'N/A',
      roomId: map['room_id']?.toString() ?? '',
      roomName: map['room_name']?.toString() ?? 'Computer Lab',
      stationId: map['station_id']?.toString() ?? '',
      stationNumber: map['station_number']?.toString() ?? 'PC-01',
      courseworkTag: map['coursework_tag']?.toString() ?? 'Flutter',
      scheduledStart:
          DateTime.tryParse(map['scheduled_start']?.toString() ?? '')
                  ?.toLocal() ??
              now,
      scheduledEnd: DateTime.tryParse(map['scheduled_end']?.toString() ?? '')
              ?.toLocal() ??
          now.add(const Duration(hours: 1)),
      durationHours: (map['duration_hours'] as num?)?.toInt() ?? 1,
      gracePeriodDeadline:
          DateTime.tryParse(map['grace_period_deadline']?.toString() ?? '')
                  ?.toLocal() ??
              now.add(const Duration(minutes: 10)),
      checkInTime: map['check_in_time'] != null
          ? DateTime.tryParse(map['check_in_time'].toString())?.toLocal()
          : null,
      checkOutTime: map['check_out_time'] != null
          ? DateTime.tryParse(map['check_out_time'].toString())?.toLocal()
          : null,
      status: BookingStatus.fromString(map['status']?.toString() ?? 'reserved'),
      qrAuthCode: map['qr_auth_code']?.toString() ?? 'LS-0000',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'student_id': studentId,
        'student_name': studentName,
        'student_id_number': studentIdNumber,
        'room_id': roomId,
        'room_name': roomName,
        'station_id': stationId,
        'station_number': stationNumber,
        'coursework_tag': courseworkTag,
        'scheduled_start': scheduledStart.toUtc().toIso8601String(),
        'scheduled_end': scheduledEnd.toUtc().toIso8601String(),
        'duration_hours': durationHours,
        'grace_period_deadline': gracePeriodDeadline.toUtc().toIso8601String(),
        'check_in_time': checkInTime?.toUtc().toIso8601String(),
        'check_out_time': checkOutTime?.toUtc().toIso8601String(),
        'status': status.dbValue,
        'qr_auth_code': qrAuthCode,
      };
}

class MaintenanceTicket {
  final String id;
  final String roomId;
  final String roomName;
  final String stationId;
  final String stationNumber;
  final String reportedById;
  final String reportedByName;
  final String? lastUserId;
  final String? lastUserName;
  final String issueCategory;
  final String description;
  final bool isResolved;
  final String? repairNotes;
  final String? resolvedByName;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const MaintenanceTicket({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.stationId,
    required this.stationNumber,
    required this.reportedById,
    required this.reportedByName,
    this.lastUserId,
    this.lastUserName,
    required this.issueCategory,
    required this.description,
    this.isResolved = false,
    this.repairNotes,
    this.resolvedByName,
    required this.createdAt,
    this.resolvedAt,
  });

  MaintenanceTicket copyWith({
    bool? isResolved,
    String? repairNotes,
    String? resolvedByName,
    DateTime? resolvedAt,
  }) {
    return MaintenanceTicket(
      id: id,
      roomId: roomId,
      roomName: roomName,
      stationId: stationId,
      stationNumber: stationNumber,
      reportedById: reportedById,
      reportedByName: reportedByName,
      lastUserId: lastUserId,
      lastUserName: lastUserName,
      issueCategory: issueCategory,
      description: description,
      isResolved: isResolved ?? this.isResolved,
      repairNotes: repairNotes ?? this.repairNotes,
      resolvedByName: resolvedByName ?? this.resolvedByName,
      createdAt: createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
    );
  }

  factory MaintenanceTicket.fromMap(Map<String, dynamic> map) {
    return MaintenanceTicket(
      id: map['id']?.toString() ?? '',
      roomId: map['room_id']?.toString() ?? '',
      roomName: map['room_name']?.toString() ?? '',
      stationId: map['station_id']?.toString() ?? '',
      stationNumber: map['station_number']?.toString() ?? 'PC-01',
      reportedById: map['reported_by_id']?.toString() ?? '',
      reportedByName: map['reported_by_name']?.toString() ?? 'User',
      lastUserId: map['last_user_id']?.toString(),
      lastUserName: map['last_user_name']?.toString(),
      issueCategory: map['issue_category']?.toString() ?? 'Hardware Fault',
      description: map['description']?.toString() ?? '',
      isResolved: (map['is_resolved'] as bool?) ?? false,
      repairNotes: map['repair_notes']?.toString(),
      resolvedByName: map['resolved_by_name']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
      resolvedAt: map['resolved_at'] != null
          ? DateTime.tryParse(map['resolved_at'].toString())?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'room_id': roomId,
        'room_name': roomName,
        'station_id': stationId,
        'station_number': stationNumber,
        'reported_by_id': reportedById,
        'reported_by_name': reportedByName,
        'last_user_id': lastUserId,
        'last_user_name': lastUserName,
        'issue_category': issueCategory,
        'description': description,
        'is_resolved': isResolved,
        'repair_notes': repairNotes,
        'resolved_by_name': resolvedByName,
        'created_at': createdAt.toUtc().toIso8601String(),
        'resolved_at': resolvedAt?.toUtc().toIso8601String(),
      };
}

class ChatMessage {
  final String id;
  final String ticketId;
  final SupportTicketTopic ticketTopic;
  final String ticketTitle;
  final String? bookingId;
  final String roomId;
  final String roomName;
  final String stationNumber;
  final String studentId;
  final String studentName;
  final String senderId;
  final String senderName;
  final UserRole senderRole;
  final String message;
  final bool isResolved;
  final DateTime? resolvedAt;
  final String? resolvedByName;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    String? ticketId,
    this.ticketTopic = SupportTicketTopic.generalQuestion,
    this.ticketTitle = 'General Support Inquiry',
    this.bookingId,
    required this.roomId,
    required this.roomName,
    required this.stationNumber,
    required this.studentId,
    required this.studentName,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.message,
    this.isResolved = false,
    this.resolvedAt,
    this.resolvedByName,
    required this.createdAt,
  }) : ticketId = ticketId ?? studentId;

  ChatMessage copyWith({
    bool? isResolved,
    DateTime? resolvedAt,
    String? resolvedByName,
    bool clearResolution = false,
  }) {
    return ChatMessage(
      id: id,
      ticketId: ticketId,
      ticketTopic: ticketTopic,
      ticketTitle: ticketTitle,
      bookingId: bookingId,
      roomId: roomId,
      roomName: roomName,
      stationNumber: stationNumber,
      studentId: studentId,
      studentName: studentName,
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      message: message,
      isResolved: isResolved ?? this.isResolved,
      resolvedAt: clearResolution ? null : (resolvedAt ?? this.resolvedAt),
      resolvedByName:
          clearResolution ? null : (resolvedByName ?? this.resolvedByName),
      createdAt: createdAt,
    );
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    final studentId = map['student_id']?.toString() ?? '';
    final rawTicketId = map['ticket_id']?.toString();
    final topic = SupportTicketTopic.fromString(
      map['ticket_topic']?.toString() ?? 'general_question',
    );
    final rawTitle = map['ticket_title']?.toString().trim();
    return ChatMessage(
      id: map['id']?.toString() ?? '',
      ticketId:
          (rawTicketId != null && rawTicketId.isNotEmpty) ? rawTicketId : studentId,
      ticketTopic: topic,
      ticketTitle:
          (rawTitle != null && rawTitle.isNotEmpty) ? rawTitle : topic.label,
      bookingId: map['booking_id']?.toString(),
      roomId: map['room_id']?.toString() ?? '',
      roomName: map['room_name']?.toString() ?? 'Computer Lab',
      stationNumber: map['station_number']?.toString() ?? 'Desk Inquiry',
      studentId: studentId,
      studentName: map['student_name']?.toString() ?? 'Student',
      senderId: map['sender_id']?.toString() ?? '',
      senderName: map['sender_name']?.toString() ?? 'User',
      senderRole: UserRole.fromString(map['sender_role']?.toString() ?? 'student'),
      message: map['message']?.toString() ?? '',
      isResolved: (map['is_resolved'] as bool?) ?? false,
      resolvedAt: map['resolved_at'] != null
          ? DateTime.tryParse(map['resolved_at'].toString())?.toLocal()
          : null,
      resolvedByName: map['resolved_by_name']?.toString(),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'ticket_id': ticketId,
        'ticket_topic': ticketTopic.dbValue,
        'ticket_title': ticketTitle,
        'booking_id': bookingId,
        'room_id': roomId,
        'room_name': roomName,
        'station_number': stationNumber,
        'student_id': studentId,
        'student_name': studentName,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_role': senderRole.dbValue,
        'message': message,
        'is_resolved': isResolved,
        'resolved_at': resolvedAt?.toUtc().toIso8601String(),
        'resolved_by_name': resolvedByName,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

class SupportTicketThread {
  final String ticketId;
  final String studentId;
  final String studentName;
  final String roomId;
  final String roomName;
  final String stationNumber;
  final SupportTicketTopic topic;
  final String title;
  final bool isResolved;
  final DateTime? resolvedAt;
  final String? resolvedByName;
  final List<ChatMessage> messages;
  final bool isUnread;

  const SupportTicketThread({
    required this.ticketId,
    required this.studentId,
    required this.studentName,
    required this.roomId,
    required this.roomName,
    required this.stationNumber,
    required this.topic,
    required this.title,
    required this.isResolved,
    this.resolvedAt,
    this.resolvedByName,
    required this.messages,
    required this.isUnread,
  });

  ChatMessage get firstMessage => messages.first;
  ChatMessage get latestMessage => messages.last;
  DateTime get lastActivityAt => latestMessage.createdAt;
}

class AuditLog {
  final String id;
  final String? actorId;
  final String actorName;
  final String actorRole;
  final String action;
  final String details;
  final DateTime createdAt;

  const AuditLog({
    required this.id,
    this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.details,
    required this.createdAt,
  });

  factory AuditLog.fromMap(Map<String, dynamic> map) {
    return AuditLog(
      id: map['id']?.toString() ?? '',
      actorId: map['actor_id']?.toString(),
      actorName: map['actor_name']?.toString() ?? 'System',
      actorRole: map['actor_role']?.toString() ?? 'system',
      action: map['action']?.toString() ?? '',
      details: map['details']?.toString() ?? '',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'actor_id': actorId,
        'actor_name': actorName,
        'actor_role': actorRole,
        'action': action,
        'details': details,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}

class AccreditationReport {
  final String scopeTitle;
  final DateTime startDate;
  final DateTime endDate;
  final int totalSessionsCompleted;
  final int totalSeatedHours;
  final int totalAvailableRoomHours;
  final double utilizationRatePercent;
  final int totalNoShowsAutoReleased;
  final int totalDefectsReported;
  final int totalDefectsResolved;
  final double averageRepairTurnaroundHours;
  final Map<String, int> softwareDemandCounts;
  final Map<String, int> roomSessionBreakdown;
  final int totalRecordsEvaluated;

  const AccreditationReport({
    required this.scopeTitle,
    required this.startDate,
    required this.endDate,
    required this.totalSessionsCompleted,
    required this.totalSeatedHours,
    required this.totalAvailableRoomHours,
    required this.utilizationRatePercent,
    required this.totalNoShowsAutoReleased,
    required this.totalDefectsReported,
    required this.totalDefectsResolved,
    required this.averageRepairTurnaroundHours,
    required this.softwareDemandCounts,
    required this.roomSessionBreakdown,
    required this.totalRecordsEvaluated,
  });

  bool get hasRecords => totalRecordsEvaluated > 0;
}
