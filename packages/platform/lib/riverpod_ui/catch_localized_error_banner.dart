import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves app errors and retry copy at the caller's localization boundary.
class CatchLocalizedErrorBanner extends StatelessWidget
    with CatchSettingsEntry
    implements CatchSectionPart {
  const CatchLocalizedErrorBanner(
    Object error, {
    super.key,
    AppErrorContext context = AppErrorContext.generic,
    this.title,
    this.onRetry,
  }) : _error = error,
       _mutation = null,
       errorContext = context;

  /// Inline mutation failure; the caller retains watching and action ownership.
  const CatchLocalizedErrorBanner.mutation({
    super.key,
    required MutationState<dynamic> this._mutation,
    AppErrorContext context = AppErrorContext.generic,
    this.title,
    this.onRetry,
  }) : _error = null,
       errorContext = context;

  @override
  CatchSectionPartVariant get sectionRole => CatchSectionPartVariant.notice;

  final Object? _error;
  final MutationState<dynamic>? _mutation;
  final AppErrorContext errorContext;

  /// Names what didn't load or go through. It stays away while nobody knows
  /// whether the change went through.
  final String? title;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final mutation = _mutation;
    final error = mutation == null
        ? _error
        : mutation is MutationError
        ? writeFailure(mutation.error)
        : null;
    if (error == null) return const SizedBox.shrink();
    final descriptor = appErrorDescriptor(
      error,
      l10n: context.l10n,
      context: errorContext,
    );
    return CatchNotice.inline(
      tone: CatchNoticeTone.danger,
      title: isUnconfirmedWrite(error) ? null : title,
      // A cause nobody named is the connection while the phone is offline.
      body:
          (descriptor.icon == null
              ? CatchBannerStatusScope.causeOf(context)?.failure
              : null) ??
          descriptor.message,
      actions: [
        // Caller recovery is authoritative; metadata cannot infer every action.
        // An unconfirmed write offers none: a repeat could apply it twice.
        if (onRetry != null && !isUnconfirmedWrite(error))
          CatchNoticeAction(
            label: context.l10n.coreCatchErrorBannerLabelTryAgain,
            onPressed: onRetry,
          ),
      ],
    );
  }
}
