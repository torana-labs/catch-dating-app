import 'package:catch_ui/src/components/catch_error_state.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:material_ui/material_ui.dart';

class CatchErrorScaffold extends StatelessWidget {
  const CatchErrorScaffold({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.retryLabel,
    this.actions = const [],
    this.footer,
    this.icon,
  }) : assert(
         onRetry == null || retryLabel != null,
         'CatchErrorScaffold requires retryLabel when onRetry is provided.',
       );

  final String title;
  final String message;
  final VoidCallback? onRetry;

  /// Caller-resolved label, required when [onRetry] is supplied.
  final String? retryLabel;
  final List<Widget> actions;

  /// Content below the actions; see [CatchErrorState.footer].
  final Widget? footer;

  /// Defaults to [CatchErrorState]'s error icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // The frame holds the body open to the page, so the error centers in it.
    return CatchScreen(
      body: CatchErrorState(
        title: title,
        message: message,
        icon: icon,
        onRetry: onRetry,
        retryLabel: retryLabel,
        actions: actions,
        footer: footer,
      ),
    );
  }
}
