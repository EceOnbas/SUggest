import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/app.dart';
import 'package:suggest/core/widgets/text_link.dart';
import 'package:suggest/features/auth/check_inbox_screen.dart';
import 'package:suggest/features/auth/login_screen.dart';
import 'package:suggest/features/auth/reset_link_sent_screen.dart';
import 'package:suggest/features/auth/sign_up_screen.dart';
import 'package:suggest/features/auth/welcome_screen.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/profile_setup/profile_intro_screen.dart';
import 'package:suggest/features/shell/main_shell.dart';
import 'package:suggest/models/user_profile.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';

final _name = FakeAuthService.demoAccounts.keys.first;
final _password = FakeAuthService.demoAccounts[_name]!;

/// A fake that counts the requests, can be [offline], and can hold the
/// answers back until [answer].
class _TestAuth extends FakeAuthService {
  _TestAuth() : super(delay: Duration.zero);

  bool offline = false;
  int logIns = 0;
  int signUps = 0;
  int resets = 0;
  Completer<void>? _held;

  void holdAnswers() => _held = Completer<void>();
  void answer() => _held?.complete();

  Future<void> _request() async {
    await _held?.future;
    if (offline) throw const AuthException(AuthError.network);
  }

  @override
  Future<void> logIn({
    required String localPart,
    required String password,
  }) async {
    logIns++;
    await _request();
    await super.logIn(localPart: localPart, password: password);
  }

  @override
  Future<void> createAccount({
    required String localPart,
    required String password,
    String? handle,
  }) async {
    signUps++;
    await _request();
    await super.createAccount(
      localPart: localPart,
      password: password,
      handle: handle,
    );
  }

  @override
  Future<void> sendPasswordReset({required String localPart}) async {
    resets++;
    await _request();
  }
}

void main() {
  late _TestAuth auth;
  setUp(() => auth = _TestAuth());

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final catalog = CourseCatalog(
      repository: const MockCatalogRepository(delay: Duration.zero),
    );
    unawaited(catalog.load());
    await tester.pumpWidget(SUggestApp(auth: auth, catalog: catalog));
    await tester.pump();
  }

  /// Lets a screen change finish. A running spinner never settles, so
  /// pumpAndSettle can't be used.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// The test font is wide, so buttons can start below the screen.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
  }

  /// The green link at the end of "New here? Create account".
  Future<void> tapPromptLink(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.byType(PromptLink));
    await tester.pump();
    await tester.tapOnText(find.textRange.ofSubstring(label).last);
  }

  Future<void> openLogin(WidgetTester tester) async {
    await start(tester);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Log in'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, _name);
    await tester.enterText(find.byType(TextField).last, _password);
  }

  Future<void> openFilledSignUp(WidgetTester tester) async {
    await start(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'new.student');
    await tester.enterText(fields.at(2), 'sakura-time7');
    await tester.enterText(fields.at(3), 'sakura-time7');
    await tap(tester, find.byType(Checkbox));
    await tester.pump();
  }

  /// Two taps before the app can draw the spinner.
  Future<void> doubleTap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    final place = tester.getCenter(finder);
    await tester.tapAt(place);
    await tester.tapAt(place);
  }

  group('no connection', () {
    testWidgets('Log in says so, keeps the fields and can be retried', (
      tester,
    ) async {
      auth.offline = true;
      await openLogin(tester);
      await tap(tester, find.widgetWithText(FilledButton, 'Log in'));
      await settle(tester);
      expect(find.text(AuthError.network.message), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(_name), findsOneWidget);

      auth.offline = false;
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
      await tap(tester, find.widgetWithText(FilledButton, 'Log in'));
      await settle(tester);
      expect(find.byType(ProfileIntroScreen), findsOneWidget);
    });

    testWidgets('Create account says so and keeps the fields', (tester) async {
      auth.offline = true;
      await openFilledSignUp(tester);
      await tap(tester, find.widgetWithText(FilledButton, 'Create account'));
      await settle(tester);
      expect(find.text(AuthError.network.message), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('new.student'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('Resend link says so instead of failing silently', (
      tester,
    ) async {
      await openLogin(tester);
      await tap(tester, find.text('Forgot password?'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, _name);
      await tester.pump();
      await tap(tester, find.text('Send reset link'));
      await settle(tester);
      expect(find.byType(ResetLinkSentScreen), findsOneWidget);

      auth.offline = true;
      await tester.pump(const Duration(seconds: 60));
      await tap(tester, find.text('Resend link'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(AuthError.network.message), findsOneWidget);
      expect(find.text('Reset link sent.'), findsNothing);
      await tester.pump(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('quick taps', () {
    testWidgets('Log in sends one request', (tester) async {
      await openLogin(tester);
      auth.holdAnswers();
      await doubleTap(tester, find.widgetWithText(FilledButton, 'Log in'));
      await tester.pump();
      // The keyboard's Done button also submits.
      await tester.showKeyboard(find.byType(TextField).last);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.logIns, 1);
      auth.answer();
      await settle(tester);
      expect(find.byType(ProfileIntroScreen), findsOneWidget);
    });

    testWidgets('Create account sends one request', (tester) async {
      await openFilledSignUp(tester);
      auth.holdAnswers();
      await doubleTap(
        tester,
        find.widgetWithText(FilledButton, 'Create account'),
      );
      await tester.pump();
      expect(auth.signUps, 1);
      auth.answer();
      await settle(tester);
      expect(find.byType(CheckInboxScreen), findsOneWidget);
    });

    testWidgets('Send reset link sends one request', (tester) async {
      await openLogin(tester);
      await tap(tester, find.text('Forgot password?'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, _name);
      await tester.pump();
      auth.holdAnswers();
      await doubleTap(tester, find.text('Send reset link'));
      await tester.pump();
      expect(auth.resets, 1);
      auth.answer();
      await settle(tester);
    });

    testWidgets('Welcome opens Log in once', (tester) async {
      await start(tester);
      await doubleTap(tester, find.widgetWithText(OutlinedButton, 'Log in'));
      await settle(tester);
      expect(
        find.byType(LoginScreen, skipOffstage: false),
        findsOneWidget,
      );
    });
  });

  testWidgets("the keyboard's Next goes from Username to Password", (
    tester,
  ) async {
    await openFilledSignUp(tester);
    final fields = find.byType(EditableText);
    await tester.showKeyboard(fields.at(1));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    EditableText field(int i) => tester.widget(fields.at(i));
    expect(field(1).focusNode.hasFocus, isFalse);
    expect(field(2).focusNode.hasFocus, isTrue);
  });

  testWidgets('leaving Log in while it is sending still opens the app', (
    tester,
  ) async {
    await openLogin(tester);
    auth.holdAnswers();
    await tap(tester, find.widgetWithText(FilledButton, 'Log in'));
    await tester.pump();
    await tapPromptLink(tester, 'Create account');
    await settle(tester);
    auth.answer();
    await settle(tester);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.byType(ProfileIntroScreen), findsOneWidget);
  });

  testWidgets('leaving Create account while it is sending still opens the app', (
    tester,
  ) async {
    await openFilledSignUp(tester);
    auth.holdAnswers();
    await tap(tester, find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    await tapPromptLink(tester, 'Log in');
    await settle(tester);
    auth.answer();
    await settle(tester);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(CheckInboxScreen), findsOneWidget);
  });

  testWidgets('Back after logging out never returns to the app', (
    tester,
  ) async {
    await auth.logIn(localPart: _name, password: _password);
    await auth.saveProfile(const UserProfile());
    await start(tester);
    await settle(tester);
    expect(find.byType(MainShell), findsOneWidget);
    await tap(tester, find.text('Profile'));
    await settle(tester);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Log out'));
    await settle(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(MainShell, skipOffstage: false), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });
}
