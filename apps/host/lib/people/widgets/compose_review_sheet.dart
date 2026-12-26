import 'package:catch_events/domain/event_update_review.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The last look before a message goes out: who gets it and its exact words,
/// as the server will send them. Pops true when the host sends it. A message
/// that cannot go says why and offers nothing to press.
class HostComposeReviewSheet extends StatelessWidget {
  const HostComposeReviewSheet({super.key, required this.review});

  final EventUpdateReview review;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final refused = review.status == EventUpdateStatus.refused;
    return CatchSheet.standard(
      title: refused ? review.headline : l10n.hostPeopleComposeReviewTitle,
      subtitle: refused ? null : review.headline,
      footer: refused
          ? null
          : CatchButton.sheet(
              key: const ValueKey<String>('host-compose-review-send'),
              label: l10n.hostPeopleComposeSend(count: review.recipientCount),
              role: CatchButtonEmphasis.commit,
              onPressed: () => Navigator.of(context).pop(true),
            ),
      child: CatchStack(
        children: [for (final line in review.lines) CatchText(line)],
      ),
    );
  }
}
