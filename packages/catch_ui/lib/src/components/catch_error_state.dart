import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_error_state_mode.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_message_layout.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:flutter/widgets.dart';

/// What a page, or one part of it, says when it could not load.
///
/// It follows the same rule as an empty state: what is around it decides how
/// it looks. A page that failed ([CatchErrorStateMode.fullScreen]) has the
/// shape of an empty page. A part of a page that failed is one row in that
/// part's box, with the retry at its end, so the rest of the page stays put.
///
/// [title] names what could not load: "We couldn’t load your chats".
class CatchErrorState extends StatelessWidget {
  const CatchErrorState({
    super.key,
    required this.title,
    this.message,
    this.icon,
    this.onRetry,
    this.retryLabel,
    this.actions = const [],
    this.footer,
    this.mode = CatchErrorStateMode.fullScreen,
  }) : assert(
         onRetry == null || retryLabel != null,
         'CatchErrorState requires retryLabel when onRetry is provided.',
       );

  final String title;

  /// What to do about it, when [title] and the retry do not already say it.
  final String? message;

  /// The icon of a page that failed. Defaults to [CatchIcons.offline].
  final IconData? icon;
  final VoidCallback? onRetry;

  /// Caller-resolved label, required when [onRetry] is supplied.
  final String? retryLabel;
  final List<Widget> actions;

  /// Content below the actions, such as a debug-only diagnostic disclosure.
  final Widget? footer;
  final CatchErrorStateMode mode;

  @override
  Widget build(BuildContext context) {
    // Unhandled exceptions can serialize stack traces into their text, which
    // would otherwise take over the page.
    const maxLines = 8;
    if (mode == CatchErrorStateMode.fullScreen) {
      return CatchMessageLayout(
        icon: icon ?? CatchIcons.offline,
        title: title,
        message: message,
        messageMaxLines: maxLines,
        actions: [
          if (onRetry != null)
            CatchButton(
              label: retryLabel!,
              variant: CatchButtonVariant.secondary,
              onPressed: onRetry,
            ),
          ...actions,
        ],
        footer: footer,
      );
    }
    final retryFits =
        (retryLabel?.length ?? 0) <= CatchRowEndAction.maxLabelLength;
    final below = [
      if (onRetry != null && !retryFits)
        CatchButton(
          label: retryLabel!,
          variant: CatchButtonVariant.secondary,
          size: CatchButtonSize.sm,
          onPressed: onRetry,
        ),
      ...actions,
    ];
    return CatchListSection(
      footer: below.isEmpty && footer == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: CatchSpacing.s2,
              children: [
                if (below.isNotEmpty)
                  Wrap(
                    spacing: CatchSpacing.s3,
                    runSpacing: CatchSpacing.s2,
                    children: below,
                  ),
                ?footer,
              ],
            ),
      children: [
        CatchIndexRow(
          title: title,
          titleMaxLines: 3,
          subtitle: message,
          onTap: null,
          end: onRetry != null && retryFits
              ? CatchRowEnd.action(label: retryLabel!, onPressed: onRetry!)
              : const CatchRowEnd.none(),
        ),
      ],
    );
  }
}
