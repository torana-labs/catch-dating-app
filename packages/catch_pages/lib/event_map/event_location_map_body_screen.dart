import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/tiles/event_tile_data.dart';
import 'package:catch_pages/event_map/event_location_map_state.dart';
import 'package:catch_pages/event_map/event_map_view_model.dart';
import 'package:catch_pages/event_map/widgets/event_map_card.dart';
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
    final l10n = context.l10n;
    final address = state.event.effectiveMeetingLocation?.address?.trim();

    if (!state.hasExactStartingPoint) {
      // Nothing failed: the host names a place and sets the point later.
      final place = [
        state.locationName,
        address ?? '',
      ].where((part) => part.trim().isNotEmpty).join('\n');
      return SafeArea(
        child: Center(
          child: CatchEmptyState(
            icon: CatchIcons.location,
            title: place.isEmpty
                ? l10n.eventsEventLocationMapBodyScreenTitleLocationUnavailable
                : place,
            message:
                l10n.eventsEventLocationMapBodyScreenMessageThisEventDoesNot,
            actions: [
              if (directionsFailed)
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: l10n.eventsEventLocationMapDirectionsOpenFailed,
                ),
              if (place.isNotEmpty)
                CatchButton(
                  label:
                      l10n.eventsEventLocationMapBodyScreenLabelGetDirections,
                  variant: CatchButtonVariant.secondary,
                  status: directionsPending
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: directionsPending ? null : onGetDirections,
                ),
            ],
          ),
        ),
      );
    }

    return EventLocationMapLayout(
      map: EventPinsMap(
        items: [
          EventMapItem(
            event: state.event,
            status: EventTileStatus.open,
            // The card says where it is.
            pinLabel: '',
          ),
        ],
        initialCenter: state.startingPoint!,
        initialZoom: 15.5,
        selectedEventId: state.event.id,
        enableNetworkTiles: state.enableNetworkTiles,
      ),
      card: EventLocationMapCard(
        name: state.locationName,
        address: address,
        notes: state.locationNotes,
        directionsPending: directionsPending,
        directionsFailed: directionsFailed,
        onGetDirections: onGetDirections,
      ),
    );
  }
}

/// Where an event meets, over its map: the place, its address, what the host
/// says about finding it, and the way there.
class EventLocationMapCard extends StatelessWidget {
  const EventLocationMapCard({
    super.key,
    required this.name,
    this.address,
    this.notes,
    this.directionsPending = false,
    this.directionsFailed = false,
    this.onGetDirections,
  });

  final String name;
  final String? address;
  final String? notes;
  final bool directionsPending, directionsFailed;
  final VoidCallback? onGetDirections;

  @override
  Widget build(BuildContext context) => EventMapCard(
    title: name,
    lines: [?address, ?notes],
    failure: directionsFailed
        ? context.l10n.eventsEventLocationMapDirectionsOpenFailed
        : null,
    actions: [
      CatchButton(
        label: context.l10n.eventsEventLocationMapBodyScreenLabelGetDirections,
        leading: CatchIcon(CatchIcons.directions, size: CatchIconSize.md),
        fullWidth: true,
        status: directionsPending
            ? CatchButtonStatus.loading
            : CatchButtonStatus.idle,
        onPressed: directionsPending ? null : onGetDirections,
      ),
    ],
  );
}

/// An event's own map edge to edge with its card at the foot, read or still
/// loading.
class EventLocationMapLayout extends StatelessWidget {
  const EventLocationMapLayout({
    super.key,
    required this.map,
    required this.card,
  });

  final Widget map;
  final Widget card;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: map),
      Positioned(
        // The card floats 8 in from these and clears the home indicator. With
        // large text it scrolls under the way back, never over it.
        top: CatchTopBar.floatingExtentOf(context) + CatchSpacing.s2,
        left: CatchSpacing.s2,
        right: CatchSpacing.s2,
        bottom: CatchSpacing.s2,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SingleChildScrollView(
            // The map beside it keeps its taps and drags.
            hitTestBehavior: HitTestBehavior.deferToChild,
            child: card,
          ),
        ),
      ),
    ],
  );
}
