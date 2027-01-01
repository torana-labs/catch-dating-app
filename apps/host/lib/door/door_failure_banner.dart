import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:flutter/widgets.dart';

/// What did not go through at the door. The button behind it may be far down
/// the list, so a new failure comes into view.
class DoorFailureBanner extends StatefulWidget {
  const DoorFailureBanner({super.key, required this.error, this.name});

  final Object error;

  /// The guest it is about, where it does not stand over their row.
  final String? name;

  @override
  State<DoorFailureBanner> createState() => _DoorFailureBannerState();
}

class _DoorFailureBannerState extends State<DoorFailureBanner> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(DoorFailureBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.error, widget.error)) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  });

  @override
  Widget build(BuildContext context) => CatchLocalizedErrorBanner(
    widget.error,
    title: widget.name,
    context: AppErrorContext.event,
  );
}
