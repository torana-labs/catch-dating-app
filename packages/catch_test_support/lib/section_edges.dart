import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The most a card or sheet puts between its own edge and what it holds.
const _widestMargin = CatchSpacing.s6;

/// The sections on screen that do not start where their page, sheet or card
/// starts its content, one line each.
///
/// The page and the sheet set the side margin, and a section adds none. A
/// section further in than that has a margin of its own on top, and one
/// further out has lost its page's. For phone widths, where a page has one
/// column. What an opened field holds lines up with that field instead.
List<String> sectionsOffTheirEdge(WidgetTester tester) {
  final found = <String>{};
  for (final element in find.byType(CatchSection).evaluate()) {
    Element? holder;
    var inField = false;
    element.visitAncestorElements((above) {
      if (above.widget is CatchField) inField = true;
      if (above.widget is CatchSheet || above.widget is CatchSurface) {
        holder = above;
      }
      return !inField && holder == null;
    });
    if (inField) continue;
    final left = _leftOf(element);
    final edge = holder == null ? 0.0 : _leftOf(holder!);
    if (left == null || edge == null) continue;
    // The next page of a pager waits beside the screen.
    if (left < 0 || left >= tester.view.physicalSize.width) continue;
    final margin = left - edge;
    final onPage = holder == null;
    if (margin <= (onPage ? CatchSpacing.screenPx : _widestMargin) + 0.5 &&
        (!onPage || margin >= CatchSpacing.s4 - 0.5)) {
      continue;
    }
    final title = (element.widget as CatchSection).title ?? 'no title';
    final where = onPage ? 'screen' : '${holder!.widget.runtimeType}';
    found.add(
      'section "$title" starts ${margin.round()} px into the $where; '
      'the page or sheet sets the margin, a section adds none',
    );
  }
  return found.toList();
}

double? _leftOf(Element element) {
  final box = element.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero).dx;
}
