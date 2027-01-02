// The Host sample clears the internal box scope its card sets.
// ignore_for_file: implementation_imports

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchListSection,
  path: '[Core primitives]/Sections',
)
Widget catchListSectionContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchSection()',
    contractId: 'catch.section.list',
    states: const [
      'system-note',
      'system-action',
      'system-empty',
      'system-spaced',
      'system-no-dividers',
      'host-boxed',
    ],
    children: [
      for (final (label, description, section) in [
        (
          'system-note',
          'Task rows under a muted note; the section draws the lines.',
          CatchSection(
            title: 'Needs you',
            action: const CatchSectionAction.fact('3 before doors'),
            children: const [
              CatchIndexRow(
                title: '2 people want in',
                subtitle: 'Ishaan and Zoya asked to join tonight',
                marker: CatchIndexRowTone.warning,
                density: CatchIndexRowSize.roomy,
                onTap: null,
                end: CatchRowEnd.action(
                  label: 'Review',
                  onPressed: widgetbookNoop,
                ),
              ),
              CatchIndexRow(
                title: 'A place opened up',
                subtitle: 'Offer it to Nikhil, first on the waitlist',
                marker: CatchIndexRowTone.info,
                density: CatchIndexRowSize.roomy,
                onTap: null,
                end: CatchRowEnd.action(
                  label: 'Offer',
                  onPressed: widgetbookNoop,
                ),
              ),
            ],
          ),
        ),
        (
          'system-action',
          'Event rows under a quiet action.',
          CatchSection(
            title: 'This week',
            action: const CatchSectionAction(
              label: 'All events',
              onPressed: widgetbookNoop,
            ),
            children: [
              const CatchIndexRow(
                title: 'Salt Air Social Run',
                meta: '6:30 AM · 32 of 40 booked',
                progress: CatchIndexRowProgress(
                  value: 32,
                  max: 40,
                  label: 'Booked',
                ),
                date: CatchIndexRowDate(
                  day: 'Sun',
                  date: '1',
                  format: CatchFormat.run,
                ),
                density: CatchIndexRowSize.regular,
                onTap: widgetbookNoop,
                end: CatchRowEnd.value('8 left'),
              ),
              const CatchIndexRow(
                title: 'Long Table Supper',
                meta: '8:00 PM · 14 of 14 booked',
                progress: CatchIndexRowProgress(
                  value: 14,
                  max: 14,
                  label: 'Booked',
                ),
                date: CatchIndexRowDate(
                  day: 'Wed',
                  date: '4',
                  format: CatchFormat.dinner,
                ),
                density: CatchIndexRowSize.regular,
                onTap: widgetbookNoop,
                end: CatchRowEnd.value('Full', tone: CatchIndexRowTone.success),
              ),
              CatchIndexRow(
                title: 'Untitled event',
                meta: 'No date yet',
                date: CatchIndexRowDate.none(CatchIcons.edit),
                density: CatchIndexRowSize.regular,
                onTap: widgetbookNoop,
                end: const CatchRowEnd.opens(),
              ),
            ],
          ),
        ),
        (
          'system-empty',
          'No rows: the empty copy under the title.',
          CatchSection(
            title: 'Needs you',
            empty: 'Nothing needs you before doors.',
            children: const [],
          ),
        ),
        (
          'system-spaced',
          'Separate cards: no lines, 12 px between them.',
          CatchSection(
            title: 'What matters most',
            dividers: CatchSectionPlacement.spaced,
            children: const [
              CatchSurface(child: CatchText('Meet as many people as possible')),
              CatchSurface(child: CatchText('Close games')),
            ],
          ),
        ),
        (
          'system-no-dividers',
          'A stat row: no lines.',
          CatchSection(
            title: 'Last 30 days',
            action: const CatchSectionAction(
              label: 'Insights',
              onPressed: widgetbookNoop,
            ),
            dividers: CatchSectionPlacement.none,
            children: const [
              CatchStack(
                direction: CatchStackDirection.row,
                equal: true,
                children: [
                  CatchMetricTile.stat(
                    label: 'Bookings',
                    value: '312',
                    note: 'Up 18%',
                    noteTone: CatchMetricTileTone.success,
                  ),
                  CatchMetricTile.stat(
                    label: 'Came back',
                    value: '41%',
                    note: 'of guests rebooked',
                  ),
                ],
              ),
            ],
          ),
        ),
        (
          'host-boxed',
          'In Host a list boxes itself and its heading lines up with the text: '
              'one box on iPhone, one piece per row on Android. A row on its '
              'own is its own box.',
          CatchRoot(
            register: CatchRegister.quiet,
            // The card stands for the page here.
            child: CatchBoxScope(
              inBox: false,
              child: CatchStack(
                children: [
                  CatchSection(
                    title: 'Drafts',
                    children: const [
                      CatchIndexRow(
                        title: 'Rooftop Quiz',
                        meta: '8:00 PM · details to add',
                        onTap: widgetbookNoop,
                        end: CatchRowEnd.value('Draft'),
                      ),
                      CatchIndexRow(
                        title: 'Clay and Coffee',
                        meta: '11:00 AM · details to add',
                        onTap: widgetbookNoop,
                        end: CatchRowEnd.value('Draft'),
                      ),
                    ],
                  ),
                  const CatchIndexRow(
                    title: 'Export people',
                    onTap: widgetbookNoop,
                    end: CatchRowEnd.opens(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ])
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: SizedBox(
            width: WidgetbookPreviewLayout.standardContractWidth,
            child: section,
          ),
        ),
    ],
  );
}
