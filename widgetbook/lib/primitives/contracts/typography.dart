import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchIndexRow,
  path: '[Core primitives]/Lists',
)
Widget catchIndexRowContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookContractFrame(
    title: 'CatchIndexRow',
    contractId: 'catch.index_row',
    states: const [
      'default',
      'selected',
      'leading',
      'trailing',
      'stacked',
      'disabled',
      'marker',
      'date',
      'progress',
      'action',
      'action-busy',
      'answer',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'default',
        child: CatchIndexRow(
          title: 'Dinner',
          onTap: widgetbookNoop,
          end: const CatchRowEnd.opens(),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected with leading and value',
        child: CatchIndexRow(
          title: 'Social run',
          selected: true,
          leading: CatchStatusIndicator(color: t.accent),
          end: const CatchRowEnd.value('12'),
          onTap: widgetbookNoop,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'stacked with subtitle and footer',
        child: CatchIndexRow(
          title: 'Sunday Long Run',
          subtitle: '6:30 am · Carter Road jetty',
          leading: const CatchAvatar.monogram(
            size: 56,
            ground: CatchBandGround.pink,
            initials: '1',
            variant: CatchAvatarVariant.square,
          ),
          footer: const CatchText(
            '₹500 · 12 spots left',
            variant: CatchTextVariant.labelAction,
          ),
          onTap: widgetbookNoop,
          end: const CatchRowEnd.opens(),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'disabled',
        child: CatchIndexRow(
          title: 'Coming soon',
          onTap: null,
          end: CatchRowEnd.none(),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'marker',
        description: 'A roomy task row: a tone dot, the title and a subtitle.',
        child: CatchIndexRow(
          title: 'A place opened up',
          subtitle: 'Offer it to Nikhil, first on the waitlist',
          marker: CatchIndexRowTone.info,
          density: CatchIndexRowSize.roomy,
          onTap: null,
          end: CatchRowEnd.none(),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'date',
        description: 'An event row led by its format-tinted date tile.',
        child: CatchIndexRow(
          title: 'Long Table Supper',
          meta: '8:00 PM · 14 of 14 booked',
          date: CatchIndexRowDate(
            day: 'Wed',
            date: '4',
            format: CatchFormat.dinner,
          ),
          density: CatchIndexRowSize.regular,
          onTap: widgetbookNoop,
          end: CatchRowEnd.value('Full', tone: CatchIndexRowTone.success),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'progress',
        description: 'Meta, status and the fill meter under the text.',
        child: CatchIndexRow(
          title: 'Salt Air Social Run',
          meta: '6:30 AM · 32 of 40 booked',
          progress: CatchIndexRowProgress(value: 32, max: 40, label: 'Booked'),
          date: CatchIndexRowDate(
            day: 'Sun',
            date: '1',
            format: CatchFormat.run,
          ),
          density: CatchIndexRowSize.regular,
          onTap: widgetbookNoop,
          end: CatchRowEnd.value('8 left'),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'action',
        description: 'One secondary button at the end; the row stays still.',
        child: CatchIndexRow(
          title: '2 people want in',
          subtitle: 'Ishaan and Zoya asked to join tonight',
          marker: CatchIndexRowTone.warning,
          density: CatchIndexRowSize.roomy,
          onTap: null,
          end: CatchRowEnd.action(label: 'Review', onPressed: widgetbookNoop),
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'action-busy',
        description: 'The pressed button works; the rest of the row stays.',
        child: CatchIndexRow(
          title: 'Ishaan Rao',
          subtitle: 'Asked to join tonight',
          onTap: widgetbookNoop,
          end: CatchRowEnd.action(
            label: 'Remove',
            busy: true,
            onPressed: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'answer',
        description: 'Two to four buttons that answer the row in place.',
        child: CatchIndexRow(
          title: 'Leela Shah',
          subtitle: 'Booked, not checked in',
          density: CatchIndexRowSize.compact,
          onTap: null,
          end: CatchRowEnd.answer(
            options: const [
              CatchOption(value: true, label: 'Came'),
              CatchOption(value: false, label: 'Didn’t come'),
            ],
            value: true,
            onChanged: (_) {},
          ),
        ),
      ),
    ],
  );
}
