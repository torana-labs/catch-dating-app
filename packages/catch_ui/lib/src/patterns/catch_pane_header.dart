import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_action_menu.dart';
import 'package:catch_ui/src/components/catch_top_bar_back_action.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/components/catch_top_bar_scope.dart';
import 'package:catch_ui/src/components/catch_top_bar_trailing.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_workspace_header_layout.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The top bar of one pane of a list and detail layout, as data: a 56 px row
/// with one hairline under it, and back and the actions of a `CatchTopBar`.
///
/// A [kicker] is the breadcrumb before the [title] ("People / Rhea Kapoor"),
/// [count] follows the title muted (how many rows the pane holds) and [note]
/// adds a muted line after it. What decides something, such as accepting a
/// document, is a button in the pane itself, never here. It sits in a
/// [CatchWorkspaceHeader], so the headers of panes side by side share one
/// height and one hairline.
class CatchPaneHeader extends StatelessWidget {
  const CatchPaneHeader({
    super.key,
    required this.title,
    this.kicker,
    this.count,
    this.note,
    this.back,
    this.action,
    this.button,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? kicker;
  final int? count;
  final String? note;

  /// A back or close button first.
  final CatchTopBarBack? back;

  /// The quieter labelled action, before [button].
  final CatchTopBarAction? action;

  /// The pane's main action, last.
  final CatchTopBarAction? button;

  /// The icon actions, such as `CatchIconAction.toolbar`, with at most one
  /// `CatchActionMenu`, last of them.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    assert(CatchActionMenu.debugOneIn(context));
    final t = CatchTokens.of(context);
    final sizeClass = CatchRootScope.sizeClassOf(context);
    final titleStyle = CatchTextVariant.titleBar
        .style(sizeClass)
        .copyWith(color: t.ink);
    final muted = titleStyle.copyWith(
      color: t.ink2,
      fontWeight: FontWeight.w400,
    );
    final kicker = this.kicker;
    final count = this.count;
    final note = this.note;
    final back = this.back;
    // As in a phone's top bar the title gives way last: first the breadcrumb
    // goes, then the button shows its icon, then a label takes two lines.
    final trailing = CatchTopBarTrailing(
      context: context,
      leadItems: const <Widget>[],
      live: null,
      actions: actions,
      quiet: action,
      main: button,
      iconOnly:
          button?.compact == CatchTopBarActionMode.icon &&
          sizeClass == CatchWindowSize.compact,
      yields: true,
    );
    const role = CatchTextVariant.titleBar;
    final named = trailing.textWidth(
      count == null ? title : '$title $count',
      role,
    );
    final full = kicker == null
        ? named
        : trailing.textWidth('$kicker / ', role) + named;
    return CatchWorkspaceHeader(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: t.line, width: CatchStroke.hairline),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CatchLayout.topBarHeight,
          ),
          child: CatchTopBarScope(
            child: LayoutBuilder(
              builder: (context, constraints) {
                double extentOf(CatchTopBarFit fit) =>
                    trailing.rowExtent(fit, title: 0, leading: back != null);
                final fitting = trailing.fits.indexWhere(
                  (fit) => extentOf(fit) + named <= constraints.maxWidth,
                );
                final at = fitting < 0 ? trailing.fits.length - 1 : fitting;
                final room = math.max(
                  0.0,
                  constraints.maxWidth - extentOf(trailing.fits[at]),
                );
                return Row(
                  spacing: CatchTopBarTokens.controlGap,
                  children: [
                    if (back != null) CatchTopBarBackAction(back),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: room),
                            child: Semantics(
                              header: true,
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    if (kicker != null && full <= room) ...[
                                      TextSpan(text: kicker, style: muted),
                                      TextSpan(
                                        text: ' / ',
                                        style: muted.copyWith(color: t.ink3),
                                      ),
                                    ],
                                    TextSpan(text: title),
                                    if (count != null)
                                      TextSpan(text: ' $count', style: muted),
                                  ],
                                ),
                                style: titleStyle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (note != null)
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: CatchSpacing.s2,
                                ),
                                child: Text(
                                  note,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CatchTextVariant.bodyMeta
                                      .style(sizeClass)
                                      .copyWith(color: t.ink2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    ...trailing.rows[at],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
