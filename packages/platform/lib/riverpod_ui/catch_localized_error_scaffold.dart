import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves app errors and inherited-locale copy for [CatchErrorScaffold].
class CatchLocalizedErrorScaffold extends StatelessWidget {
  const CatchLocalizedErrorScaffold(
    this.error, {
    super.key,
    AppErrorContext context = AppErrorContext.generic,
    this.title,
    this.onRetry,
    this.retryLabel,
    this.icon,
    this.actions = const [],
  }) : errorContext = context;

  final Object error;
  final AppErrorContext errorContext;

  /// Names what didn't load, as in [CatchLocalizedErrorState].
  final String? title;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final IconData? icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final descriptor = appErrorDescriptor(
      error,
      l10n: context.l10n,
      context: errorContext,
    );
    return CatchErrorScaffold(
      title: title ?? descriptor.title,
      message: title == null ? descriptor.detail : descriptor.message,
      icon: icon ?? descriptor.icon,
      // An explicit caller recovery remains authoritative even when the
      // descriptor cannot infer that this operation is retryable.
      onRetry: onRetry,
      retryLabel: retryLabel ?? descriptor.retryLabel,
      actions: actions,
    );
  }
}
