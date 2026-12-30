import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/core/theme/app_theme.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/program/models/program_post.dart';
import 'package:suggest/features/program/program_mock_data.dart';
import 'package:suggest/features/program/program_post_repository.dart';
import 'package:suggest/features/program/program_post_store.dart';
import 'package:suggest/features/program/program_repository.dart';
import 'package:suggest/features/program/widgets/write_post_form.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

const _me = FakeAuthService.showcaseAccount;

/// A post written by the signed-in showcase student.
final _myPost = ProgramPost(
  id: 'mine',
  uid: 'fake-$_me',
  programName: 'Computer Science and Engineering',
  topic: 'Advice',
  term: 'Fall 2026',
  text: 'Start the projects early, they take longer than you think.',
  posted: DateTime(2026, 11, 1),
);

/// Opens [route] on a phone of [size] with fake repositories, so the
/// test never touches Firebase.
Future<void> _open(
  WidgetTester tester,
  String route, {
  List<ProgramPost>? posts,
  Size size = const Size(390, 844),
  bool online = true,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final auth = FakeAuthService(delay: Duration.zero);
  await auth.logIn(
    localPart: _me,
    password: FakeAuthService.demoAccounts[_me]!,
  );
  final store = ProgramPostStore(
    posts: FakeProgramPostRepository(posts ?? ProgramMockData.posts)
      ..online = online,
    programs: FakeProgramRepository(programs: ProgramMockData.starterPrograms),
  );
  addTearDown(store.dispose);
  await tester.pumpWidget(
    AuthScope(
      service: auth,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<CourseCatalog>(
            create: (_) => CourseCatalog(
              repository: const MockCatalogRepository(delay: Duration.zero),
            )..load(),
          ),
          ChangeNotifierProvider<ProgramPostStore>.value(value: store),
          // Home lists the latest reviews.
          Provider<ReviewRepository>.value(value: FakeReviewRepository()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          initialRoute: route,
          routes: AppRoutes.table,
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('programs list switches type and opens a program', (
    tester,
  ) async {
    await _open(tester, AppRoutes.programs);
    expect(find.text('Computer Science and Engineering'), findsOneWidget);

    await _tap(tester, find.text('Minor'));
    expect(find.text('Business Analytics'), findsOneWidget);

    await _tap(tester, find.text('Business Analytics'));
    expect(find.text('Usual route'), findsOneWidget);
    expect(find.text('First term'), findsOneWidget);
  });

  testWidgets('write a post shows inline errors', (tester) async {
    await _open(tester, AppRoutes.program);
    await _tap(tester, find.text('Posts (2)'));
    await _tap(tester, find.text('Write a post'));

    await _tap(tester, find.text('Share'));
    expect(find.text(WritePostForm.topicError), findsOneWidget);
    expect(find.text(WritePostForm.emptyError), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Too short');
    await tester.pumpAndSettle();
    expect(find.text(WritePostForm.shortError), findsOneWidget);
  });

  testWidgets('only your own posts can be edited and deleted', (tester) async {
    await _open(
      tester,
      AppRoutes.program,
      posts: [...ProgramMockData.posts, _myPost],
    );
    await _tap(tester, find.text('Posts (3)'));
    expect(find.byTooltip('Edit post'), findsOneWidget);
    expect(find.byTooltip('Delete post'), findsOneWidget);

    // Update.
    await _tap(tester, find.byTooltip('Edit post'));
    await tester.enterText(
      find.byType(TextField).last,
      'Start the projects early and go to the office hours.',
    );
    await _tap(tester, find.text('Save'));
    await _tap(tester, find.text('Save').last); // The confirm dialog.
    expect(
      find.text('Start the projects early and go to the office hours.'),
      findsOneWidget,
    );
    expect(find.text('Your post is updated.'), findsOneWidget);

    // Delete.
    await _tap(tester, find.byTooltip('Delete post'));
    await _tap(tester, find.text('Delete'));
    expect(find.text('Posts (2)'), findsOneWidget);
    expect(find.byTooltip('Edit post'), findsNothing);
  });

  testWidgets('a program with no posts shows the empty state', (tester) async {
    await _open(tester, AppRoutes.program, posts: const []);
    await _tap(tester, find.text('Posts (0)'));
    expect(find.text('No posts yet'), findsOneWidget);
  });

  testWidgets('program pages have no overflow on a small phone', (
    tester,
  ) async {
    await _open(tester, AppRoutes.program, size: const Size(320, 568));
    await _tap(tester, find.text('Posts (2)'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an offline edit says it is waiting for a connection', (
    tester,
  ) async {
    await _open(tester, AppRoutes.program, posts: [_myPost], online: false);
    await _tap(tester, find.text('Posts (1)'));
    await _tap(tester, find.byTooltip('Edit post'));
    await tester.enterText(
      find.byType(TextField).last,
      'Start the projects early and go to the office hours.',
    );
    await _tap(tester, find.text('Save'));
    await _tap(tester, find.text('Save').last); // The confirm dialog.

    expect(
      find.text('Saved on your phone. It will be updated when you are online.'),
      findsOneWidget,
    );
    expect(find.text('Your post is updated.'), findsNothing);
  });

  testWidgets('an offline delete says it is waiting for a connection', (
    tester,
  ) async {
    await _open(tester, AppRoutes.program, posts: [_myPost], online: false);
    await _tap(tester, find.text('Posts (1)'));
    await _tap(tester, find.byTooltip('Delete post'));
    await _tap(tester, find.text('Delete'));

    expect(find.text('Post deleted. It syncs when online.'), findsOneWidget);
    expect(find.text('Post deleted.'), findsNothing);
  });
}
