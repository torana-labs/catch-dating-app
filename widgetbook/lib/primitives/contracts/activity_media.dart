import 'package:catch_events/parts/activity_map_pin.dart';
import 'package:catch_events/parts/event_activity_badge.dart';
import 'package:catch_events/parts/event_activity_visuals.dart';
import 'package:catch_events/parts/event_backdrop_image.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPolaroid,
  path: '[Core primitives]/Media',
)
Widget catchPolaroidContractStates(BuildContext context) {
  final t = CatchTokens.of(context);
  return WidgetbookContractFrame(
    title: 'CatchPolaroid',
    contractId: 'catch.person_polaroid',
    states: const [
      'photo',
      'fallback-artwork',
      'read-only',
      'reactable',
      'long-copy',
      'text-scale',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'read-only',
        child: CatchPolaroid(
          media: ColoredBox(
            color: t.primarySoft,
            child: Icon(
              CatchIcons.person,
              size: CatchSpacing.s16,
              color: t.primary,
            ),
          ),
          kicker: 'Was at · Sundowner 5K',
          name: 'Maya, 29',
          meta: 'Designer · Bandra',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'reactable',
        child: CatchPolaroid(
          media: ColoredBox(
            color: t.raised,
            child: Icon(
              CatchIcons.person,
              size: CatchSpacing.s16,
              color: t.ink3,
            ),
          ),
          mediaOverlay: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: CatchInsets.contentDense,
              child: CatchBadge(
                label: 'LIKE',
                emphasis: CatchBadgeEmphasis.solid,
              ),
            ),
          ),
          kicker: 'Crossed paths',
          name: 'A long profile name, 31',
          meta: 'Runner · Lower Parel',
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPosterImage,
  path: '[Core primitives]/Media',
)
Widget catchPosterImageContractStates(BuildContext context) {
  final picture = EventBackdropImage(
    visual: eventActivityVisual(ActivityKind.socialRun, context: context),
  );
  return WidgetbookContractFrame(
    title: 'CatchPosterImage',
    contractId: 'catch.organizer_poster',
    states: const ['on-page', 'in-a-box', 'with-overlay'],
    children: [
      WidgetbookContractStateCard(
        label: 'on-page',
        child: SizedBox(
          height: WidgetbookPreviewLayout.mediaPanelHeight,
          child: CatchPosterImage(media: picture),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'in-a-box',
        child: CatchSurface(
          child: SizedBox(
            height: WidgetbookPreviewLayout.mediaPanelHeight,
            child: CatchPosterImage(media: picture),
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'with-overlay',
        child: SizedBox(
          height: WidgetbookPreviewLayout.mediaPanelHeight,
          child: CatchPosterImage(
            media: picture,
            mediaOverlay: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: CatchInsets.contentDense,
                child: CatchBadge(
                  label: 'Tonight',
                  emphasis: CatchBadgeEmphasis.solid,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: MapPreview,
  path: '[Core primitives]/Product composites',
)
Widget catchMapPreviewContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'MapPreview',
    contractId: 'catch.map_preview',
    states: [
      'exact-location',
      'missing-coordinate',
      'network-disabled',
      'android-lite-mode',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'exact-location / network-disabled',
        child: SizedBox(
          height: WidgetbookPreviewLayout.mediaPanelHeight,
          child: MapPreview(
            coordinate: LocationCoordinate(19.076, 72.8777),
            fallbackLabel: 'Bandra meeting point',
            enableNetworkTiles: false,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'missing-coordinate',
        child: SizedBox(
          height: WidgetbookPreviewLayout.mediaPanelHeight,
          child: MapPreview(
            coordinate: null,
            fallbackLabel: 'Location unavailable',
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: EventActivityBadge,
  path: '[Core primitives]/Product composites',
)
Widget eventActivityStampContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'EventActivityBadge',
    contractId: 'catch.event_card.activity_stamp',
    states: const ['default', 'custom-size', 'activity-variants'],
    children: [
      WidgetbookContractStateCard(
        label: 'default',
        child: EventActivityBadge(
          visual: eventActivityVisual(ActivityKind.socialRun, context: context),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'custom-size',
        child: EventActivityBadge(
          visual: eventActivityVisual(ActivityKind.dinner, context: context),
          size: 64,
          iconSize: 30,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'activity-variants',
        child: WidgetbookContractWrap(
          children: [
            EventActivityBadge(
              visual: eventActivityVisual(
                ActivityKind.socialRun,
                context: context,
              ),
            ),
            EventActivityBadge(
              visual: eventActivityVisual(
                ActivityKind.dinner,
                context: context,
              ),
            ),
            EventActivityBadge(
              visual: eventActivityVisual(
                ActivityKind.pickleball,
                context: context,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: ActivityMapPin,
  path: '[Core primitives]/Activity',
)
Widget catchActivityMapPinContractStates(BuildContext context) {
  return const WidgetbookContractFrame(
    title: 'ActivityMapPin',
    contractId: 'catch.activity_map_pin',
    states: ['dot', 'resting', 'selected', 'tappable'],
    children: [
      WidgetbookContractStateCard(
        label: 'dot',
        child: ActivityMapPin(activityKind: ActivityKind.socialRun),
      ),
      WidgetbookContractStateCard(
        label: 'resting',
        child: ActivityMapPin(
          activityKind: ActivityKind.pickleball,
          label: 'Pickleball · Sat',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'selected',
        child: ActivityMapPin(
          activityKind: ActivityKind.dinner,
          selected: true,
          label: 'Dinner · Fri',
        ),
      ),
      WidgetbookContractStateCard(
        label: 'tappable',
        child: ActivityMapPin(
          activityKind: ActivityKind.pubQuiz,
          label: 'Pub quiz · Tue',
          onTap: widgetbookNoop,
        ),
      ),
    ],
  );
}
