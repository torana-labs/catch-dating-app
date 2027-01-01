import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_host_photos.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Tells everyone who came that the photos are ready, or says when they were
/// told.
class HostPhotosReadyRow extends StatelessWidget {
  const HostPhotosReadyRow({
    super.key,
    required this.notice,
    required this.onTell,
    this.telling = false,
  });

  final EventPhotosReadyNotice notice;

  final VoidCallback onTell;

  /// Guests are being told.
  final bool telling;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final toldAt = notice.toldAt;
    if (toldAt != null) {
      return CatchFactRow(
        label: l10n.hostPhotosReadyTold(
          date: EventFormatters.shortDate(toldAt),
        ),
        value: null,
      );
    }
    return CatchTaskRow.action(
      title: l10n.hostPhotosReadyTitle,
      support: l10n.hostPhotosReadyBody,
      action: CatchRowEndAction(
        label: l10n.hostPhotosReadySend,
        busy: telling,
        onPressed: onTell,
      ),
    );
  }
}
