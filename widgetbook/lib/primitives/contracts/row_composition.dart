// Corpus annotations name internal owners; all construction uses public APIs.
// catch_row_geometry_is_internal still forbids direct renderer construction.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
// Internal types identify the rendered owner for corpus coverage. Public
// Section and row APIs construct every specimen below.
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end_layout.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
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
import 'package:catch_ui/src/primitives/catch_row_tap_layout.dart';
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
  title: 'Section owns the perimeter; the row owns interaction',
  contractId: 'catch.section',
  states: const ['resting'],
  children: [
    CatchSection(
      title: 'People',
      children: [
        CatchLinkRow(title: 'Riya', value: '2 events', onTap: () {}),
        CatchLinkRow(title: 'Manan', value: 'New', onTap: () {}),
        CatchFactRow(label: 'Asha', value: ''),
      ],
    ),
  ],
);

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
  type: CatchIndexRow,
  path: '[Core primitives]/Rows',
)
Widget catchIndexRowContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchIndexRow',
      contractId: 'catch.index_row',
      states: const ['starts', 'ends'],
      children: [
        WidgetbookContractStateCard(
          label: 'starts',
          description: 'What the rows by job put in front of their text.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: [
                const CatchEventRow(
                  title: 'Long Table Supper',
                  date: CatchIndexRowDate(
                    day: 'Wed',
                    date: '4',
                    format: CatchFormat.dinner,
                  ),
                  onTap: null,
                ),
                const CatchPersonRow(name: 'Dev Patel'),
                CatchFactRow(
                  icon: CatchIcons.download,
                  label: 'Guest list',
                  value: null,
                ),
                const CatchFactRow(rank: 1, label: 'Table Six', value: null),
                const CatchTaskRow(
                  title: 'Arrival message',
                  tone: CatchIndexRowTone.warning,
                  onTap: widgetbookNoop,
                ),
              ],
            ),
          ),
        ),
        WidgetbookContractStateCard(
          label: 'ends',
          description: 'The closed list a row ends in, one of each.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: [
                const CatchFactRow(label: 'Nothing', value: null),
                const CatchLinkRow(title: 'Opens', onTap: widgetbookNoop),
                const CatchFactRow(label: 'Waitlist', value: '4'),
                const CatchPersonRow(
                  name: 'Dev Patel',
                  action: CatchRowEndAction(
                    label: 'Check in',
                    onPressed: widgetbookNoop,
                  ),
                ),
                CatchSettingRow(
                  title: 'Waitlist when it’s full',
                  value: true,
                  onChanged: (_) {},
                ),
                CatchChoiceRow(
                  title: 'Vegetarian',
                  selected: true,
                  onTap: widgetbookNoop,
                ),
              ],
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
                child: const CatchFactRow(
                  label: 'Practice the live screens',
                  value: 'With made-up guests and your real plan',
                  action: CatchRowEndAction(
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
  type: CatchRowTapMarker,
  path: '[Core primitives]/Rows',
)
Widget catchRowTapMarkerContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowTapMarker',
      contractId: 'catch.index_row.tap_marker',
      states: const ['row'],
      children: [
        WidgetbookContractStateCard(
          label: 'row',
          description: 'The whole row takes the tap.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: const [
                CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
              ],
            ),
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchRowTapLayout,
  path: '[Core primitives]/Rows',
)
Widget catchRowTapLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchRowTapLayout',
      contractId: 'catch.index_row.tap_layout',
      states: const ['margin'],
      children: [
        WidgetbookContractStateCard(
          label: 'margin',
          description: 'Press the grey beside the words: the row opens.',
          child: WidgetbookContractFieldWidth(
            child: CatchSection(
              children: const [
                CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
              ],
            ),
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
            child: CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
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
                CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
                CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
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
                CatchLinkRow(
                  title: 'Guest list',
                  icon: CatchIcons.download,
                  onTap: widgetbookNoop,
                ),
                CatchLinkRow(
                  title: 'Payments',
                  icon: CatchIcons.download,
                  onTap: widgetbookNoop,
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
              children: [CatchLinkRow(title: 'Sales', onTap: widgetbookNoop)],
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
              CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
              CatchLinkRow(title: 'Getting paid', onTap: widgetbookNoop),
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
          child: CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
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
                child: CatchLinkRow(title: 'Sales', onTap: widgetbookNoop),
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
Widget catchBoxScopeContractStates(
  BuildContext context,
) => WidgetbookContractFrame(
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
              children: [CatchLinkRow(title: 'Sales', onTap: widgetbookNoop)],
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
              children: [CatchLinkRow(title: 'Sales', onTap: widgetbookNoop)],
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
