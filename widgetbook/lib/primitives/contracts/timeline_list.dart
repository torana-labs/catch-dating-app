import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const _copy = CatchTimelineListCopy(done: 'Done', current: 'Now', next: 'Next');

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchTimelineList,
  path: '[Core patterns]/Sections',
)
Widget catchTimelineListContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchTimelineList',
      contractId: 'catch.section.timeline_list',
      states: const [
        'done',
        'current',
        'current-warning',
        'current-danger',
        'next',
        'times',
        'opens',
      ],
      children: [
        for (final (label, tone) in const [
          ('neutral', CatchSectionStepTone.neutral),
          ('warning', CatchSectionStepTone.warning),
          ('danger', CatchSectionStepTone.danger),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchTimelineList(
              copy: _copy,
              steps: [
                const CatchSectionStep(
                  title: 'Someone nominated Moonmoth',
                  subtitle: 'Catch built a page from luma.com/moonmoth',
                  meta: 'Mon 28 Oct',
                  status: CatchSectionStepStatus.done,
                ),
                CatchSectionStep(
                  title: 'You asked to claim it',
                  subtitle: 'We check claims within a day',
                  meta: 'Today',
                  status: CatchSectionStepStatus.current,
                  tone: tone,
                ),
                const CatchSectionStep(
                  title: 'Run your page',
                  subtitle: 'Edit it, add photos, connect payments',
                  meta: 'Next',
                  status: CatchSectionStepStatus.next,
                ),
              ],
            ),
          ),
        const WidgetbookContractStateCard(
          label: 'times',
          description: 'The plan of a night. A step that opens has a chevron.',
          child: CatchTimelineList(
            copy: _copy,
            steps: [
              CatchSectionStep(
                time: '7:30',
                title: 'Doors and hellos',
                subtitle: '30 min',
                status: CatchSectionStepStatus.done,
                onTap: widgetbookNoop,
              ),
              CatchSectionStep(
                time: '8:00',
                title: 'Quiz rounds',
                subtitle: '100 min',
                meta: 'Now',
                status: CatchSectionStepStatus.current,
                onTap: widgetbookNoop,
              ),
              CatchSectionStep(
                time: '9:40',
                title: 'Goodbyes',
                subtitle: '20 min',
                status: CatchSectionStepStatus.next,
                onTap: widgetbookNoop,
              ),
            ],
          ),
        ),
      ],
    );
