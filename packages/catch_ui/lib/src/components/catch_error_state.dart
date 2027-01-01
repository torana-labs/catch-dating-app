import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_error_state_mode.dart';
import 'package:catch_ui/src/components/catch_shown_failure.dart';
import 'package:catch_ui/src/components/catch_state_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:material_ui/material_ui.dart';

/// What a page or a section says when it failed: what didn't load, what to try
/// and a button that tries. It looks like an empty state, with its icon in red.
///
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
    final content = CatchStateLayout(
      icon: widget.icon ?? CatchIcons.error,
      failed: true,
      title: widget.title,
      message: widget.message,
      actions: [
        if (widget.onRetry != null)
          CatchButton(
            label: widget.retryLabel!,
            onPressed: widget.onRetry,
            leading: Icon(CatchIcons.refresh),
          ),
        ...widget.actions,
      ],
      footer: widget.footer,
    );

    if (widget.mode == CatchErrorStateMode.inline ||
        widget.mode == CatchErrorStateMode.compact) {
      // Error content inherits containment from its section. A state change
      // must not introduce a second card, fill, or outline around the same
      // content module.
      return Padding(
        padding: EdgeInsets.all(
          widget.mode == CatchErrorStateMode.compact
              ? CatchSpacing.s4
              : CatchSpacing.s5,
        ),
        child: Align(heightFactor: 1, child: content),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(CatchSpacing.s5),
        child: content,
      ),
    );
  }
}
