import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How far through the pile the host is: who is left, how many are on the
/// guest list, and that the rest are only on this phone.
class PhoneImportProgressSection extends StatelessWidget {
  const PhoneImportProgressSection({super.key, required this.controller});

  final PhoneImportController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      key: const ValueKey<String>('phone-import-progress'),
      title: l10n.phoneImportLeft(count: controller.entries.length),
      footer: controller.entries.isEmpty
          ? null
          : CatchText(
              controller.kept
                  ? l10n.phoneImportOnlyHere
                  : l10n.phoneImportNotKept,
              variant: CatchTextVariant.bodySmall,
              tone: controller.kept
                  ? CatchTextTone.secondary
                  : CatchTextTone.warning,
            ),
      children: [
        Semantics(
          liveRegion: true,
          child: CatchMeter(
            value: controller.added,
            max: controller.total,
            label: l10n.phoneImportOnGuestList(
              count: controller.added,
              total: controller.total,
            ),
            showLabel: true,
          ),
        ),
      ],
    );
  }
}
