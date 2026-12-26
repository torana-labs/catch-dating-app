import 'package:catch_host_app/programs/planner/widgets/program_guest_difference_sheet.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Two phone numbers',
  type: HostProgramGuestDifferenceSheet,
  path: '[P1 product surfaces]/Host/Programs/Import',
)
Widget hostProgramGuestDifferenceSheet(BuildContext context) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(
    child: HostProgramGuestDifferenceSheet(
      guest: ProgramGuestDifference(
        guestId: 'guest-1',
        displayName: 'Rohan Mehta',
        revision: 1,
        fields: {
          ProgramGuestField.phoneE164: [
            for (final (index, phone) in const [
              '+919900001111',
              '+919900002222',
            ].indexed)
              ProgramGuestFieldOption(
                assertionId: 'phone-$index',
                value: phone,
                fromList: index > 0,
                observedAt: DateTime(2026, 10, 12 + index * 6),
                current: index == 0,
              ),
          ],
        },
      ),
      onSave: (_) async => true,
    ),
  ),
);
