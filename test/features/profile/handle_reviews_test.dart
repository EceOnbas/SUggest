import 'package:flutter_test/flutter_test.dart';

import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/services/review_repository.dart';

import 'profile_test_data.dart';
import 'profile_test_utils.dart';

/// A new username is put on the student's earlier reviews, so the course
/// pages show one handle for them. Everything is in memory; nothing here
/// touches Firebase.
void main() {
  group('changeAuthorHandle', () {
    test('changes only the handle, and only on that uid\'s reviews', () async {
      final reviews = FakeReviewRepository();
      final first = ProfileTestData.showcaseReviews.first;
      final mine = MyReview.fromMap({
        ...first.toMap(),
        'authorMajor': 'Economics',
      }, id: first.id);
      await reviews.saveReview(mine, uid: 'u1', authorHandle: 'old_name');
      await reviews.saveReview(
        ProfileTestData.showcaseReviews.last,
        uid: 'u2',
        authorHandle: 'someone_else',
      );

      expect(await reviews.changeAuthorHandle('u1', 'new_name'), isTrue);

      final all = await reviews.watchAllReviews().first;
      expect(_handles(all), {'new_name', 'someone_else'});
      final saved = (await reviews.watchMyReviews('u1').first).single;
      expect(saved.toMap(), mine.toMap());
      expect(saved.authorMajor, 'Economics');
      expect(saved.edited, isNull, reason: 'it does not count as edited');
    });

    test('says so when the reviews are kept offline', () async {
      final reviews = OfflineReviewRepository();
      await reviews.saveReview(
        ProfileTestData.showcaseReviews.first,
        uid: 'u1',
        authorHandle: 'old_name',
      );
      expect(await reviews.changeAuthorHandle('u1', 'new_name'), isFalse);
      final all = await reviews.watchAllReviews().first;
      expect(_handles(all), {'new_name'});
    });
  });

  group('Edit Account Details', () {
    testWidgets('a new handle shows on the earlier reviews', (tester) async {
      await openProfile(tester);
      await _changeHandle(tester, 'ada_l');
      expect(find.text('Account details updated successfully.'), findsOne);
      final all = await tester.runAsync(
        () => testReviews.watchAllReviews().first,
      );
      expect(all, hasLength(ProfileTestData.showcaseReviews.length));
      expect(_handles(all!), {'ada_l'});
    });

    testWidgets('the same handle saves no review again', (tester) async {
      final reviews = _CountingReviews();
      await openProfile(tester, reviews: reviews);
      reviews.saves = 0;
      await tapOn(tester, editAccountLink);
      await tester.enterText(fieldLabelled('Full Name (optional)'), 'Ada');
      await tapText(tester, 'Save Changes');
      expect(find.text('Account details updated successfully.'), findsOne);
      expect(reviews.saves, 0);
    });

    testWidgets('a failed update says the old reviews keep the old handle', (
      tester,
    ) async {
      final reviews = FailingReviewRepository()..failing = false;
      final auth = await openProfile(tester, reviews: reviews);
      reviews.failing = true;
      await _changeHandle(tester, 'ada_l');
      expect(auth.handle, 'ada_l');
      expect(
        find.textContaining('your earlier reviews still show the old one'),
        findsOneWidget,
      );
    });
  });
}

Future<void> _changeHandle(WidgetTester tester, String handle) async {
  await tapOn(tester, editAccountLink);
  await tester.enterText(fieldLabelled('Username'), handle);
  await tapText(tester, 'Save Changes');
}

Set<String?> _handles(List<Review> reviews) => {
  for (final r in reviews) r.authorHandle,
};

/// Counts the review saves.
class _CountingReviews extends FakeReviewRepository {
  int saves = 0;

  @override
  Future<bool> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  }) {
    saves++;
    return super.saveReview(review, uid: uid, authorHandle: authorHandle);
  }
}
