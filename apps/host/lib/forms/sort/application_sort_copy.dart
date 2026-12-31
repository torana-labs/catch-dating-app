import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_l10n/l10n.dart';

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
