import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves app errors and inherited-locale copy for [CatchErrorState].
class CatchLocalizedErrorState extends StatelessWidget {
  const CatchLocalizedErrorState(
    this.error, {
    super.key,
    AppErrorContext context = AppErrorContext.generic,
    this.title,
    this.onRetry,
    this.retryLabel,
    this.icon,
    this.actions = const [],
    this.mode = CatchErrorStateMode.fullScreen,
  }) : errorContext = context;

  final Object error;
  final AppErrorContext errorContext;

  /// Names what didn't load, such as "Your plans didn’t load"; the words for
  /// [error] stay under it. Null takes the title of the [errorContext].
  final String? title;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final IconData? icon;
  final List<Widget> actions;
  final CatchErrorStateMode mode;

  @override
  Widget build(BuildContext context) {
    final descriptor = appErrorDescriptor(
      error,
      l10n: context.l10n,
      context: errorContext,
    );
    return CatchErrorState(
      title: title ?? descriptor.title,
      // Under the caller's own title the whole sentence says something new.
      message: title == null ? descriptor.detail : descriptor.message,
      icon: icon ?? descriptor.icon,
      // An explicit caller recovery remains authoritative even when the
      // descriptor cannot infer that this operation is retryable.
      onRetry: onRetry,
      retryLabel: retryLabel ?? descriptor.retryLabel,
      actions: actions,
      mode: mode,
    );
  }
}
