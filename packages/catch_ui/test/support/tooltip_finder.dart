import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [CommonFinders.byTooltip] for widgets built with material_ui.
///
/// Flutter 3.50's finder recognises only the SDK's own Material `Tooltip`
/// class, so a material_ui `Tooltip` that excludes itself from semantics (as
/// Catch's icon controls do) is never found. This keeps the finder's rules: a
/// tooltip that excludes semantics, or has no message, matches on its
/// `Tooltip`; every other tooltip matches on the `RawTooltip` it builds.
/// Remove once flutter_test's finder understands material_ui.
Finder findByTooltip(Pattern message, {bool skipOffstage = true}) {
  bool matches(String? text) =>
      message is RegExp ? message.hasMatch(text ?? '') : text == message;
  return find.byWidgetPredicate((widget) {
    if (widget is Tooltip) {
      final text = widget.message ?? widget.richMessage?.toPlainText() ?? '';
      if ((widget.excludeFromSemantics ?? false) || text.isEmpty) {
        return matches(text);
      }
    }
    return widget is RawTooltip && matches(widget.semanticsTooltip);
  }, skipOffstage: skipOffstage);
}
