import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../services/auth_service.dart';
import '../../services/review_repository.dart';
import 'models/my_review.dart';
import 'widgets/my_review_card.dart';

/// The review actions My Profile and My Courses share, so both show the
/// same screens, questions and messages.
abstract final class ReviewActions {
  /// Opens Write Review. With [courseCode], that course is picked (or its
  /// review opens when there is one already).
  static Future<void> write(BuildContext context, {String? courseCode}) async {
    final review = await Navigator.pushNamed<MyReview>(
      context,
      AppRoutes.writeReview,
      arguments: courseCode,
    );
    if (review == null || !context.mounted) return;
    AppToast.show(
      context,
      review.edited == null
          ? 'Review submitted successfully.'
          : 'Review changes saved successfully.',
    );
  }

  static Future<void> edit(BuildContext context, MyReview review) async {
    final updated = await Navigator.pushNamed<MyReview>(
      context,
      AppRoutes.writeReview,
      arguments: review,
    );
    if (updated == null || !context.mounted) return;
    AppToast.show(context, 'Review changes saved successfully.');
  }

  /// Asks first, then deletes [review] through the [ReviewRepository].
  /// The lists showing it update by themselves.
  static Future<void> delete(BuildContext context, MyReview review) async {
    final repository = context.read<ReviewRepository>();
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete Review?',
      message:
          'This action is permanent and cannot be undone. Your course '
          'ratings and feedback will be removed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final bool sent;
    try {
      sent = await repository.deleteReview(review.id);
    } on ReviewException catch (e) {
      if (context.mounted) AppToast.show(context, e.message, isError: true);
      return;
    }
    if (!context.mounted) return;
    AppToast.show(context, sent ? 'Review deleted.' : offlineDeleteMessage);
  }

  static const offlineDeleteMessage =
      'No connection. The review is removed on this phone and will be '
      'deleted online when you are back online.';

  /// Shows [review] open in a sheet, with Edit and Delete.
  static Future<void> open(BuildContext context, MyReview review) async {
    final handle = AuthScope.of(context).handle;
    final choice = await showAppBottomSheet<_SheetChoice>(
      context: context,
      title: 'My review of ${review.courseCode}',
      builder: (sheet) => MyReviewCard(
        review: review,
        handle: handle,
        initiallyExpanded: true,
        onEdit: () => Navigator.pop(sheet, _SheetChoice.edit),
        onDelete: () => Navigator.pop(sheet, _SheetChoice.delete),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case _SheetChoice.edit:
        await edit(context, review);
      case _SheetChoice.delete:
        await delete(context, review);
      case null:
        break;
    }
  }
}

enum _SheetChoice { edit, delete }
