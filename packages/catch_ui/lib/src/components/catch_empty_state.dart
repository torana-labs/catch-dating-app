import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_empty_state_variant.dart';
import 'package:catch_ui/src/components/catch_state_layout.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:material_ui/material_ui.dart';

/// What a page or a section says when there is nothing in it: one sentence and
/// one action that leads somewhere. It looks like an error state, with its icon
/// in grey.
class CatchEmptyState extends StatelessWidget {
  const CatchEmptyState({
    super.key,
    this.icon,
    this.title,
    this.message,
    this.actions = const [],
    this.surface = false,
    this.variant = CatchEmptyStateVariant.stacked,
    this.padding = const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
  });

  final IconData? icon;
  final String? title;
  final String? message;
  final List<Widget> actions;
  final bool surface;
  final CatchEmptyStateVariant variant;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final iconData = icon;
        final titleText = title;
        final messageText = message;
        final child = switch (variant) {
          CatchEmptyStateVariant.stacked => Center(
            heightFactor: 1,
            child: CatchStateLayout(
              icon: iconData,
              failed: false,
              title: titleText,
              message: messageText,
              actions: actions,
            ),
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
                      child: Text(
                        titleText!,
                        style: CatchTextStyles.cardTitle(context),
                      ),
                    ),
                  ],
                ),
              if (_hasText(messageText)) ...[
                if (_hasText(titleText)) gapH8,
                Text(
                  messageText!,
                  style: CatchTextStyles.supporting(context, color: t.ink2),
                ),
              ],
              if (actions.isNotEmpty) ...[
                gapH16,
                Wrap(
                  spacing: CatchSpacing.s3,
                  runSpacing: CatchSpacing.s2,
                  children: actions,
                ),
              ],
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
