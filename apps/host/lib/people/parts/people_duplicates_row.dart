import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The People list's way into the duplicate review: how many pairs wait.
class PeopleDuplicatesRow extends StatelessWidget {
  const PeopleDuplicatesRow({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final HostPeopleDuplicateSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = summary.openCount;
    return CatchLinkRow(
      key: const ValueKey<String>('host-people-duplicates'),
      title: l10n.hostPeopleDuplicatesTitle,
      support: count == 0
          ? l10n.hostPeopleDuplicatesEntryNone
          : summary.atLeast
          ? l10n.hostPeopleDuplicatesEntryMore(count: '$count')
          : l10n.hostPeopleDuplicatesEntryCount(count: count),
      onTap: onTap,
    );
  }
}
