import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// How many people a group's rules match, and the first few of them.
class HostSavedGroupMatchesSection extends StatelessWidget {
  const HostSavedGroupMatchesSection({
    super.key,
    required this.preview,
    required this.onOpenPerson,
  });

  final HostSavedAudiencePreview preview;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostPeopleGroupMatch(
        count: preview.matchCount,
        people: NumberFormat.decimalPattern(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(preview.matchCount),
      ),
      empty: l10n.hostPeopleGroupMatchEmpty,
      children: [
        for (final person in preview.sample)
          CatchPersonRow(
            key: ValueKey<String>('host-group-person-${person.contactId}'),
            name: person.displayName,
            onTap: () => onOpenPerson(person),
          ),
      ],
    );
  }
}
