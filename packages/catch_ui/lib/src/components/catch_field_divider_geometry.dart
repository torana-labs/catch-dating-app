import 'package:flutter/widgets.dart';

/// Numeric text-lane geometry exposed by direct field rows to their section.
///
/// A row without this contract retains the section's existing adapter fallback.
/// Implementations report only the leading inset; the section owns its outer
/// gutter, separator role, and placement.
abstract interface class CatchFieldDividerGeometry {
  double get fieldDividerLeadingInset;

  /// True when the row draws its own boundary, such as an outlined text box.
  /// Sections then leave out the separators on either side of it.
  bool get suppressesFieldDividers;
}

/// A field that is a label over its own box, whatever it holds. A section draws
/// no line and no second box around one.
mixin CatchOutlinedField on Widget implements CatchFieldDividerGeometry {
  @override
  bool get suppressesFieldDividers => true;

  @override
  double get fieldDividerLeadingInset => 0;
}
