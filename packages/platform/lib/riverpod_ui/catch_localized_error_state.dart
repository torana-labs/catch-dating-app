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

  /// What could not load: "We couldn’t load your chats". Every read says this;
  /// without it the title is only as specific as [errorContext].
  final String? title;
  final AppErrorContext errorContext;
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
      message: switch ((title, descriptor.adds)) {
        (null, _) || (_, true) => descriptor.message,
        // The row says what failed and carries the retry.
        _ when mode != CatchErrorStateMode.fullScreen => null,
        _ => context.l10n.loadFailedCheckConnection,
      },
      icon:
          icon ??
          (title == null || descriptor.adds
              ? descriptor.icon
              : CatchIcons.offline),
      // An explicit caller recovery remains authoritative even when the
      // descriptor cannot infer that this operation is retryable.
      onRetry: onRetry,
      retryLabel:
          retryLabel ??
          (title == null
              ? descriptor.retryLabel
              : context.l10n.sharedActionTryAgain),
      actions: actions,
      mode: mode,
    );
  }
}
