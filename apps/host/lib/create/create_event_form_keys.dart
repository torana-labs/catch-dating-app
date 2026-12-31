import 'package:flutter/foundation.dart';

abstract final class CreateEventFormKeys {
  static const capacity = ValueKey('create-event-capacity-field');
  static const price = ValueKey('create-event-price-field');
  static const accessibility = ValueKey('create-event-accessibility-field');
  static const included = ValueKey('create-event-included-field');
  static const routePlanEnabled = ValueKey('create-event-route-plan-enabled');
  static const routePlanSummary = ValueKey('create-event-route-plan-summary');
  static const routeMovement = ValueKey('create-event-route-movement');
  static const routeShape = ValueKey('create-event-route-shape');
  static const routeGroupStrategy = ValueKey('create-event-route-group');
  static const routeStopCadence = ValueKey('create-event-route-stop-cadence');
  static const routeStopKinds = ValueKey('create-event-route-stop-kinds');
  static const routeRoleKinds = ValueKey('create-event-route-role-kinds');
  static const routePath = ValueKey('create-event-route-path');
  static const routePaceGroups = ValueKey('create-event-route-pace-groups');
  static const routeLiveTracking = ValueKey('create-event-route-live-tracking');
  static const itineraryOffset = ValueKey('create-event-itinerary-offset');
  static const meetingPoint = ValueKey('create-event-meeting-point-field');
  static const minAge = ValueKey('create-event-min-age-field');
  static const maxMen = ValueKey('create-event-max-men-field');
  static const maxWomen = ValueKey('create-event-max-women-field');
  static const cohortCapsToggle = ValueKey('create-event-cohort-caps-toggle');
  static const dynamicPricingToggle = ValueKey(
    'create-event-dynamic-pricing-toggle',
  );
  static const dynamicPricingStep = ValueKey(
    'create-event-dynamic-pricing-step-field',
  );
  static const dynamicPricingMax = ValueKey(
    'create-event-dynamic-pricing-max-field',
  );
  static const earlyBirdToggle = ValueKey('create-event-early-bird-toggle');
  static const earlyBirdStep = ValueKey('create-event-early-bird-step-field');
  static const earlyBirdPlaces = ValueKey(
    'create-event-early-bird-places-field',
  );
  static const earlyBirdMax = ValueKey('create-event-early-bird-max-field');
}
