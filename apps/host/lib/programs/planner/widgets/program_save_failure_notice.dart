import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Why a page's Save did not go through. Save is in the bar and the page may be
/// scrolled far down, so a new failure comes into view.
class HostProgramSaveFailureNotice extends StatefulWidget {
  const HostProgramSaveFailureNotice(this.message, {super.key});

  final String message;

  @override
  State<HostProgramSaveFailureNotice> createState() =>
      _HostProgramSaveFailureNoticeState();
}

class _HostProgramSaveFailureNoticeState
    extends State<HostProgramSaveFailureNotice> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context);
    });
  }

  @override
  Widget build(BuildContext context) =>
      CatchNotice.inline(tone: CatchNoticeTone.danger, body: widget.message);
}
