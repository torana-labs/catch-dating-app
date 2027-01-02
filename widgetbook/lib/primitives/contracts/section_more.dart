// The case names its internal owner; construction uses CatchSection.
// ignore_for_file: implementation_imports

import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_more_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSectionMoreRow,
  path: '[Core primitives]/Sections',
)
Widget catchSectionMoreRowContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSectionMoreRow',
      contractId: 'catch.section.more_row',
      states: const ['more', 'loading', 'failed', 'cards', 'emptySoFar'],
      children: [
        for (final (label, more, dividers) in const [
          (
            'more',
            CatchSectionMore(label: 'Show 12 more', onPressed: widgetbookNoop),
            CatchSectionPlacement.between,
          ),
          (
            'loading',
            CatchSectionMore(
              label: 'Show more',
              status: CatchButtonStatus.loading,
              onPressed: widgetbookNoop,
            ),
            CatchSectionPlacement.between,
          ),
          (
            'failed',
            CatchSectionMore(
              label: 'Try again',
              error: 'Couldn’t load more.',
              onPressed: widgetbookNoop,
            ),
            CatchSectionPlacement.between,
          ),
          (
            'cards',
            CatchSectionMore(label: 'Show more', onPressed: widgetbookNoop),
            CatchSectionPlacement.spaced,
          ),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchSection(
              title: 'Guests',
              dividers: dividers,
              more: more,
              children: const [
                CatchIndexRow(
                  title: 'Asha Rao',
                  subtitle: 'Booked 2 places',
                  onTap: widgetbookNoop,
                  end: CatchRowEnd.opens(),
                ),
                CatchIndexRow(
                  title: 'Kabir Shah',
                  subtitle: 'Booked 1 place',
                  onTap: widgetbookNoop,
                  end: CatchRowEnd.opens(),
                ),
              ],
            ),
          ),
        const WidgetbookContractStateCard(
          label: 'emptySoFar',
          child: CatchSection(
            title: 'Guests',
            empty: 'Nobody matches so far.',
            more: CatchSectionMore(
              label: 'Show more',
              onPressed: widgetbookNoop,
            ),
            children: [],
          ),
        ),
      ],
    );
