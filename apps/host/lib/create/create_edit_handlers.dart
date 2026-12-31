import 'package:catch_events/domain/route_event_plan.dart';
import 'package:flutter/foundation.dart';

/// What editing a saved event adds to [CreateHandlers]: Review and Discard, and the
/// fields only an edit shows, as callbacks the edit screen supplies. The
/// admission fields come through [CreateHandlers.policy], as when creating.
@immutable
class CreateEditHandlers {
  const CreateEditHandlers({
    required this.onSave,
    required this.onDiscard,
    required this.onPlaceName,
    required this.onRoutePlan,
    required this.onWomenLed,
  });

  /// Check the changes and show them before they are published.
  final VoidCallback onSave;

  /// Throw the changes away; the event stays as guests see it.
  final VoidCallback onDiscard;

  /// The place's name as guests see it.
  final ValueChanged<String> onPlaceName;

  /// The route plan of a moving event; null turns it off.
  final ValueChanged<RouteEventPlan?> onRoutePlan;

  /// Whether women lead or host the event; null follows the organizer's page.
  final ValueChanged<bool?> onWomenLed;
}
