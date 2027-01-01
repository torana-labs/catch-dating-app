import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/primitives/viewport_layout_use_cases.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Localized constraint messages',
  type: CatchFormValidationCopy,
  path: '[Core primitives]/Field protocols',
)
Widget fieldValidationCopyStates(BuildContext context) {
  final copy = catchFormValidationCopy(context.l10n);
  const contract = CatchContractFieldConstraints(
    path: 'preview.name',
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
        CatchField.input(
          copy: catchFieldCopy(context.l10n),
          title: 'Name',
          initialValue: value,
          error: CatchContractFieldPolicy.validateText(
            copy: copy,
            label: 'Name',
            value: value,
            contract: contract,
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Exclusive field disclosure',
  type: CatchAccordionController,
  path: '[Core primitives]/Field protocols',
)
Widget accordionControllerStates(BuildContext context) =>
    const WidgetbookCatalogFrame(
      title: 'One expanded editor',
      catalogId: 'catch.field.accordion_controller',
      children: [_AccordionFields()],
    );

class _AccordionFields extends StatefulWidget {
  const _AccordionFields();

  @override
  State<_AccordionFields> createState() => _AccordionFieldsState();
}

class _AccordionFieldsState extends State<_AccordionFields> {
  final _controller = CatchAccordionController(initialExpanded: 'Timing');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => CatchSection(
      children: [
        for (final title in ['Timing', 'Channel'])
          CatchField<String>.control(
            copy: catchFieldCopy(context.l10n),
            title: title,
            disclosureMode: _controller.isExpanded(title)
                ? CatchFieldMode.controlledExpanded
                : CatchFieldMode.controlledCollapsed,
            onOpenChanged: (open) {
              if (open) {
                _controller.toggle(title);
              } else if (_controller.isExpanded(title)) {
                _controller.collapse();
              }
            },
            body: 'Default',
            child: CatchChoiceInput<String>(
              values: const ['Default', 'Custom'],
              itemLabelBuilder: (value) => value,
              selected: const {'Default'},
              mode: CatchChipMode.single,
              autoClose: true,
              onChanged: (_) {},
            ),
          ),
      ],
    ),
  );
}

Widget _openField(BuildContext context) => CatchField<String>.control(
  copy: catchFieldCopy(context.l10n),
  title: 'Reminder',
  disclosureMode: CatchFieldMode.localExpanded,
  body: 'Before',
  child: CatchChoiceInput<String>(
    values: const ['Before', 'After'],
    itemLabelBuilder: (value) => value,
    selected: const {'Before'},
    mode: CatchChipMode.single,
    autoClose: true,
    onChanged: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Gutters and active silhouettes',
  type: CatchFieldGeometryScope,
  path: '[Core primitives]/Field protocols',
)
Widget fieldGeometryStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Field geometry',
  catalogId: 'catch.field.geometry_scope',
  children: [
    for (final gutter in CatchFieldGeometryScopeMode.values) ...[
      CatchText(
        '${gutter.name} gutter',
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.primary,
      ),
      CatchFieldGeometryScope(
        gutterOwnership: gutter,
        child: CatchField.read(
          copy: catchFieldCopy(context.l10n),
          title: 'Name',
          body: 'Alex',
        ),
      ),
    ],
    for (final shape in CatchFieldGeometryScopeVariant.values) ...[
      CatchText(
        shape.name,
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.primary,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s4),
        child: CatchFieldInteractionPlaneScope(
          outsets: const EdgeInsets.symmetric(horizontal: CatchSpacing.s4),
          child: CatchFieldGeometryScope(
            gutterOwnership: CatchFieldGeometryScopeMode.container,
            interactionShape: shape,
            child: _openField(context),
          ),
        ),
      ),
    ],
  ],
);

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
              child: CatchSection(children: [_openField(context)]),
            ),
          ),
        ],
      ],
    );

@widgetbook.UseCase(
  name: 'Section interaction policies',
  type: CatchDividedFieldInteractionScope,
  path: '[Core primitives]/Field protocols',
)
Widget dividedFieldInteractionStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Divided section policy',
      catalogId: 'catch.field.divided_interaction_scope',
      children: [
        for (final interaction
            in CatchDividedFieldInteractionScopeMode.values) ...[
          CatchText(
            interaction.name,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          CatchPageBody.screen(
            padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s4),
            child: CatchDividedFieldInteractionScope(
              interaction: interaction,
              child: CatchSection(children: [_openField(context)]),
            ),
          ),
        ],
      ],
    );

@widgetbook.UseCase(
  name: 'Compact and split section defaults',
  type: CatchResponsiveFieldInteractionPolicy,
  path: '[Core primitives]/Field protocols',
)
Widget responsiveFieldInteractionStates(BuildContext context) =>
    WidgetbookCatalogFrame(
      title: 'Responsive field policy',
      catalogId: 'catch.field.responsive_interaction_policy',
      children: [
        for (final width in [360.0, 760.0]) ...[
          CatchText(
            width < 660 ? 'Single column' : 'Split panes',
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.primary,
          ),
          WidgetbookLayoutViewport(
            size: Size(width, width < 660 ? 560 : 280),
            child: CatchPageBody.screen(
              child: CatchSectionList.responsive(
                emptyStateOmitted: true,
                mode: CatchSectionListMode.adaptiveTwoColumn,
                fieldInteractionPolicy:
                    const CatchResponsiveFieldInteractionPolicy(),
                items: [
                  for (final lane in [
                    CatchSectionListPlacement.primary,
                    CatchSectionListPlacement.secondary,
                  ])
                    CatchSectionListItem(
                      lane: lane,
                      child: CatchSection(children: [_openField(context)]),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );

@widgetbook.UseCase(
  name: 'Disclosure clears bottom obstruction',
  type: CatchFieldVisibilityScope,
  path: '[Core primitives]/Field protocols',
)
Widget fieldVisibilityStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Disclosure visibility',
  catalogId: 'catch.field.visibility_scope',
  children: [
    CatchText(
      'Open the editor: its actions clear the bottom overlay.',
      variant: CatchTextVariant.bodySmall,
      tone: CatchTextTone.primary,
    ),
    const _ObstructedDisclosure(),
  ],
);

class _ObstructedDisclosure extends StatefulWidget {
  const _ObstructedDisclosure();

  @override
  State<_ObstructedDisclosure> createState() => _ObstructedDisclosureState();
}

class _ObstructedDisclosureState extends State<_ObstructedDisclosure> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _open = true);
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: WidgetbookPreviewLayout.obstructedStageHeight,
    child: Stack(
      children: [
        CatchFieldVisibilityScope(
          bottomObstruction: WidgetbookPreviewLayout.obstructionStandInHeight,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              CatchSpacing.s4,
              0,
              CatchSpacing.s4,
              WidgetbookPreviewLayout.obstructedListEndInset,
            ),
            children: [
              const SizedBox(
                height: WidgetbookPreviewLayout.obstructedLeadHeight,
              ),
              CatchSection(
                children: [
                  CatchField<String>.control(
                    copy: catchFieldCopy(context.l10n),
                    title: 'Reminder',
                    disclosureMode: _open
                        ? CatchFieldMode.controlledExpanded
                        : CatchFieldMode.controlledCollapsed,
                    onOpenChanged: (open) => setState(() => _open = open),
                    onCancel: () => setState(() => _open = false),
                    onSubmit: () => setState(() => _open = false),
                    body: 'Before',
                    child: CatchChoiceInput<String>(
                      values: const ['Before', 'After'],
                      itemLabelBuilder: (value) => value,
                      selected: const {'Before'},
                      mode: CatchChipMode.single,
                      onChanged: (_) {},
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: WidgetbookPreviewLayout.obstructionStandInHeight,
            width: double.infinity,
            child: ColoredBox(
              color: CatchTokens.of(context).surface,
              child: Center(
                child: CatchText(
                  'Shell obstruction',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

@widgetbook.UseCase(
  name: 'Single, custom, divided and paired rows',
  type: CatchFieldLanes,
  path: '[Core primitives]/Field protocols',
)
Widget fieldLaneStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Field composition lanes',
  catalogId: 'catch.field.lanes',
  children: [
    CatchFieldLanes.single(
      child: CatchField.read(
        copy: catchFieldCopy(context.l10n),
        title: 'Single lane',
        body: 'One independent row',
      ),
    ),
    CatchFieldLanes.custom(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CatchField.read(
            copy: catchFieldCopy(context.l10n),
            title: 'Custom lane',
            body: 'Specialized layout',
          ),
          SizedBox(height: CatchSpacing.s4),
          CatchFieldSupportRow(
            text: 'Caller-owned spacing between controls',
            color: CatchTokens.of(context).ink2,
          ),
        ],
      ),
    ),
    CatchFieldLanes.divided(
      children: [
        CatchField.read(
          copy: catchFieldCopy(context.l10n),
          title: 'Divided group',
          body: 'First row',
        ),
        CatchField.read(
          copy: catchFieldCopy(context.l10n),
          title: 'Shared separators',
          body: 'Second row',
        ),
      ],
    ),
    for (final (starts, ends) in const [
      ('7:30 PM', '10:00 PM'),
      ('Thursday at 7:30 in the evening', 'Friday at 1:00 in the morning'),
    ])
      CatchFieldLanes.paired(
        values: [starts, ends],
        children: [
          for (final (title, value) in [('Starts', starts), ('Ends', ends)])
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: title,
              contractExemption: 'A Widgetbook sample; nothing is saved.',
              initialValue: value,
              inputMode: CatchTextInputMode.readOnlyWithoutSelection,
              onTap: () {},
            ),
        ],
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Default and overridden search copy',
  type: CatchSearchFieldCopy,
  path: '[Core primitives]/Search copy',
)
Widget searchCopyDefaultAndOverriddenStates(BuildContext context) {
  final copy = catchSearchFieldCopy(context.l10n);
  return WidgetbookCatalogFrame(
    title: 'Search copy',
    catalogId: 'catch.search_field',
    children: [
      CatchSearchField(copy: copy),
      CatchSearchField(
        copy: copy,
        placeholder: 'Find a person',
        value: 'Taylor',
      ),
      CatchSearchField.expanding(copy: copy, onCloseSearch: () {}),
      CatchSearchField.expanding(
        copy: copy,
        status: CatchSearchFieldStatus.collapsed,
        onOpenSearch: () {},
      ),
    ],
  );
}
