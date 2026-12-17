import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/state_views.dart';
import '../../models/course.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/course_catalog.dart';
import '../../services/review_repository.dart';
import 'overview_tab.dart';
import 'review_filter.dart';
import 'reviews_tab.dart';
import 'saved_courses.dart';
import 'sections_tab.dart';
import 'widgets/course_header.dart';
import 'widgets/course_tab_bar.dart';

/// The course page: a header with the course's sakura branch, then the
/// Overview, Sections and Reviews tabs.
///
/// The course comes from the shared [CourseCatalog], so the page shows
/// the same data as Home and Search and needs no load of its own. The
/// reviews come from [ReviewRepository.watchCourseReviews], a stream, so
/// a review that is written, edited or deleted shows up here at once.
///
/// Open it with
/// `Navigator.pushNamed(context, AppRoutes.course, arguments: 'CS 310')`.
class CourseScreen extends StatefulWidget {
  const CourseScreen({
    super.key,
    required this.courseCode,
    this.savedCourses = const SavedCourses(),
  });

  final String courseCode;

  /// Where the "Save course" bookmark is kept.
  final SavedCourses savedCourses;

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  /// This course's reviews, sent again after every change.
  late Stream<List<Review>> _reviews;
  CourseTab _tab = CourseTab.overview;
  ReviewFilter _filter = const ReviewFilter();
  bool _saved = false;

  /// The signed-in student, whose saved courses the bookmark shows.
  String? _uid;

  /// Side padding of the page.
  static const _gutter = EdgeInsets.symmetric(horizontal: 20);

  @override
  void initState() {
    super.initState();
    _loadReviews();
    _uid = context.read<AuthService>().uid;
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await widget.savedCourses.load(_uid);
    if (mounted) setState(() => _saved = saved.contains(widget.courseCode));
  }

  /// Starts listening to the reviews, and the catalog to the ratings.
  /// Also used by "Try again", which listens again after the stream
  /// failed.
  void _loadReviews() {
    final reviews = context.read<ReviewRepository>();
    _reviews = reviews.watchCourseReviews(widget.courseCode);
    context.read<CourseCatalog>().followReviews(reviews);
  }

  Future<void> _toggleSaved() async {
    final save = !_saved;
    setState(() => _saved = save);
    final ok = await widget.savedCourses.set(
      _uid,
      widget.courseCode,
      saved: save,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _saved = !save);
      AppToast.show(context, "Couldn't save that. Please try again.");
      return;
    }
    AppToast.show(
      context,
      save ? 'Course saved.' : 'Removed from saved courses.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CourseCatalog>();
    final course = catalog.byCode(widget.courseCode);
    if (course == null) {
      if (catalog.loading) {
        return const _MessagePage(child: LoadingList(label: 'Loading course'));
      }
      if (catalog.error != null) {
        return _MessagePage(child: ErrorState(onRetry: catalog.load));
      }
      return _MessagePage(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Course not found',
          message: '${widget.courseCode} is not in the catalog.',
        ),
      );
    }
    // The reviews load on their own, so the page does not wait for them.
    return StreamBuilder<List<Review>>(
      stream: _reviews,
      builder: (context, reviews) => _buildPage(context, course, reviews),
    );
  }

  Widget _buildPage(
    BuildContext context,
    Course course,
    AsyncSnapshot<List<Review>> reviews,
  ) {
    // The tab bar is 48 px tall and grows with the user's text size.
    final tabBarHeight =
        math.max(48.0, MediaQuery.textScalerOf(context).scale(16) * 1.2 + 20) +
        1;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: CourseHeader(
                course: course,
                saved: _saved,
                onToggleSaved: _toggleSaved,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
            SliverPersistentHeader(
              pinned: true,
              delegate: CourseTabBarDelegate(
                height: tabBarHeight,
                child: CourseTabBar(
                  selected: _tab,
                  reviewCount: reviews.data?.length,
                  onSelected: (tab) => setState(() => _tab = tab),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 24, bottom: 32),
              sliver: SliverToBoxAdapter(child: _buildTab(course, reviews)),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _WriteReviewBar(courseCode: widget.courseCode),
    );
  }

  Widget _buildTab(Course course, AsyncSnapshot<List<Review>> reviews) {
    switch (_tab) {
      case CourseTab.overview:
        return Padding(
          padding: _gutter,
          child: OverviewTab(course: course),
        );
      case CourseTab.sections:
        return Padding(
          padding: _gutter,
          child: SectionsTab(course: course),
        );
      case CourseTab.reviews:
        if (!reviews.hasData && !reviews.hasError) {
          return const Padding(
            padding: _gutter,
            child: LoadingList(label: 'Loading reviews'),
          );
        }
        if (reviews.hasError) {
          return Padding(
            padding: _gutter,
            child: ErrorState(
              title: "Couldn't load reviews",
              onRetry: () => setState(_loadReviews),
            ),
          );
        }
        // The chip row runs edge to edge, so this tab pads itself.
        return ReviewsTab(
          reviews: reviews.requireData,
          filter: _filter,
          onFilterChanged: (filter) => setState(() => _filter = filter),
        );
    }
  }
}

/// A plain page with a back arrow, used while the course loads or when it
/// cannot be shown.
class _MessagePage extends StatelessWidget {
  const _MessagePage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.pagePadding,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: AppBackButton(),
            ),
            const SizedBox(height: AppSpacing.lg),
            child,
          ],
        ),
      ),
    );
  }
}

/// The bar that keeps "Write a review" at the bottom of the screen.
class _WriteReviewBar extends StatelessWidget {
  const _WriteReviewBar({required this.courseCode});

  final String courseCode;

  /// Opens the review form for this course. The form checks that the
  /// student took it, and opens their review instead if they have one.
  Future<void> _write(BuildContext context) async {
    final saved = await Navigator.pushNamed<Object?>(
      context,
      AppRoutes.writeReview,
      arguments: courseCode,
    );
    if (saved != null && context.mounted) {
      AppToast.show(context, 'Your review was saved.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceMuted,
        border: Border(top: BorderSide(color: AppColors.borderStrong)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: PrimaryButton(
            label: 'Write a review',
            onPressed: () => _write(context),
          ),
        ),
      ),
    );
  }
}
