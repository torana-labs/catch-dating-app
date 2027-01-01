import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Direct-row divider geometry',
  type: CatchFieldDividerGeometry,
  path: '[Core primitives]/Fields',
)
Widget fieldDividerGeometryStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Field divider geometry',
      catalogId: 'catch.field.divider_geometry',
      children: [
        for (final geometry in ['Plain', 'Icon', 'Custom leading', 'Add']) ...[
          CatchText(
            geometry,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          CatchSection(
            children: [
              if (geometry == 'Add')
                CatchField.add(
                  copy: catchFieldCopy(context.l10n),
                  title: 'Add a detail',
                  icon: CatchIcons.add,
                  onTap: () {},
                )
              else
                CatchField.action(
                  copy: catchFieldCopy(context.l10n),
                  title: 'Detail',
                  body: 'Leading text lane',
                  icon: geometry == 'Icon' ? CatchIcons.location : null,
                  leading: geometry == 'Custom leading'
                      ? Icon(CatchIcons.check)
                      : null,
                  leadingExtent: geometry == 'Custom leading'
                      ? CatchSpacing.s8
                      : null,
                  onTap: null,
                ),
              CatchField.read(
                copy: catchFieldCopy(context.l10n),
                title: 'Value',
                body: 'Aligned separator',
              ),
            ],
          ),
        ],
      ],
    );
