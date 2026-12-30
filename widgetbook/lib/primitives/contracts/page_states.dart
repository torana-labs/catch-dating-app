// ignore_for_file: implementation_imports
// The message layout and the page outline are internal to catch_ui; the
// catalog is where they are looked at.

import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_message_layout.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_page_layout.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchStatusState,
  path: '[Core primitives]/Feedback',
)
Widget catchStatusStateContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchStatusState',
      contractId: 'catch.empty_state.status',
      states: const ['status', 'with-action', 'working'],
      children: [
        WidgetbookContractStateCard(
          label: 'status',
          child: CatchStatusState(
            icon: CatchIcons.time,
            title: 'Under review',
            message: 'Your application is saved.',
          ),
        ),
        WidgetbookContractStateCard(
          label: 'with-action',
          child: CatchStatusState(
            icon: CatchIcons.time,
            title: 'Update required',
            message: 'A new version is available.',
            action: CatchEmptyAction(
              label: 'Update now',
              onPressed: widgetbookNoop,
            ),
          ),
        ),
        const WidgetbookContractStateCard(
          label: 'working',
          child: CatchStatusState.working(
            title: 'Setting up your defaults',
            message: 'This takes a moment.',
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMessageLayout,
  path: '[Core primitives]/Feedback',
)
Widget catchMessageLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchMessageLayout',
      contractId: 'catch.empty_state.message_layout',
      states: const ['icon', 'working', 'with-action'],
      children: [
        WidgetbookContractStateCard(
          label: 'icon',
          child: CatchMessageLayout(
            icon: CatchIcons.offline,
            title: 'We couldn’t load your events',
          ),
        ),
        const WidgetbookContractStateCard(
          label: 'working',
          child: CatchMessageLayout(icon: null, title: 'Switching accounts'),
        ),
        WidgetbookContractStateCard(
          label: 'with-action',
          child: CatchMessageLayout(
            icon: CatchIcons.offline,
            title: 'We couldn’t load your events',
            message: 'Check your connection and try again.',
            actions: [
              CatchButton(
                label: 'Try again',
                variant: CatchButtonVariant.secondary,
                onPressed: widgetbookNoop,
              ),
            ],
          ),
        ),
      ],
    );

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchSkeletonPageLayout,
  path: '[Core primitives]/Loading',
)
Widget catchSkeletonPageLayoutContractStates(BuildContext context) =>
    WidgetbookContractFrame(
      title: 'CatchSkeletonPageLayout',
      contractId: 'catch.skeleton.page_layout',
      states: const [
        'rows',
        'cards',
        'chat',
        'detail',
        'form',
        'numbers',
        'photos',
        'table',
        'map',
      ],
      children: [
        for (final shape in CatchSkeletonBlock.values)
          WidgetbookContractStateCard(
            label: shape.name,
            child: CatchSkeletonPageLayout(shape: shape),
          ),
      ],
    );
