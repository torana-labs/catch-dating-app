import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:flutter/widgets.dart';

/// What did not go through on a page. The button or menu behind it may be far
/// from here, so a new failure comes into view.
class HostFailureBanner extends StatefulWidget {
  const HostFailureBanner({super.key, required this.error, this.name});

  final Object error;

  /// The guest it is about, where it does not stand over their row.
  final String? name;

  @override
  State<HostFailureBanner> createState() => _HostFailureBannerState();
}

class _HostFailureBannerState extends State<HostFailureBanner> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(HostFailureBanner oldWidget) {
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
