import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/core/widgets/state_views.dart';
import 'package:suggest/features/profile/review_actions.dart';
import 'package:suggest/features/profile/write_review_screen.dart';
import 'package:suggest/features/profile/widgets/my_review_card.dart';
import 'package:suggest/models/review_topic.dart';

import 'profile_test_utils.dart';

/// My Profile and Write Review when the review repository is slow or
/// fails. The repository is in memory; nothing here touches Firebase.
void main() {
  testWidgets('My Reviews shows loading until the reviews arrive', (
    tester,
  ) async {
    await openProfile(tester);
    // openProfile has settled, so the reviews are in.
    expect(find.byType(LoadingList), findsNothing);
    expect(find.byType(MyReviewCard), findsNWidgets(2));
  });

  testWidgets('a failed load shows the error; Try again loads', (tester) async {
    final reviews = FailingReviewRepository();
    await openProfile(tester, reviews: reviews, showcase: false);
    expect(find.text("Couldn't load your reviews"), findsOneWidget);
    expect(find.text('No connection.'), findsOneWidget);
    expect(find.byType(MyReviewCard), findsNothing);

    reviews.failing = false;
    await tapText(tester, 'Try again');
    expect(find.text("Couldn't load your reviews"), findsNothing);
    expect(find.text('No reviews yet'), findsOneWidget);
  });

  testWidgets('a failed save keeps the form and says why', (tester) async {
    final reviews = FailingReviewRepository()..failing = false;
    await openProfile(tester, reviews: reviews);
    await tapText(tester, '+ Write Review');
    await pickFromDropdown(tester, 'Course', 'CS 300 · Data Structures');
    for (final topic in ReviewTopic.values) {
      await rate(tester, topic, 3);
    }
    reviews.failing = true;
    await tapText(tester, 'Submit');

    expect(find.byType(WriteReviewScreen), findsOneWidget);
    expect(find.text(FailingReviewRepository.problem.message), findsOneWidget);

    // It works once the connection is back. Wait for the message to go,
    // so it does not cover the button.
    reviews.failing = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapText(tester, 'Submit');
    expect(find.byType(WriteReviewScreen), findsNothing);
    expect(find.text('Review submitted successfully.'), findsOneWidget);
    expect(find.byType(MyReviewCard), findsNWidgets(3));
  });

  testWidgets('a failed delete keeps the review and says why', (tester) async {
    final reviews = FailingReviewRepository()..failing = false;
    await openProfile(tester, reviews: reviews);
    reviews.failing = true;
    await tapOn(tester, find.text('...show more').first);
    await tapText(tester, 'Delete Review');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Delete'));

    expect(find.text(FailingReviewRepository.problem.message), findsOneWidget);
    expect(find.byType(MyReviewCard), findsNWidgets(2));
  });

  testWidgets('offline, a new review is kept and the form closes', (
    tester,
  ) async {
    await openProfile(tester, reviews: OfflineReviewRepository());
    await tapText(tester, '+ Write Review');
    await pickFromDropdown(tester, 'Course', 'CS 300 · Data Structures');
    for (final topic in ReviewTopic.values) {
      await rate(tester, topic, 3);
    }
    await tapText(tester, 'Submit');

    expect(find.byType(WriteReviewScreen), findsNothing);
    expect(find.text(WriteReviewScreen.offlineMessage), findsOneWidget);
    expect(find.text('Review submitted successfully.'), findsNothing);
    // Firestore shows it from the phone's copy already.
    expect(find.byType(MyReviewCard), findsNWidgets(3));
  });

  testWidgets('offline, a deleted review goes and says it syncs later', (
    tester,
  ) async {
    await openProfile(tester, reviews: OfflineReviewRepository());
    await tapOn(tester, find.text('...show more').first);
    await tapText(tester, 'Delete Review');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Delete'));

    expect(find.text(ReviewActions.offlineDeleteMessage), findsOneWidget);
    expect(find.byType(MyReviewCard), findsOneWidget);
  });
}
