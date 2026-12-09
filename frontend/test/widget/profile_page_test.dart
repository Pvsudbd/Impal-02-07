import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:impal_smart_todolist/core/services/auth_session_cache.dart';
import 'package:impal_smart_todolist/core/services/reminder_notification_service.dart';
import 'package:impal_smart_todolist/presentation/common_widgets/impal_bottom_nav_bar.dart';
import 'package:impal_smart_todolist/presentation/features/notifikasi/models/notification_model.dart';
import 'package:impal_smart_todolist/presentation/features/notifikasi/models/notification_repository.dart';
import 'package:impal_smart_todolist/presentation/features/profile/edit_profile_page.dart';
import 'package:impal_smart_todolist/presentation/features/profile/models/user_profile_model.dart';
import 'package:impal_smart_todolist/presentation/features/profile/profile_page.dart';
import 'package:impal_smart_todolist/presentation/features/profile/widgets/daily_briefing_settings_modal.dart';
import 'package:impal_smart_todolist/presentation/features/profile/widgets/deadline_alert_settings_modal.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ProfilePage Widget Tests', () {
    testWidgets(
        'renders Profile & Settings with all sections, stats, XAI, and Account group',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(
            userName: 'Yoga Perkasa Didik',
            isStandalone: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check header and titles
      expect(find.text('Profile & Settings'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);

      // Check Profile details: Name and email present, NIM and major removed
      expect(find.text('Yoga Perkasa Didik'), findsOneWidget);
      expect(find.text('NIM: 103072400106'), findsNothing);
      expect(
        find.text('S1 Informatika • Telkom University Surabaya'),
        findsNothing,
      );
      expect(find.text('Kelompok 7 IMPAL (Lead Architect)'), findsNothing);

      // Check 4-column Stats Row uses live repository labels (not dummy 28 / 94%)
      expect(find.text('DONE'), findsOneWidget);
      expect(find.text('PENDING'), findsOneWidget);
      expect(find.textContaining('MK'), findsOneWidget);
      expect(find.textContaining('SKS'), findsOneWidget);
      expect(find.text('ON-TIME'), findsOneWidget);

      // Check Settings and AI Fuzzy (including XAI and alert categories + Daily Morning Briefing)
      expect(find.text('Reminders & Schedule'), findsOneWidget);
      expect(find.text('Task Deadlines'), findsOneWidget);
      expect(find.text('Schedule Alerts'), findsOneWidget);
      expect(find.text('Team Alerts'), findsOneWidget);
      expect(find.text('Daily Morning Briefing'), findsOneWidget);
      expect(find.text('Send Test Notification'), findsOneWidget);
      expect(find.text('Intelligent System (AI Fuzzy)'), findsOneWidget);
      expect(find.text('Fuzzy Inference Model'), findsOneWidget);
      expect(find.text('Score Explainability (XAI)'), findsOneWidget);

      // Check Account & Integration Section
      expect(find.text('Account & Integration'), findsOneWidget);
      expect(find.text('Change Password'), findsOneWidget);
      expect(find.text('Terms & Privacy Policy'), findsOneWidget);

      // Scroll to bottom to view Log Out button and footer
      await tester.scrollUntilVisible(
        find.text('Smart Task Manager v2.0 • Team 7 IMPAL Telkom University'),
        200,
      );

      // Check Log Out Account button and Footer
      expect(find.text('Log Out Account'), findsOneWidget);
      expect(
        find.text(
          'Smart Task Manager v2.0 • Team 7 IMPAL Telkom University',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'EditProfilePage renders form without NIM/Campus/GroupRole and has Email/Bio',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const testProfile = UserProfileModel();

      await tester.pumpWidget(
        const MaterialApp(
          home: EditProfilePage(
            currentProfile: testProfile,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('Full Name'), findsOneWidget);

      // Verify NIM, Campus & Major, Group Role, and encryption notice are removed
      expect(find.text('STUDENT ID (NIM)'), findsNothing);
      expect(find.text('MAJOR & CAMPUS'), findsNothing);
      expect(find.text('GROUP ROLE (COURSE PROJECT)'), findsNothing);
      expect(
        find.text(
          'Profile information and credentials are encrypted and synchronized securely.',
        ),
        findsNothing,
      );

      // Verify Email, WhatsApp, and Bio exist
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('WhatsApp / Mobile Number'), findsOneWidget);
      expect(find.text('Status / Bio'), findsOneWidget);

      expect(find.byKey(const ValueKey('save_profile_button')), findsOneWidget);

      // Verify Change Profile Photo opens pop-up Dialog without subtitle
      await tester.tap(find.text('Change Profile Picture'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Change Profile Photo'), findsOneWidget);
      expect(
        find.text('Select source to update your student avatar'),
        findsNothing,
      );
      expect(find.text('Take Photo with Camera'), findsOneWidget);
      expect(find.text('Choose from Gallery'), findsOneWidget);
    });

    testWidgets(
        'Tapping Task Deadlines opens DeadlineAlertSettingsModal and saves preferences',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(userName: 'Yoga Perkasa Didik'),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Task Deadlines tile
      await tester.tap(find.text('Task Deadlines'));
      await tester.pumpAndSettle();

      // Verify full page is open
      expect(find.byType(DeadlineAlertSettingsModal), findsOneWidget);
      expect(find.text('Task Deadlines Settings'), findsOneWidget);
      expect(find.text('Remind Me Before'), findsOneWidget);
      expect(find.text('Sound & Vibration Mode'), findsOneWidget);

      // Select Vibration Only mode
      await tester.tap(find.text('Vibration Only'));
      await tester.pumpAndSettle();

      // Tap Save Alert Preferences
      await tester.tap(find.text('Save Alert Preferences'));
      await tester.pumpAndSettle();

      // Modal closed and summary reflects Vibrate Only
      expect(find.byType(DeadlineAlertSettingsModal), findsNothing);
      expect(find.text('H-1, 1 Hour • Vibrate Only'), findsOneWidget);
    });

    testWidgets(
        'DeadlineAlertSettingsModal custom timing can be added, deleted, and Sound Only chosen',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(userName: 'Yoga Perkasa Didik'),
        ),
      );
      await tester.pumpAndSettle();

      // Open modal for Task Deadlines
      await tester.tap(find.text('Task Deadlines'));
      await tester.pumpAndSettle();

      // Verify Sound Only option exists
      expect(find.text('Sound Only'), findsOneWidget);

      // Verify input row has '+ Add'
      expect(find.text('+ Add'), findsOneWidget);

      // Tap '+ Add' to add '2 Hours'
      await tester.tap(find.text('+ Add'));
      await tester.pumpAndSettle();

      // '2 Hours' chip should now exist with delete icon
      expect(find.text('2 Hours'), findsOneWidget);
      expect(find.byKey(const ValueKey('delete_timing_2 Hours')), findsOneWidget);

      // Scroll horizontal list to reveal '2 Hours' chip & delete it
      await tester.ensureVisible(
        find.byKey(const ValueKey('delete_timing_2 Hours')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('delete_timing_2 Hours')));
      await tester.pumpAndSettle();

      // '2 Hours' chip is now removed
      expect(find.text('2 Hours'), findsNothing);

      // Select Sound Only mode
      await tester.tap(find.text('Sound Only'));
      await tester.pumpAndSettle();

      // Save preferences
      await tester.tap(find.text('Save Alert Preferences'));
      await tester.pumpAndSettle();

      // Summary now reflects Sound Only
      expect(find.text('H-1, 1 Hour • Sound Only'), findsOneWidget);
    });

    testWidgets(
        'Schedule Alerts and Team Alerts have segmented sub-tabs and independent configurations',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(userName: 'Yoga Perkasa Didik'),
        ),
      );
      await tester.pumpAndSettle();

      // Open Schedule Alerts settings
      await tester.tap(find.text('Schedule Alerts'));
      await tester.pumpAndSettle();

      expect(find.text('Schedule Alerts Settings'), findsOneWidget);
      expect(find.text('Lecture Schedule'), findsWidgets);
      expect(find.text('External Schedule'), findsOneWidget);

      // Tap External Schedule tab
      await tester.tap(find.text('External Schedule'));
      await tester.pumpAndSettle();

      // Select Sound Only for External Schedule
      await tester.tap(find.text('Sound Only'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Alert Preferences'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Open Team Alerts settings
      await tester.tap(find.text('Team Alerts'));
      await tester.pumpAndSettle();

      expect(find.text('Team Alerts Settings'), findsOneWidget);
      expect(find.text('Team Tasks'), findsWidgets);
      expect(find.text('Team Meetings'), findsOneWidget);

      // Select Silent for Team Tasks
      await tester.tap(find.text('Silent'));
      await tester.pumpAndSettle();

      // Tap Team Meetings tab
      await tester.tap(find.text('Team Meetings'));
      await tester.pumpAndSettle();

      // Select Sound & Vibration for Team Meetings
      await tester.tap(find.text('Sound & Vibration'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Alert Preferences'));
      await tester.pumpAndSettle();

      // Verify team summary reflects new independent configs
      expect(find.textContaining('(Silent)'), findsOneWidget);
      expect(find.textContaining('(Sound & Vibrate)'), findsOneWidget);
    });

    testWidgets(
        'DailyBriefingSettingsModal opens, configures topics, and updates briefing settings',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(userName: 'Yoga Perkasa Didik'),
        ),
      );
      await tester.pumpAndSettle();

      // Open Daily Morning Briefing settings
      await tester.tap(find.text('Daily Morning Briefing'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyBriefingSettingsModal), findsOneWidget);
      expect(find.text('Briefing Delivery Time'), findsOneWidget);
      expect(find.text('Notification Display Format'), findsOneWidget);
      expect(find.text('Included Briefing Topics'), findsOneWidget);
      expect(find.text('Change Time'), findsOneWidget);
      expect(find.text('Detailed Agenda (Recommended)'), findsOneWidget);
      expect(find.text('Compact Summary'), findsOneWidget);

      // Verify all 5 topics are displayed
      expect(find.text('Personal Tasks'), findsOneWidget);
      expect(find.text('Lecture Schedule'), findsOneWidget);
      expect(find.text('External Schedule'), findsOneWidget);
      expect(find.text('Team Tasks'), findsOneWidget);
      expect(find.text('Team Meetings'), findsOneWidget);

      // Tap Compact Summary format
      await tester.tap(find.text('Compact Summary'));
      await tester.pumpAndSettle();

      // Toggle off Team Meetings
      await tester.tap(find.text('Team Meetings'));
      await tester.pumpAndSettle();

      // Save preferences
      await tester.tap(find.text('Save Briefing Preferences'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyBriefingSettingsModal), findsNothing);
      // Summary updates with Compact format reflected
      expect(find.textContaining('07:00 WIB'), findsWidgets);
      expect(find.textContaining('Compact'), findsWidgets);
    });

    test('AlertSoundVibrationMode has verified intuitive icon mappings', () {
      expect(AlertSoundVibrationMode.soundAndVibrate.icon, Icons.notifications_active_rounded);
      expect(AlertSoundVibrationMode.soundOnly.icon, Icons.volume_up_rounded);
      expect(AlertSoundVibrationMode.vibrationOnly.icon, Icons.vibration_rounded);
      expect(AlertSoundVibrationMode.silent.icon, Icons.notifications_off_outlined);
    });

    testWidgets(
        'ProfilePage does not render ImpalBottomNavBar and relies purely on top back button',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(
            userName: 'Yoga Perkasa Didik',
            isStandalone: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ImpalBottomNavBar), findsNothing);
      expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);
    });

    testWidgets(
        'Tapping Send Test Notification records test alert and shows in-app popup',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        NotificationRepository.instance.reset();
      });

      final initialCount = NotificationRepository.instance.notifications.length;

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfilePage(
            userName: 'Yoga Perkasa Didik',
            isStandalone: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('send_test_notification_row')),
        150,
      );
      await tester.tap(find.byKey(const Key('send_test_notification_row')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        NotificationRepository.instance.notifications.length,
        greaterThan(initialCount),
      );
      expect(
        NotificationRepository.instance.notifications
            .any((n) => n.title == 'Test Reminder Alert'),
        isTrue,
      );
      expect(find.text('Test Saved to Bell Feed'), findsOneWidget);
      expect(
        find.text('Added to your Notifications bell feed.'),
        findsOneWidget,
      );

      // Allow PopUpPemberitahuan timer to complete cleanly before widget disposal.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    test(
        'ReminderNotificationService emits scheduled briefing to onScheduledNotification stream',
        () async {
      SharedPreferences.setMockInitialValues({});
      AuthSessionCache.instance.setSession(token: 'unit-test-token');
      UserProfileRepository().updateDailyBriefingSettings(
        enabled: true,
        time: '07:05 WIB',
        topics: const [DailyBriefingTopic.personalTasks],
        isCompact: true,
      );

      final emitted = <NotificationModel>[];
      final sub = ReminderNotificationService()
          .onScheduledNotification
          .listen(emitted.add);

      try {
        await ReminderNotificationService()
            .evaluateNow(DateTime(2026, 12, 9, 7, 5));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(
          emitted.any((n) => n.categoryLabel == 'Daily Morning Briefing'),
          isTrue,
        );
      } finally {
        await sub.cancel();
        await ReminderNotificationService().stopAndReset();
        await NotificationRepository.instance.clearForLogout();
        AuthSessionCache.instance.clear();
      }
    });
  });
}
