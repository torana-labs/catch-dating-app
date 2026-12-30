import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_empty_reason_rows.dart';
import 'package:catch_ui/src/components/catch_empty_state_variant.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical successful-empty content with bounded and inline layout.
///
/// Use [CatchEmptyState.because]: the reason says what has to be there, and
/// what else is on the page decides the layout. The unnamed constructor leaves
/// both to the screen, and goes once the last screen has moved.
class CatchEmptyState extends StatelessWidget {
  const CatchEmptyState({
    super.key,
    this.icon,
    this.title,
    this.message,
    this.actions = const [],
    this.surface = false,
    this.iconVariant = CatchIconTileVariant.plain,
    this.variant = CatchEmptyStateVariant.stacked,
    this.iconSize,
    this.iconContainerSize,
    this.padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
    this.titleStyle,
    this.messageStyle,
  }) : reason = null,
       below = const [];

  /// The message of a page or pane with nothing in it.
  ///
  /// How it looks follows from what is around it, never from [reason]:
  /// - alone, it is centered with its [icon];
  /// - with something [below] it, or ways to start, it is the first thing on
  ///   the page, so it starts at the top on the same edge as what follows;
  /// - an empty section among others is not this: `CatchSection.whenEmpty`
  ///   makes it a row in that section's box.
  const CatchEmptyState.because(
    CatchEmptyReason this.reason, {
    super.key,
    required IconData this.icon,
    this.below = const [],
  }) : title = null,
       message = null,
       actions = const [],
       surface = false,
       iconVariant = CatchIconTileVariant.plain,
       variant = CatchEmptyStateVariant.stacked,
       iconSize = null,
       iconContainerSize = null,
       padding = EdgeInsets.zero,
       titleStyle = null,
       messageStyle = null;

  final CatchEmptyReason? reason;

  /// Real things to pick from under the message, such as events nearby. When
  /// there are none the message is alone, and centers.
  final List<Widget> below;

  final IconData? icon;
  final String? title;
  final String? message;
  final List<Widget> actions;
  final bool surface;
  final CatchIconTileVariant iconVariant;
  final CatchEmptyStateVariant variant;
  final double? iconSize;
  final double? iconContainerSize;
  final EdgeInsetsGeometry padding;
  final TextStyle? titleStyle;
  final TextStyle? messageStyle;

  @override
  Widget build(BuildContext context) {
    if (reason case final reason?) {
      final (:message, :action) = catchEmptyWords(reason);
      final button = action == null
          ? null
          : CatchButton(
              key: action.key,
              label: action.label,
              leading: switch (action.icon) {
                null => null,
                final icon => CatchIcon(icon),
              },
              variant: CatchButtonVariant.secondary,
              onPressed: action.onPressed,
            );

      if (below.isNotEmpty || reason is CatchEmptyWaysToStart) {
        return SizedBox(
          width: double.infinity,
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              CatchStack(
                gap: CatchStackGap.g16,
                align: CatchStackAlign.start,
                children: [
                  CatchStack(
                    gap: CatchStackGap.g8,
                    align: CatchStackAlign.start,
                    children: [
                      Semantics(
                        header: true,
                        child: CatchText(
                          reason.title,
                          // Host stays plain; the guest app speaks in the
                          // brand's voice.
                          variant:
                              CatchRootScope.registerOf(context) ==
                                  CatchRegister.quiet
                              ? CatchTextVariant.displaySm
                              : CatchTextVariant.displaySection,
                        ),
                      ),
                      if (message != null)
                        CatchText(message, tone: CatchTextTone.secondary),
                    ],
                  ),
                  ?button,
                ],
              ),
              if (reason is CatchEmptyWaysToStart)
                CatchListSection(
                  title: reason.waysTitle,
                  children: catchEmptyReasonRows(reason),
                ),
              ...below,
            ],
          ),
        );
      }

      return LayoutBuilder(
        builder: (context, constraints) {
          final content = SizedBox(
            width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CatchIconTile.empty(icon: icon!),
                  gapH12,
                  CatchText(
                    reason.title,
                    variant: CatchTextVariant.titleRow,
                    align: TextAlign.center,
                  ),
                  if (message != null) ...[
                    gapH4,
                    CatchText(
                      message,
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                      align: TextAlign.center,
                    ),
                  ],
                  if (button != null) ...[gapH16, button],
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
              // Under a search field the page body centers it in what is
              // left; this is the least room it keeps around itself there.
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: CatchSpacing.s16,
                  ),
                  child: content,
                );
        },
      );
    }
    final t = CatchTokens.of(context);
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final effectiveTitleStyle =
            titleStyle ?? CatchTextStyles.cardTitle(context);
        final effectiveMessageStyle =
            messageStyle ??
            (variant == CatchEmptyStateVariant.stacked
                ? CatchTextStyles.bodyS(context, color: t.ink2)
                : CatchTextStyles.supporting(context, color: t.ink2));
        final iconData = icon;
        final titleText = title;
        final messageText = message;
        final actionWidget = switch (actions.length) {
          0 => null,
          1 => actions.single,
          _ => Wrap(
            alignment: variant == CatchEmptyStateVariant.inline
                ? WrapAlignment.start
                : WrapAlignment.center,
            spacing: CatchSpacing.s3,
            runSpacing: CatchSpacing.s2,
            children: actions,
          ),
        };

        final child = switch (variant) {
          CatchEmptyStateVariant.stacked => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (iconData != null)
                CatchIconTile.empty(
                  icon: iconData,
                  variant: iconVariant,
                  iconSize: iconSize,
                  size: iconContainerSize,
                ),
              if (_hasText(titleText)) ...[
                if (iconData != null) gapH12,
                Text(
                  titleText!,
                  style: effectiveTitleStyle,
                  textAlign: TextAlign.center,
                ),
              ],
              if (_hasText(messageText)) ...[
                if (_hasText(titleText))
                  gapH6
                else if (iconData != null)
                  gapH12,
                Text(
                  messageText!,
                  style: effectiveMessageStyle,
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionWidget != null) ...[gapH16, actionWidget],
            ],
          ),
          CatchEmptyStateVariant.inline => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasText(titleText))
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (iconData != null) ...[
                      Icon(iconData, size: CatchIconSize.md, color: t.ink3),
                      gapW8,
                    ],
                    Expanded(
                      child: Text(titleText!, style: effectiveTitleStyle),
                    ),
                  ],
                ),
              if (_hasText(messageText)) ...[
                if (_hasText(titleText)) gapH8,
                Text(messageText!, style: effectiveMessageStyle),
              ],
              if (actionWidget != null) ...[gapH16, actionWidget],
            ],
          ),
        };

        final constrainedChild = constraints.hasBoundedWidth
            ? SizedBox(width: constraints.maxWidth, child: child)
            : child;
        if (!constraints.hasBoundedHeight) {
          // In a scroll view that holds the page open to its viewport (the
          // screen frame's or a CatchPane's), a page's sole empty state is
          // handed that minimum height and centers in it. Inside a stack or
          // section the minimum is gone, so it keeps its own height.
          return constraints.minHeight > 0 && !surface
              ? Align(child: constrainedChild)
              : constrainedChild;
        }
        return SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Align(child: constrainedChild),
          ),
        );
      },
    );

    if (!surface) {
      return Padding(padding: padding, child: content);
    }

    return CatchPaintSurface(
      padding: padding,
      borderRole: CatchBorderRole.separator,
      child: content,
    );
  }
}

bool _hasText(String? value) => value != null && value.isNotEmpty;
