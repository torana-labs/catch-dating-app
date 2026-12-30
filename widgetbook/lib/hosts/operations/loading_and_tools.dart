import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Action card states',
  type: CatchEmptyState,
  path: '[P1 product surfaces]/Host operations/Composed sections',
)
Widget hostEmptyStateStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'CatchEmptyState',
    contractId: 'component.host.empty_action_card',
    children: [
      WidgetbookPageStateCard(
        label: 'first event',
        child: WidgetbookHostHomeSectionFrame(
          child: CatchEmptyState.because(
            CatchEmptyReason.firstUse(
              title: 'Create your first event',
              message: 'Guests book it from your page.',
              action: CatchEmptyAction(label: 'New event', onPressed: () {}),
            ),
            icon: CatchIcons.event,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'first organizer',
        child: WidgetbookHostHomeSectionFrame(
          child: CatchEmptyState.because(
            CatchEmptyReason.firstUse(
              title: 'No organizer yet',
              message: 'An organizer has its own page, events and people.',
              action: CatchEmptyAction(
                label: 'New organizer',
                onPressed: () {},
              ),
            ),
            icon: CatchIcons.event,
          ),
        ),
      ),
    ],
  );
}

// Exact host coverage entries. These point narrow promoted classes at the
// catalog route/component state that renders the owning workflow.
