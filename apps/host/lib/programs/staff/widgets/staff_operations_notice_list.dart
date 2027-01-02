import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/parts/staff_outbox_notice.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What keeps a staff page from being plainly live, and what to do about it.
@immutable
class StaffNotices {
  const StaffNotices({
    required this.outbox,
    required this.busy,
    required this.onSync,
    required this.onReview,
    this.savedAt,
    this.errorMessage,
    this.onSaveCopy,
  });

  /// When the shown view was saved on this phone, while offline.
  final DateTime? savedAt;
  final ProgramOperationOutboxSummary outbox;
  final bool busy;
  final String? errorMessage;
  final VoidCallback onSync;
  final VoidCallback onReview;
  final VoidCallback? onSaveCopy;
}

/// The notices over a staff screen's buttons when it is not plainly live: the
/// saved copy it shows offline, the work this phone has not sent, and the
/// last send or journal failure.
class StaffOperationsNoticeList extends StatelessWidget {
  const StaffOperationsNoticeList(this.notices, {super.key});

  final StaffNotices notices;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      children: [
        if (notices.savedAt case final saved?)
          StaffSnapshotNotice(savedAt: saved),
        if (notices.outbox.entries.isNotEmpty)
          StaffOutboxNotice(
            outbox: notices.outbox,
            busy: notices.busy,
            onSync: notices.onSync,
            onReview: notices.onReview,
          ),
        if (notices.errorMessage case final message?)
          StaffOutboxErrorNotice(
            message: message,
            onRetry: notices.onSync,
            onSaveCopy: notices.onSaveCopy,
          ),
      ],
    );
  }
}
