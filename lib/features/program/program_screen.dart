import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/state_views.dart';
import '../../data/mock_data.dart';
import '../../services/auth_service.dart';
import '../../services/course_catalog.dart';
import 'models/program_info.dart';
import 'models/program_post.dart';
import 'program_post_repository.dart';
import 'program_post_store.dart';
import 'widgets/post_card.dart';
import 'widgets/write_post_form.dart';

/// One program's page, with two tabs:
///
/// - **Usual route**: the courses most students take in each term.
///   Tapping a course opens its course page.
/// - **Posts**: what students of the program share. "Write a post" opens
///   a form in a bottom sheet. Students can edit and delete their own
///   posts.
///
/// The route and the posts come from [ProgramPostStore], which reads
/// them from Firestore; the course names come from `CourseCatalog`.
///
/// Open it with `Navigator.pushNamed(context, AppRoutes.program,
/// arguments: ProgramRef(...))`.
class ProgramScreen extends StatefulWidget {
  const ProgramScreen({super.key, required this.program});

  final ProgramRef program;

  static const routeTab = 'Usual route';
  static const postsTab = 'Posts';

  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

class _ProgramScreenState extends State<ProgramScreen> {
  String _tab = ProgramScreen.routeTab;

  @override
  void initState() {
    super.initState();
    context.read<ProgramPostStore>().start();
  }

  Future<void> _writePost() async {
    final store = context.read<ProgramPostStore>();
    final auth = context.read<AuthService>();
    final draft = await showAppBottomSheet<PostDraft>(
      context: context,
      title: 'Write a post',
      builder: (_) => const WritePostForm(),
    );
    if (draft == null || !mounted) return;
    setState(() => _tab = ProgramScreen.postsTab);
    await _run(
      () => store.add(
        programName: widget.program.name,
        topic: draft.topic,
        text: draft.text,
        term: MockData.currentTerm,
        uid: auth.uid ?? '',
        authorHandle: auth.handle,
      ),
      done: 'Your post is shared.',
      offline: 'Saved on your phone. It will be shared when you are online.',
    );
  }

  Future<void> _editPost(ProgramPost post) async {
    final store = context.read<ProgramPostStore>();
    final draft = await showAppBottomSheet<PostDraft>(
      context: context,
      title: 'Edit your post',
      builder: (_) => WritePostForm(
        initial: PostDraft(topic: post.topic, text: post.text),
      ),
    );
    if (draft == null || !mounted) return;
    await _run(
      () => store.edit(post, topic: draft.topic, text: draft.text),
      done: 'Your post is updated.',
      offline: 'Saved on your phone. It will be updated when you are online.',
    );
  }

  Future<void> _deletePost(ProgramPost post) async {
    final store = context.read<ProgramPostStore>();
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete your post?',
      message: 'It will be removed from this program page.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(
          () => store.remove(post.id),
      done: 'Post deleted.',
      offline: 'Post deleted. It syncs when online.',
    );
  }

  /// Runs a save or delete and shows how it went: [done] when the server
  /// has it, [offline] when it is waiting for a connection.
  Future<void> _run(
      Future<bool> Function() action, {
        required String done,
        required String offline,
      }) async {
    try {
      final online = await action();
      if (mounted) AppToast.show(context, online ? done : offline);
    } on ProgramPostException catch (e) {
      if (mounted) AppToast.show(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final program = widget.program;
    final store = context.watch<ProgramPostStore>();
    final posts = store.postsFor(program.name);
    final postsLabel = '${ProgramScreen.postsTab} (${posts.length})';
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: AppBackButton(),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(program.type.label, style: AppTextStyles.label),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              header: true,
              child: Text(program.name, style: AppTextStyles.courseTitle),
            ),
            const SizedBox(height: AppSpacing.lg),
            ChipFilterRow(
              options: [ProgramScreen.routeTab, postsLabel],
              selected: _tab == ProgramScreen.routeTab
                  ? ProgramScreen.routeTab
                  : postsLabel,
              onSelected: (label) => setState(() {
                _tab = label == ProgramScreen.routeTab
                    ? ProgramScreen.routeTab
                    : ProgramScreen.postsTab;
              }),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_tab == ProgramScreen.routeTab)
              ..._buildRoute(store)
            else
              ..._buildPosts(store, posts),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRoute(ProgramPostStore store) {
    if (store.programsLoading) {
      return const [LoadingList(label: 'Loading the route')];
    }
    if (store.programsError != null) {
      return [
        ErrorState(message: '${store.programsError}', onRetry: store.retry),
      ];
    }
    final terms = store.programFor(widget.program)?.route ?? const [];
    if (terms.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.route_outlined,
          title: 'No route yet',
          message: 'The usual route of this program is not added yet.',
        ),
      ];
    }
    return [
      Text(
        'What most students in this program take each term. Your own '
        'route can be different.',
        style: AppTextStyles.helper,
      ),
      const SizedBox(height: AppSpacing.md),
      for (final term in terms) ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(term.label, style: AppTextStyles.bodyStrong),
              const SizedBox(height: AppSpacing.sm),
              for (final code in term.courseCodes) _RouteCourse(code: code),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    ];
  }

  List<Widget> _buildPosts(ProgramPostStore store, List<ProgramPost> posts) {
    final uid = AuthScope.of(context).uid;
    return [
      PrimaryButton(label: 'Write a post', onPressed: _writePost),
      const SizedBox(height: AppSpacing.lg),
      if (store.postsLoading)
        const LoadingList(label: 'Loading posts')
      else if (store.postsError != null)
        ErrorState(message: '${store.postsError}', onRetry: store.retry)
      else if (posts.isEmpty)
        const EmptyState(
          icon: Icons.forum_outlined,
          title: 'No posts yet',
          message: 'Ask a question or share advice about this program.',
        )
      else
        for (final post in posts) ...[
          PostCard(
            post: post,
            // Only the author can change a post.
            onEdit: post.uid == uid ? () => _editPost(post) : null,
            onDelete: post.uid == uid ? () => _deletePost(post) : null,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
    ];
  }
}

/// A course in the usual route. Opens the course page when tapped.
class _RouteCourse extends StatelessWidget {
  const _RouteCourse({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    // Nullable: without a catalog the code is shown on its own.
    final course = context.watch<CourseCatalog?>()?.byCode(code);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.input),
      onTap: () =>
          Navigator.pushNamed(context, AppRoutes.course, arguments: code),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
        child: Row(
          children: [
            Expanded(
              child: Text(course?.fullName ?? code, style: AppTextStyles.body),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}
