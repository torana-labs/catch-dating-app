import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Localized constraint messages',
  type: CatchFormValidationCopy,
  path: '[Core primitives]/Field protocols',
)
Widget fieldValidationCopyStates(BuildContext context) {
  final copy = catchFormValidationCopy(context.l10n);
  const limits = CatchFieldLimits(
    required: true,
    minLength: 3,
    maxLength: 5,
    pattern: r'^[a-z]+$',
  );
  return WidgetbookCatalogFrame(
    title: 'Validation messages',
    catalogId: 'catch.field',
    children: [
      for (final value in ['', 'a', 'abcdef', 'ABC', 'abc'])
        CatchTextField(
          label: 'Name',
          value: value,
          error: limits.problemWith(value, label: 'Name', copy: copy),
          onChanged: (_) {},
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Page and lane paint extents',
  type: CatchFieldInteractionPlaneScope,
  path: '[Core primitives]/Field protocols',
)
Widget fieldInteractionPlaneStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Interaction plane',
      catalogId: 'catch.field.interaction_plane_scope',
      children: [
        for (final outset in [0.0, CatchSpacing.s6]) ...[
          CatchText(
            outset == 0 ? 'Lane edge' : 'Page edge',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          CatchPageBody(
            padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
            child: CatchFieldInteractionPlaneScope(
              outsets: EdgeInsets.symmetric(horizontal: outset),
              child: CatchSection(
                children: [
                  CatchLinkRow(
                    title: 'Reminder',
                    value: 'Before',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );

@widgetbook.UseCase(
  name: 'A field clears the bar over the page',
  type: CatchFieldVisibilityScope,
  path: '[Core primitives]/Field protocols',
)
Widget fieldVisibilityStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Type in the field: it scrolls clear of the bar',
  catalogId: 'catch.field.visibility_scope',
  children: [
    SizedBox(
      height: WidgetbookPreviewLayout.obstructedStageHeight,
      child: Stack(
        children: [
          CatchFieldVisibilityScope(
            bottomObstruction: WidgetbookPreviewLayout.obstructionStandInHeight,
            child: ListView(
              padding: const EdgeInsets.only(
                top: WidgetbookPreviewLayout.obstructedLeadHeight,
                bottom: WidgetbookPreviewLayout.obstructedListEndInset,
              ),
              children: [
                CatchTextField(label: 'Note', value: '', onChanged: (_) {}),
              ],
            ),
          ),
          const Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: WidgetbookPreviewLayout.obstructionStandInHeight,
              child: CatchSurface(child: Center(child: CatchText('The bar'))),
            ),
          ),
        ],
      ),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Two fields side by side, or stacked when they do not fit',
  type: CatchFieldLanes,
  path: '[Core primitives]/Field protocols',
)
Widget fieldLaneStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'A start and an end',
  catalogId: 'catch.field.lanes',
  children: [
    for (final (starts, ends) in const [
      ('7:30 PM', '10:00 PM'),
      ('Thursday at 7:30 in the evening', 'Friday at 1:00 in the morning'),
    ])
      CatchFieldLanes.paired(
        values: [starts, ends],
        children: [
          for (final (label, value) in [('Starts', starts), ('Ends', ends)])
            CatchPickerField(label: label, text: value, onOpen: () {}),
        ],
      ),
  ],
);
