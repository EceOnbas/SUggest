import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:suggest/core/theme/app_theme.dart';
import 'package:suggest/features/admin/admin_screen.dart';
import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/features/program/models/program_post.dart';
import 'package:suggest/features/program/program_mock_data.dart';
import 'package:suggest/features/program/program_post_repository.dart';
import 'package:suggest/features/program/program_post_store.dart';
import 'package:suggest/features/program/program_repository.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

const _me = FakeAuthService.showcaseAccount;

/// Opens the admin panel with fake repositories. The showcase student
/// is signed in; [admin] decides whether their uid is in `admins`.
Future<void> _openAdmin(
  WidgetTester tester, {
  bool admin = true,
  List<ProgramPost>? posts,
  ReviewRepository? reviews,
}) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final auth = FakeAuthService(delay: Duration.zero);
  await auth.logIn(
    localPart: _me,
    password: FakeAuthService.demoAccounts[_me]!,
  );
  final store = ProgramPostStore(
    posts: FakeProgramPostRepository(posts ?? ProgramMockData.posts),
    programs: FakeProgramRepository(
      programs: posts == null ? ProgramMockData.starterPrograms : const [],
      admins: admin ? {'fake-$_me'} : const <String>{},
    ),
  );
  addTearDown(store.dispose);
  await tester.pumpWidget(
    AuthScope(
      service: auth,
      child: MultiProvider(
        providers: [
          Provider<ReviewRepository>(
            create: (_) => reviews ?? FakeReviewRepository(),
          ),
          ChangeNotifierProvider<ProgramPostStore>.value(value: store),
        ],
        // Only the admin panel: the signed-in start screen behind it
        // would start its own loading timers.
        child: MaterialApp(theme: AppTheme.light, home: const AdminScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The count line under the chips. Tapping a card scrolls the list, so
/// the line can be above the screen; still look for it there.
Finder _count(String text) => find.text(text, skipOffstage: false);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

MyReview _review(
  String course, {
  String feedback = 'A fair course with a lot of homework.',
}) => MyReview(
  id: '',
  courseCode: course,
  courseTitle: 'Some course',
  term: 'Fall 2025',
  instructor: 'Instructor A',
  ratings: {for (final t in ReviewTopic.values) t: 3},
  tags: const [ReviewTopic.workload],
  feedback: feedback,
  posted: DateTime(2026, 1, 1),
);

void main() {
  testWidgets('a student who is not an admin sees "Admins only"', (
    tester,
  ) async {
    await _openAdmin(tester, admin: false);
    expect(find.text('Admins only'), findsOneWidget);
    expect(find.byTooltip('Delete post'), findsNothing);
  });

  testWidgets('admin deletes a post after confirming', (tester) async {
    await _openAdmin(tester);
    expect(_count('4 posts'), findsOneWidget);

    // Cancel keeps the post.
    await _tap(tester, find.byTooltip('Delete post').first);
    expect(find.text('Delete this post?'), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(_count('4 posts'), findsOneWidget);

    await _tap(tester, find.byTooltip('Delete post').first);
    await _tap(tester, find.text('Delete'));
    expect(_count('3 posts'), findsOneWidget);
    expect(find.text('Post deleted.'), findsOneWidget);
  });

  testWidgets('admin deletes a review after confirming', (tester) async {
    final reviews = FakeReviewRepository();
    await reviews.saveReview(_review('CS 310'), uid: 'u1');
    await reviews.saveReview(_review('CS 204'), uid: 'u2');
    await _openAdmin(tester, reviews: reviews);

    await _tap(tester, find.text('Reviews'));
    expect(_count('2 reviews'), findsOneWidget);

    await _tap(tester, find.byTooltip('Delete review').first);
    expect(find.text('Delete this review?'), findsOneWidget);
    await _tap(tester, find.text('Delete'));
    expect(_count('1 review'), findsOneWidget);
  });

  testWidgets('admin loads the starter programs and posts once', (
    tester,
  ) async {
    await _openAdmin(tester, posts: const []);
    expect(find.text('No posts to review'), findsOneWidget);

    await _tap(tester, find.text('Load starter programs'));
    expect(_count('4 posts'), findsOneWidget);
    expect(find.text('Load starter programs'), findsNothing);
  });

  testWidgets('a review without text says there is no written feedback', (
    tester,
  ) async {
    final reviews = FakeReviewRepository();
    await reviews.saveReview(_review('CS 310'), uid: 'u1');
    await reviews.saveReview(_review('CS 204', feedback: ''), uid: 'u2');
    await _openAdmin(tester, reviews: reviews);

    await _tap(tester, find.text('Reviews'));
    expect(
      find.text('No written feedback.', skipOffstage: false),
      findsOneWidget,
    );
  });
}
