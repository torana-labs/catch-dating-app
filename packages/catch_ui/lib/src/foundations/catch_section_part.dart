import 'package:flutter/widgets.dart';

/// What a part of a `CatchSection` is to the parts around it.
enum CatchSectionPartVariant {
  /// One thing of the list, in the section's box, with a line to the next.
  row,

  /// A control with its own outline: no line beside it and no second box.
  field,

  /// A paragraph: it introduces or explains the rows, it isn't one of them.
  text,

  /// Why the row under it failed. The section keeps the two together.
  notice;

  /// What [part] says of itself; a part that says nothing is a [row].
  static CatchSectionPartVariant of(Widget part) =>
      part is CatchSectionPart ? part.sectionRole : row;
}

/// A piece that is more to a section than a plain row, and says so itself, so
/// no parent asks which piece it holds.
abstract interface class CatchSectionPart implements Widget {
  CatchSectionPartVariant get sectionRole;
}

/// A field that is a label over its own box, whatever it holds.
mixin CatchOutlinedField on Widget implements CatchSectionPart {
  @override
  CatchSectionPartVariant get sectionRole => CatchSectionPartVariant.field;
}
