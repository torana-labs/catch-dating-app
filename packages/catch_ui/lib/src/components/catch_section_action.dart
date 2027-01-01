import 'package:flutter/widgets.dart';

/// The one thing at the end of a section's title, in one size: a link that
/// opens something, a link that acts here, or a fact. What can be tapped is ink
/// and what can only be read is grey; the chevron alone says that it opens.
@immutable
class CatchSectionAction {
  /// Something the section does in place: "New", "Edit", "Refresh".
  const CatchSectionAction({required this.label, this.onPressed})
    : _kind = _SectionActionKind.acts;

  /// A link that goes to another screen: "All 14". It ends in a chevron, as a
  /// row that opens does.
  const CatchSectionAction.opens({required this.label, this.onPressed})
    : _kind = _SectionActionKind.opens;

  /// A short fact about the section, with nothing to tap: "3 before doors".
  const CatchSectionAction.fact(this.label)
    : _kind = _SectionActionKind.fact,
      onPressed = null;

  final String label;

  /// Null disables a link.
  final VoidCallback? onPressed;
  final _SectionActionKind _kind;

  /// Whether it goes to another screen.
  bool get opens => _kind == _SectionActionKind.opens;

  /// Whether it is only there to read.
  bool get isFact => _kind == _SectionActionKind.fact;
}

enum _SectionActionKind { acts, opens, fact }
