import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_body.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/pile_choice_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

import '../../support/forms/forms_fixtures.dart';

/// An application form's Sort view: the people still to sort, and several of
/// them picked to move together.
final hostApplicationSortCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_application_sort',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) => _sort(),
  ),
  ScreenCaptureEntry(
    id: 'host_application_sort_picking',
    routeIds: const <String>['hostFormBuilderScreen'],
    device: CaptureDevice.claudePhone390,
    builder: (_) =>
        _sort(picked: const {'application-tara', 'application-nikhil'}),
  ),
];

Widget _sort({Set<String>? picked}) => CatchRoot(
  child: Builder(
    builder: (context) {
      final l10n = context.l10n;
      return CatchViewScreen<HostResponsesView>(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Join the Sunday run',
          kicker: l10n.hostFormsResponsesKicker(
            kind: l10n.hostFormsKindApplication,
            count: 61,
          ),
          back: CatchTopBarBack(label: l10n.hostFormsBack, onPressed: () {}),
          action: CatchTopBarAction(
            label: l10n.hostFormsShareTitle,
            onPressed: () {},
          ),
        ),
        label: l10n.hostFormsResponsesViews,
        selected: HostResponsesView.sort,
        onSelected: (_) {},
        views: [
          CatchScreenView(
            value: HostResponsesView.sort,
            label: l10n.hostSortView,
            dock: picked == null
                ? null
                : CatchDock.custom(
                    header: CatchText(
                      l10n.hostSortMovePicked(count: picked.length),
                      tone: CatchTextTone.secondary,
                    ),
                    child: HostPileChoiceRow(onMove: (_) {}),
                  ),
            body: HostApplicationSortBody(
              state: HostApplicationSortState(
                entries: [
                  ...formEntries,
                  formEntry(
                    id: 'meera',
                    name: 'Meera Joshi',
                    pile: HostApplicationPile.letIn,
                  ),
                  formEntry(
                    id: 'rohan',
                    name: 'Rohan Das',
                    pile: HostApplicationPile.maybe,
                  ),
                ],
              ),
              tab: HostPileFilter.toSort,
              now: formsNow,
              onTab: (_) {},
              onOpen: (_) {},
              onMove: (_, _) {},
              onLoadMore: () {},
              onRetry: () {},
              picked: picked,
              onPick: (_) {},
              onPicking: () {},
              onPickAll: () {},
              onFilters: () {},
            ),
          ),
          CatchScreenView(
            value: HostResponsesView.responses,
            label: l10n.hostFormsResponsesViewResponses,
            body: const SizedBox.shrink(),
          ),
          CatchScreenView(
            value: HostResponsesView.results,
            label: l10n.hostFormsResponsesViewResults,
            body: const SizedBox.shrink(),
          ),
        ],
      );
    },
  ),
);
