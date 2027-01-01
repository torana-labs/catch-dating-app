// Corpus annotations name internal owners; all construction uses public APIs.
// catch_row_geometry_is_internal still forbids direct renderer construction.
// ignore_for_file: implementation_imports

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// Internal types identify the rendered owner for corpus coverage. Public
// Section and Field APIs construct every specimen below.
import 'package:catch_ui/src/components/catch_field_activity_notification.dart';
import 'package:catch_ui/src/components/catch_row_end_layout.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/components/catch_row_time_layout.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_section_surface_layout.dart';
import 'package:catch_ui/src/patterns/catch_page_tabs_scope.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_band_marker.dart';
import 'package:catch_ui/src/primitives/catch_row_lines_layout.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

Widget _choiceGroup(BuildContext context) => WidgetbookContractFrame(
  title: 'A pressed row takes in the lines above and below it',
  contractId: 'catch.section.row_band',
  states: const ['resting', 'lit'],
  children: [
    CatchSection(
      children: [
        for (final label in const ['All', 'Unread', 'Tonight'])
          CatchMenuRow<String>.sheet(
            item: CatchMenuItem<String>(
              value: label,
              label: label,
              selected: label == 'All',
              variant: CatchMenuItemVariant.choice,
            ),
            onSelected: (_, _) {},
          ),
      ],
    ),
  ],
);

Widget _fieldGroup(BuildContext context) => WidgetbookContractFrame(
  title: 'Section owns the perimeter; Field owns interaction',
  contractId: 'catch.section',
  states: const ['resting'],
  children: [
    CatchSection(
      title: 'People',
      children: [
        CatchField.nav(
          copy: catchFieldCopy(context.l10n),
          title: 'Riya',
          body: '2 events',
          onTap: () {},
        ),
        CatchField.nav(
          copy: catchFieldCopy(context.l10n),
          title: 'Manan',
          body: 'New',
          onTap: () {},
        ),
        CatchField.read(copy: catchFieldCopy(context.l10n), title: 'Asha'),
      ],
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Field active handoff',
  type: CatchFieldActivityNotification,
  path: '[Core primitives]/Inputs',
)
Widget catchFieldActivityContract(BuildContext context) => _fieldGroup(context);

@widgetbook.UseCase(
  name: 'Field-owned press states',
  type: CatchRowPressSurface,
  path: '[Core primitives]/Inputs',
)
Widget catchInternalRowPressContract(BuildContext context) =>
    _fieldGroup(context);

@widgetbook.UseCase(
  name: 'Lines join a lit row',
  type: CatchRowLinesLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowLinesLayoutContract(BuildContext context) =>
    _choiceGroup(context);

@widgetbook.UseCase(
  name: 'Row band beside its lines',
  type: CatchRowBandMarker,
  path: '[Core primitives]/Rows',
)
Widget catchRowBandMarkerContract(BuildContext context) =>
    _choiceGroup(context);

@widgetbook.UseCase(
  name: 'Control press states',
  type: CatchPressSurface,
  path: '[Core primitives]/Inputs',
)
Widget catchPressSurfaceContract(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'A control presses with a flat tint in its own shape',
      contractId: 'catch.surface.press',
      states: const ['resting', 'hovered', 'pressed'],
      children: [
        CatchSearchField(
          copy: catchSearchFieldCopy(context.l10n),
          value: '',
          placeholder: 'Search events',
          onChanged: (_) {},
          onFilter: () {},
          filterCount: 2,
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Pane interaction width',
  type: CatchRowViewport,
  path: '[Core primitives]/Layout',
)
Widget catchRowViewportContract(BuildContext context) =>
    CatchNavigationViewport(
      panes: [CatchWorkspacePane(id: 'people', child: _fieldGroup(context))],
    );

@widgetbook.UseCase(
  name: 'Published pane width',
  type: CatchRowViewportScope,
  path: '[Core primitives]/Layout',
)
Widget catchRowViewportScopeContract(BuildContext context) =>
    CatchNavigationViewport(
      panes: [CatchWorkspacePane(id: 'people', child: _fieldGroup(context))],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowTimeLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowTimeLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowTimeLayout',
      contractId: 'catch.index_row.time_layout',
      states: const ['on-title', 'ahead', 'above'],
      children: [
        for (final (state, description, marker, scale) in const [
          (
            'on-title',
            "The time stands on the title's line, and the line under it has "
                'the whole width.',
            null,
            1.0,
          ),
          (
            'ahead',
            'With a marker, the time has a column of its own ahead of it.',
            CatchIndexRowTone.info,
            1.0,
          ),
          ('above', 'Large text puts the time over the title.', null, 2.0),
        ])
          WidgetbookContractStateCard(
            label: state,
            description: description,
            child: SizedBox(
              width: WidgetbookPreviewLayout.standardContractWidth,
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: CatchIndexRow(
                  time: '8:36',
                  marker: marker,
                  title: 'Arrive and settle',
                  subtitle: 'Guests find a seat and a first question card',
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowEndLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowEndLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowEndLayout',
      contractId: 'catch.index_row.end_layout',
      states: const ['beside', 'below'],
      children: [
        for (final (state, description, scale) in const [
          ('beside', 'The ending fits beside the text.', 1.0),
          (
            'below',
            'At large text the ending would squeeze the text, so it drops '
                'under it.',
            2.0,
          ),
        ])
          WidgetbookContractStateCard(
            label: state,
            description: description,
            child: SizedBox(
              width: WidgetbookPreviewLayout.standardContractWidth,
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: const CatchIndexRow(
                  title: 'Practice the live screens',
                  subtitle: 'With pretend guests and your real plan',
                  onTap: null,
                  end: CatchRowEnd.action(
                    label: 'Practice now',
                    onPressed: widgetbookNoop,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowTextLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowTextLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowTextLayout',
      contractId: 'catch.index_row.text',
      states: const ['marked'],
      children: [
        WidgetbookContractStateCard(
          label: 'marked',
          description: 'The mark is not drawn; the section reads it.',
          child: WidgetbookContractFieldWidth(
            child: const CatchRowTextLayout(child: CatchText('Guest list')),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDisclosureIcon,
  path: '[Core primitives]/Rows',
)
Widget catchDisclosureIconContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchDisclosureIcon',
      contractId: 'catch.index_row.disclosure',
      states: const ['row', 'link'],
      children: [
        WidgetbookContractStateCard(
          label: 'row',
          description: 'It ends on the edge of the row.',
          child: WidgetbookContractFieldWidth(
            child: CatchIndexRow(
              title: 'Sales',
              onTap: widgetbookNoop,
              end: const CatchRowEnd.opens(),
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'link',
          description: 'It ends a link to another screen.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              title: 'This week',
              action: const CatchSectionAction.opens(
                label: 'All events',
                onPressed: widgetbookNoop,
              ),
              children: const [],
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowDividerLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowDividerLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowDividerLayout',
      contractId: 'catch.section.row_divider',
      states: const ['edge', 'text'],
      children: [
        WidgetbookContractStateCard(
          label: 'edge',
          description: 'Rows of text alone: the line starts at the edge.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: [
                CatchIndexRow(
                  title: 'Sales',
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
                CatchIndexRow(
                  title: 'Sales',
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
              ],
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'text',
          description: 'Rows with a picture: the line starts under the text.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: [
                CatchIndexRow(
                  title: 'Guest list',
                  icon: CatchIcons.download,
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
                CatchIndexRow(
                  title: 'Payments',
                  icon: CatchIcons.download,
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
              ],
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionContentLayout,
  path: '[Core primitives]/Rows',
)
Widget catchSectionContentLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSectionContentLayout',
      contractId: 'catch.section.content',
      states: const ['rows', 'box'],
      children: [
        WidgetbookContractStateCard(
          label: 'rows',
          description: 'A row brings its own space.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              title: 'Money',
              children: [
                CatchIndexRow(
                  title: 'Sales',
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
              ],
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'box',
          description: 'Anything else gets a gap.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              title: 'Money',
              children: const [CatchSurface(child: CatchText('Ticket sales'))],
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchOverhangFitLayout,
  path: '[Core primitives]/Sections',
)
Widget catchOverhangFitLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchOverhangFitLayout',
      contractId: 'catch.section.overhang_fit',
      states: const ['beside', 'below'],
      children: [
        for (final (state, description, label) in const [
          ('beside', 'A short link ends the title line.', 'Change'),
          (
            'below',
            'A long link drops under the title.',
            'Change what happens after the answer',
          ),
        ])
          WidgetbookContractStateCard(
            label: state,
            description: description,
            child: WidgetbookContractFieldWidth(
              child: CatchSection(
                title: 'What happens next',
                action: CatchSectionAction(
                  label: label,
                  onPressed: widgetbookNoop,
                ),
                children: const [CatchText('The guest gets a message.')],
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionSurface,
  path: '[Core primitives]/Sections',
)
Widget catchSectionSurfaceContractStates(
  BuildContext context,
) => WidgetbookContractFrame(
  title: 'CatchSectionSurface',
  contractId: 'catch.section.surface',
  states: const ['list', 'row'],
  children: [
    WidgetbookContractStateCard(
      label: 'list',
      description: 'A whole list in one box, as on iPhone.',
      child: WidgetbookContractFieldWidth(
        child: CatchSectionSurface(
          child: CatchStack(
            children: [
              CatchIndexRow(
                title: 'Sales',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.opens(),
              ),
              CatchIndexRow(
                title: 'Getting paid',
                onTap: widgetbookNoop,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
        ),
      ),
    ),
    WidgetbookContractStateCard(
      label: 'row',
      description:
          'The first row of a list on Android: tight corners toward the next one.',
      child: WidgetbookContractFieldWidth(
        child: CatchSectionSurface(
          corners: const BorderRadius.vertical(
            top: Radius.circular(CatchRadius.lg),
            bottom: Radius.circular(CatchSpacing.s1),
          ),
          child: CatchIndexRow(
            title: 'Sales',
            onTap: widgetbookNoop,
            end: const CatchRowEnd.opens(),
          ),
        ),
      ),
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionSurfaceLayout,
  path: '[Core primitives]/Sections',
)
Widget catchSectionSurfaceLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSectionSurfaceLayout',
      contractId: 'catch.section.surface_layout',
      states: const ['rows', 'copy'],
      children: [
        WidgetbookContractStateCard(
          label: 'rows',
          description: 'A row meets the edge of the box.',
          child: WidgetbookContractFieldWidth(
            child: CatchRoot(
              register: CatchRegister.quiet,
              child: CatchSectionSurface(
                child: CatchIndexRow(
                  title: 'Sales',
                  onTap: widgetbookNoop,
                  end: const CatchRowEnd.opens(),
                ),
              ),
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'copy',
          description: 'A paragraph gets the inset of the box.',
          child: WidgetbookContractFieldWidth(
            child: CatchRoot(
              register: CatchRegister.quiet,
              child: const CatchSectionSurface(
                child: CatchText('Nothing is planned yet.'),
              ),
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchBoxScope,
  path: '[Core primitives]/Sections',
)
Widget catchBoxScopeContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchBoxScope',
      contractId: 'catch.surface.box_scope',
      states: const ['page', 'in-box'],
      children: [
        WidgetbookContractStateCard(
          label: 'page',
          description: 'A Host list on the page draws its box.',
          child: WidgetbookContractFieldWidth(
            child: CatchRoot(
              register: CatchRegister.quiet,
              // The card stands for the page here.
              child: CatchBoxScope(
                inBox: false,
                child: CatchSection(
                  children: [
                    CatchIndexRow(
                      title: 'Sales',
                      onTap: widgetbookNoop,
                      end: const CatchRowEnd.opens(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'in-box',
          description: 'The same list in a tile draws none.',
          child: WidgetbookContractFieldWidth(
            child: CatchRoot(
              register: CatchRegister.quiet,
              child: CatchSurface(
                child: CatchSection(
                  children: [
                    CatchIndexRow(
                      title: 'Sales',
                      onTap: widgetbookNoop,
                      end: const CatchRowEnd.opens(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPageTabsScope,
  path: '[Core patterns]/Viewport',
)
Widget catchPageTabsScopeContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchPageTabsScope',
      contractId: 'catch.screen_body.page_tabs_scope',
      states: const ['bar', 'tabs'],
      children: [
        WidgetbookContractStateCard(
          label: 'bar',
          description: 'The page starts a step below a bar.',
          child: WidgetbookContractFieldWidth(
            child: const CatchRoot(
              register: CatchRegister.quiet,
              child: CatchPageBody.screen(children: [CatchText('Tonight')]),
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'tabs',
          description: 'Under a view switcher it starts a little higher.',
          child: WidgetbookContractFieldWidth(
            child: const CatchRoot(
              register: CatchRegister.quiet,
              child: CatchPageTabsScope(
                child: CatchPageBody.screen(children: [CatchText('Tonight')]),
              ),
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionColumnsLayout,
  path: '[Core primitives]/Sections',
)
Widget catchSectionColumnsLayoutContractStates(BuildContext context) {
  Widget columns(List<String> labels) => WidgetbookContractFieldWidth(
    child: CatchSectionColumnsLayout(
      labels: labels,
      builder: (context, fits) => CatchSection(
        children: [
          if (fits)
            CatchStack.gridLine(
              gap: CatchStackGap.g4,
              children: [
                for (final label in labels)
                  CatchText(label, variant: CatchTextVariant.labelKicker),
              ],
            ),
          CatchIndexRow(
            title: 'Rhea Kapoor',
            subtitle: fits ? null : 'Coming: ${labels.join(', ')}',
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
        ],
      ),
    ),
  );
  return WidgetbookContractFrame(
    title: 'CatchSectionColumnsLayout',
    contractId: 'catch.section.columns_layout',
    states: const ['fits', 'too-narrow'],
    children: [
      WidgetbookContractStateCard(
        label: 'fits',
        description: 'Every label stands over its column.',
        child: columns(const ['Lunch', 'Dinner']),
      ),
      WidgetbookContractStateCard(
        label: 'too-narrow',
        description: 'One label is cut, so the row says it in words.',
        child: columns(const ['Lunch by the lake', 'Welcome drinks', 'Dinner']),
      ),
    ],
  );
}
