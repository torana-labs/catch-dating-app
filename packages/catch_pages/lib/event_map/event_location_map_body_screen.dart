import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_pages/event_map/event_location_map_state.dart';
import 'package:catch_pages/event_map/event_map_view_model.dart';
import 'package:catch_pages/event_map/widgets/event_pins_map.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventLocationMapScreen extends StatelessWidget {
  const EventLocationMapScreen({
    super.key,
    required this.state,
    required this.onGetDirections,
    this.directionsPending = false,
    this.directionsFailed = false,
  });

  final EventLocationMapState state;
  final VoidCallback? onGetDirections;
  final bool directionsPending;

  /// The maps app did not open; said over the button.
  final bool directionsFailed;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    if (!state.hasExactStartingPoint) {
      return SafeArea(
        child: CatchErrorState(
          title: context
              .l10n
              .eventsEventLocationMapBodyScreenTitleLocationUnavailable,
          message: context
              .l10n
              .eventsEventLocationMapBodyScreenMessageThisEventDoesNot,
          actions: const [CatchErrorBackButton()],
        ),
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: EventPinsMap(
            items: [
              EventMapItem(
                event: state.event,
                status: EventTileStatus.open,
                pinLabel: state.locationName,
              ),
            ],
            initialCenter: state.startingPoint!,
            initialZoom: 15.5,
            selectedEventId: state.event.id,
            labelFillsWidth: true,
            enableNetworkTiles: state.enableNetworkTiles,
          ),
        ),
        Positioned(
          // The sheet floats 8 in from these and clears the home indicator.
          left: CatchSpacing.s2,
          right: CatchSpacing.s2,
          bottom: CatchSpacing.s2,
          child: SafeArea(
            top: false,
            bottom: false,
            child: CatchSheet.contained(
              scrim: false,
              overMap: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  gapH8,
                  Row(
                    children: [
                      CatchIconTile(
                        icon: CatchIcons.location,
                        iconColor: t.ink,
                        backgroundColor: t.tile,
                        size: CatchLayout.eventInfoTileExtent,
                        iconSize: CatchIconSize.row,
                      ),
                      const SizedBox(width: CatchSpacing.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CatchText(
                              state.locationName,
                              variant: CatchTextVariant.titleRow,
                            ),
                            if (state.event.effectiveMeetingLocation?.address
                                    ?.trim()
                                case final address?
                                when address.isNotEmpty) ...[
                              gapH2,
                              CatchText(
                                address,
                                variant: CatchTextVariant.bodySmall,
                                tone: CatchTextTone.secondary,
                              ),
                            ],
                            if (state.locationNotes != null) ...[
                              gapH2,
                              CatchText(
                                state.locationNotes!,
                                variant: CatchTextVariant.bodySmall,
                                tone: CatchTextTone.secondary,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CatchSpacing.s3),
                  if (directionsFailed) ...[
                    CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: context
                          .l10n
                          .eventsEventLocationMapDirectionsOpenFailed,
                    ),
                    const SizedBox(height: CatchSpacing.s3),
                  ],
                  CatchButton(
                    label: context
                        .l10n
                        .eventsEventLocationMapBodyScreenLabelGetDirections,
                    leading: CatchIcon(
                      CatchIcons.directions,
                      size: CatchIconSize.md,
                    ),
                    fullWidth: true,
                    status: (directionsPending)
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: onGetDirections,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
