import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/sync_status.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Puts a strip above [child] while the app shows saved data, so the
/// student knows it may be out of date. `lib/app.dart` wraps every
/// screen in it.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  static const message =
      "You're offline. Showing saved data, which may be out of date.";

  @override
  Widget build(BuildContext context) {
    final offline = context.watch<SyncStatus>().offline;
    // [child] keeps its place in the tree, so the open screen and what
    // is typed in it survive the banner coming and going.
    return Column(
      children: [
        if (offline)
          const _Strip(key: ValueKey('offline'))
        else
          const SizedBox.shrink(key: ValueKey('online')),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            // The strip already covers the status bar area.
            removeTop: offline,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.tagBackground,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 20,
                  color: AppColors.tagText,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    OfflineBanner.message,
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.tagText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
