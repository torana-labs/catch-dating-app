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
    final left = controller.entries.length;
    final onList = l10n.phoneImportOnGuestList(
      count: controller.added,
      total: controller.total,
    );
    return CatchSurface(
      key: const ValueKey<String>('phone-import-progress'),
      child: CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          CatchStack(
            children: [
              Semantics(
                liveRegion: true,
                child: CatchText(
                  l10n.phoneImportLeft(count: left),
                  variant: CatchTextVariant.displaySection,
                ),
              ),
              CatchMeter(
                value: controller.added,
                max: controller.total,
                label: onList,
                showLabel: true,
              ),
              CatchText(
                controller.kept
                    ? l10n.phoneImportOnlyHere
                    : l10n.phoneImportNotKept,
                variant: CatchTextVariant.bodySmall,
                tone: controller.kept
                    ? CatchTextTone.secondary
                    : CatchTextTone.warning,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
