import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchDataBody,
  path: '[Core primitives]/Sections',
)
Widget catchDataBodyContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchDataBody',
      contractId: 'catch.screen_body.data',
      states: const ['loading', 'ready', 'empty', 'failed', 'header'],
      children: [
        for (final (label, data, header) in const [
          ('loading', CatchData<List<String>>.loading(), false),
          (
            'ready',
            CatchData<List<String>>.ready(['Asha Rao', 'Kabir Shah']),
            false,
          ),
          (
            'empty',
            CatchData<List<String>>.empty(
              CatchEmptyState(
                title: 'No guests yet',
                message: 'Everyone who books shows here.',
              ),
            ),
            false,
          ),
          (
            'failed',
            CatchData<List<String>>.failed(
              CatchErrorState(
                title: 'The guests didn’t load',
                message: 'Check your connection and try again.',
                retryLabel: 'Try again',
                onRetry: widgetbookNoop,
              ),
            ),
            false,
          ),
          ('header', CatchData<List<String>>.loading(), true),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchDataBody<List<String>>(
              data: data,
              sample: const [
                CatchSkeleton.samplePersonName,
                CatchSkeleton.samplePersonName,
              ],
              header: header
                  ? CatchPageTabBar<int>.segmented(
                      selected: 0,
                      label: 'Period',
                      onChanged: (_) {},
                      options: const [
                        CatchOption(value: 0, label: 'This week'),
                        CatchOption(value: 1, label: 'All'),
                      ],
                    )
                  : null,
              sections: (guests) => [
                CatchSection(
                  title: 'Guests',
                  children: [
                    for (final guest in guests)
                      CatchIndexRow(
                        title: guest,
                        onTap: widgetbookNoop,
                        end: const CatchRowEnd.opens(),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchAsyncBody,
  path: '[Core primitives]/Sections',
)
Widget catchAsyncBodyContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchAsyncBody',
      contractId: 'catch.async_value.body',
      states: const ['loading', 'ready', 'empty', 'failed'],
      children: [
        for (final (label, value) in const [
          ('loading', AsyncValue<List<String>>.loading()),
          ('ready', AsyncValue<List<String>>.data(['Asha Rao', 'Kabir Shah'])),
          ('empty', AsyncValue<List<String>>.data([])),
          (
            'failed',
            AsyncValue<List<String>>.error(
              NetworkException('unavailable', 'Offline'),
              StackTrace.empty,
            ),
          ),
        ])
          WidgetbookContractStateCard(
            label: label,
            child: CatchAsyncBody<List<String>>(
              value: value,
              sample: const [CatchSkeleton.samplePersonName],
              onRetry: widgetbookNoop,
              empty: (guests) => guests.isEmpty
                  ? const CatchEmptyState(title: 'No guests yet')
                  : null,
              sections: (guests) => [
                CatchSection(
                  title: 'Guests',
                  children: [
                    for (final guest in guests)
                      CatchIndexRow(
                        title: guest,
                        onTap: null,
                        end: const CatchRowEnd.none(),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
