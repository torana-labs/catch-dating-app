import 'dart:async';

import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_movement_command.dart';
import 'package:catch_live/domain/event_rehearsal_operation_change.dart';
import 'package:catch_live/domain/event_rehearsal_settings_change.dart';
import 'package:catch_live/domain/event_rehearsal_staff.dart';
import 'package:catch_live/domain/event_rehearsal_staff_change.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_repository.g.dart';

class EventRehearsalRepository {
  const EventRehearsalRepository(this._functions, {this.firestore});

  static const _milestonesPath = 'eventRehearsalMilestones';
  static const _hostViewsPath = 'eventRehearsalHostViews';

  final FirebaseFunctions _functions;

  /// The milestone listener's database; completion reads need it.
  final FirebaseFirestore? firestore;

  /// Whether the organizer has completed a dress rehearsal: its server-written
  /// milestone document exists for this organizer. Failures stay errors
  /// rather than a false "not yet".
  ///
  /// @internal Waiting for the owner: should Today show a new host's setup steps again, with a practice run as one of them?
  Stream<bool> watchRehearsalCompletion(String organizerId) {
    final db = firestore;
    if (db == null) {
      throw StateError('Rehearsal completion reads need Firestore.');
    }
    return withBackendErrorStream(
      () => db
          .collection(_milestonesPath)
          .doc(organizerId)
          .snapshots()
          .map(
            (snapshot) =>
                snapshot.exists &&
                snapshot.data()?['organizerId'] == organizerId,
          ),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'watch rehearsal completion',
        resource: _milestonesPath,
      ),
    );
  }

  Future<EventRehearsalCreated> create({
    required String organizerId,
    required String? sourceEventId,
    required EventRehearsalScenario scenario,
    required int seed,
    required int actorCount,
    EventRehearsalSetup? setup,
    String guestSource = 'simulated',
    bool startImmediately = false,
  }) => _call(
    name: 'createEventRehearsal',
    payload: CreateEventRehearsalCallableRequest(
      organizerId: organizerId,
      sourceEventId: sourceEventId,
      scenarioId: scenario.name,
      seed: seed,
      actorCount: actorCount,
      setup: setup?.toJson(),
      guestSource: guestSource,
      startImmediately: startImmediately,
    ).toJson(),
    action: 'create an event dress rehearsal',
    parse: EventRehearsalCreated.fromCallableData,
  );

  /// One read of the owner's view, for reviews that must describe a single
  /// runtime revision rather than follow the listener.
  Future<EventRehearsalBootstrap> fetch(String sessionId) =>
      withBackendErrorContext(
        () async => _hostView(await _hostViewRef(sessionId).get(), sessionId),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'load an event dress rehearsal',
          resource: _hostViewsPath,
        ),
      );

  /// A practice staff role's projection is computed per role on demand, so
  /// it stays a callable step inside the review that asks for it.
  Future<EventRehearsalBootstrap> fetchPracticeRole({
    required String sessionId,
    required String practiceOperatorId,
    required String hostUid,
  }) => _call(
    name: 'getEventRehearsalBootstrap',
    payload: GetEventRehearsalBootstrapCallableRequest(
      sessionId: sessionId,
      practiceOperatorId: rehearsalOperatorId(practiceOperatorId),
    ).toJson(),
    action: 'review a practice staff role',
    parse: (data) {
      final result = EventRehearsalBootstrap.fromCallableData(data);
      if (result.session.id != sessionId ||
          result.staffReview?.hostUid != hostUid ||
          result.staffReview?.practiceOperatorId != practiceOperatorId) {
        throw const FormatException(
          'Practice review returned a different role.',
        );
      }
      return result;
    },
  );

  Future<EventRehearsalBootstrap> applyStaff(RehearsalStaffChange change) =>
      _call(
        name: 'controlEventRehearsal',
        payload: change.toJson(),
        action: 'configure practice staff',
        parse: (data) {
          final result = EventRehearsalBootstrap.fromCallableData(data);
          change.requireResult(result);
          return result;
        },
      );

  Future<EventRehearsalBootstrap> applySettings(
    RehearsalSettingsChange change,
  ) => _call(
    name: 'controlEventRehearsal',
    payload: change.toJson(),
    action: 'configure practice updates',
    parse: (data) {
      final result = EventRehearsalBootstrap.fromCallableData(data);
      change.requireResult(result);
      return result;
    },
  );

  /// The rehearsal as its owning Host sees it: a listener on the
  /// server-written `eventRehearsalHostViews/{sessionId}`, which every
  /// command and guest action rewrites before it returns. It renders from
  /// the on-device cache on re-open and needs no polling.
  Stream<EventRehearsalBootstrap> watch(String sessionId) =>
      withBackendErrorStream(
        () => _hostViewRef(
          sessionId,
        ).snapshots().map((snapshot) => _hostView(snapshot, sessionId)),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch an event dress rehearsal',
          resource: _hostViewsPath,
        ),
      );

  DocumentReference<Map<String, dynamic>> _hostViewRef(String sessionId) {
    final db = firestore;
    if (db == null) {
      throw StateError('Rehearsal reads need Firestore.');
    }
    return db.collection(_hostViewsPath).doc(sessionId);
  }

  static EventRehearsalBootstrap _hostView(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String sessionId,
  ) {
    final data = snapshot.data();
    if (data == null) {
      throw const DocumentNotFoundException('this dress rehearsal');
    }
    final result = EventRehearsalBootstrap.fromCallableData(data['view']);
    if (result.session.id != sessionId) {
      throw const FormatException('Rehearsal view names another session.');
    }
    return result;
  }

  Future<EventRehearsalBootstrap> updateSetup({
    required EventRehearsalSession session,
    required EventRehearsalSetup setup,
    required EventRehearsalScenario scenario,
    required int actorCount,
  }) => _call(
    name: 'updateEventRehearsalSetup',
    payload: UpdateEventRehearsalSetupCallableRequest(
      sessionId: session.id,
      expectedRevision: session.setupRevision,
      scenarioId: scenario.name,
      actorCount: actorCount,
      setup: setup.toJson(),
    ).toJson(),
    action: 'update event rehearsal setup',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<EventRehearsalBootstrap> control({
    required EventRehearsalSession session,
    required EventRehearsalControlAction action,
    required String clientActionId,
    int? minutes,
  }) => _call(
    name: 'controlEventRehearsal',
    payload: ControlEventRehearsalCallableRequest(
      sessionId: session.id,
      expectedRevision: session.runtimeRevision,
      clientActionId: clientActionId,
      action: action.name,
      minutes: minutes,
    ).toJson(),
    action: 'control an event rehearsal',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  /// Reuse the reviewed command unchanged after an uncertain network result.
  Future<EventRehearsalBootstrap> applyAssistance(
    RehearsalAssistanceChange change,
  ) => _call(
    name: 'controlEventRehearsal',
    payload: change.toJson(),
    action: 'simulate event rehearsal assistance',
    parse: (data) {
      final result = EventRehearsalBootstrap.fromCallableData(data);
      change.requireResult(result);
      return result;
    },
  );

  Future<RehearsalMovementReview> fetchMovement({
    required EventRehearsalBootstrap snapshot,
    required RehearsalMovementSelection selection,
    required String actorUid,
  }) => _call(
    name: 'getEventRehearsalMovement',
    payload: GetEventRehearsalMovementCallableRequest(
      sessionId: selection.scope.sessionId,
      expectedSetupRevision: selection.scope.setupRevision,
      scope: selection.toJson(),
      practiceOperatorId: selection.practiceOperatorId,
    ).toJson(),
    action: 'review rehearsal group movement',
    parse: (data) => RehearsalMovementReview.fromJson(
      data,
      session: snapshot.session,
      actors: snapshot.actors,
      selection: selection,
      expectedActorUid: actorUid,
    ),
  );

  Future<EventRehearsalBootstrap> applyMovement(
    RehearsalMovementChange change,
  ) => _call(
    name: 'controlEventRehearsal',
    payload: change.toJson(),
    action: 'rehearse group departure or checkpoint reporting',
    parse: (data) {
      final result = EventRehearsalBootstrap.fromCallableData(data);
      change.requireResult(result);
      return result;
    },
  );

  Future<EventRehearsalBootstrap> inject({
    required EventRehearsalSession session,
    required String clientActionId,
    String? actorId,
    EventRehearsalBehavior? behavior,
    EventRehearsalFault fault = EventRehearsalFault.none,
  }) => _call(
    name: 'injectEventRehearsalBehavior',
    payload: InjectEventRehearsalBehaviorCallableRequest(
      sessionId: session.id,
      expectedRevision: session.runtimeRevision,
      clientActionId: clientActionId,
      actorId: actorId,
      behavior: behavior?.wireValue,
      faultId: fault.name,
    ).toJson(),
    action: 'simulate an event rehearsal behavior',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<EventRehearsalBootstrap> controlSpatial({
    required EventRehearsalSession session,
    required String clientActionId,
    required String actorId,
    required EventRehearsalSpatialAction action,
    String? destinationUnitId,
    EventRehearsalSpatialScope? scope,
  }) => _call(
    name: 'controlEventRehearsalSpatial',
    payload: ControlEventRehearsalSpatialCallableRequest(
      sessionId: session.id,
      expectedRevision: session.runtimeRevision,
      clientActionId: clientActionId,
      actorId: actorId,
      action: action.name,
      destinationUnitId: destinationUnitId,
      scope: scope?.name,
    ).toJson(),
    action: 'change a rehearsal Room placement',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<EventRehearsalBootstrap> reset({
    required String sessionId,
    int? seed,
  }) => _call(
    name: 'resetEventRehearsal',
    payload: ResetEventRehearsalCallableRequest(
      sessionId: sessionId,
      fork: false,
      seed: seed,
    ).toJson(),
    action: 'reset an event rehearsal',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<EventRehearsalCreated> fork({required String sessionId, int? seed}) =>
      _call(
        name: 'resetEventRehearsal',
        payload: ResetEventRehearsalCallableRequest(
          sessionId: sessionId,
          fork: true,
          seed: seed,
        ).toJson(),
        action: 'fork an event rehearsal',
        parse: EventRehearsalCreated.fromCallableData,
      );

  /// Reuse the frozen operation unchanged after an uncertain network result.
  Future<EventRehearsalBootstrap> applyOperation(
    RehearsalOperationChange change,
  ) => _call(
    name: 'controlEventRehearsal',
    payload: change.toJson(),
    action: 'apply a typed rehearsal operation',
    parse: (data) {
      final result = EventRehearsalBootstrap.fromCallableData(data);
      change.requireResult(result);
      return result;
    },
  );

  Future<EventRehearsalBootstrap> rotateGuestLink(String sessionId) => _call(
    name: 'rotateEventRehearsalGuestLink',
    payload: RotateEventRehearsalGuestLinkCallableRequest(
      sessionId: sessionId,
    ).toJson(),
    action: 'rotate an event rehearsal guest link',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<EventRehearsalBootstrap> complete(String sessionId) => _call(
    name: 'completeEventRehearsal',
    payload: GetEventRehearsalBootstrapCallableRequest(
      sessionId: sessionId,
    ).toJson(),
    action: 'complete an event rehearsal',
    parse: EventRehearsalBootstrap.fromCallableData,
  );

  Future<Map<Object?, Object?>> exportReproduction(String sessionId) => _call(
    name: 'exportEventRehearsalReproduction',
    payload: GetEventRehearsalBootstrapCallableRequest(
      sessionId: sessionId,
    ).toJson(),
    action: 'export an event rehearsal reproduction',
    parse: (data) {
      if (data is Map<Object?, Object?>) return data;
      throw const FormatException('Rehearsal reproduction must be a map.');
    },
  );

  Future<T> _call<T>({
    required String name,
    required Map<String, Object?> payload,
    required String action,
    required T Function(Object?) parse,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return parse(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
  );
}

/// Typed mutation seam used by the assistance editor.
final class EventRehearsalAssistanceCommands {
  const EventRehearsalAssistanceCommands(this._repository);

  final EventRehearsalRepository _repository;

  Future<EventRehearsalBootstrap> apply(RehearsalAssistanceChange change) =>
      _repository.applyAssistance(change);
}

/// Typed mutation seam for bounded non-messaging rehearsal operations.
///
/// @feature practice-controls
final class EventRehearsalOperationCommands {
  const EventRehearsalOperationCommands(this._repository);

  final EventRehearsalRepository _repository;

  Future<EventRehearsalBootstrap> apply(RehearsalOperationChange change) =>
      _repository.applyOperation(change);
}

// keepalive: account-free: one stateless client (Firebase handles only) owns
// the isolated rehearsal domain; it holds no per-account data.
@Riverpod(keepAlive: true)
EventRehearsalRepository eventRehearsalRepository(Ref ref) =>
    EventRehearsalRepository(
      ref.watch(firebaseFunctionsProvider),
      firestore: ref.watch(firebaseFirestoreProvider),
    );

@riverpod
EventRehearsalAssistanceCommands eventRehearsalAssistanceCommands(Ref ref) =>
    EventRehearsalAssistanceCommands(
      ref.watch(eventRehearsalRepositoryProvider),
    );

@riverpod
Stream<EventRehearsalBootstrap> eventRehearsal(Ref ref, String sessionId) =>
    ref.watch(eventRehearsalRepositoryProvider).watch(sessionId);
