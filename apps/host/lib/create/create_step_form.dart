import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_basics_body.dart';
import 'package:catch_host_app/create/create_edit_handlers.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_host_app/create/create_tickets_body.dart';
import 'package:catch_host_app/create/create_when_body.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/hosted_event_membership_rules_section.dart';
import 'package:catch_host_app/create/widgets/create_route_plan_section.dart';
import 'package:catch_host_app/create/widgets/edit_women_led_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:flutter/widgets.dart';

/// Whether a saved event in [currencyCode] offers member pricing: paid
/// membership rules apply wherever guests can pay the organizer on Catch's
/// checkout, which the payments catalog decides per market.
bool createShowsMemberPricing(String currencyCode) =>
    opensOrganizerCheckout(currencyCode);

/// One step's form, for the expanded editor and the edit page. With [edit]
/// handlers it adds what only an edit shows: the place's name, member
/// pricing, and the route plan of a moving event.
class CreateStepForm extends StatelessWidget {
  const CreateStepForm({
    super.key,
    required this.state,
    required this.handlers,
    required this.step,
    required this.today,
    this.edit,
    this.showTitle = false,
    this.enableNetworkTiles = true,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;
  final CreateStep step;
  final DateTime today;

  /// Set when the editor changes a saved event.
  final CreateEditHandlers? edit;
  final bool showTitle;

  /// False draws the maps' no-network fallback (previews and captures).
  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    final edit = state.edit == null ? null : this.edit;
    final facts = state.edit;
    return switch (step) {
      CreateStep.basics => CreateBasicsBody(
        state: state,
        showTitle: showTitle,
        onName: handlers.onName,
        onFormat: handlers.onFormat,
        onDescription: handlers.onDescription,
        onDistance: handlers.onDistance,
        onPace: handlers.onPace,
        onAddPhoto: handlers.onAddPhoto,
        onPhoto: handlers.onPhoto,
        onRetryPhotos: handlers.onRetryPhotos,
        onKindName: handlers.onKindName,
        onRunStyle: handlers.onRunStyle,
        onResult: handlers.onResult,
        onIncluded: handlers.onIncluded,
        onAccessibility: handlers.onAccessibility,
        trailing: [
          if (edit != null)
            EditWomenLedSection(state: state, onChanged: edit.onWomenLed),
        ],
      ),
      CreateStep.when => CreateWhenBody(
        state: state,
        today: today,
        showTitle: showTitle,
        enableNetworkTiles: enableNetworkTiles,
        onDate: handlers.onDate,
        onPickDate: handlers.onPickDate,
        onStart: handlers.onStart,
        onEnd: handlers.onEnd,
        onMultiDay: handlers.onMultiDay,
        onEndDate: handlers.onEndDate,
        onPlace: handlers.onPlace,
        onSavedPlaces: handlers.onSavedPlaces,
        onSavePlace: handlers.onSavePlace,
        onDirections: handlers.onDirections,
        onRepeat: edit == null ? handlers.onRepeat : null,
        onPlaceName: edit?.onPlaceName,
      ),
      CreateStep.tickets => CreateTicketsBody(
        state: state,
        showTitle: showTitle,
        onSellElsewhere: handlers.onSellElsewhere,
        onPrice: handlers.onPrice,
        onPlaces: handlers.onPlaces,
        policy: handlers.policy,
        onWaitlist: handlers.onWaitlist,
        onApproveEach: handlers.onApproveEach,
        onBookingLink: handlers.onBookingLink,
        trailing: [
          if (edit != null &&
              facts != null &&
              createShowsMemberPricing(facts.currencyCode))
            HostedEventMembershipRulesSection(eventId: facts.event.id),
        ],
      ),
      CreateStep.plan || CreateStep.share => CreatePlanBody(
        state: state,
        showTitle: showTitle,
        onTemplate: handlers.onTemplate,
        onBlank: handlers.onBlank,
        onEdit: handlers.onEditStep,
        onAdd: handlers.onAddStep,
        onPlanVisible: edit == null ? handlers.onPlanVisible : null,
        onNeed: edit == null ? handlers.onNeed : null,
        onRetryPhotos: handlers.onRetryPhotos,
        trailing: [
          if (edit != null && facts != null)
            // The route plan of a moving event (a run, walk, ride or
            // crawl, or a custom activity), or of any event that already
            // has one.
            if (_offersRoutePlan(facts.event.eventFormat.activityKind) ||
                editRoutePlanOf(state.draft) != null)
              CreateRoutePlanSection(
                activityKind: facts.event.eventFormat.activityKind,
                plan: editRoutePlanOf(state.draft),
                onChanged: state.canChange ? edit.onRoutePlan : null,
                initialCenter: _routeCenter(state),
                enableNetworkTiles: enableNetworkTiles,
              ),
        ],
      ),
    };
  }
}

/// Where the route map opens: the event's place, or the market's city.
LocationCoordinate _routeCenter(CreateFlowState state) {
  final lat = state.draft.startingPointLat;
  final lng = state.draft.startingPointLng;
  if (lat != null && lng != null) return LocationCoordinate(lat, lng);
  final city = defaultCityDataForMarket();
  return LocationCoordinate(city.latitude, city.longitude);
}

/// Whether an event of [activityKind] offers a route plan: every activity
/// with a route preset (runs, walks, rides and crawls) and custom activities.
bool _offersRoutePlan(ActivityKind activityKind) =>
    activityKind == ActivityKind.openActivity ||
    RouteEventPlan.defaultForActivity(activityKind) != null;
