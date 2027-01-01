import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:flutter/foundation.dart';

/// What the create screens do when the host acts, as callbacks the route
/// screen supplies, so the step screens and bodies stay provider-free.
@immutable
class CreateHandlers {
  const CreateHandlers({
    required this.onBack,
    required this.onNext,
    required this.onFinishLater,
    required this.onStep,
    required this.onName,
    required this.onFormat,
    required this.onDescription,
    required this.onDistance,
    required this.onPace,
    required this.onAddPhoto,
    required this.onDate,
    required this.onPickDate,
    required this.onStart,
    required this.onEnd,
    required this.onMultiDay,
    required this.onEndDate,
    required this.onPlace,
    required this.onDirections,
    required this.onSellElsewhere,
    required this.onPrice,
    required this.onPlaces,
    required this.policy,
    required this.onTemplate,
    required this.onBlank,
    required this.onEditStep,
    required this.onAddStep,
    required this.onCopyLink,
    required this.onPrint,
    required this.onShareStory,
    required this.onShareWhatsApp,
    required this.onDone,
    this.onWaitlist,
    this.onApproveEach,
    this.onPlanVisible,
    this.onRepeat,
    this.onBookingLink,
    this.onKindName,
    this.onRunStyle,
    this.onResult,
    this.onIncluded,
    this.onAccessibility,
    this.onPhoto,
    this.onRetryPhotos,
    this.onSavedPlaces,
    this.onSavePlace,
    this.onNeed,
    this.onDeleteDraft,
    this.onRetrySaved,
  });

  /// Back a step, or close on the first.
  final VoidCallback onBack;

  /// Next, or Publish on the plan.
  final VoidCallback onNext;

  /// Keeps the draft and closes.
  final VoidCallback onFinishLater;
  final ValueChanged<CreateStep> onStep;
  final ValueChanged<String> onName;
  final ValueChanged<CreateFormat> onFormat;
  final ValueChanged<String> onDescription;
  final ValueChanged<String> onDistance;
  final ValueChanged<String> onPace;
  final VoidCallback onAddPhoto;
  final ValueChanged<DateTime> onDate;
  final VoidCallback onPickDate;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  /// Whether the event ends on a later date than it starts.
  final ValueChanged<bool> onMultiDay;
  final VoidCallback onEndDate;
  final VoidCallback onPlace;
  final ValueChanged<String> onDirections;
  final ValueChanged<bool> onSellElsewhere;
  final ValueChanged<String> onPrice;
  final ValueChanged<int> onPlaces;

  /// The admission fields of the tickets step.
  final CreatePolicyHandlers policy;
  final VoidCallback onTemplate;
  final VoidCallback onBlank;
  final ValueChanged<EventItineraryItem> onEditStep;
  final VoidCallback onAddStep;
  final VoidCallback onCopyLink;
  final VoidCallback onPrint;
  final VoidCallback onShareStory;
  final VoidCallback onShareWhatsApp;

  /// Share is done: back to Today.
  final VoidCallback onDone;
  final ValueChanged<bool>? onWaitlist;
  final ValueChanged<bool>? onApproveEach;
  final ValueChanged<bool>? onPlanVisible;
  final ValueChanged<bool>? onRepeat;
  final ValueChanged<String>? onBookingLink;

  /// The name of the host's own kind of event, how it runs and what it
  /// records; null leaves them off the basics.
  final ValueChanged<String>? onKindName;
  final ValueChanged<EventInteractionModel>? onRunStyle;
  final ValueChanged<EventSuccessUnitOutcome>? onResult;

  /// What is included and how accessible it is; null leaves them off the
  /// basics.
  final ValueChanged<String>? onIncluded;
  final ValueChanged<String>? onAccessibility;

  /// The options of the photo with this id; null leaves photos untappable.
  final ValueChanged<String>? onPhoto;

  /// Sends the photos, or the photo change, that did not go through.
  final VoidCallback? onRetryPhotos;

  /// Choose from the organizer's saved places; null hides the row.
  final VoidCallback? onSavedPlaces;

  /// Keep the picked place for next time.
  final VoidCallback? onSavePlace;

  /// Opens the field that publishing still needs.
  final ValueChanged<CreateProblem>? onNeed;

  /// Deletes a draft that is only on this phone; null leaves it out.
  final VoidCallback? onDeleteDraft;

  /// Reads a saved event again after it failed to load.
  final VoidCallback? onRetrySaved;
}
