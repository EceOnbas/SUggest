import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/services/review_repository.dart';

import 'profile_test_utils.dart';

/// Reviews that arrive in two steps, as Firestore sends them: first the
/// copy saved on the phone, which may be old, then the server's list.
class _LateReviews extends FakeReviewRepository {
  final _lists = StreamController<List<MyReview>>.broadcast();

  @override
  Stream<List<MyReview>> watchMyReviews(String uid) async* {
    yield const [];
    yield* _lists.stream;
  }

  void serverSends(List<MyReview> list) => _lists.add(list);
}

final _reviewed = MyReview(
  id: 'server-1',
  courseCode: 'CS 300',
  courseTitle: 'Data Structures',
  term: 'Spring 2025',
  instructor: 'Instructor A',
  ratings: {for (final t in ReviewTopic.values) t: 5},
  feedback: 'Written on my other phone.',
  posted: DateTime(2026, 1, 1),
);

void main() {
  testWidgets('a review that arrives late opens for editing', (tester) async {
    final reviews = _LateReviews();
    await openProfile(tester, reviews: reviews);
    await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 300');
    expect(find.text('Write Review'), findsOneWidget);

    reviews.serverSends([_reviewed]);
    await tester.pumpAndSettle();

    expect(find.text('Edit Review'), findsOneWidget);
    expect(find.text('Written on my other phone.'), findsOneWidget);
  });

  testWidgets('a course reviewed elsewhere cannot be reviewed twice', (
    tester,
  ) async {
    final reviews = _LateReviews();
    await openProfile(tester, reviews: reviews);
    await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 300');
    for (final topic in ReviewTopic.values) {
      await rate(tester, topic, 3);
    }

    reviews.serverSends([_reviewed]);
    await tester.pumpAndSettle();
    expect(
      find.text('You already reviewed CS 300. Edit that review on My Profile.'),
      findsOneWidget,
    );

    await tapText(tester, 'Submit');
    final saved = (await tester.runAsync(
      () => reviews.watchAllReviews().first,
    ))!;
    expect(saved.where((r) => r.courseCode == 'CS 300'), isEmpty);
  });
}
