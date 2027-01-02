import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Returns a user-facing error message for a mutation in error state.
///
/// Usage:
/// ```dart
/// if (mutation.hasError)
///   CatchNotice.inline(tone: CatchNoticeTone.danger, body: mutationErrorMessage(mutation)),
/// ```
///
/// Prefer `CatchLocalizedErrorBanner.mutation` for new inline mutation error surfaces.
String mutationErrorMessage(
  MutationState mutation, {
  required AppLocalizations l10n,
  AppErrorContext context = AppErrorContext.generic,
}) {
  if (!mutation.hasError) return '';
  return appErrorMessage(
    writeFailure((mutation as MutationError).error),
    l10n: l10n,
    context: context,
  );
}

/// Why [mutation] did not go through, for a body that shows it beside what
/// saves; null while it has not failed.
Object? failedMutationError(MutationState<dynamic> mutation) =>
    mutation is MutationError ? writeFailure(mutation.error) : null;

/// Keeps only the newest failure of a page's [mutations]: when one starts, an
/// older failure of another is taken down, so nothing on the page says that
/// something went wrong after the next thing worked.
///
/// Call it in the build that shows the failures with [failedMutationError].
void keepNewestMutationFailure(
  WidgetRef ref,
  List<Mutation<dynamic>> mutations,
) {
  for (final mutation in mutations) {
    ref.listen(mutation, (_, current) {
      if (!current.isPending) return;
      for (final other in mutations) {
        if (!identical(other, mutation) && ref.read(other).hasError) {
          other.reset(ref);
        }
      }
    });
  }
}
