import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How each grouping rule turned out in the groups just made, in the server's
/// words: only counts, never who.
class HostFormatsRuleResultsSection extends StatelessWidget {
  const HostFormatsRuleResultsSection({super.key, required this.results});

  final CatchFilled<String> results;

  @override
  Widget build(BuildContext context) => CatchSection(
    key: const ValueKey<String>('formats-rule-results'),
    title: context.l10n.hostFormatsRuleResults,
    children: [for (final result in results) CatchText(result)],
  );
}
