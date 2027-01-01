import 'package:catch_host_app/programs/planner/program_phone.dart';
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
    required this.sending,
    required this.onOpen,
    this.onAdd,
  });

  final PhoneImportEntry entry;
  final bool sharedPhone;

  /// On the way to the guest list, so nothing about them changes now.
  final bool sending;
  final VoidCallback onOpen;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = entry.displayName.trim();
    final onAdd = this.onAdd;
    return CatchPersonRow(
      name: name,
      support: _meta(l10n),
      onTap: sending ? null : onOpen,
      action: entry.stage == PhoneImportEntryStage.ready && onAdd != null
          ? CatchRowEndAction(
              key: ValueKey<String>('phone-import-add-${entry.id}'),
              label: sending
                  ? l10n.coreCatchFieldLabelSaving
                  : l10n.phoneImportAdd,
              semanticLabel: l10n.phoneImportAddNamed(name: name),
              onPressed: sending ? null : onAdd,
            )
          : null,
    );
  }

  String _meta(AppLocalizations l10n) {
    final phone = entry.phoneForImport ?? '';
    return switch (entry.stage) {
      PhoneImportEntryStage.ready when sharedPhone =>
        l10n.phoneImportSharesNumber(phone: programPhoneShown(phone)),
      PhoneImportEntryStage.ready when entry.backupForImport != null =>
        l10n.phoneImportWithBackup(phone: programPhoneShown(phone)),
      PhoneImportEntryStage.ready =>
        phone.isEmpty
            ? l10n.phoneImportNoPhoneNeeded
            : programPhoneShown(phone),
      PhoneImportEntryStage.chooseNumber => l10n.phoneImportNumberCount(
        count: entry.numbers.length,
      ),
      PhoneImportEntryStage.fix => switch (entry.problem) {
        PhoneImportEntryProblem.refused => entry.issue ?? '',
        PhoneImportEntryProblem.number => l10n.phoneImportFixNumber,
        PhoneImportEntryProblem.countryCode => l10n.phoneImportFixCountryCode(
          phone: entry.selectedPhone ?? '',
        ),
        PhoneImportEntryProblem.digits => l10n.phoneImportFixDigits(
          phone: entry.shownPhone ?? '',
        ),
        PhoneImportEntryProblem.length => l10n.phoneImportFixLength,
        PhoneImportEntryProblem.name || null => l10n.phoneImportFixName,
      },
    };
  }
}
