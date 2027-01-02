import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A page's data that didn't load: what [failed], by its name, then the app's
/// words for the [error] and what to do about it.
CatchData<T> catchDataFailed<T>(
  BuildContext context,
  Object error, {
  required String failed,
  AppErrorContext errorContext = AppErrorContext.generic,
  required VoidCallback? onRetry,
}) {
  final words = appErrorDescriptor(
    error,
    l10n: context.l10n,
    context: errorContext,
  );
  return CatchData.failed(
    CatchErrorState(
      title: failed,
      message: words.message,
      icon: words.icon,
      onRetry: onRetry,
      retryLabel: words.retryLabel,
    ),
  );
}
