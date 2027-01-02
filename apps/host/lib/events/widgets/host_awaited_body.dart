import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Stands in for a page's body while a record it can't do without is not
/// there: grey rows while it is on its way, what didn't load with Try again,
/// or that the record is gone.
class HostAwaitedBody extends StatelessWidget {
  const HostAwaitedBody({
    super.key,
    required this.error,
    required this.missing,
    required this.onRetry,
    required this.failed,
    required this.gone,
  });

  final Object? error;

  /// It was read, and it is not there.
  final bool missing;
  final VoidCallback onRetry;

  /// What didn't load, and that it is gone, as titles.
  final String failed;
  final String gone;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return CatchDataBody<void>(
      data: error != null
          ? catchDataFailed(
              context,
              error,
              failed: failed,
              errorContext: AppErrorContext.event,
              onRetry: onRetry,
            )
          : missing
          ? CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.noResults,
                title: gone,
                message: context.l10n.hostEventsMissingBody,
                actions: const [CatchErrorBackButton()],
              ),
            )
          : const CatchData.loading(),
      sample: null,
      sectionsBuilder: (_) => [
        for (final rows in const [1, 3])
          CatchSection(
            title: CatchSkeleton.sampleMetadataText,
            children: [
              for (var row = 0; row < rows; row++)
                CatchLinkRow(
                  title: CatchSkeleton.sampleRecordTitle,
                  support: CatchSkeleton.sampleDescriptionText,
                  onTap: () {},
                ),
            ],
          ),
      ],
    );
  }
}
