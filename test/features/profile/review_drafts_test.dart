import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/features/profile/review_drafts.dart';
import 'package:suggest/features/profile/write_review_screen.dart';
import 'package:suggest/models/review_topic.dart';

import 'profile_test_utils.dart';

const _draft = ReviewDraft(
  courseCode: 'CS 300',
  scores: {ReviewTopic.difficulty: 4},
  tags: [ReviewTopic.workload],
  feedback: 'Half a review',
);

void main() {
  const drafts = ReviewDrafts();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ReviewDrafts', () {
    test('a saved draft comes back the same', () async {
      await drafts.save('u1', _draft);
      expect((await drafts.load('u1'))!.toMap(), _draft.toMap());
    });

    test('another student on the phone does not see it', () async {
      await drafts.save('u1', _draft);
      expect(await drafts.load('u2'), isNull);
      expect(await drafts.load(null), isNull);
    });

    test('broken saved data never crashes', () async {
      for (final broken in <Object>['', '{oops', '[1, 2]', '"text"', 7]) {
        SharedPreferences.setMockInitialValues({'review.draft.u1': broken});
        expect(await drafts.load('u1'), isNull, reason: '$broken');
      }
      SharedPreferences.setMockInitialValues({
        'review.draft.u1':
            '{"courseCode": 3, "scores": {"difficulty": 99, "x": 1}, '
            '"tags": "none", "feedback": null}',
      });
      final read = (await drafts.load('u1'))!;
      expect(read.courseCode, isNull);
      expect(read.scores, {ReviewTopic.difficulty: 5});
      expect(read.tags, isEmpty);
      expect(read.feedback, '');
    });

    test('an empty draft removes the saved one', () async {
      await drafts.save('u1', _draft);
      await drafts.save('u1', const ReviewDraft(courseCode: 'CS 300'));
      expect(await drafts.load('u1'), isNull);
    });
  });

  group('Write Review', () {
    Future<void> leaveAndReturn(WidgetTester tester) async {
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 300');
    }

    Finder feedback() =>
        find.byWidgetPredicate((w) => w is TextField && w.minLines == 4);

    testWidgets('keeps an unfinished review; Start over empties it', (
      tester,
    ) async {
      final auth = await openProfile(tester);
      await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 300');
      await rate(tester, ReviewTopic.difficulty, 4);
      await tester.enterText(feedback(), 'Half a review');

      await leaveAndReturn(tester);
      expect(find.text('Half a review'), findsOneWidget);
      expect(
        find.text('We kept the review you started earlier.'),
        findsOneWidget,
      );

      await tapText(tester, 'Start over');
      expect(find.text('Half a review'), findsNothing);
      expect(await drafts.load(auth.uid), isNull);
    });

    testWidgets('submitting removes the draft', (tester) async {
      final auth = await openProfile(tester);
      await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 300');
      for (final topic in ReviewTopic.values) {
        await rate(tester, topic, 3);
      }
      expect(await drafts.load(auth.uid), isNotNull);

      await tapText(tester, 'Submit');
      expect(find.byType(WriteReviewScreen), findsNothing);
      expect(await drafts.load(auth.uid), isNull);
    });

    testWidgets('editing an old review leaves the draft alone', (tester) async {
      final auth = await openProfile(tester);
      await drafts.save(auth.uid, _draft);
      await pushRoute(tester, AppRoutes.writeReview, arguments: 'CS 310');
      expect(find.text('Edit Review'), findsWidgets);
      await tester.enterText(feedback(), 'Changed');
      await tapText(tester, 'Save Changes');
      expect((await drafts.load(auth.uid))!.feedback, 'Half a review');
    });
  });
}
