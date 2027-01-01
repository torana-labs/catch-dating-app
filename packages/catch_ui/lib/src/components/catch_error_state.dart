import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_error_state_mode.dart';
import 'package:catch_ui/src/components/catch_shown_failure.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical error content with full-region, inline and compact placement.
/// While it is on screen, the app's frame does not add that something didn't
/// load.
class CatchErrorState extends StatefulWidget {
  const CatchErrorState({
    super.key,
    required this.title,
    required this.message,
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
  final String message;

  /// Defaults to [CatchIcons.error].
  final IconData? icon;
  final VoidCallback? onRetry;

  /// Caller-resolved label, required when [onRetry] is supplied.
  final String? retryLabel;
  final List<Widget> actions;

  /// Content below the actions, such as a debug-only diagnostic disclosure.
  final Widget? footer;
  final CatchErrorStateMode mode;

  @override
  State<CatchErrorState> createState() => _CatchErrorStateState();
}

class _CatchErrorStateState extends State<CatchErrorState>
    with CatchShownFailure {
  @override
  bool get showsFailure => true;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final isCompact = widget.mode == CatchErrorStateMode.compact;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CatchIconTile.error(
          icon: widget.icon ?? CatchIcons.error,
          size: isCompact ? 48 : 64,
          iconSize: isCompact ? 24 : 30,
        ),
        SizedBox(height: isCompact ? CatchSpacing.s3 : CatchSpacing.s4),
        Text(
          widget.title,
          style: isCompact
              ? CatchTextStyles.cardTitle(context)
              : CatchTextStyles.titleL(context),
          textAlign: TextAlign.center,
        ),
        gapH8,
        Text(
          widget.message,
          style: CatchTextStyles.bodyInput(context, color: t.ink2),
          textAlign: TextAlign.center,
          // Cap message lines because unhandled exceptions can serialize stack
          // traces into `error.toString()` and otherwise consume the viewport.
          maxLines: isCompact ? 4 : 8,
          overflow: TextOverflow.ellipsis,
        ),
        if (widget.onRetry != null || widget.actions.isNotEmpty) ...[
          SizedBox(height: isCompact ? CatchSpacing.s3 : CatchSpacing.s4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: CatchSpacing.s3,
            runSpacing: CatchSpacing.s2,
            children: [
              if (widget.onRetry != null)
                CatchButton(
                  label: widget.retryLabel!,
                  onPressed: widget.onRetry,
                  size: isCompact ? CatchButtonSize.md : CatchButtonSize.lg,
                  leading: Icon(CatchIcons.refresh),
                ),
              ...widget.actions,
            ],
          ),
        ],
        if (widget.footer case final footer?) ...[
          SizedBox(height: isCompact ? CatchSpacing.s3 : CatchSpacing.s4),
          footer,
        ],
      ],
    );

    if (widget.mode == CatchErrorStateMode.inline ||
        widget.mode == CatchErrorStateMode.compact) {
      // Error content inherits containment from its section. A state change
      // must not introduce a second card, fill, or outline around the same
      // content module.
      return Padding(
        padding: EdgeInsets.all(isCompact ? CatchSpacing.s4 : CatchSpacing.s5),
        child: content,
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(CatchSpacing.s5),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: content,
        ),
      ),
    );
  }
}
