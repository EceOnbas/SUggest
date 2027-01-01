import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/note_box.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/state_views.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/review_repository.dart';
import '../program/models/program_post.dart';
import '../program/program_post_repository.dart';
import '../program/program_post_store.dart';
import '../program/widgets/post_card.dart';

/// The admin panel. Admins do not approve content first:
/// they remove a post or review that breaks the community rules with
/// its delete icon, after confirming.
///
/// It opens only for admins: the signed-in user's uid must have a
/// document in the Firestore `admins` collection. Everyone else sees
/// "Admins only".
///
/// Two lists, picked with the chips: program posts (from
/// [ProgramPostStore]) and course reviews (from [ReviewRepository]).
/// When the programs or posts are still empty, "Load starter programs"
/// uploads the starter data. Open it with
/// `Navigator.pushNamed(context, AppRoutes.admin)`.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  static const postsTab = 'Posts';
  static const reviewsTab = 'Reviews';

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  String _tab = AdminScreen.postsTab;

  /// Null while checking, then whether the user is an admin.
  bool? _isAdmin;
  Object? _adminError;

  StreamSubscription<List<Review>>? _reviewSubscription;
  List<Review>? _reviews;
  Object? _reviewsError;

  @override
  void initState() {
    super.initState();
    context.read<ProgramPostStore>().start();
    _checkAdmin();
  }

  @override
  void dispose() {
    _reviewSubscription?.cancel();
    super.dispose();
  }

  /// Asks Firestore whether `admins/{uid}` exists.
  Future<void> _checkAdmin() async {
    final uid = context.read<AuthService>().uid;
    final store = context.read<ProgramPostStore>();
    if (uid == null) {
      _isAdmin = false;
      return;
    }
    try {
      final isAdmin = await store.isAdmin(uid);
      if (!mounted) return;
      setState(() => _isAdmin = isAdmin);
      if (isAdmin) setState(_listenToReviews);
    } on ProgramPostException catch (e) {
      if (mounted) setState(() => _adminError = e);
    }
  }

  void _retryAdminCheck() {
    setState(() {
      _isAdmin = null;
      _adminError = null;
    });
    _checkAdmin();
  }

  /// Every review, newest first, again after every change.
  void _listenToReviews() {
    _reviewSubscription?.cancel();
    _reviews = null;
    _reviewsError = null;
    // Nullable lookup: without a repository the tab shows an error
    // instead of crashing.
    final repository = context.read<ReviewRepository?>();
    if (repository == null) {
      _reviewsError = const ReviewException("Couldn't load the reviews.");
      return;
    }
    _reviewSubscription = repository.watchAllReviews().listen(
      (reviews) => setState(() {
        _reviews = reviews;
        _reviewsError = null;
      }),
      onError: (Object e) => setState(() {
        _reviews = null;
        _reviewsError = e;
      }),
    );
  }

  Future<void> _loadStarterData() async {
    final store = context.read<ProgramPostStore>();
    final uid = context.read<AuthService>().uid ?? '';
    try {
      await store.loadStarterData(uid: uid);
      if (mounted) AppToast.show(context, 'Starter programs and posts added.');
    } on ProgramPostException catch (e) {
      if (mounted) AppToast.show(context, e.message, isError: true);
    }
  }

  Future<void> _deletePost(ProgramPost post) async {
    final store = context.read<ProgramPostStore>();
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete this post?',
      message:
          'It will be removed from the ${post.programName} page. This '
          'cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      // False means offline: Firestore deletes it once online.
      final online = await store.remove(post.id);
      if (!mounted) return;
      AppToast.show(
        context,
        online ? 'Post deleted.' : 'Post deleted. It syncs when online.',
      );
    } on ProgramPostException catch (e) {
      if (mounted) AppToast.show(context, e.message, isError: true);
    }
  }

  Future<void> _deleteReview(Review review) async {
    final repository = context.read<ReviewRepository>();
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete this review?',
      message:
          'It will be removed from the ${review.courseCode} course page. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      // False means offline: Firestore deletes it once online.
      final online = await repository.deleteReview(review.id);
      if (!mounted) return;
      AppToast.show(
        context,
        online ? 'Review deleted.' : 'Review deleted. It syncs when online.',
      );
    } on ReviewException catch (e) {
      if (mounted) AppToast.show(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ProgramPostStore>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Row(
              children: [
                const AppBackButton(),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Admin panel',
                      style: AppTextStyles.heading.copyWith(fontSize: 24),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ..._buildBody(store),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(ProgramPostStore store) {
    if (_adminError != null) {
      return [
        ErrorState(
          title: "Couldn't check admin access",
          message: '$_adminError',
          onRetry: _retryAdminCheck,
        ),
      ];
    }
    if (_isAdmin == null) {
      return const [LoadingList(itemCount: 2, label: 'Checking admin access')];
    }
    if (_isAdmin != true) {
      return const [
        EmptyState(
          icon: Icons.lock_outline,
          title: 'Admins only',
          message: 'This panel is only for admin accounts.',
        ),
      ];
    }
    final canLoadStarter =
        !store.programsLoading &&
        !store.postsLoading &&
        store.programsError == null &&
        store.postsError == null &&
        (store.programs.isEmpty || store.all.isEmpty);
    return [
      const NoteBox.info(
        'Admin view. Delete posts and reviews that break the '
        'community rules.',
      ),
      const SizedBox(height: AppSpacing.lg),
      if (canLoadStarter) ...[
        SecondaryButton(
          label: 'Load starter programs',
          onPressed: _loadStarterData,
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      ChipFilterRow(
        options: const [AdminScreen.postsTab, AdminScreen.reviewsTab],
        selected: _tab,
        onSelected: (tab) => setState(() => _tab = tab),
      ),
      const SizedBox(height: AppSpacing.md),
      if (_tab == AdminScreen.postsTab)
        ..._buildPosts(store)
      else
        ..._buildReviews(),
    ];
  }

  static String _countLabel(int count, String noun) =>
      count == 1 ? '1 $noun' : '$count ${noun}s';

  List<Widget> _buildPosts(ProgramPostStore store) {
    if (store.postsLoading) {
      return const [LoadingList(label: 'Loading posts')];
    }
    if (store.postsError != null) {
      return [ErrorState(message: '${store.postsError}', onRetry: store.retry)];
    }
    final posts = store.all;
    if (posts.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.forum_outlined,
          title: 'No posts to review',
          message: 'New program posts will show up here.',
        ),
      ];
    }
    return [
      Text(_countLabel(posts.length, 'post'), style: AppTextStyles.helper),
      const SizedBox(height: AppSpacing.md),
      for (final post in posts) ...[
        PostCard(
          post: post,
          showProgram: true,
          onDelete: () => _deletePost(post),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    ];
  }

  List<Widget> _buildReviews() {
    final reviews = _reviews;
    if (_reviewsError != null) {
      return [
        ErrorState(
          message: '$_reviewsError',
          onRetry: () => setState(_listenToReviews),
        ),
      ];
    }
    if (reviews == null) {
      return const [LoadingList(label: 'Loading reviews')];
    }
    if (reviews.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.rate_review_outlined,
          title: 'No reviews to review',
          message: 'New course reviews will show up here.',
        ),
      ];
    }
    return [
      Text(_countLabel(reviews.length, 'review'), style: AppTextStyles.helper),
      const SizedBox(height: AppSpacing.md),
      for (final review in reviews) ...[
        _AdminReviewCard(review: review, onDelete: () => _deleteReview(review)),
        const SizedBox(height: AppSpacing.md),
      ],
    ];
  }
}

/// A course review with its course, author and a red delete icon.
class _AdminReviewCard extends StatelessWidget {
  const _AdminReviewCard({required this.review, required this.onDelete});

  final Review review;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final author = review.authorHandle == null
        ? 'Anonymous'
        : '@${review.authorHandle}';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.courseCode, style: AppTextStyles.bodyStrong),
                    Text(
                      '$author, ${review.term}, ${review.instructor}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete review',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // Written feedback is optional, so say when there is none.
          if (review.text.trim().isEmpty)
            Text('No written feedback.', style: AppTextStyles.helper)
          else
            Text(review.text, style: AppTextStyles.body),
          if (review.topics.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [for (final t in review.topics) TagChip(t.label)],
            ),
          ],
        ],
      ),
    );
  }
}
