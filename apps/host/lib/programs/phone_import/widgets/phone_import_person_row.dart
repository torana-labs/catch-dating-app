import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One picked person: the number they would be added with, or what they
/// still need. A ready person has Add; every row opens their details.
class PhoneImportPersonRow extends StatelessWidget {
  const PhoneImportPersonRow({
    super.key,
    required this.entry,
    required this.sharedPhone,
    required this.onOpen,
    this.onAdd,
  });

  final PhoneImportEntry entry;
  final bool sharedPhone;
  final VoidCallback? onOpen;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = entry.displayName.trim();
    final title = name.isEmpty ? l10n.phoneImportNoName : name;
    return CatchIndexRow(
      leading: CatchAvatar.system(name: title, size: CatchAvatarSize.md),
      title: title,
      meta: _meta(l10n),
      onTap: onOpen,
      end: switch (entry.stage) {
        PhoneImportEntryStage.ready when onAdd != null => CatchRowEnd.action(
          key: ValueKey<String>('phone-import-add-${entry.id}'),
          label: l10n.phoneImportAdd,
          semanticLabel: l10n.phoneImportAddNamed(name: title),
          onPressed: onAdd,
        ),
        _ => const CatchRowEnd.opens(),
      },
    );
  }

  String _meta(AppLocalizations l10n) => switch (entry.stage) {
    PhoneImportEntryStage.ready when sharedPhone =>
      l10n.phoneImportSharesNumber(phone: entry.shownPhone ?? ''),
    PhoneImportEntryStage.ready =>
      entry.shownPhone ?? l10n.phoneImportNoPhoneNeeded,
    PhoneImportEntryStage.chooseNumber => l10n.phoneImportNumberCount(
      count: entry.numbers.length,
    ),
    PhoneImportEntryStage.fix => switch (entry.problem) {
      PhoneImportEntryProblem.refused => entry.issue ?? '',
      PhoneImportEntryProblem.number => l10n.phoneImportFixNumber,
      PhoneImportEntryProblem.countryCode => l10n.phoneImportFixCountryCode(
        phone: entry.selectedPhone ?? '',
      ),
      PhoneImportEntryProblem.length => l10n.phoneImportFixLength,
      PhoneImportEntryProblem.name || null => l10n.phoneImportFixName,
    },
  };
}
