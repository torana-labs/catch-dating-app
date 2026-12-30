// catch_ui: internal
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The message that is alone on a page, in the middle of the room it has.
///
/// An empty page, a page that failed and a page that says where something
/// stands all draw this, so a page never changes shape between them.
class CatchMessageLayout extends StatelessWidget {
  const CatchMessageLayout({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.messageMaxLines,
    this.actions = const [],
    this.footer,
  });

  /// Null while work is under way: the spinner stands where it would.
  final IconData? icon;
  final String title;
  final String? message;
  final int? messageMaxLines;
  final List<Widget> actions;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final content = SizedBox(
        width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              switch (icon) {
                null => const CatchLoadingIndicator(),
                final icon => CatchIconTile.empty(icon: icon),
              },
              gapH12,
              CatchText(
                title,
                variant: CatchTextVariant.titleRow,
                align: TextAlign.center,
              ),
              if (message case final message? when message.isNotEmpty) ...[
                gapH4,
                CatchText(
                  message,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                  align: TextAlign.center,
                  maxLines: messageMaxLines,
                ),
              ],
              if (actions.isNotEmpty) ...[
                gapH16,
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: CatchSpacing.s3,
                  runSpacing: CatchSpacing.s2,
                  children: actions,
                ),
              ],
              if (footer case final footer?) ...[gapH16, footer],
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
          // Under a search field the page body centers it in what is left;
          // this is the least room it keeps around itself there.
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s16),
              child: content,
            );
    },
  );
}
