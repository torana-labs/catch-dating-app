import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One number saved for a picked person, to tick or leave: its label, what
/// to know before choosing it, and what it is for once ticked.
class PhoneImportNumberRow extends StatelessWidget {
  const PhoneImportNumberRow({
    super.key,
    required this.entry,
    required this.number,
    required this.onTick,
  });

  final PhoneImportEntry entry;
  final PhoneContactNumber number;
  final VoidCallback onTick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = entry.read(number.value);
    final repeated = entry.sameAs(number) != null;
    final first = entry.selectedPhone == number.value;
    final ticked = first || entry.backupPhone == number.value;
    final hint = repeated
        ? l10n.phoneImportNumberSame
        : switch (read.kind) {
            PhoneImportNumberKind.usable => null,
            PhoneImportNumberKind.landline => l10n.phoneImportNumberLandline,
            PhoneImportNumberKind.short => l10n.phoneImportNumberShort,
            PhoneImportNumberKind.countryCode => l10n.phoneImportNumberCode,
            PhoneImportNumberKind.unreadable =>
              l10n.phoneImportNumberUnreadable,
          };
    // A first number can be put right below; a backup has to be whole.
    final offered =
        ticked ||
        (!repeated && (read.e164 != null || entry.selectedPhone == null));
    final about = [
      if (ticked)
        first ? l10n.phoneImportNumberInvites : l10n.phoneImportNumberBackup,
      if (number.label.trim().isNotEmpty) number.label.trim(),
      ?hint,
    ].join(' · ');
    return CatchCheckboxInput(
      value: ticked,
      label: read.kind == PhoneImportNumberKind.usable
          ? programPhoneShown(read.e164!)
          : number.value,
      description: about.isEmpty ? null : about,
      onChanged: offered ? (_) => onTick() : null,
    );
  }
}
