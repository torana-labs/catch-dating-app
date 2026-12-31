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
  });

  final EventPhotosReadyNotice notice;

  /// Null while guests are being told.
  final VoidCallback? onTell;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final toldAt = notice.toldAt;
    return CatchIndexRow(
      icon: CatchIcons.send,
      title: l10n.hostPhotosReadyTitle,
      titleMaxLines: 3,
      subtitle: toldAt == null
          ? l10n.hostPhotosReadyBody
          : l10n.hostPhotosReadyTold(date: EventFormatters.shortDate(toldAt)),
      onTap: null,
      end: toldAt == null
          ? CatchRowEnd.action(
              label: l10n.hostPhotosReadySend,
              onPressed: onTell,
            )
          : const CatchRowEnd.none(),
    );
  }
}
