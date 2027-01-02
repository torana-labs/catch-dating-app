import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_consumer_app/companion/event_success_live_effects_controller.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_attendee_reveal_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_countdown_indicator.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/data/event_success_companion_clock.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_arrival_mission.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_presence.dart';
import 'package:catch_live/domain/event_success_wingman_request.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart'
    show buildEvent, buildEventParticipation, buildPublicProfile, buildUser;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_success_live_test_helpers.dart';

part 'event_success_companion_flow_tests.dart';
part 'event_success_companion_profiles_tests.dart';

void main() {
  _registerEventSuccessCompanionFlowTests();
  _registerEventSuccessCompanionProfilesTests();
}

EventSuccessPlan _withGuidedRotations(EventSuccessPlan plan) {
  final moduleIds = {
    ...plan.selectedModuleIds,
    EventSuccessModuleCatalog.guidedRotations.id,
  }.toList()..sort();
  return plan.copyWith(selectedModuleIds: moduleIds);
}

EventSuccessPlan _withLiveReveal(EventSuccessPlan plan) {
  final moduleIds = {
    ...plan.selectedModuleIds,
    EventSuccessModuleCatalog.liveReveal.id,
  }.toList()..sort();
  return plan.copyWith(selectedModuleIds: moduleIds);
}

EventSuccessPlan _racketPlan(Event event) {
  final moduleIds =
      EventSuccessPlaybookLibrary.pickleball.moduleIds
          .where(
            (id) =>
                id != EventSuccessModuleCatalog.compatibilityQuestionnaire.id,
          )
          .toList()
        ..sort();
  return EventSuccessPlan.defaultForEvent(event, now: event.startTime).copyWith(
    playbookId: EventSuccessPlaybookLibrary.pickleball.id,
    selectedModuleIds: moduleIds,
  );
}

Event _racketEvent({required DateTime startTime, required DateTime endTime}) {
  return buildEvent(
    startTime: startTime,
    endTime: endTime,
    eventFormat: const EventFormatSnapshot(
      activityKind: ActivityKind.pickleball,
      interactionModel: EventInteractionModel.pairedRotations,
      defaultPlaybookId: 'pickleball_rotations',
      // These tests exercise the assignment-payload ceremony. Rank formats
      // use the standings-payload ceremony covered by the focused T7 tests.
      eventSuccessPrimitives: {'unitOutcome': 'none'},
    ),
    distanceKm: 0,
    meetingPoint: 'Court 2 by the clubhouse',
  );
}

extension on EventSuccessAssignment {
  EventSuccessAssignment copyWithPeerUids(List<String> peerUids) {
    return EventSuccessAssignment(
      id: id,
      eventId: eventId,
      organizerId: organizerId,
      uid: this.uid,
      moduleId: moduleId,
      label: label,
      displayTitle: displayTitle,
      displaySubtitle: displaySubtitle,
      peerUids: peerUids,
      rotationSlots: rotationSlots,
      groupRotationSlots: groupRotationSlots,
      source: source,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

EventSuccessAssignment _assignment({
  required Event event,
  required String uid,
  required String label,
  required DateTime now,
}) {
  return EventSuccessAssignment(
    id: eventSuccessAssignmentId(
      eventId: event.id,
      moduleId: EventSuccessModuleCatalog.microPods.id,
      uid: uid,
    ),
    eventId: event.id,
    organizerId: event.organizerId,
    uid: uid,
    moduleId: EventSuccessModuleCatalog.microPods.id,
    label: label,
    displayTitle: label,
    displaySubtitle: 'Generated pod.',
    peerUids: const [],
    source: 'server_v1',
    createdAt: now,
    updatedAt: now,
  );
}

EventSuccessAssignment _rotationAssignment({
  required Event event,
  required String uid,
  required String peerUid,
  required DateTime now,
  required int roundCount,
  String source = 'server_v1',
}) {
  return EventSuccessAssignment(
    id: eventSuccessAssignmentId(
      eventId: event.id,
      moduleId: EventSuccessModuleCatalog.guidedRotations.id,
      uid: uid,
    ),
    eventId: event.id,
    organizerId: event.organizerId,
    uid: uid,
    moduleId: EventSuccessModuleCatalog.guidedRotations.id,
    label: 'Guided rotations',
    displayTitle:
        '$roundCount ${roundCount == 1 ? 'round' : 'rounds'} with a partner',
    displaySubtitle: '15-minute pairings during the event.',
    peerUids: [peerUid],
    rotationSlots: [
      for (var index = 0; index < roundCount; index++)
        EventSuccessRotationSlot(
          roundIndex: index,
          label: 'Round ${index + 1}',
          startsAt: now.add(Duration(minutes: index * 15)),
          endsAt: now.add(Duration(minutes: (index + 1) * 15)),
          peerUid: peerUid,
          compatibility: 'mutual_interest',
        ),
    ],
    source: source,
    createdAt: now,
    updatedAt: now,
  );
}

Finder _toggle(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is CatchToggleInput && widget.semanticLabel == label,
  );
}

class _WingmanTestFirebaseFunctions extends Fake implements FirebaseFunctions {
  _WingmanTestFirebaseFunctions(this._firestore, {required this.requesterUid});

  final FirebaseFirestore _firestore;
  final String requesterUid;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    return _WingmanTestHttpsCallable(
      name,
      firestore: _firestore,
      requesterUid: requesterUid,
    );
  }
}

class _FakeEventSuccessLiveEffectsController
    extends EventSuccessLiveEffectsController {
  _FakeEventSuccessLiveEffectsController();

  final List<EventSuccessLiveEffectKind> playedKinds = [];

  @override
  Future<void> play(EventSuccessLiveEffectKind kind) async {
    playedKinds.add(kind);
  }
}

class _WingmanTestHttpsCallable extends Fake implements HttpsCallable {
  _WingmanTestHttpsCallable(
    this.name, {
    required this._firestore,
    required this.requesterUid,
  });

  final String name;
  final FirebaseFirestore _firestore;
  final String requesterUid;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async {
    final payload = Map<String, Object?>.from(parameters as Map);
    final eventId = payload['eventId'] as String;
    if (name == 'submitEventSuccessWingmanRequest') {
      final now = Timestamp.fromDate(DateTime(2026, 5, 21));
      await _firestore
          .collection('eventSuccessWingmanRequests')
          .doc(
            eventSuccessWingmanRequestId(eventId: eventId, uid: requesterUid),
          )
          .set({
            'eventId': eventId,
            'organizerId': 'club-1',
            'requesterUid': requesterUid,
            'targetUid': payload['targetUid'],
            'status': 'active',
            'hostVisibleConsent': true,
            'note': payload['note'],
            'createdAt': now,
            'updatedAt': now,
          });
    } else if (name == 'withdrawEventSuccessWingmanRequest') {
      await _firestore
          .collection('eventSuccessWingmanRequests')
          .doc(
            eventSuccessWingmanRequestId(eventId: eventId, uid: requesterUid),
          )
          .update({'status': 'withdrawn'});
    }
    return _WingmanTestHttpsCallableResult<T>(null as T);
  }
}

class _WingmanTestHttpsCallableResult<T> extends Fake
    implements HttpsCallableResult<T> {
  _WingmanTestHttpsCallableResult(this.dataValue);

  final T dataValue;

  @override
  T get data => dataValue;
}
