import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A guest review for the host: the reviewer (or "A guest" when anonymous), the
/// stars, what they wrote, whether they booked on Catch, and the organizer's
/// own [reply].
class HostEventReviewRow extends StatelessWidget {
  const HostEventReviewRow({
    super.key,
    required this.name,
    required this.rating,
    required this.comment,
    this.anonymous = false,
    this.bookedOnCatch = false,
    this.reply,
    this.onTap,
  });

  final String name;

  /// Stars out of five.
  final int rating;
  final String comment;
  final bool anonymous;
  final bool bookedOnCatch;

  /// What the organizer answered; null while nobody has.
  final String? reply;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stars = rating.clamp(0, 5);
    final text = comment.trim();
    final title = anonymous ? l10n.hostEventReportReviewAnonymous : name;
    return CatchReviewRow(
      title: title,
      stars: l10n.eventPageReviewStars(rating: stars),
      badge: bookedOnCatch
          ? CatchIndexRowBadge(
              label: l10n.eventPageReviewVerified(brand: Brand.name),
              tone: CatchBadgeTone.success,
            )
          : null,
      body: text.isEmpty ? null : text,
      reply: switch (reply?.trim()) {
        null || '' => null,
        final reply => l10n.hostEventReviewsYourReply(reply: reply),
      },
      semanticLabel: l10n.hostEventReportReviewSemantics(
        name: title,
        rating: stars,
      ),
      onTap: onTap,
    );
  }
}
