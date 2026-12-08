import 'dart:async';

import 'package:bai_bills/src/app.dart';
import 'package:bai_bills/src/auth.dart';
import 'package:bai_bills/src/reminders.dart';
import 'package:bai_bills/src/storage/bill_repository.dart';
import 'package:bai_bills/src/ui/theme.dart';
import 'package:bai_bills/src/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime clock() => DateTime(2026, 5, 21, 19);

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    BaiBillsApp(
      auth: DemoAuthService(),
      repository: MemoryBillRepository(),
      reminders: NoopReminders(),
      clock: clock,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> startDemo(WidgetTester tester) async {
  await pumpApp(tester);
  await reveal(tester, find.text('Try the demo'));
  await tester.tap(find.text('Try the demo'));
  await tester.pumpAndSettle();
}

Finder paidButton() => find.widgetWithText(FilledButton, 'Paid');

void main() {
  setUpAll(() async {
    final loader = FontLoader('PlusJakartaSans');
    for (final w in ['400', '500', '600', '700', '800']) {
      loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
    }
    await loader.load();
  });

  testWidgets('without Firebase, sign-in explains the demo and validates', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Offline preview'), findsOneWidget);
    await reveal(tester, find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Account sign-in is turned off in offline preview'),
      findsOneWidget,
    );

    await reveal(tester, find.text('New to BaiBills? Create account'));
    await tester.tap(find.text('New to BaiBills? Create account'));
    await tester.pumpAndSettle();
    await reveal(tester, find.widgetWithText(FilledButton, 'Create account'));
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter at least 8 characters.'), findsOneWidget);
  });

  testWidgets('home shows greeting, totals, this week and overdue', (
    tester,
  ) async {
    await startDemo(tester);
    expect(find.text('THURSDAY, MAY 21'), findsOneWidget);
    expect(find.textContaining('Good evening'), findsOneWidget);
    expect(find.text('₱13,499'), findsOneWidget);
    expect(find.text('₱14,999'), findsOneWidget);
    expect(
      find.textContaining('Davao Light is overdue 2 days'),
      findsOneWidget,
    );
    await reveal(tester, find.text('₱2,159'));
    expect(find.text('2 due in 7 days'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('Next month'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('June 2026'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await reveal(tester, find.text('No bills in June'));
    expect(find.text('No bills in June'), findsOneWidget);
  });

  testWidgets('recording a payment updates totals, history and next cycle; '
      'Undo restores', (tester) async {
    await startDemo(tester);
    await reveal(tester, find.text('Davao Light'));
    await tester.tap(paidButton().first);
    await tester.pumpAndSettle();
    expect(find.text('Record payment'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '2830.50');
    await tester.tap(find.text('Bank'));
    await reveal(tester, find.text('Confirm payment'));
    await tester.tap(find.text('Confirm payment'));
    await tester.pumpAndSettle();
    expect(find.text('Davao Light paid · next due Jun 19'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byTooltip('Next month'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('₱10,659'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Davao Light'));
    expect(find.text('₱2,840'), findsWidgets);
    expect(find.text('No bills in June'), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('History'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('₱2,830.50'), findsWidgets);
    expect(find.text('Bank'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('₱2,830.50'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Overview'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('₱13,499'), findsOneWidget);
  });

  testWidgets('add bill validates, saves, and appears in Bills', (
    tester,
  ) async {
    await startDemo(tester);
    await tester.tap(find.byTooltip('Add bill'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Save bill'));
    await tester.tap(find.text('Save bill'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bill details'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Enter a bill name.'), findsOneWidget);
    expect(find.text('Enter an amount greater than ₱0.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Davao City Water',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '512.25');
    await reveal(tester, find.text('Remind me'));
    expect(find.text('3 days before'), findsOneWidget);
    expect(find.textContaining('Will ring on'), findsOneWidget);
    await reveal(tester, find.text('Save bill'));
    await tester.tap(find.text('Save bill'));
    await tester.pumpAndSettle();
    expect(find.text('Davao City Water added'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Bills'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'city water');
    await tester.pumpAndSettle();
    expect(find.text('Davao City Water'), findsOneWidget);
    expect(find.text('₱512.25'), findsOneWidget);
    expect(find.textContaining('3d before, 8:00 AM'), findsOneWidget);
  });

  testWidgets('swipe deletes a bill and Undo restores it', (tester) async {
    await startDemo(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Bills'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fiber');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Home Fiber deleted'), findsOneWidget);
    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Home Fiber'), findsOneWidget);
  });

  testWidgets('signing out returns to sign in', (tester) async {
    await startDemo(tester);
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Demo'), findsOneWidget);
    await tester.tap(find.text('Leave demo'));
    await tester.pumpAndSettle();
    expect(find.text('Try the demo'), findsOneWidget);
  });

  testWidgets('fits a small Android screen without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.text('New to BaiBills? Create account')).dy,
      lessThanOrEqualTo(760),
    );
    await reveal(tester, find.text('Try the demo'));
    await tester.tap(find.text('Try the demo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final tab in ['Bills', 'Reminders', 'History']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'history filter shows empty message for categories with no payments',
    (tester) async {
      await startDemo(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('History'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Converge'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Water'));
      await tester.pumpAndSettle();
      expect(find.text('No Water payments'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'All'));
      await tester.pumpAndSettle();
      expect(find.text('Converge'), findsOneWidget);
    },
  );

  testWidgets(
    'signed-in account supports password reset and account deletion',
    (tester) async {
      final auth = _FakeSignedInAuth();
      await tester.pumpWidget(
        BaiBillsApp(
          auth: auth,
          repository: MemoryBillRepository(),
          reminders: NoopReminders(),
          clock: clock,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Reset password'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Reset password'), findsOneWidget);

      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();
      expect(auth.resetSentTo, 'marc@example.com');
      expect(
        find.text('Password reset link sent to marc@example.com.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Delete account'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete account'), findsOneWidget);
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('Delete account?'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete account'),
        ),
      );
      await tester.pumpAndSettle();
      expect(auth.deleted, isTrue);
      expect(find.text('Sign in'), findsWidgets);
    },
  );

  testWidgets('all mascot pose assets load cleanly', (tester) async {
    for (final pose in MascotPose.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: Mascot(pose: pose)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Failed for ${pose.name}');
    }
  });

  testWidgets('launch animation plays on startup and transitions to AuthGate', (
    tester,
  ) async {
    await tester.pumpWidget(
      BaiBillsApp(
        auth: DemoAuthService(),
        repository: MemoryBillRepository(),
        reminders: NoopReminders(),
        clock: clock,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('launch-splash')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-gate')), findsOneWidget);
  });

  testWidgets('theme toggle switches between light and dark mode cleanly', (
    tester,
  ) async {
    final theme = ThemeController(ThemeMode.light);
    await tester.pumpWidget(
      BaiBillsApp(
        auth: DemoAuthService(),
        repository: MemoryBillRepository(),
        reminders: NoopReminders(),
        clock: clock,
        themeController: theme,
      ),
    );
    await tester.pumpAndSettle();
    expect(theme.mode, ThemeMode.light);

    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();
    expect(theme.mode, ThemeMode.dark);
    expect(tester.takeException(), isNull);

    await reveal(tester, find.text('Try the demo'));
    await tester.tap(find.text('Try the demo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Reminders tab in navbar shows notification status and schedule',
    (tester) async {
      await startDemo(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Reminders'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Scheduled alerts'), findsOneWidget);
      expect(find.textContaining('Test notification'), findsNothing);
      expect(find.textContaining('Test 5-second'), findsNothing);
    },
  );

  testWidgets('blocked notifications prompt shows Open settings action', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final reminders = _BlockedReminders();
    await tester.pumpWidget(
      BaiBillsApp(
        auth: DemoAuthService(),
        repository: MemoryBillRepository(),
        reminders: reminders,
        clock: clock,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Stay ahead of due dates'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(reminders.openedSettings, isTrue);
  });

  testWidgets('user can edit profile name and details in Account sheet', (
    tester,
  ) async {
    await startDemo(tester);
    expect(find.textContaining('Guest!'), findsOneWidget);

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Marc Jeric',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number (optional)'),
      '0917 555 0199',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Household / address (optional)'),
      'Davao City',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('Profile updated'), findsOneWidget);
    expect(find.text('Marc Jeric'), findsOneWidget);
    expect(find.text('0917 555 0199'), findsOneWidget);
    expect(find.text('Davao City'), findsOneWidget);

    Navigator.of(tester.element(find.text('Marc Jeric'))).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('Marc!'), findsOneWidget);
  });

  testWidgets('Bills search can be cleared with one tap', (tester) async {
    await startDemo(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Bills'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fiber');
    await tester.pumpAndSettle();
    expect(find.text('Home Fiber'), findsOneWidget);
    expect(find.text('Davao Light'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Davao Light'), findsOneWidget);
  });
}

class _BlockedReminders extends NoopReminders {
  bool openedSettings = false;
  @override
  bool get supported => true;
  @override
  Future<bool> hasPermission() async => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<bool> openSettings() async {
    openedSettings = true;
    return true;
  }
}

class _FakeSignedInAuth implements AuthService {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _current = const AppUser(
    id: 'uid-1',
    name: 'Marc',
    email: 'marc@example.com',
  );
  String? resetSentTo;
  bool deleted = false;

  @override
  bool get cloudReady => true;
  @override
  AppUser? get current => _current;
  @override
  Stream<AppUser?> get changes => _controller.stream;
  @override
  Future<void> signIn(String email, String password) async {}
  @override
  Future<void> register(String name, String email, String password) async {}
  @override
  Future<void> signInWithGoogle() async {}
  @override
  Future<void> resetPassword(String email) async => resetSentTo = email;
  @override
  Future<void> updateProfile({
    required String name,
    String phone = '',
    String household = '',
  }) async {
    _current = _current?.copyWith(
      name: name.trim(),
      phone: phone.trim(),
      household: household.trim(),
    );
    _controller.add(_current);
  }

  @override
  Future<void> loadProfileDetails() async {}
  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    deleted = true;
    await signOut();
  }

  @override
  Future<void> startDemo() async {}
}
