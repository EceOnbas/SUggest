import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/app.dart';
import 'package:suggest/features/auth/check_inbox_screen.dart';
import 'package:suggest/features/auth/welcome_screen.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/profile_setup/profile_intro_screen.dart';
import 'package:suggest/features/shell/main_shell.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/user_profile.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';

void main() {
  late FakeAuthService auth;
  setUp(() => auth = FakeAuthService(delay: Duration.zero));

  Future<void> start(WidgetTester tester, {CourseCatalog? catalog}) async {
    await tester.pumpWidget(SUggestApp(auth: auth, catalog: catalog));
    await tester.pumpAndSettle();
  }

  testWidgets('courses that were empty before sign-in load again', (
    tester,
  ) async {
    final repo = _EmptyBeforeSignIn();
    final catalog = CourseCatalog(repository: repo);
    await catalog.load();
    expect(catalog.courses, isEmpty);

    final name = FakeAuthService.demoAccounts.keys.first;
    await auth.logIn(
      localPart: name,
      password: FakeAuthService.demoAccounts[name]!,
    );
    await start(tester, catalog: catalog);
    expect(repo.calls, 2);
    expect(catalog.byCode('CS 310'), isNotNull);
  });

  testWidgets('not signed in: Welcome', (tester) async {
    await start(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('email not verified: Check your inbox', (tester) async {
    await auth.createAccount(localPart: 'new.student', password: 'abcdefg1');
    await start(tester);
    expect(find.byType(CheckInboxScreen), findsOneWidget);
  });

  testWidgets('verified, no profile: Profile intro', (tester) async {
    final name = FakeAuthService.demoAccounts.keys.first;
    await auth.logIn(
      localPart: name,
      password: FakeAuthService.demoAccounts[name]!,
    );
    await start(tester);
    expect(find.byType(ProfileIntroScreen), findsOneWidget);
  });

  testWidgets('verified with profile: Home; log out returns to Welcome', (
    tester,
  ) async {
    final name = FakeAuthService.demoAccounts.keys.first;
    await auth.logIn(
      localPart: name,
      password: FakeAuthService.demoAccounts[name]!,
    );
    await auth.saveProfile(const UserProfile());
    await start(tester);
    expect(find.byType(MainShell), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });
}

/// Empty the first time, like Firestore before anyone signed in to
/// upload the starter courses, then the full list.
class _EmptyBeforeSignIn implements CatalogRepository {
  int calls = 0;

  @override
  Future<List<Course>> fetchCourses() async {
    if (calls++ == 0) return const [];
    return const MockCatalogRepository(delay: Duration.zero).fetchCourses();
  }
}
