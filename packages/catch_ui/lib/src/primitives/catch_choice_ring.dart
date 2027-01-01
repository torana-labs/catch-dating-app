// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The ring at the end of one answer: hollow, or thick and ink once chosen.
class CatchChoiceRing extends StatelessWidget {
  const CatchChoiceRing({super.key, required this.chosen});

  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return SizedBox.square(
      dimension: CatchIconSize.row,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: t.nested,
          border: chosen
              ? Border.all(
                  color: t.ink,
                  width: CatchComponentLayout.choiceTileSelectedRingWidth,
                )
              : Border.all(color: t.fieldLine, width: CatchStroke.control),
        ),
      ),
    );
  }
}
