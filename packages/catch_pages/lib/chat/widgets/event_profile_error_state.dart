import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event profile that could not be read, and the way to try again.
class EventProfileErrorState extends StatelessWidget {
  const EventProfileErrorState(this.error, {super.key, required this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final words = appErrorDescriptor(error, l10n: context.l10n);
    return CatchErrorState(
      title: context.l10n.eventProfileNotLoaded,
      message: words.message,
      icon: words.icon,
      retryLabel: words.retryLabel,
      onRetry: onRetry,
    );
  }
}
