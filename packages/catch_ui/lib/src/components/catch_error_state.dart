import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner_status_scope.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_error_state_mode.dart';
import 'package:catch_ui/src/components/catch_failure_marker.dart';
import 'package:catch_ui/src/components/catch_state_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:material_ui/material_ui.dart';

/// What a page or a section says when it failed: what didn't load, what to try
/// and a button that tries. It looks like an empty state, with its icon in red.
///
/// While the phone is offline, a failure that names no cause of its own with an
/// [icon] says that instead of its [message].
///
/// While it is on screen, the app's frame does not add that something didn't
/// load.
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

  /// What to try, where the button doesn't already say it.
  final String? message;

  /// The cause, where it is known. Defaults to [CatchIcons.error].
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
    final cause = icon == null && onRetry != null
        ? CatchBannerStatusScope.causeOf(context)
        : null;
    final content = CatchFailureMarker(
      child: CatchStateLayout(
        icon: icon ?? cause?.icon ?? CatchIcons.error,
        failed: true,
        title: title,
        message: cause?.failure ?? message,
        actions: [
          if (onRetry != null)
            CatchButton(
              label: retryLabel!,
              onPressed: onRetry,
              leading: Icon(CatchIcons.refresh),
            ),
          ...actions,
        ],
        footer: footer,
      ),
    );

    if (mode == CatchErrorStateMode.inline ||
        mode == CatchErrorStateMode.compact) {
      // Error content inherits containment from its section. A state change
      // must not introduce a second card, fill, or outline around the same
      // content module.
      return Padding(
        padding: EdgeInsets.all(
          mode == CatchErrorStateMode.compact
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
