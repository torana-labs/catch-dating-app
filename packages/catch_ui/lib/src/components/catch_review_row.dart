import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// One review in a list: who wrote it or what it is about, the stars, every
/// word of it, and the host's reply.
class CatchReviewRow extends StatelessWidget {
  const CatchReviewRow({
    super.key,
    required this.title,
    required this.rating,
    this.comment,
    this.support,
    this.badge,
    this.reply,
    this.onTap,
    this.semanticLabel,
  });

  final String title;

  /// The stars as they read: "5 stars".
  final String rating;

  /// What they wrote, whole.
  final String? comment;

  /// A line about the review: when it was, or that they booked here.
  final String? support;
  final CatchIndexRowBadge? badge;

  /// What the host answered, with who says it: "You replied: Come again!"
  final String? reply;

  /// Opens the review, to change or answer it. Null shows it only to read.
  final VoidCallback? onTap;

  /// The full words for a screen reader, where the row shows less.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: title,
    titleMaxLines: 3,
    badge: badge,
    body: comment,
    meta: support,
    footer: switch (reply) {
      final reply? => CatchText(
        reply,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
      null => null,
    },
    semanticLabel: semanticLabel,
    onTap: onTap,
    end: CatchRowEnd.value(rating),
  );
}
