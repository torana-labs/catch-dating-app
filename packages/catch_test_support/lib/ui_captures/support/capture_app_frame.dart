import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/app_offline_status.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Draws a capture as the app is while the phone is offline.
final captureOfflineProvider = Provider<bool>((_) => false);

/// What the app root (`AppRouterRoot`) draws around every screen: the notices,
/// and the band that says some of a screen did not load when the screen itself
/// does not. The provider scope needs a [FailedReadRecorder] for the band.
class CaptureAppFrame extends ConsumerWidget {
  const CaptureAppFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isIncomplete = ref.watch(frameSaysIncompleteProvider);
    return CatchNoticeOverlay(
      child: CatchBannerStatusScope(
        statuses: [
          if (ref.watch(captureOfflineProvider))
            appOfflineStatus(context.l10n)
          else if (isIncomplete)
            CatchBannerStatus(
              id: 'load.incomplete',
              label: context.l10n.sharedIncompleteTitle,
              action: CatchNoticeAction(
                label: context.l10n.sharedActionTryAgain,
                onPressed: ref.read(unexplainedFailuresProvider.notifier).retry,
              ),
            ),
        ],
        child: child,
      ),
    );
  }
}
