import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/phone_import_batch.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only confirmed command, including after a process restart. No native
/// contact identifiers, unused numbers or draft data are rendered here.
class PhoneImportSavedReviewSection extends StatelessWidget {
  const PhoneImportSavedReviewSection({super.key, required this.batch});
  final PhoneImportBatch batch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.phoneImportConfirmedGuests,
      children: [
        for (final row in batch.rows)
          CatchPersonRow(
            name: row['displayName']! as String,
            support: [
              if (row['phoneE164'] case final String phone)
                programPhoneShown(phone)
              else
                l10n.phoneImportManualSource,
              if (row['householdLabel'] case final String household) household,
              if (row['groupLabels'] case final String side) side.substring(5),
            ].join(' · '),
          ),
      ],
    );
  }
}
