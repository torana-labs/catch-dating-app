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
/// The picture stands beside the name. A page that opens with a large [photo]
/// hands it over, and the name follows it. In a list a person is a
/// `CatchPersonRow`.
class CatchPersonHeader extends StatelessWidget {
  const CatchPersonHeader({
    super.key,
    required this.name,
    this.imageUrl,
    this.photo,
    this.kicker,
    this.badge,
    this.line,
    this.about,
    this.note,
    this.action,
  }) : assert(
         photo == null || imageUrl == null,
         'One picture: the small one or the large one.',
       );

  final String name;

  /// Their picture beside the name; null draws their initials.
  final String? imageUrl;

  /// A picture as wide as the page, over the name.
  final Widget? photo;

  /// How the reader knows them: "From Tuesday’s run".
  final String? kicker;

  /// Where they stand: "Withdrawn".
  final CatchBadge? badge;

  /// Facts about them: "29 · Woman · Indore". A new line starts a new fact.
  final String? line;

  /// Their own words.
  final String? about;

  /// What the reader should know, such as who sees this.
  final String? note;
  final CatchButton? action;

  @override
  Widget build(BuildContext context) {
    final photo = this.photo;
    final words = CatchStack(
      gap: CatchStackGap.g4,
      children: [
        if (kicker case final kicker?)
          CatchText(kicker, variant: CatchTextVariant.labelKicker),
        if (badge case final badge?)
          Align(alignment: AlignmentDirectional.centerStart, child: badge),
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
        if (photo != null) ...[
          photo,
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
        if (action case final action?)
          Align(alignment: AlignmentDirectional.centerStart, child: action),
      ],
    );
  }
}
