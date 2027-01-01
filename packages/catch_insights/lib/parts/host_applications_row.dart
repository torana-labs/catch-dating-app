import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Several people waiting for a decision as one row: who they are and how
/// many. One alone is a [HostAttentionRow] of its own.
class HostApplicationsRow extends StatelessWidget {
  const HostApplicationsRow({
    super.key,
    required this.items,
    required this.onOpen,
  }) : assert(items.length > 1, 'One application is its own attention row.');

  /// The application reviews, most urgent first.
  final List<HostAttentionItem> items;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String name(HostAttentionItem item) =>
        item.context.subjectLabel ?? l10n.hostTodayAttentionFallbackSubject;
    return CatchTaskRow(
      title: l10n.hostTodayApplicationsTitle(count: items.length),
      support: items.length == 2
          ? l10n.hostTodayApplicationsTwo(
              first: name(items.first),
              second: name(items.last),
            )
          : l10n.hostTodayApplicationsMore(
              first: name(items.first),
              second: name(items[1]),
              count: items.length - 2,
            ),
      onTap: onOpen,
      tone: hostAttentionTone(items.first),
    );
  }
}
