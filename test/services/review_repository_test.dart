import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/services/review_repository.dart';

MyReview _review({
  String id = '',
  String course = 'CS 310',
  String feedback = 'Good course.',
  DateTime? posted,
}) => MyReview(
  id: id,
  courseCode: course,
  courseTitle: 'Some course',
  term: 'Fall 2025',
  instructor: 'Instructor A',
  ratings: {for (final t in ReviewTopic.values) t: 3},
  tags: const [ReviewTopic.workload],
  feedback: feedback,
  posted: posted ?? DateTime(2026, 1, 1),
);

void main() {
  late ReviewRepository repo;

  setUp(() => repo = FakeReviewRepository());

  test('the app uses Firestore, without touching it until a query runs', () {
    expect(ReviewRepository(), isA<FirestoreReviewRepository>());
  });

  test('create, read, update and delete', () async {
    final mine = repo.watchMyReviews('u1');
    final course = repo.watchCourseReviews('CS 310');
    expect(await mine.first, isEmpty);

    await repo.saveReview(_review(), uid: 'u1', authorHandle: 'night_owl');
    final saved = (await mine.first).single;
    expect(saved.id, isNotEmpty);

    final shown = (await course.first).single;
    expect(shown.text, 'Good course.');
    expect(shown.topics, [ReviewTopic.workload]);
    expect(shown.authorHandle, 'night_owl');

    await repo.saveReview(
      _review(id: saved.id, feedback: 'Changed.'),
      uid: 'u1',
    );
    expect((await mine.first).single.feedback, 'Changed.');

    await repo.deleteReview(saved.id);
    expect(await mine.first, isEmpty);
    expect(await repo.watchAllReviews().first, isEmpty);
  });

  test('streams send a new list after every change', () async {
    final lists = <int>[];
    final sub = repo.watchAllReviews().listen((l) => lists.add(l.length));
    await pumpEventQueue();

    await repo.saveReview(_review(), uid: 'u1');
    await repo.saveReview(_review(course: 'CS 300'), uid: 'u2');
    await pumpEventQueue();

    expect(lists, [0, 1, 2]);
    await sub.cancel();
  });

  test('only my reviews, newest first, latest is limited', () async {
    await repo.saveReview(_review(posted: DateTime(2026, 1, 1)), uid: 'u1');
    await repo.saveReview(_review(posted: DateTime(2026, 3, 1)), uid: 'u2');
    await repo.saveReview(_review(posted: DateTime(2026, 2, 1)), uid: 'u1');

    final mine = await repo.watchMyReviews('u1').first;
    expect(mine.map((r) => r.posted.month), [2, 1]);

    final latest = await repo.watchLatestReviews(limit: 2).first;
    expect(latest, hasLength(2));
  });
}
