// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The ring at the end of one answer: hollow, or thick and ink once chosen.
BoxDecoration catchChoiceRingDecoration(
  CatchTokens t, {
  required bool chosen,
}) => BoxDecoration(
  shape: BoxShape.circle,
  color: t.nested,
  border: chosen
      ? Border.all(
          color: t.ink,
          width: CatchComponentLayout.choiceTileSelectedRingWidth,
        )
      : Border.all(color: t.fieldLine, width: CatchStroke.control),
);
