import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One booked guest nobody checked in, as a list row with Came and
/// Didn't come. It draws nothing of its own.
class HostEventCloseOutRow extends StatelessWidget {
  const HostEventCloseOutRow({
    super.key,
    required this.attendee,
    required this.came,
    required this.onMark,
  });

  final EventAttendee attendee;

  /// True once marked as come, false once marked as not, null before.
  final bool? came;

  /// Marks them as come (true) or not; null locks the answer.
  final ValueChanged<bool>? onMark;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final came = this.came;
    final onMark = this.onMark;
    return CatchIndexRow(
      title: attendee.displayName,
      subtitle: l10n.hostEventsCloseOutRowNote,
      leading: CatchAvatar(
        size: GeneratedCatchSizeTokens.avatarMd,
        name: attendee.displayName,
      ),
      density: CatchIndexRowSize.compact,
      onTap: null,
      end: CatchRowEnd.answer(
        options: [
          CatchOption(value: true, label: l10n.hostEventsCloseOutCame),
          CatchOption(value: false, label: l10n.hostEventsCloseOutNoShow),
        ],
        value: came,
        onChanged: onMark,
        // A mark stays when its save fails, so pressing it again tries again.
        onGivenPressed: came == null || onMark == null
            ? null
            : () => onMark(came),
      ),
    );
  }
}
