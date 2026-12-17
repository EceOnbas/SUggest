import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/state_views.dart';
import '../../models/course.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/course_catalog.dart';
import '../../services/review_repository.dart';
import 'home_view.dart';
import 'recent_searches.dart';
import 'search_view.dart';

/// The Courses tab: a shelf of courses, the latest reviews and search.
///
/// The courses come from the shared [CourseCatalog] and the latest
/// reviews from [ReviewRepository.watchLatestReviews], a stream, so a
/// review that is written, edited or deleted shows here at once. The
/// recent searches are saved on the phone with [RecentSearches].
///
/// Search opens inside this tab, so the bottom bar stays visible. The
/// Android back button closes search before it leaves the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.recentSearches = const RecentSearches()});

  final RecentSearches recentSearches;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Stream<List<Review>> _reviews;
  bool _searching = false;

  /// Lives here so recent searches survive closing and reopening search.
  List<String> _recent = const [];

  /// Whose recent searches [_recent] holds.
  String? _recentUid;
  bool _recentLoaded = false;

  @override
  void initState() {
    super.initState();
    _listenToReviews();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Loads the saved searches, and again when another student signs in.
    final uid = Provider.of<AuthService>(context).uid;
    if (!_recentLoaded || uid != _recentUid) _loadRecent(uid);
  }

  /// Starts listening to the latest reviews, and the catalog to the
  /// ratings. "Try again" listens again after the stream failed.
  void _listenToReviews() {
    final reviews = context.read<ReviewRepository>();
    _reviews = reviews.watchLatestReviews(limit: 5);
    context.read<CourseCatalog>().followReviews(reviews);
  }

  Future<void> _loadRecent(String? uid) async {
    _recentLoaded = true;
    _recentUid = uid;
    final saved = await widget.recentSearches.load(uid);
    if (mounted && uid == _recentUid) setState(() => _recent = saved);
  }

  void _setRecent(List<String> recent) {
    setState(() => _recent = recent);
    widget.recentSearches.save(_recentUid, recent);
  }

  void _openCourse(Course course) =>
      Navigator.of(context).pushNamed(AppRoutes.course, arguments: course.code);

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CourseCatalog>();
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _searching = false);
      },
      child: Scaffold(body: SafeArea(child: _body(catalog))),
    );
  }

  Widget _body(CourseCatalog catalog) {
    if (catalog.courses.isEmpty) {
      if (catalog.loading) return const _Message(_HomeLoading());
      if (catalog.error != null) {
        return _Message(
          ErrorState(title: "Courses didn't load", onRetry: catalog.load),
        );
      }
      return _Message(
        EmptyState(
          icon: Icons.menu_book_outlined,
          title: 'No courses yet',
          message: 'The course catalog is empty.',
          actionLabel: 'Refresh',
          onAction: catalog.load,
        ),
      );
    }
    if (_searching) {
      return SearchView(
        courses: catalog.courses,
        recent: _recent,
        onRecentChanged: _setRecent,
        onClose: () => setState(() => _searching = false),
        onOpenCourse: _openCourse,
      );
    }
    return StreamBuilder<List<Review>>(
      stream: _reviews,
      builder: (context, reviews) => HomeView(
        courses: catalog.courses,
        reviews: reviews,
        onRetryReviews: () => setState(_listenToReviews),
        onSearch: () => setState(() => _searching = true),
        onOpenCourse: _openCourse,
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text('Courses', style: AppTextStyles.title),
        const SizedBox(height: AppSpacing.xl),
        child,
      ],
    );
  }
}

class _HomeLoading extends StatelessWidget {
  const _HomeLoading();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SkeletonBox(height: AppSpacing.inputHeight, radius: AppRadius.input),
        SizedBox(height: AppSpacing.xl),
        SkeletonBox(width: 160, height: 22),
        SizedBox(height: AppSpacing.md),
        SkeletonBox(height: 150, radius: AppRadius.card),
        SizedBox(height: AppSpacing.xl),
        LoadingList(itemCount: 2, label: 'Loading courses'),
      ],
    );
  }
}
