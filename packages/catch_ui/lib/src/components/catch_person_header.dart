import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// Who a page is about, at its top: their picture, their name and a line about
/// them, then their own words, a note and the page's one action.
///
/// The picture stands beside the name. A page that opens with a large picture
/// hands it over as [media], and the name follows it. In a list a person is a
/// `CatchPersonRow`.
class CatchPersonHeader extends StatelessWidget {
  const CatchPersonHeader({
    super.key,
    required this.name,
    this.imageUrl,
    this.media,
    this.kicker,
    this.status,
    this.statusTone = CatchBadgeTone.neutral,
    this.line,
    this.about,
    this.note,
    this.actions = const [],
  }) : assert(
         media == null || imageUrl == null,
         'One picture: the small one or the large one.',
       );

  final String name;

  /// Their picture beside the name; null draws their initials.
  final String? imageUrl;

  /// A picture as wide as the page, over the name.
  final Widget? media;

  /// How the reader knows them: "From Tuesday’s run".
  final String? kicker;

  /// Where they stand: "Withdrawn".
  final String? status;
  final CatchBadgeTone statusTone;

  /// Facts about them: "29 · Woman · Indore". A new line starts a new fact.
  final String? line;

  /// Their own words.
  final String? about;

  /// What the reader should know, such as who sees this.
  final String? note;

  /// What the page is for, such as "Edit": one button, or two at most.
  final List<CatchButton> actions;

  @override
  Widget build(BuildContext context) {
    final media = this.media;
    final words = CatchStack(
      gap: CatchStackGap.g4,
      children: [
        if (kicker case final kicker?)
          CatchText(kicker, variant: CatchTextVariant.labelKicker),
        if (status case final status?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CatchBadge(label: status, tone: statusTone),
          ),
        Semantics(
          header: true,
          child: CatchText(name, variant: CatchTextVariant.displaySection),
        ),
        if (line case final line?)
          CatchText(
            line,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        if (media != null) ...[
          media,
          words,
        ] else
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g16,
            align: CatchStackAlign.center,
            children: [
              CatchAvatar.system(
                size: CatchAvatarSize.xl,
                name: name,
                imageUrl: imageUrl,
              ),
              Expanded(child: words),
            ],
          ),
        if (about case final about?)
          CatchText(about, variant: CatchTextVariant.bodyLead),
        if (note case final note?)
          CatchText(
            note,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (actions.isNotEmpty)
          CatchStack(
            direction: CatchStackDirection.row,
            wrap: true,
            children: actions,
          ),
      ],
    );
  }
}
