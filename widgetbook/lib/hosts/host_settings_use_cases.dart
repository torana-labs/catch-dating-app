import 'package:catch_host_app/organizer/settings_usage_sharing_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

@widgetbook.UseCase(
  name: 'Usage sharing',
  type: SettingsUsageSharingRow,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget settingsUsageSharingRowPreview(BuildContext context) =>
    WidgetbookScrollCatalogFrame(
      title: 'Usage sharing',
      catalogId: 'host.settings_usage_sharing',
      children: [
        for (final (label, value, saving) in [
          ('Off, as it starts', false, false),
          ('On', true, false),
          ('While another change is saving', true, true),
        ])
          WidgetbookPageStateCard(
            label: label,
            child: WidgetbookContentFrame(
              child: SettingsUsageSharingRow(
                value: value,
                onChanged: saving ? null : (_) {},
              ),
            ),
          ),
      ],
    );
