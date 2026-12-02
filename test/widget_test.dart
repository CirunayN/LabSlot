import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:labslot/core/models/labslot_models.dart';
import 'package:labslot/core/providers/labslot_controller.dart';
import 'package:labslot/main.dart';

void main() {
  group('LabSlot Clean Database & RBAC System Use Case Tests', () {
    late ProviderContainer container;
    late LabSlotController controller;

    setUp(() {
      container = ProviderContainer();
      controller = container.read(labSlotProvider.notifier);
    });

    tearDown(() {
      container.dispose();
    });

    test('Auth: Starts empty, supports optional 6-digit student ID, rejects wrong password, allows ID login', () async {
      // Zero hardcoded seed data at startup
      final startState = container.read(labSlotProvider);
      expect(startState.currentUser, isNull);
      expect(startState.users, isEmpty);
      expect(startState.rooms, isEmpty);

      // Student registration rejects non-6-digit ID when provided
      final badIdRes = await controller.signUpWithCredentials(
        email: 'marco@campus.edu.ph',
        password: 'password123',
        fullName: 'Marco Santos',
        studentIdNumber: '12345',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      expect(badIdRes.success, isFalse);

      // Student registration succeeds when Student ID is omitted (optional)
      final optionalIdSignUp = await controller.signUpWithCredentials(
        email: 'optional@campus.edu.ph',
        password: 'password123',
        fullName: 'Optional Student',
        studentIdNumber: '',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      expect(optionalIdSignUp.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.studentIdNumber,
        isNull,
      );

      // Student registration succeeds with valid 6-digit ID
      final studentSignUp = await controller.signUpWithCredentials(
        email: 'marco@campus.edu.ph',
        password: 'password123',
        fullName: 'Marco Santos',
        studentIdNumber: '543210',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      expect(studentSignUp.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.studentIdNumber,
        '543210',
      );

      // Custodian & Admin register without needing any ID
      final custodianSignUp = await controller.signUpWithCredentials(
        email: 'custodian@campus.edu.ph',
        password: 'password123',
        fullName: 'Engr. Ramon',
        studentIdNumber: null,
        courseDepartment: 'Lab Services',
        role: UserRole.custodian,
      );
      expect(custodianSignUp.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.studentIdNumber,
        isNull,
      );

      final adminSignUp = await controller.signUpWithCredentials(
        email: 'admin@campus.edu.ph',
        password: 'password123',
        fullName: 'Dr. Elena',
        studentIdNumber: null,
        courseDepartment: 'ITS Office',
        role: UserRole.admin,
      );
      expect(adminSignUp.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.studentIdNumber,
        isNull,
      );

      // Sign out and verify wrong password is REJECTED (no bypass!)
      controller.signOut();
      expect(container.read(labSlotProvider).currentUser, isNull);

      final wrongPass = await controller.signInWithCredentials(
        identifier: '543210',
        password: 'wrongpassword',
      );
      expect(wrongPass.success, isFalse);
      expect(container.read(labSlotProvider).currentUser, isNull);

      // Login using 6-digit Student ID + matching password succeeds
      final idLogin = await controller.signInWithCredentials(
        identifier: '543210',
        password: 'password123',
      );
      expect(idLogin.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.fullName,
        'Marco Santos',
      );

      // Admin logs in using email without any student ID
      controller.signOut();
      final adminLogin = await controller.signInWithCredentials(
        identifier: 'admin@campus.edu.ph',
        password: 'password123',
      );
      expect(adminLogin.success, isTrue);
      expect(container.read(labSlotProvider).currentUser?.role, UserRole.admin);
    });

    test('Full End-to-End Flow: Admin Inventory -> Student Booking -> Custodian Check-In -> Maintenance -> Chat -> Reports', () async {
      // Register Admin, Custodian, and 2 Students
      await controller.signUpWithCredentials(
        email: 'admin@campus.edu.ph',
        password: 'password123',
        fullName: 'Dr. Elena',
        courseDepartment: 'ITS',
        role: UserRole.admin,
      );
      final adminId = container.read(labSlotProvider).currentUser!.id;

      await controller.signUpWithCredentials(
        email: 'custodian@campus.edu.ph',
        password: 'password123',
        fullName: 'Engr. Ramon',
        courseDepartment: 'Labs',
        role: UserRole.custodian,
      );
      final custodianId = container.read(labSlotProvider).currentUser!.id;

      await controller.signUpWithCredentials(
        email: 's1@campus.edu.ph',
        password: 'password123',
        fullName: 'Student One',
        studentIdNumber: '111111',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      final student1Id = container.read(labSlotProvider).currentUser!.id;

      await controller.signUpWithCredentials(
        email: 's2@campus.edu.ph',
        password: 'password123',
        fullName: 'Student Two',
        studentIdNumber: '222222',
        courseDepartment: 'BSCS',
        role: UserRole.student,
      );
      final student2Id = container.read(labSlotProvider).currentUser!.id;

      // 1. Admin creates COMLAB-1 with 3 PCs and adds PC-04 -> totalCapacity syncs to 4
      controller.switchActiveAccount(adminId);
      final roomRes = controller.addLabRoom(
        code: 'COMLAB-1',
        name: 'ComLab 1 - Programming Lab',
        buildingFloor: '3rd Floor, IT Building',
        initialStationsCount: 3,
      );
      expect(roomRes.success, isTrue);
      final roomId = container.read(labSlotProvider).rooms.first.id;

      final addPcRes = controller.addOrUpdatePcStation(
        roomId: roomId,
        stationNumber: 'PC-04',
        cpu: 'Intel Core i7-13700',
        ramGb: 32,
        gpu: 'NVIDIA RTX 3060',
        installedSoftware: const ['Flutter', 'Docker'],
      );
      expect(addPcRes.success, isTrue);
      expect(container.read(labSlotProvider).rooms.first.totalCapacity, 4);

      // 2. Empty report returns 0.0% utilization and hasRecords == false
      final emptyReport = controller.generateAccreditationReport(
        startDate: DateTime.now().subtract(const Duration(days: 7)),
        endDate: DateTime.now(),
      );
      expect(emptyReport.hasRecords, isFalse);
      expect(emptyReport.utilizationRatePercent, 0.0);
      expect(emptyReport.averageRepairTurnaroundHours, 0.0);

      // Invalid date range throws ArgumentError
      expect(
        () => controller.generateAccreditationReport(
          startDate: DateTime.now().add(const Duration(days: 2)),
          endDate: DateTime.now(),
        ),
        throwsArgumentError,
      );

      // 3. Student 1 books PC-01, Custodian checks in
      controller.switchActiveAccount(student1Id);
      final pc1 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-01');
      final bookRes = controller.reservePcStationSlot(
        stationId: pc1.id,
        durationHours: 2,
        courseworkTag: 'Flutter',
      );
      expect(bookRes.success, isTrue);
      final booking1 = container
          .read(labSlotProvider)
          .activeBookingForCurrentUser!;

      controller.switchActiveAccount(custodianId);
      final checkInRes = controller.processStudentCheckIn(
        bookingId: booking1.id,
      );
      expect(checkInRes.success, isTrue);

      // Student 2 cannot sabotage/quarantine Student 1's currently occupied PC-01
      controller.switchActiveAccount(student2Id);
      final sabotageRes = controller.reportDefectivePcStation(
        stationId: pc1.id,
        issueCategory: 'Broken Mouse / Peripheral',
        description: 'Testing unauthorized quarantine',
      );
      expect(sabotageRes.success, isFalse);

      // Student 2 reserves PC-02, then Custodian closes room -> auto-cancels PC-02 with 0 strikes!
      final pc2 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-02');
      controller.reservePcStationSlot(
        stationId: pc2.id,
        durationHours: 1,
        courseworkTag: 'VS Code',
      );
      controller.switchActiveAccount(custodianId);
      final closeRoomRes = controller.updateRoomAvailability(
        roomId: roomId,
        newStatus: RoomStatus.classInSession,
        subjectNote: 'IT-302 Make-up Class',
      );
      expect(closeRoomRes.success, isTrue);
      final s2AfterClose = container
          .read(labSlotProvider)
          .users
          .firstWhere((u) => u.id == student2Id);
      expect(s2AfterClose.strikeCount, 0);

      // Custodian checks out Student 1, flags PC-03 defective, resolves ticket
      final checkOutRes = controller.processStudentCheckOut(booking1.id);
      expect(checkOutRes.success, isTrue);

      final pc3 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-03');
      final flagRes = controller.reportDefectivePcStation(
        stationId: pc3.id,
        issueCategory: 'No Network / Internet',
        description: 'Loose ethernet jack',
      );
      expect(flagRes.success, isTrue);
      final ticketId = container
          .read(labSlotProvider)
          .maintenanceTickets
          .first
          .id;
      final resolveRes = controller.resolveMaintenanceTicket(
        ticketId: ticketId,
        repairNotes: 'Replaced RJ45 connector',
      );
      expect(resolveRes.success, isTrue);

      // Multi-student Help Desk Chat + Resolve Thread
      controller.switchActiveAccount(student1Id);
      controller.sendHelpDeskMessage(messageText: 'Question from Student 1');
      controller.switchActiveAccount(student2Id);
      controller.sendHelpDeskMessage(messageText: 'Question from Student 2');
      // No active booking -> defaults to Desk Inquiry (not PC-01!)
      expect(
        container.read(labSlotProvider).chatMessages.last.stationNumber,
        'Desk Inquiry',
      );

      controller.switchActiveAccount(custodianId);
      controller.resolveHelpDeskThread(student1Id);
      final s1Msgs = container
          .read(labSlotProvider)
          .chatMessages
          .where((m) => m.studentId == student1Id);
      final s2Msgs = container
          .read(labSlotProvider)
          .chatMessages
          .where((m) => m.studentId == student2Id);
      expect(s1Msgs.every((m) => m.isResolved), isTrue);
      expect(s2Msgs.every((m) => !m.isResolved), isTrue);

      // Report now has real records + audit logging
      controller.switchActiveAccount(adminId);
      final report = controller.generateAccreditationReport(
        startDate: DateTime.now().subtract(const Duration(days: 7)),
        endDate: DateTime.now(),
      );
      expect(report.hasRecords, isTrue);
      expect(report.totalSessionsCompleted, 1);
      expect(report.totalSeatedHours, 2);
      controller.logReportExport('PDF', report);
      expect(
        container
            .read(labSlotProvider)
            .auditLogs
            .any((a) => a.action == 'REPORT_EXPORTED_PDF'),
        isTrue,
      );
    });

    test('Admin Lab & PC CRUD updates, delete guards, and capacity sync', () async {
      await controller.signUpWithCredentials(
        email: 'admin@campus.edu.ph',
        password: 'password123',
        fullName: 'Dr. Elena',
        courseDepartment: 'ITS',
        role: UserRole.admin,
      );
      final adminId = container.read(labSlotProvider).currentUser!.id;

      await controller.signUpWithCredentials(
        email: 'custodian@campus.edu.ph',
        password: 'password123',
        fullName: 'Engr. Ramon',
        courseDepartment: 'Labs',
        role: UserRole.custodian,
      );
      final custodianId = container.read(labSlotProvider).currentUser!.id;

      await controller.signUpWithCredentials(
        email: 'student@campus.edu.ph',
        password: 'password123',
        fullName: 'Marco',
        studentIdNumber: '654321',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      final studentId = container.read(labSlotProvider).currentUser!.id;

      controller.switchActiveAccount(adminId);
      expect(
        controller
            .addLabRoom(
              code: 'LAB-X',
              name: 'Test Lab',
              buildingFloor: '2nd Floor',
              initialStationsCount: 2,
            )
            .success,
        isTrue,
      );
      final roomId = container.read(labSlotProvider).rooms.first.id;

      final updateRes = controller.updateLabRoom(
        roomId: roomId,
        code: 'LAB-X',
        name: 'Renamed Lab',
        buildingFloor: '4th Floor',
        status: RoomStatus.open,
      );
      expect(updateRes.success, isTrue);
      expect(container.read(labSlotProvider).rooms.first.name, 'Renamed Lab');
      expect(
        container.read(labSlotProvider).rooms.first.buildingFloor,
        '4th Floor',
      );

      // Student reserves PC-01 and checks in -> cannot delete occupied PC or lab
      controller.switchActiveAccount(studentId);
      final pc1 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-01');
      final pc2 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-02');
      controller.reservePcStationSlot(
        stationId: pc1.id,
        durationHours: 1,
        courseworkTag: 'Flutter',
      );
      final bookingId =
          container.read(labSlotProvider).activeBookingForCurrentUser!.id;

      controller.switchActiveAccount(custodianId);
      controller.processStudentCheckIn(bookingId: bookingId);

      controller.switchActiveAccount(adminId);
      expect(controller.deletePcStation(pc1.id).success, isFalse);
      expect(controller.deleteLabRoom(roomId).success, isFalse);

      // Available PC-02 can be deleted and syncs totalCapacity 2 -> 1
      expect(controller.deletePcStation(pc2.id).success, isTrue);
      expect(container.read(labSlotProvider).rooms.first.totalCapacity, 1);

      // After student checks out, lab can be removed cleanly
      controller.switchActiveAccount(custodianId);
      controller.processStudentCheckOut(bookingId);
      controller.switchActiveAccount(adminId);
      expect(controller.deleteLabRoom(roomId).success, isTrue);
      expect(container.read(labSlotProvider).rooms, isEmpty);
      expect(container.read(labSlotProvider).stations, isEmpty);
    });
  });

  testWidgets(
    'Starts on LoginScreen without Account Role dropdown, allows optional Student ID, and renders all tabs without overflow on 360x780 phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const ProviderScope(child: LabSlotApp()));
      await tester.pumpAndSettle();

      // App starts on LoginScreen (no auto-logged-in hardcoded user, no design label badge)
      expect(find.byKey(const Key('login-email-field')), findsOneWidget);
      expect(find.byKey(const Key('login-password-field')), findsOneWidget);
      expect(find.textContaining('Design 2'), findsNothing);

      // Switch to Create Account: Account Role dropdown is removed; Course & Email Address labels are shown
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup-role-dropdown')), findsNothing);
      expect(find.byKey(const Key('signup-id-field')), findsOneWidget);
      expect(find.text('Course'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);

      // Register Dr. Elena without entering a Student ID (optional)
      await tester.enterText(
        find.byKey(const Key('signup-fullname-field')),
        'Dr. Elena',
      );
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'admin@campus.edu.ph',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();

      // Promote Dr. Elena to System Administrator (only super admin can change roles)
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LabSlotApp)),
      );
      final elenaId = container.read(labSlotProvider).currentUser!.id;
      container
          .read(labSlotProvider.notifier)
          .updateUserRole(elenaId, UserRole.admin);
      await tester.pumpAndSettle();

      // Inside Admin LabSlotShell (user email/name removed from top-left header)
      expect(find.text('LabSlot'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Dr. Elena'), findsNothing);
      expect(find.text('Lab Inventory'), findsOneWidget);
      expect(find.text('Users'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);

      // Create COMLAB-1 as Admin
      await tester.enterText(
        find.byKey(const Key('admin-room-code-field')),
        'COMLAB-1',
      );
      await tester.enterText(
        find.byKey(const Key('admin-room-capacity-field')),
        '4',
      );
      await tester.enterText(
        find.byKey(const Key('admin-room-name-field')),
        'ComLab 1 - Coding Lab',
      );
      await tester.ensureVisible(
        find.byKey(const Key('admin-create-room-button')),
      );
      await tester.tap(find.byKey(const Key('admin-create-room-button')));
      await tester.pumpAndSettle();

      // Verify Admin lab list, edit/delete actions, and PC grid items on phone
      await tester.ensureVisible(
        find.byKey(const Key('admin-room-tile-COMLAB-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('admin-room-tile-COMLAB-1')), findsOneWidget);
      expect(find.byKey(const Key('admin-edit-room-COMLAB-1')), findsOneWidget);
      expect(
        find.byKey(const Key('admin-delete-room-COMLAB-1')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('admin-edit-pc-PC-01')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('admin-edit-pc-PC-01')), findsOneWidget);
      expect(find.byKey(const Key('admin-delete-pc-PC-01')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('admin-edit-room-COMLAB-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('admin-edit-room-COMLAB-1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('admin-edit-room-name-field')),
        'ComLab 1 - Updated',
      );
      await tester.tap(find.byKey(const Key('admin-save-room-edit-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('ComLab 1 - Updated'), findsWidgets);

      // Check Users & Reports tabs on 360px phone
      ScaffoldMessenger.of(
        tester.element(find.text('Users')),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Users'));
      await tester.pumpAndSettle();
      expect(find.text('ACTIVE'), findsWidgets);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-validation-banner')), findsOneWidget);

      // Sign out and register Student with 6-digit ID
      await tester.tap(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('signup-fullname-field')),
        'Marco Santos',
      );
      await tester.enterText(
        find.byKey(const Key('signup-id-field')),
        '543210',
      );
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'marco@campus.edu.ph',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();

      // Inside Student view: no top-left user name/email, no top stat cards, minimal filter strip
      expect(find.text('Marco Santos'), findsNothing);
      expect(find.text('marco@campus.edu.ph'), findsNothing);
      expect(find.text('Open Labs'), findsNothing);
      expect(find.text('Available PCs'), findsNothing);
      expect(find.text('Fair-Use Strikes'), findsNothing);
      expect(find.text('Toolchain & Hardware Filters'), findsNothing);
      expect(find.text('Labs'), findsOneWidget);
      expect(find.text('Booking Pass'), findsOneWidget);
      expect(find.text('Help Chat'), findsOneWidget);

      // Book PC-01 (verify grace reminder banner in slot sheet) and verify countdown
      final pc1Card = find.text('PC-01');
      await tester.ensureVisible(pc1Card);
      await tester.tap(pc1Card);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('booking-grace-reminder-banner')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-booking-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('grace-countdown-text')), findsOneWidget);

      // Send Help Chat message (verify active station tag badge)
      await tester.tap(find.text('Help Chat'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('student-chat-station-tag')),
        findsOneWidget,
      );
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('student-chat-send-button'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('student-chat-input')),
        'Need help with Flutter SDK',
      );
      await tester.tap(find.byKey(const Key('student-chat-send-button')));
      await tester.pumpAndSettle();

      // Sign out, register Engr. Ramon without ID, then promote to Custodian
      await tester.tap(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('signup-fullname-field')),
        'Engr. Ramon',
      );
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'custodian@campus.edu.ph',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();

      final ramonId = container.read(labSlotProvider).currentUser!.id;
      container
          .read(labSlotProvider.notifier)
          .updateUserRole(ramonId, UserRole.custodian);
      await tester.pumpAndSettle();

      // Inside Custodian view with tabs + Pending/Seated segmented switcher
      expect(find.text('Check-In'), findsOneWidget);
      expect(find.text('Maintenance'), findsOneWidget);
      expect(find.text('Help Inbox'), findsOneWidget);
      expect(
        find.byKey(const Key('custodian-desk-segment-toggle')),
        findsOneWidget,
      );
      await tester.tap(find.textContaining('Seated ('));
      await tester.pumpAndSettle();
      expect(
        find.text('No active checked-in workstation sessions right now.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Maintenance'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('custodian-flag-defect-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custodian-flag-defect-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Flag PC-02 defect and verify Admin sees alert panel in Lab Inventory
      final pc2 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-02');
      container.read(labSlotProvider.notifier).reportDefectivePcStation(
            stationId: pc2.id,
            issueCategory: 'No Network / Internet',
            description: 'Ethernet port loose',
          );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Help Inbox'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('resolve-chat-thread-button')),
        findsOneWidget,
      );

      // Sign back into Admin (Elena) and check Flagged PCs panel on Lab Inventory
      await tester.tap(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'admin@campus.edu.ph',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('admin-flagged-pcs-panel')), findsOneWidget);
    },
  );
}
