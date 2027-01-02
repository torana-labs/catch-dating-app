import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// One review in a list: whose it is or what it is about, the stars, the words
/// and the organizer's reply under them.
///
/// The stars are words, such as "5 stars": no Catch font has a star. They end
/// the first line, before the chevron when the review opens.
class CatchReviewRow extends StatelessWidget {
  const CatchReviewRow({
    super.key,
    required this.title,
    required this.stars,
    required this.onTap,
    this.support,
    this.badge,
    this.body,
    this.date,
    this.reply,
    this.semanticLabel,
  });

  /// The reviewer, or the event in a list of someone's own reviews.
  final String title;

  /// "5 stars".
  final String stars;

  /// Edits or answers the review; null shows it only to read.
  final VoidCallback? onTap;

  /// Under the title: when and where the event was.
  final String? support;

  /// Whether the reviewer booked here.
  final CatchIndexRowBadge? badge;

  /// What they wrote, never cut.
  final String? body;

  /// When they wrote it, under the words.
  final String? date;

  /// The organizer's answer as a sentence: "Mira replied: See you Sunday".
  final String? reply;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 2,
    badge: badge,
    subtitle: support,
    body: body,
    meta: date,
    footer: switch (reply) {
      final reply? => CatchText(
        reply,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      null => null,
    },
    density: CatchIndexRowSize.roomy,
    end: CatchRowEnd.value(stars),
    semanticLabel: semanticLabel,
    onTap: onTap,
  );
}
