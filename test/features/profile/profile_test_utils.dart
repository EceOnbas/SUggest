import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/core/theme/app_theme.dart';
import 'package:suggest/core/widgets/app_card.dart';
import 'package:suggest/core/widgets/app_text_field.dart';
import 'package:suggest/features/profile/my_profile_screen.dart';
import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/features/profile/my_profile_store.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/profile/models/profile_details.dart';
import 'package:suggest/features/profile/profile_details_repository.dart';
import 'package:suggest/features/profile/widgets/my_review_card.dart';
import 'package:suggest/features/profile/widgets/rating_row.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/models/user_profile.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

import 'profile_test_data.dart';

/// The in-memory reviews of the screen [openProfile] opened last.
late FakeReviewRepository testReviews;

/// The in-memory contact details and graduation, by uid, of the screen
/// [openProfile] opened last.
late FakeProfileDetailsRepository testDetails;

/// The signed-in student's reviews in [testReviews], newest first.
/// Read outside the test's fake clock, where a stream's `first` would
/// never arrive.
Future<List<MyReview>> savedReviews(
  WidgetTester tester,
  FakeAuthService auth,
) async =>
    (await tester.runAsync(() => testReviews.watchMyReviews(auth.uid!).first))!;

/// Opens My Profile signed in. By default it is the showcase account,
/// which has a full profile, six courses and two reviews. With
/// [showcase] false it is the empty demo account. [profile] replaces the
/// profile setup answers; for the empty account, null means setup was
/// never finished. [reviews] and [details] replace the in-memory review
/// and details repositories, for example with ones that fail; [catalog]
/// replaces the instant course list.
Future<FakeAuthService> openProfile(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  bool showcase = true,
  UserProfile? profile,
  FakeReviewRepository? reviews,
  FakeProfileDetailsRepository? details,
  CatalogRepository catalog = const MockCatalogRepository(delay: Duration.zero),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  // Review drafts are kept in memory too, never on the disk.
  SharedPreferences.setMockInitialValues({});
  // Each test starts from the account's saved data, kept in memory,
  // never in Firebase.
  testDetails = details ?? FakeProfileDetailsRepository();
  MyProfileStore.instance.reset(repository: testDetails);
  addTearDown(MyProfileStore.instance.reset);
  final auth = FakeAuthService(delay: Duration.zero);
  final name = showcase
      ? FakeAuthService.showcaseAccount
      : FakeAuthService.demoAccounts.keys.first;
  await auth.logIn(
    localPart: name,
    password: FakeAuthService.demoAccounts[name]!,
  );
  if (profile != null) await auth.saveProfile(profile);
  // Reviews live in memory, never in Firebase. The showcase account
  // starts with its two reviews.
  testReviews = reviews ?? FakeReviewRepository();
  if (showcase) {
    await testDetails.save(auth.uid!, ProfileTestData.showcaseDetails);
    for (final review in ProfileTestData.showcaseReviews) {
      await testReviews.saveReview(
        review,
        uid: auth.uid!,
        authorHandle: auth.handle,
      );
    }
  }
  await tester.pumpWidget(
    AuthScope(
      service: auth,
      child: MultiProvider(
        providers: [
          Provider<ReviewRepository>.value(value: testReviews),
          ChangeNotifierProvider<CourseCatalog>(
            create: (_) => CourseCatalog(repository: catalog)..load(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MyProfileScreen(),
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

/// Opens [route] on top of My Profile, as another screen would.
Future<void> pushRoute(
  WidgetTester tester,
  String route, {
  Object? arguments,
}) async {
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushNamed(route, arguments: arguments);
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view and taps it.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) =>
    tapOn(tester, find.text(text).last);

/// Opens the dropdown under [label] and picks [option].
Future<void> pickFromDropdown(
  WidgetTester tester,
  String label,
  String option,
) async {
  final field = find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(DropdownButton<String>),
  );
  await tapOn(tester, field);
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Taps [score] on the 1–5 picker of [topic].
Future<void> rate(WidgetTester tester, ReviewTopic topic, int score) async {
  final row = find.byWidgetPredicate((w) => w is RatingRow && w.topic == topic);
  await tapOn(tester, find.descendant(of: row, matching: find.text('$score')));
}

/// The text field labelled [label]. The last match is used, because
/// the profile page under a sheet may show the same words.
Finder fieldLabelled(String label) => find.descendant(
  of: find
      .ancestor(of: find.text(label).last, matching: find.byType(Column))
      .first,
  matching: find.byType(TextField),
);

/// The "Edit" link of the account card and of the academic card.
final editAccountLink = find.text('Edit').first;
final editAcademicLink = find.text('Edit').at(1);

/// The "Manage" link of the Courses Taken card.
final manageCoursesLink = find.text('Manage');

/// The card on My Courses for [label], for example
/// "CS 310 · Mobile Application Development".
Finder courseTile(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(AppCard)).first;

/// [text] inside the My Courses card for [label].
Finder inCourseTile(String label, Finder finder) =>
    find.descendant(of: courseTile(label), matching: finder);

/// The text in the locked field labelled [label], such as "Term Taken".
String lockedValue(WidgetTester tester, String label) =>
    tester.widget<TextField>(lockedField(label)).controller!.text;

/// The read-only field labelled [label] on Write Review.
Finder lockedField(String label) => find.descendant(
  of: find
      .ancestor(of: find.text(label).first, matching: find.byType(AppTextField))
      .first,
  matching: find.byType(TextField),
);

/// [text] on one of the My Reviews cards (the Courses Taken card may
/// show the same course name).
Finder inReviews(String text) =>
    find.descendant(of: find.byType(MyReviewCard), matching: find.text(text));

/// An in-memory repository that fails while [failing] is true, as
/// Firestore does without a connection.
class FailingReviewRepository extends FakeReviewRepository {
  bool failing = true;

  static const problem = ReviewException(
    "Couldn't save your review. Check your internet and try again.",
  );

  @override
  Stream<List<MyReview>> watchMyReviews(String uid) => failing
      ? Stream.error(const ReviewException('No connection.'))
      : super.watchMyReviews(uid);

  @override
  Future<bool> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  }) async {
    if (failing) throw problem;
    return super.saveReview(review, uid: uid, authorHandle: authorHandle);
  }

  @override
  Future<bool> deleteReview(String reviewId) async {
    if (failing) throw problem;
    return super.deleteReview(reviewId);
  }
}

/// An in-memory repository with no connection: changes are kept, as
/// Firestore keeps them on the phone, but never reach the server.
class OfflineReviewRepository extends FakeReviewRepository {
  @override
  Future<bool> saveReview(
    MyReview review, {
    required String uid,
    String? authorHandle,
  }) async {
    await super.saveReview(review, uid: uid, authorHandle: authorHandle);
    return false;
  }

  @override
  Future<bool> deleteReview(String reviewId) async {
    await super.deleteReview(reviewId);
    return false;
  }
}

/// In-memory details that fail while [failing] is true, as Firestore
/// does when the save is refused or there is no connection.
class FailingDetailsRepository extends FakeProfileDetailsRepository {
  FailingDetailsRepository([super.saved]);

  bool failLoad = false;
  bool failSave = false;

  static const loadProblem = ProfileDetailsException(
    "Couldn't load your details. Check your internet and try again.",
  );
  static const saveProblem = ProfileDetailsException(
    'You are not allowed to save your details.',
  );

  @override
  Future<MyProfileData> load(String uid) async {
    if (failLoad) throw loadProblem;
    return super.load(uid);
  }

  @override
  Future<bool> save(String uid, MyProfileData details) async {
    if (failSave) throw saveProblem;
    return super.save(uid, details);
  }
}

/// In-memory details with no connection: saves are kept, as Firestore
/// keeps them on the phone, but never reach the server.
class OfflineDetailsRepository extends FakeProfileDetailsRepository {
  @override
  Future<bool> save(String uid, MyProfileData details) async {
    await super.save(uid, details);
    return false;
  }
}
