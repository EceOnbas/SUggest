import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:suggest/core/routes/app_routes.dart';
import 'package:suggest/core/theme/app_theme.dart';
import 'package:suggest/core/widgets/state_views.dart';
import 'package:suggest/features/exchange/exchange_screen.dart';
import 'package:suggest/features/home/catalog_repository.dart';
import 'package:suggest/features/home/home_screen.dart';
import 'package:suggest/features/home/recent_searches.dart';
import 'package:suggest/features/profile/models/my_review.dart';
import 'package:suggest/models/course.dart';
import 'package:suggest/models/review.dart';
import 'package:suggest/models/review_topic.dart';
import 'package:suggest/services/auth_service.dart';
import 'package:suggest/services/course_catalog.dart';
import 'package:suggest/services/fake_auth_service.dart';
import 'package:suggest/services/review_repository.dart';

class _FailingOnce implements CatalogRepository {
  _FailingOnce();

  var _calls = 0;
  final _ok = const MockCatalogRepository(delay: Duration.zero);

  @override
  Future<List<Course>> fetchCourses() async {
    if (_calls++ == 0) throw Exception('offline');
    return _ok.fetchCourses();
  }

  @override
  Future<List<Review>> fetchLatestReviews() async => const [];
}

/// A catalog with no courses, like an empty Firestore collection.
class _EmptyCatalog implements CatalogRepository {
  @override
  Future<List<Course>> fetchCourses() async => const [];

  @override
  Future<List<Review>> fetchLatestReviews() async => const [];
}

/// Reviews whose stream fails, like a dropped connection.
class _FailingReviews extends FakeReviewRepository {
  @override
  Stream<List<Review>> watchLatestReviews({int limit = 10}) =>
      Stream.error(const ReviewException('offline'));
}

final _cs310Review = MyReview(
  id: '',
  courseCode: 'CS 310',
  courseTitle: 'Mobile Application Development',
  term: 'Fall 2026',
  instructor: 'Instructor A',
  ratings: const {
    ReviewTopic.difficulty: 3,
    ReviewTopic.workload: 4,
    ReviewTopic.instructor: 5,
    ReviewTopic.attendance: 2,
  },
  tags: const [ReviewTopic.workload],
  feedback: 'Start the project early.',
  posted: DateTime(2026, 11, 20),
);

/// Home with the services it reads from Provider: the session, the
/// course catalog and the reviews, all in memory.
Widget _app(
  CatalogRepository repo, {
  List<Object?>? opened,
  ReviewRepository? reviews,
  AuthService? auth,
}) => AuthScope(
  service: auth ?? FakeAuthService(delay: Duration.zero),
  child: MultiProvider(
    providers: [
      ChangeNotifierProvider<CourseCatalog>(
        create: (_) => CourseCatalog(repository: repo)..load(),
      ),
      Provider<ReviewRepository>.value(
        value: reviews ?? FakeReviewRepository(),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: const HomeScreen(),
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.course) {
          opened?.add(settings.arguments);
          return MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('course page')),
          );
        }
        return null;
      },
    ),
  ),
);

const _instant = MockCatalogRepository(delay: Duration.zero);

/// A tall phone, so the whole scrolling page is built and on screen.
void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // Every test starts with nothing saved on the phone.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows a loading skeleton, then the shelf and reviews', (
    tester,
  ) async {
    _tallScreen(tester);
    await tester.pumpWidget(
      _app(const MockCatalogRepository(delay: Duration(milliseconds: 300))),
    );
    expect(find.byType(LoadingList), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(LoadingList), findsNothing);
    expect(find.text('Browse courses'), findsOneWidget);
    expect(find.byKey(const Key('shelf-CS 310')), findsOneWidget);
    expect(find.text('Latest reviews'), findsOneWidget);
    expect(find.text('No reviews yet'), findsOneWidget);
  });

  testWidgets('a new review shows in Latest reviews without a refresh', (
    tester,
  ) async {
    _tallScreen(tester);
    final reviews = FakeReviewRepository();
    await tester.pumpWidget(_app(_instant, reviews: reviews));
    await tester.pumpAndSettle();
    expect(find.text('Start the project early.'), findsNothing);

    await reviews.saveReview(_cs310Review, uid: 'u1');
    await tester.pumpAndSettle();
    expect(find.text('Start the project early.'), findsOneWidget);
    expect(find.text('CS 310 · Fall 2026'), findsOneWidget);
  });

  testWidgets('reviews that fail to load offer Try again', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app(_instant, reviews: _FailingReviews()));
    await tester.pumpAndSettle();
    expect(find.text("Reviews didn't load"), findsOneWidget);
    expect(find.text('Browse courses'), findsOneWidget);
  });

  testWidgets('an empty catalog shows the empty state', (tester) async {
    await tester.pumpWidget(_app(_EmptyCatalog()));
    await tester.pumpAndSettle();
    expect(find.text('No courses yet'), findsOneWidget);
  });

  testWidgets('a shelf cover opens the course by code', (tester) async {
    final opened = <Object?>[];
    await tester.pumpWidget(_app(_instant, opened: opened));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shelf-CS 310')));
    await tester.pumpAndSettle();
    expect(opened, ['CS 310']);
    expect(find.text('course page'), findsOneWidget);
  });

  testWidgets('an error offers Try again, which loads the courses', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_FailingOnce()));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsNothing);
    expect(find.text('Browse courses'), findsOneWidget);
  });

  testWidgets('the Exchange card opens the exchange screen', (tester) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app(_instant));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-exchange')));
    await tester.pumpAndSettle();
    expect(find.byType(ExchangeScreen), findsOneWidget);
  });

  group('search', () {
    Future<void> openSearch(WidgetTester tester) async {
      await tester.pumpWidget(_app(_instant));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('search-bar')));
      await tester.pumpAndSettle();
    }

    testWidgets('typing filters the results', (tester) async {
      await openSearch(tester);
      expect(find.text('All courses'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'calculus');
      await tester.pumpAndSettle();
      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('MATH 102'), findsOneWidget);
    });

    testWidgets('no match shows the empty state', (tester) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('No courses found'), findsOneWidget);
    });

    testWidgets('a submitted search is remembered and can be removed', (
      tester,
    ) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'data');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      // Clear the box: the recent search card appears.
      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('data'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove "data" from recent searches'));
      await tester.pumpAndSettle();
      expect(find.text('Recent searches'), findsNothing);
    });

    testWidgets('recent searches are saved and come back after a restart', (
      tester,
    ) async {
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'calculus');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(await const RecentSearches().load(null), ['calculus']);

      // A new Home, like after closing and opening the app.
      await tester.pumpWidget(const SizedBox());
      await openSearch(tester);
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('calculus'), findsOneWidget);
    });

    testWidgets('each student has their own recent searches', (tester) async {
      SharedPreferences.setMockInitialValues({
        'home.recentSearches.someone-else': ['physics'],
      });
      await openSearch(tester);
      expect(find.text('physics'), findsNothing);
    });

    testWidgets('the system back button closes search first', (tester) async {
      await openSearch(tester);
      expect(find.text('Course code or title'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Course code or title'), findsNothing);
      expect(find.text('Browse courses'), findsOneWidget);
    });

    testWidgets('a result opens its course', (tester) async {
      final opened = <Object?>[];
      await tester.pumpWidget(_app(_instant, opened: opened));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('search-bar')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'cs310');
      await tester.pumpAndSettle();
      await tester.tap(find.text('CS 310'));
      await tester.pumpAndSettle();
      expect(opened, ['CS 310']);
    });
  });

  for (final size in const [Size(320, 568), Size(430, 932)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(_instant));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('search-bar')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
