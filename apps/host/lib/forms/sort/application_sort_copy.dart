import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';

/// The piles to choose between, from no to yes.
const hostSortChoices = [
  HostApplicationPile.notNow,
  HostApplicationPile.maybe,
  HostApplicationPile.letIn,
];

String hostPileText(AppLocalizations l10n, HostApplicationPile pile) =>
    switch (pile) {
      HostApplicationPile.letIn => l10n.hostSortLetIn,
      HostApplicationPile.maybe => l10n.hostSortMaybe,
      HostApplicationPile.notNow => l10n.hostSortNotNow,
    };

String hostPileFilterText(AppLocalizations l10n, HostPileFilter tab) =>
    switch (tab.pile) {
      null => l10n.hostSortToSort,
      final pile => hostPileText(l10n, pile),
    };

/// "Asha moved to Maybe", or "6 people moved to Not now".
String hostSortMovedText(
  AppLocalizations l10n, {
  required HostApplicationPile? pile,
  required int count,
  String? name,
}) {
  final where = pile == null ? l10n.hostSortToSort : hostPileText(l10n, pile);
  return count == 1 && name != null
      ? l10n.hostSortMovedOne(name: name, pile: where)
      : l10n.hostSortMovedMany(count: count, pile: where);
}

/// Why a move was not saved.
String hostPileFailureText(AppLocalizations l10n, Object error) =>
    error == HostApplicationSortOutcome.changed
    ? l10n.hostSortNoteChanged
    : appErrorMessage(error, l10n: l10n, context: AppErrorContext.applications);

/// Why someone was not answered, and what the host can do about it.
String hostAnswerOutcomeText(
  AppLocalizations l10n,
  HostApplicationAnswerOutcome outcome,
) => switch (outcome) {
  HostApplicationAnswerOutcome.sent => l10n.hostAnswerDone,
  HostApplicationAnswerOutcome.answered => l10n.hostAnswerAnswered,
  HostApplicationAnswerOutcome.moved => l10n.hostAnswerMoved,
  HostApplicationAnswerOutcome.unavailable => l10n.hostAnswerUnavailable,
  HostApplicationAnswerOutcome.noContact => l10n.hostAnswerNoContact,
  HostApplicationAnswerOutcome.duplicate => l10n.hostAnswerDuplicate,
  HostApplicationAnswerOutcome.full => l10n.hostAnswerFull,
  HostApplicationAnswerOutcome.notAllowed => l10n.hostAnswerNotAllowed,
  HostApplicationAnswerOutcome.failed => l10n.hostAnswerFailed,
};
