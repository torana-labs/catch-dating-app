import 'package:catch_ui/src/components/catch_failure_shown_notification.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:flutter/widgets.dart';

/// The one line a part of a page shows when it could not be loaded, with Try
/// again at its end.
///
/// A part with nothing else to show is `CatchSection.failed`, which draws this
/// row. Use the row itself above rows that are still good. It tells the app
/// frame that the failure is on screen, so the frame's own notice stays away.
class CatchFailedRow extends StatefulWidget {
  const CatchFailedRow({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    this.leading,
    this.density = CatchIndexRowSize.regular,
  });

  final String message;
  final String retryLabel;

  /// Null while there is nothing to try again.
  final VoidCallback? onRetry;

  /// Only where the rows beside it have one, such as a checklist's marks.
  final Widget? leading;
  final CatchIndexRowSize density;

  @override
  State<CatchFailedRow> createState() => _CatchFailedRowState();
}

class _CatchFailedRowState extends State<CatchFailedRow> {
  @override
  void initState() {
    super.initState();
    _tellFrame();
  }

  // A read that fails again rebuilds the row with the new failure.
  @override
  void didUpdateWidget(CatchFailedRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tellFrame();
  }

  void _tellFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) const CatchFailureShownNotification().dispatch(context);
  });

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: widget.message,
    titleMaxLines: 3,
    leading: widget.leading,
    density: widget.density,
    onTap: null,
    end: switch (widget.onRetry) {
      null => const CatchRowEnd.none(),
      final onRetry => CatchRowEnd.action(
        label: widget.retryLabel,
        onPressed: onRetry,
      ),
    },
  );
}
