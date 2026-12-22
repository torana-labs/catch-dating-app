import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/cross_paths_event_consent_section.dart';
import 'package:catch_pages/event/cross_paths_event_consent_state.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'fixtures.dart';

const _path = '[Event Detail]/Page';

@widgetbook.UseCase(name: 'Full page', type: EventDetailBody, path: _path)
Widget eventDetailBodyFullPage(BuildContext context) => _EventPagePreview(
  state: eventPageStateFrom(
    page: buildEventPage(
      widgetbookEvent,
      organizer: widgetbookEventsOrganizer,
      reviews: widgetbookEventsReviews,
      moreEvents: widgetbookEventsAgendaEvents(),
    ),
    event: widgetbookEvent,
    reviews: widgetbookEventsReviews,
    l10n: context.l10n,
    now: widgetbookEventsNow,
    canWriteReview: true,
    yourPlace: const EventPageYourPlace(companion: true, invite: true),
  ),
);

@widgetbook.UseCase(name: 'Empty sections', type: EventDetailBody, path: _path)
Widget eventDetailBodyEmptySections(BuildContext context) => _EventPagePreview(
  state: eventPageStateFrom(
    page: buildEventPage(widgetbookEventDetailFixture()),
    event: widgetbookEventDetailFixture(),
    l10n: context.l10n,
    now: widgetbookEventsNow,
  ),
);

@widgetbook.UseCase(name: 'Loading', type: EventDetailLoadingBody, path: _path)
Widget eventDetailBodyLoading(BuildContext context) =>
    const CatchRoot(child: CatchScreen(body: EventDetailLoadingBody()));

class _EventPagePreview extends StatelessWidget {
  const _EventPagePreview({required this.state});

  final EventPageState state;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      body: EventDetailBody(
        state: state,
        enableMapNetworkTiles: false,
        onOpenOrganizer: () {},
        onOpenMap: () {},
        onOpenEvent: (_) {},
        onOpenCompanion: () {},
        onInvite: (_) {},
        onWriteReview: () {},
        onMessageHost: () {},
      ),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Cross Paths consent states',
  type: CrossPathsEventConsentSection,
  path: '[Event Detail]/Sections',
)
Widget crossPathsEventConsentStates(BuildContext context) {
  Widget state({bool enabled = false, bool loaded = true}) => IgnorePointer(
    child: CrossPathsEventConsentSection(
      state: CrossPathsEventConsentSectionState(
        visible: true,
        enabled: enabled,
        loaded: loaded,
        pending: false,
        unavailable: false,
      ),
      onChanged: (_) {},
    ),
  );

  return WidgetbookScrollCatalogFrame(
    title: 'CrossPathsEventConsentSection',
    catalogId: 'section.event.cross_paths_consent',
    children: [
      WidgetbookPageStateCard(label: 'available and off', child: state()),
      WidgetbookPageStateCard(label: 'enabled', child: state(enabled: true)),
      WidgetbookPageStateCard(label: 'loading', child: state(loaded: false)),
      WidgetbookPageStateCard(
        label: 'text scale 2',
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: state(),
        ),
      ),
    ],
  );
}
