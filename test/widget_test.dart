import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:labslot/core/config/supabase_config.dart';
import 'package:labslot/core/models/labslot_models.dart';
import 'package:labslot/core/providers/labslot_controller.dart';
import 'package:labslot/core/repositories/labslot_repository.dart';
import 'package:labslot/core/repositories/local_preferences_repository.dart';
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
      expect(container.read(labSlotProvider).unreadBookingPassCount, 1);
      controller.markStudentBookingPassViewed();
      expect(container.read(labSlotProvider).unreadBookingPassCount, 0);
      final booking1 = container
          .read(labSlotProvider)
          .activeBookingForCurrentUser!;

      controller.switchActiveAccount(custodianId);
      final checkInRes = controller.processStudentCheckIn(
        bookingId: booking1.id,
      );
      expect(checkInRes.success, isTrue);
      // Status change (reserved -> checkedIn) re-triggers badge until viewed again
      controller.switchActiveAccount(student1Id);
      expect(container.read(labSlotProvider).unreadBookingPassCount, 1);
      controller.markStudentBookingPassViewed();
      expect(container.read(labSlotProvider).unreadBookingPassCount, 0);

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
      expect(container.read(labSlotProvider).unreadCustodianThreadsCount, 2);
      controller.selectCustodianChatThread(student1Id);
      expect(container.read(labSlotProvider).unreadCustodianThreadsCount, 1);
      controller.selectCustodianChatThread(student2Id);
      expect(container.read(labSlotProvider).unreadCustodianThreadsCount, 0);
      controller.sendHelpDeskMessage(
        messageText: 'Reply to Student 1',
        targetStudentId: student1Id,
      );
      controller.switchActiveAccount(student1Id);
      expect(container.read(labSlotProvider).unreadStudentChatCount, 1);
      controller.markStudentChatViewed();
      expect(container.read(labSlotProvider).unreadStudentChatCount, 0);

      // Multi-ticket creation, selective resolution, and per-role History visibility
      final techTicketRes = controller.createSupportTicket(
        topic: SupportTicketTopic.technicalIssue,
        title: 'Mouse not clicking',
        messageText: 'Left click unresponsive on PC-01',
      );
      expect(techTicketRes.success, isTrue);
      final techTicketId = container
          .read(labSlotProvider)
          .selectedStudentTicketId!;

      controller.switchActiveAccount(custodianId);
      final resolveTicketRes = controller.resolveSupportTicket(techTicketId);
      expect(resolveTicketRes.success, isTrue);

      final s1History = container
          .read(labSlotProvider)
          .buildTicketThreads(onlyForStudentId: student1Id, isResolved: true);
      final s2History = container
          .read(labSlotProvider)
          .buildTicketThreads(onlyForStudentId: student2Id, isResolved: true);
      final custodianHistory = container
          .read(labSlotProvider)
          .buildTicketThreads(isResolved: true);
      expect(s1History.length, 1);
      expect(s1History.first.resolvedByName, 'Engr. Ramon');
      expect(s2History, isEmpty);
      expect(custodianHistory.length, 1);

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

    test(
      'Admin Lab & PC CRUD updates, delete guards, and capacity sync',
      () async {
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
        final bookingId = container
            .read(labSlotProvider)
            .activeBookingForCurrentUser!
            .id;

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
      },
    );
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
      expect(
        find.byKey(const Key('signup-confirm-password-field')),
        findsNothing,
      );
      expect(find.textContaining('Design 2'), findsNothing);

      // Switch to Create Account: Account Role dropdown is removed; Course, Year Level, Email Address & Confirm Password are shown
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup-role-dropdown')), findsNothing);
      expect(find.byKey(const Key('signup-id-field')), findsOneWidget);
      expect(find.byKey(const Key('signup-yearlevel-dropdown')), findsOneWidget);
      expect(find.textContaining('556466'), findsNothing);
      expect(
        find.byKey(const Key('signup-confirm-password-field')),
        findsOneWidget,
      );
      expect(find.text('Course'), findsOneWidget);
      expect(find.text('Year Level'), findsOneWidget);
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
      // Verify mismatched password is rejected before signing up
      await tester.ensureVisible(
        find.byKey(const Key('signup-confirm-password-field')),
      );
      await tester.enterText(
        find.byKey(const Key('signup-confirm-password-field')),
        'password999',
      );
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup-fullname-field')), findsOneWidget);

      // Enter matching confirmation password and create account
      await tester.enterText(
        find.byKey(const Key('signup-confirm-password-field')),
        'password123',
      );
      await tester.pumpAndSettle();
      expect(find.text('Passwords match'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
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

      // Inside Admin LabSlotShell: Violet Bento header with bell + avatar squircle & 4 bottom tabs
      expect(find.text('LabSlot'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Dr. Elena'), findsNothing);
      expect(find.byKey(const Key('actor-switcher-menu')), findsNothing);
      expect(
        find.byKey(const Key('notifications-bell-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('header-profile-avatar-button')),
        findsOneWidget,
      );
      expect(find.text('Inventory'), findsOneWidget);
      expect(find.text('Users'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Lab inventory'), findsNothing);

      // Open Notifications & Live Sync sheet from top bell button
      await tester.tap(find.byKey(const Key('notifications-bell-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-data-button')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('sync-data-button'))))
          .pop();
      await tester.pumpAndSettle();

      // Create COMLAB-1 as Admin via "+ Add lab" bottom sheet
      await tester.tap(find.byKey(const Key('admin-open-add-lab-button')));
      await tester.pumpAndSettle();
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

      await tester.ensureVisible(find.byKey(const Key('admin-edit-pc-PC-01')));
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
      ScaffoldMessenger.of(tester.element(find.text('Users'))).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Users'));
      await tester.pumpAndSettle();
      expect(find.text('User management'), findsNothing);
      expect(find.text('ACTIVE'), findsWidgets);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Analytics & reports'), findsNothing);
      expect(find.byKey(const Key('report-validation-banner')), findsOneWidget);

      // Open Admin Profile tab -> verify Administrator sections -> Sign out and register Student
      await tester.tap(find.byKey(const Key('nav-tab-profile')));
      await tester.pumpAndSettle();
      expect(find.text('Administrator information'), findsOneWidget);
      expect(find.text('Administrative scope'), findsOneWidget);
      expect(find.text('Protected account'), findsOneWidget);
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('sign-out-button'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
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
      await tester.ensureVisible(
        find.byKey(const Key('signup-yearlevel-dropdown')),
      );
      await tester.tap(find.byKey(const Key('signup-yearlevel-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3rd Year').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'marco@campus.edu.ph',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.ensureVisible(
        find.byKey(const Key('signup-confirm-password-field')),
      );
      await tester.enterText(
        find.byKey(const Key('signup-confirm-password-field')),
        'password123',
      );
      await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();

      // Inside redesigned Student Labs workspace: global search, hero greeting, Bento KPIs & 4 squircle tabs
      expect(find.text('Marco Santos'), findsNothing);
      expect(find.text('marco@campus.edu.ph'), findsNothing);
      expect(find.text('MS'), findsOneWidget);
      expect(find.text('Find your perfect workspace.'), findsOneWidget);
      expect(
        find.byKey(const Key('student-global-search-field')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('view-floor-map-button')), findsOneWidget);
      expect(find.text('Labs'), findsOneWidget);
      expect(find.text('Bookings'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Open interactive Classroom Floor Seat Map and tap PC-01 to reserve
      await tester.ensureVisible(
        find.byKey(const Key('view-floor-map-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('view-floor-map-button')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Floor Seat Map'), findsOneWidget);
      await tester.tap(find.byKey(const Key('floor-map-seat-PC-01')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('booking-grace-reminder-banner')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-booking-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('grace-countdown-text')), findsOneWidget);
      expect(container.read(labSlotProvider).unreadBookingPassCount, 0);

      // Open Support -> create categorized support ticket -> reply inside ticket chat
      await tester.tap(find.byKey(const Key('nav-tab-support')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('student-new-ticket-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('student-ticket-segment-toggle')),
        findsOneWidget,
      );
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('student-new-ticket-button'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('student-new-ticket-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('ticket-topic-software_access')),
      );
      await tester.tap(find.byKey(const Key('ticket-topic-software_access')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('ticket-initial-message-field')),
      );
      await tester.enterText(
        find.byKey(const Key('ticket-initial-message-field')),
        'Need help with Flutter SDK',
      );
      await tester.ensureVisible(
        find.byKey(const Key('create-ticket-submit-button')),
      );
      await tester.tap(find.byKey(const Key('create-ticket-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('student-chat-station-tag')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('student-chat-input')),
        'Also need emulator admin privileges',
      );
      await tester.tap(find.byKey(const Key('student-chat-send-button')));
      await tester.pumpAndSettle();
      final marcoTicketId = container
          .read(labSlotProvider)
          .selectedStudentTicketId!;

      // Open Student Profile tab -> edit program & save -> verify Good standing -> Sign out
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('nav-tab-profile'))),
      ).clearSnackBars();
      await tester.tap(find.byKey(const Key('nav-tab-profile')));
      await tester.pumpAndSettle();
      expect(find.text('Marco Santos'), findsWidgets);
      expect(find.text('Good standing'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-edit-toggle-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('profile-program-field')),
      );
      await tester.enterText(
        find.byKey(const Key('profile-program-field')),
        'BS Information Technology',
      );
      await tester.ensureVisible(find.byKey(const Key('profile-save-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-save-button')));
      await tester.pumpAndSettle();
      expect(
        container.read(labSlotProvider).currentUser?.courseDepartment,
        'BS Information Technology · 3rd Year',
      );

      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('sign-out-button'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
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
      await tester.ensureVisible(
        find.byKey(const Key('signup-confirm-password-field')),
      );
      await tester.enterText(
        find.byKey(const Key('signup-confirm-password-field')),
        'password123',
      );
      await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
      await tester.tap(find.byKey(const Key('sign-in-button')));
      await tester.pumpAndSettle();

      final ramonId = container.read(labSlotProvider).currentUser!.id;
      container
          .read(labSlotProvider.notifier)
          .updateUserRole(ramonId, UserRole.custodian);
      await tester.pumpAndSettle();

      // Inside Custodian view with 4 tabs + Pending/Seated segmented switcher (no header title blocks)
      expect(find.text('Check-in'), findsOneWidget);
      expect(find.text('Maintenance'), findsOneWidget);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Check-in desk'), findsNothing);
      expect(
        find.byKey(const Key('custodian-open-qr-scanner-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('custodian-desk-segment-toggle')),
        findsOneWidget,
      );
      await tester.tap(find.text('Seated'));
      await tester.pumpAndSettle();
      expect(
        find.text('No active checked-in workstation sessions right now.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Maintenance'));
      await tester.pumpAndSettle();
      expect(find.text('Rooms & maintenance'), findsNothing);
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
      container
          .read(labSlotProvider.notifier)
          .reportDefectivePcStation(
            stationId: pc2.id,
            issueCategory: 'No Network / Internet',
            description: 'Ethernet port loose',
          );
      await tester.pumpAndSettle();

      expect(container.read(labSlotProvider).unreadCustodianThreadsCount, 1);
      await tester.tap(find.text('Inbox'));
      await tester.pumpAndSettle();
      expect(find.text('Help inbox'), findsNothing);
      // Messenger inbox list renders search, Active/History switcher, problem filter & Marco's ticket
      expect(
        find.byKey(const Key('custodian-inbox-search-field')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('custodian-inbox-segment-toggle')),
        findsOneWidget,
      );
      final softwareFilterChip = find.byKey(
        const Key('custodian-topic-filter-software_access'),
      );
      expect(softwareFilterChip, findsOneWidget);
      await tester.ensureVisible(softwareFilterChip);
      await tester.pumpAndSettle();
      await tester.tap(softwareFilterChip);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('custodian-ticket-tile-$marcoTicketId')));
      await tester.pumpAndSettle();
      expect(container.read(labSlotProvider).unreadCustodianThreadsCount, 0);
      expect(
        find.byKey(const Key('resolve-chat-thread-button')),
        findsOneWidget,
      );

      // Resolve Marco's ticket and verify it appears under Custodian History
      await tester.tap(find.byKey(const Key('resolve-chat-thread-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custodian-chat-back-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custodian-inbox-history-tab')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('custodian-ticket-tile-$marcoTicketId')),
        findsOneWidget,
      );

      // Verify Custodian staff profile sections -> Sign back into Admin (Elena)
      await tester.tap(find.byKey(const Key('nav-tab-profile')));
      await tester.pumpAndSettle();
      expect(find.text('Staff information'), findsOneWidget);
      expect(find.text('Work assignment'), findsOneWidget);
      expect(find.text('Full staff access'), findsOneWidget);
      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('sign-out-button'))),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('sign-out-button')));
      await tester.pumpAndSettle();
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

  testWidgets(
    'Forgot Password OTP Code Flow: Request via 6-Digit ID -> Verify OTP Code -> ResetPasswordScreen -> Sign In with New Password',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: LabSlotApp()));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(LabSlotApp)),
      );

      // Register a student with 6-digit ID and a custodian without student ID, then sign out
      final ctrl = container.read(labSlotProvider.notifier);
      await ctrl.signUpWithCredentials(
        email: 'marco@campus.edu.ph',
        password: 'oldpassword1',
        fullName: 'Marco Santos',
        studentIdNumber: '654321',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      await ctrl.signUpWithCredentials(
        email: 'custodian@campus.edu.ph',
        password: 'staffpassword1',
        fullName: 'Engr. Ramon',
        courseDepartment: 'Lab Services',
        role: UserRole.custodian,
      );
      ctrl.signOut();
      await tester.pumpAndSettle();

      // Forgot Password? appears in Sign In mode and hides in Create Account mode
      expect(find.byKey(const Key('forgot-password-button')), findsOneWidget);
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forgot-password-button')), findsNothing);
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forgot-password-button')), findsOneWidget);

      // Pre-fill login field with Student ID and open Forgot Password dialog
      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        '654321',
      );
      await tester.tap(find.byKey(const Key('forgot-password-button')));
      await tester.pumpAndSettle();

      expect(find.text('Reset Password'), findsOneWidget);
      expect(
        find.byKey(const Key('forgot-password-identifier-field')),
        findsOneWidget,
      );

      // Reject unknown 6-digit Student ID
      await tester.enterText(
        find.byKey(const Key('forgot-password-identifier-field')),
        '999999',
      );
      await tester.tap(find.byKey(const Key('forgot-password-submit-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('forgot-password-error-banner')),
        findsOneWidget,
      );

      // Request OTP reset code using valid 6-digit Student ID -> advances to Step 2 with masked email
      await tester.enterText(
        find.byKey(const Key('forgot-password-identifier-field')),
        '654321',
      );
      await tester.tap(find.byKey(const Key('forgot-password-submit-button')));
      await tester.pump();
      expect(find.text('Enter Verification Code'), findsOneWidget);
      expect(
        find.byKey(const Key('forgot-password-success-banner')),
        findsOneWidget,
      );
      expect(find.textContaining('ma***@campus.edu.ph'), findsOneWidget);
      expect(find.textContaining('Resend ('), findsOneWidget);
      expect(find.byKey(const Key('forgot-password-otp-field')), findsOneWidget);

      // Wrong OTP code is rejected cleanly inside the dialog
      await tester.enterText(
        find.byKey(const Key('forgot-password-otp-field')),
        '000000',
      );
      await tester.tap(find.byKey(const Key('forgot-password-verify-button')));
      await tester.pump();
      expect(
        find.byKey(const Key('forgot-password-error-banner')),
        findsOneWidget,
      );

      // Valid OTP code closes dialog and opens ResetPasswordScreen automatically
      await tester.enterText(
        find.byKey(const Key('forgot-password-otp-field')),
        LabSlotController.offlineTestResetCode,
      );
      await tester.tap(find.byKey(const Key('forgot-password-verify-button')));
      await tester.pumpAndSettle();

      expect(find.text('Set New Password'), findsOneWidget);
      expect(
        find.text('Resetting password for marco@campus.edu.ph'),
        findsOneWidget,
      );

      // Mismatched confirm password shows validation error and stays on ResetPasswordScreen
      await tester.enterText(
        find.byKey(const Key('reset-new-password-field')),
        'newpass2026',
      );
      await tester.enterText(
        find.byKey(const Key('reset-confirm-password-field')),
        'differentpass',
      );
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);

      // Fix confirm password -> green match indicator -> submit
      await tester.enterText(
        find.byKey(const Key('reset-confirm-password-field')),
        'newpass2026',
      );
      await tester.pumpAndSettle();
      expect(find.text('Passwords match'), findsOneWidget);

      await tester.tap(find.byKey(const Key('reset-submit-password-button')));
      await tester.pumpAndSettle();

      // Returns cleanly to LoginScreen with email prefilled and success SnackBar
      expect(find.byKey(const Key('sign-in-button')), findsOneWidget);
      expect(
        find.text(
          'Password updated successfully! Please sign in with your new password.',
        ),
        findsOneWidget,
      );

      // Old password is rejected; new password signs Marco in
      final oldLogin = await ctrl.signInWithCredentials(
        identifier: '654321',
        password: 'oldpassword1',
      );
      expect(oldLogin.success, isFalse);

      final newLogin = await ctrl.signInWithCredentials(
        identifier: '654321',
        password: 'newpass2026',
      );
      expect(newLogin.success, isTrue);
      expect(
        container.read(labSlotProvider).currentUser?.fullName,
        'Marco Santos',
      );

      // Custodian email OTP reset also works end-to-end + Cancel recovery returns cleanly
      ctrl.signOut();
      final custodianReset = await ctrl.requestPasswordReset(
        identifier: 'custodian@campus.edu.ph',
      );
      expect(custodianReset.success, isTrue);
      final custodianVerify = await ctrl.verifyPasswordResetCode(
        identifier: 'custodian@campus.edu.ph',
        code: LabSlotController.offlineTestResetCode,
      );
      expect(custodianVerify.success, isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Set New Password'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reset-cancel-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sign-in-button')), findsOneWidget);
    },
  );

  test(
    'System Bug Audit Regressions: Defect quarantine penalty exemption, copyWith preservation, open-room KPIs, natural PC sort, HH:mm validation, and Admin self-demotion guard',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(labSlotProvider.notifier);

      await ctrl.signUpWithCredentials(
        email: 'admin@campus.edu.ph',
        password: 'password123',
        fullName: 'Dr. Elena',
        courseDepartment: 'ITS',
        role: UserRole.admin,
      );
      final adminId = container.read(labSlotProvider).currentUser!.id;

      // BUG-10: Admin cannot self-demote or remove the last System Administrator
      final selfDemote = ctrl.updateUserRole(adminId, UserRole.student);
      expect(selfDemote.success, isFalse);
      expect(
        container.read(labSlotProvider).currentUser!.role,
        UserRole.admin,
      );

      ctrl.addLabRoom(
        code: 'COMLAB-1',
        name: 'Google Lab',
        buildingFloor: '3rd Floor',
        initialStationsCount: 2,
      );
      final room = container.read(labSlotProvider).rooms.first;

      // BUG-11: Natural numeric sorting puts PC-2 before PC-10
      ctrl.addOrUpdatePcStation(
        roomId: room.id,
        stationNumber: 'PC-10',
        cpu: 'Intel Core i7',
        ramGb: 32,
        gpu: 'RTX 3060',
        installedSoftware: const ['Flutter'],
      );
      ctrl.addOrUpdatePcStation(
        roomId: room.id,
        stationNumber: 'PC-2',
        cpu: 'Intel Core i7',
        ramGb: 32,
        gpu: 'RTX 3060',
        installedSoftware: const ['Flutter'],
      );
      final sortedNums = container
          .read(labSlotProvider)
          .stationsForRoom(room.id, applyFilters: false)
          .map((s) => s.stationNumber)
          .toList();
      expect(sortedNums.indexOf('PC-2') < sortedNums.indexOf('PC-10'), isTrue);

      // BUG-11: Invalid HH:mm or close <= open is rejected
      expect(
        ctrl
            .updateLabRoom(
              roomId: room.id,
              code: room.code,
              name: room.name,
              buildingFloor: room.buildingFloor,
              status: RoomStatus.open,
              openTime: '19:00',
              closeTime: '07:30',
            )
            .success,
        isFalse,
      );

      // BUG-09: Closed / Class-in-Session rooms do not inflate availableStationsNowCount
      expect(container.read(labSlotProvider).availableStationsNowCount, 4);
      ctrl.updateRoomAvailability(
        roomId: room.id,
        newStatus: RoomStatus.closed,
        subjectNote: 'Maintenance',
      );
      expect(container.read(labSlotProvider).availableStationsNowCount, 0);
      ctrl.updateRoomAvailability(
        roomId: room.id,
        newStatus: RoomStatus.open,
        subjectNote: 'Open Lab',
      );
      expect(container.read(labSlotProvider).availableStationsNowCount, 4);

      // BUG-06 & BUG-07: Quarantining a PC with a pending reservation cancels booking with 0 strikes,
      // and updating PC specs via copyWith preserves defectCategory and defectNotes
      await ctrl.signUpWithCredentials(
        email: 'marco@campus.edu.ph',
        password: 'password123',
        fullName: 'Marco Santos',
        studentIdNumber: '654321',
        courseDepartment: 'BSIT',
        role: UserRole.student,
      );
      final marcoId = container.read(labSlotProvider).currentUser!.id;
      final pc1 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.stationNumber == 'PC-01');

      expect(
        ctrl
            .reservePcStationSlot(
              stationId: pc1.id,
              durationHours: 1,
              courseworkTag: 'Flutter',
            )
            .success,
        isTrue,
      );
      expect(
        container.read(labSlotProvider).activeBookingForCurrentUser,
        isNotNull,
      );

      ctrl.switchActiveAccount(adminId);
      final defectRes = ctrl.reportDefectivePcStation(
        stationId: pc1.id,
        issueCategory: 'Display Blank',
        description: 'HDMI cable damaged',
      );
      expect(defectRes.success, isTrue);

      final marcoAfterQuarantine = container
          .read(labSlotProvider)
          .users
          .firstWhere((u) => u.id == marcoId);
      expect(marcoAfterQuarantine.strikeCount, 0);
      final cancelledBooking = container
          .read(labSlotProvider)
          .bookings
          .firstWhere((b) => b.studentId == marcoId);
      expect(cancelledBooking.status, BookingStatus.cancelled);

      // Edit specs on quarantined PC-01 -> defectCategory & defectNotes stay intact!
      ctrl.addOrUpdatePcStation(
        roomId: room.id,
        stationNumber: 'PC-01',
        cpu: 'Intel Core i9',
        ramGb: 64,
        gpu: 'RTX 4070',
        installedSoftware: const ['Flutter', 'Docker'],
      );
      final updatedPc1 = container
          .read(labSlotProvider)
          .stations
          .firstWhere((s) => s.id == pc1.id);
      expect(updatedPc1.isDefective, isTrue);
      expect(updatedPc1.defectCategory, 'Display Blank');
      expect(updatedPc1.defectNotes, 'HDMI cable damaged');
    },
  );

  test('Architecture & Credential Safety: Zero hardcoded credentials and clean repository providers', () {
    expect(SupabaseConfig.supabaseUrl, isEmpty);
    expect(SupabaseConfig.supabaseAnonKey, isEmpty);
    expect(SupabaseConfig.isConfigured, isFalse);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final repo = container.read(labSlotRepositoryProvider);
    final localPrefs = container.read(localPreferencesRepositoryProvider);
    expect(repo.isLiveConnected, isFalse);
    expect(localPrefs, isA<LocalPreferencesRepository>());

    const loadingState = LabSlotState(
      currentUser: UserProfile(
        id: 'u1',
        email: 's@campus.edu.ph',
        fullName: 'Student',
        role: UserRole.student,
        courseDepartment: 'BSIT',
      ),
      users: [],
      rooms: [],
      stations: [],
      bookings: [],
      maintenanceTickets: [],
      chatMessages: [],
      auditLogs: [],
      selectedRoomId: '',
      selectedSoftwareFilters: {},
      hasCompletedInitialSync: false,
    );
    expect(loadingState.isInitialLoading, isTrue);
    expect(
      loadingState.copyWith(hasCompletedInitialSync: true).isInitialLoading,
      isFalse,
    );
  });
}
