import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// Draws a [CatchEmptyReason]; `CatchEmptyState.because` and `CatchSection`
/// place it.
///
/// On its own page a first visit starts at the top, in line with what will
/// be there, and leads with what to do. Everything else is one message, so it
/// sits in the middle of the room it is given. In a section it is one row in
/// the section's box, with the action at its end.
class CatchEmptyReasonLayout extends StatelessWidget {
  const CatchEmptyReasonLayout.page({super.key, required this.reason})
    : _section = false;

  const CatchEmptyReasonLayout.section({super.key, required this.reason})
    : _section = true;

  final CatchEmptyReason reason;
  final bool _section;

  /// The rows a section shows for [reason], in place of the ones it has not
  /// got.
  static List<Widget> rowsFor(CatchEmptyReason reason) => switch (reason) {
    CatchEmptyWaysToStart(:final first, :final second, :final others) => [
      for (final way in [first, second, ...others]) _way(way),
    ],
    CatchEmptyFirstUse(:final title, :final message, :final action) ||
    CatchEmptyNeedsFirst(
      :final title,
      :final message,
      :final action,
    ) => [_row(title, message, action)],
    CatchEmptyNoMatch(:final title, :final message, :final clear) => [
      _row(title, message, clear),
    ],
    CatchEmptyLocked(:final title, :final message, :final action) => [
      _row(title, message, action),
    ],
    CatchEmptyGone(:final title, :final message, :final back) => [
      _row(title, message, back),
    ],
    CatchEmptyAllClear(:final title, :final message) => [
      _row(title, message, null, icon: CatchIcons.success),
    ],
    CatchEmptyFillsItself(:final title, :final message) => [
      _row(title, message, null),
    ],
    CatchEmptyPickOne(:final title) => [_row(title, null, null)],
  };

  static Widget _row(
    String title,
    String? message,
    CatchEmptyAction? action, {
    IconData? icon,
  }) => CatchIndexRow(
    title: title,
    titleMaxLines: 3,
    subtitle: message,
    icon: icon,
    onTap: null,
    end: action == null
        ? const CatchRowEnd.none()
        : CatchRowEnd.action(
            key: action.key,
            label: action.label,
            onPressed: action.onPressed,
          ),
  );

  static Widget _way(CatchEmptyWay way) => CatchIndexRow(
    key: way.key,
    icon: way.icon,
    title: way.title,
    titleMaxLines: 2,
    subtitle: way.message,
    density: CatchIndexRowSize.roomy,
    onTap: way.onTap,
    end: const CatchRowEnd.opens(),
  );

  @override
  Widget build(BuildContext context) {
    final reason = this.reason;
    if (_section) return CatchListSection(children: rowsFor(reason));
    return switch (reason) {
      CatchEmptyFirstUse(
        :final title,
        :final message,
        :final action,
        :final more,
      ) =>
        _start([
          CatchStack(
            gap: CatchStackGap.g16,
            children: [
              _lead(context, title, message),
              _button(action, fullWidth: true),
            ],
          ),
          ...more,
        ]),
      CatchEmptyWaysToStart(:final title, :final message, :final waysTitle) =>
        _start([
          _lead(context, title, message),
          CatchListSection(title: waysTitle, children: rowsFor(reason)),
        ]),
      CatchEmptyNoMatch(:final title, :final message, :final clear) => _start([
        CatchListSection(children: [_row(title, message, clear)]),
      ]),
      CatchEmptyFillsItself(:final title, :final message, :final icon) =>
        _middle(icon: icon, title: title, message: message),
      CatchEmptyNeedsFirst(
        :final title,
        :final message,
        :final icon,
        :final action,
      ) =>
        _middle(icon: icon, title: title, message: message, action: action),
      CatchEmptyAllClear(:final title, :final message) => _middle(
        icon: CatchIcons.success,
        title: title,
        message: message,
      ),
      CatchEmptyLocked(:final title, :final message, :final action) => _middle(
        icon: CatchIcons.locked,
        title: title,
        message: message,
        action: action,
      ),
      CatchEmptyGone(:final title, :final message, :final icon, :final back) =>
        _middle(
          icon: icon,
          title: title,
          message: message,
          action: back,
          quiet: true,
        ),
      CatchEmptyPickOne(:final title, :final icon) => _middle(
        icon: icon,
        title: title,
      ),
    };
  }

  /// A first visit: at the top, on the page's own edge.
  static Widget _start(List<Widget> children) => Align(
    alignment: AlignmentDirectional.topStart,
    heightFactor: 1,
    child: SizedBox(
      width: double.infinity,
      child: CatchStack(gap: CatchStackGap.section, children: children),
    ),
  );

  static Widget _lead(BuildContext context, String title, String? message) =>
      CatchStack(
        gap: CatchStackGap.g8,
        children: [
          Semantics(
            header: true,
            child: CatchText(
              title,
              // Host stays plain; the guest app speaks in the brand's voice.
              variant: CatchRootScope.registerOf(context) == CatchRegister.quiet
                  ? CatchTextVariant.displaySm
                  : CatchTextVariant.displaySection,
            ),
          ),
          if (message != null)
            CatchText(message, tone: CatchTextTone.secondary),
        ],
      );

  static Widget _button(
    CatchEmptyAction action, {
    bool fullWidth = false,
    bool quiet = false,
  }) => CatchButton(
    key: action.key,
    label: action.label,
    leading: switch (action.icon) {
      null => null,
      final icon => CatchIcon(icon),
    },
    variant: quiet ? CatchButtonVariant.secondary : CatchButtonVariant.primary,
    fullWidth: fullWidth,
    onPressed: action.onPressed,
  );

  /// One message, in the middle of the room it is given.
  static Widget _middle({
    required String title,
    IconData? icon,
    String? message,
    CatchEmptyAction? action,
    bool quiet = false,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final content = SizedBox(
        width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                CatchIconTile.empty(icon: icon),
                const SizedBox(height: CatchSpacing.s3),
              ],
              CatchText(
                title,
                variant: CatchTextVariant.titleRow,
                align: TextAlign.center,
              ),
              if (message != null) ...[
                const SizedBox(height: CatchSpacing.s1),
                CatchText(
                  message,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                  align: TextAlign.center,
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: CatchSpacing.s4),
                _button(action, quiet: quiet),
              ],
            ],
          ),
        ),
      );
      if (constraints.hasBoundedHeight) {
        // Short room, such as a split pane at large text, scrolls.
        return SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: content),
          ),
        );
      }
      return constraints.minHeight > 0
          ? Center(child: content)
          // Under other things in a stack there is no middle to sit in, so
          // it takes the room of a message instead of clinging to the top.
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s16),
              child: content,
            );
    },
  );
}
