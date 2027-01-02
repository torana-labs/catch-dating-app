import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_departure_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_provider.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/domain/event_assistance_departure.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_departure_editor.g.dart';

enum EventDepartureFormPhase {
  choosing,
  reviewingRoster,
  submitting,
  retryRequired,
  refreshRequired,
  saved,
}

/// An account change removes the entire form from the renderable state.
sealed class EventDepartureEditorState {
  const EventDepartureEditorState();

  bool get canDismiss => switch (this) {
    EventDepartureForm(:final phase) =>
      phase != EventDepartureFormPhase.submitting,
    EventDepartureFormIdle() || EventDepartureFormUnavailable() => true,
  };
}

final class EventDepartureFormIdle extends EventDepartureEditorState {
  const EventDepartureFormIdle();
}

final class EventDepartureFormUnavailable extends EventDepartureEditorState {
  const EventDepartureFormUnavailable._(this.error);
  final Object error;
}

final class EventDepartureForm extends EventDepartureEditorState {
  const EventDepartureForm._({
    required this.session,
    this.destination,
    this.selection,
    this.roster,
    this.checkpoint,
    this.phase = EventDepartureFormPhase.choosing,
    this.action,
    this.result,
    this.error,
  });

  final EventDepartureSession session;
  final AssistanceJoiningTarget? destination;
  final EventAssistanceDepartureRosterSelection? selection;
  final EventAssistanceDepartureRosterReview? roster;
  final AssistanceDepartureCheckpointRequest? checkpoint;
  final EventDepartureFormPhase phase;
  final EventDeparturePendingAction? action;
  final EventAssistanceGroupProgressResult? result;
  final Object? error;

  bool get canEdit =>
      phase == EventDepartureFormPhase.choosing && session.view.canConfirm;
  bool get needsRosterReview => selection != null && roster == null;
  bool get canReviewRoster => canEdit && selection != null;
  bool get canSubmit =>
      (canEdit && destination != null && !needsRosterReview) ||
      phase == EventDepartureFormPhase.retryRequired;
  bool get canConfigureCheckpoint =>
      canEdit &&
      roster != null &&
      destination != null &&
      destination is! AssistanceFixedPlace;
  bool get canReload =>
      phase == EventDepartureFormPhase.choosing ||
      phase == EventDepartureFormPhase.refreshRequired;

  EventDepartureForm _withPhase(
    EventDepartureFormPhase phase, {
    EventDeparturePendingAction? action,
    EventAssistanceGroupProgressResult? result,
    Object? error,
  }) => EventDepartureForm._(
    session: session,
    destination: destination,
    selection: selection,
    roster: roster,
    checkpoint: checkpoint,
    phase: phase,
    action: action ?? this.action,
    result: result,
    error: error,
  );
}

/// One group owns its unresolved departure across review refresh and closure.
@riverpod
class EventAssistanceDepartureEditor extends _$EventAssistanceDepartureEditor {
  final _write =
      LiveWrite<
        EventDeparturePendingAction,
        EventAssistanceGroupProgressResult
      >(sessionChanged: departureSessionChanged);
  Future<EventAssistanceDepartureRosterReview>? _review;

  @override
  EventDepartureEditorState build(EventAssistanceGroupScope scope) {
    ref.watch(eventAssistanceDepartureControllerProvider);
    _review = null;
    return switch (_write.bind(ref)) {
      null => const EventDepartureFormIdle(),
      final error => EventDepartureFormUnavailable._(error),
    };
  }

  void _requireReview(EventDepartureSession session) {
    if (!_write.isCurrent(session.account)) throw departureSessionChanged;
    final page = ref.read(eventAssistanceDepartureProvider(scope));
    if (session.view.scope != scope ||
        !session.isCurrent ||
        page.isLoading ||
        page.hasError ||
        !identical(page.asData?.value, session)) {
      throw const ValidationException('Reload the current departure details.');
    }
  }

  void open(EventDepartureSession session) {
    if (!_write.isCurrent(session.account)) throw departureSessionChanged;
    if (session.view.scope != scope) {
      throw const ValidationException('Choose the reviewed group.');
    }
    if (_write.isBusy || _review != null) return;
    _requireReview(session);
    state = EventDepartureForm._(session: session);
  }

  void reload() {
    final form = _form;
    if (form == null || !form.canReload || _write.isBusy || _review != null) {
      return;
    }
    ref.read(eventAssistanceDepartureProvider(scope).notifier).reload();
    state = const EventDepartureFormIdle();
  }

  EventDepartureForm? get _form => switch (state) {
    final EventDepartureForm form when _write.isCurrent(form.session.account) =>
      form,
    _ => null,
  };

  EventDepartureForm? get _editable {
    final form = _form;
    if (form == null || !form.canEdit || _write.pending != null) return null;
    try {
      _requireReview(form.session);
      return form;
    } catch (error) {
      state = form._withPhase(
        EventDepartureFormPhase.refreshRequired,
        error: error,
      );
      return null;
    }
  }

  void selectDestination(AssistanceJoiningTarget target) {
    final form = _editable;
    if (form == null) return;
    if (!form.session.view.destinations.any((item) => item.target == target)) {
      throw ArgumentError('Choose a destination from this event snapshot.');
    }
    if (form.destination == target) return;
    state = EventDepartureForm._(
      session: form.session,
      destination: target,
      selection: form.selection,
      roster: form.roster,
    );
  }

  /// Null skips recording; an explicit empty selection records nobody.
  void selectRoster(Iterable<String>? attendeeIds) {
    final form = _editable;
    if (form == null) return;
    state = EventDepartureForm._(
      session: form.session,
      destination: form.destination,
      selection: attendeeIds == null
          ? null
          : EventAssistanceDepartureRosterSelection(attendeeIds),
    );
  }

  void setCheckpoint(AssistanceDepartureCheckpointRequest? request) {
    final form = _editable;
    if (form == null) return;
    if (request != null) {
      if (!form.canConfigureCheckpoint) {
        throw const ValidationException(
          'Review the departure roster and choose a route stop first.',
        );
      }
      EventAssistanceDepartureChange.prepare(
        snapshot: form.session.view,
        operationId: 'departure:review',
        destination: form.destination!,
        roster: form.roster,
        checkpoint: request,
      );
    }
    state = EventDepartureForm._(
      session: form.session,
      destination: form.destination,
      selection: form.selection,
      roster: form.roster,
      checkpoint: request,
    );
  }

  Future<EventAssistanceDepartureRosterReview> reviewRoster() {
    final form = _form;
    if (form == null) return Future.error(departureSessionChanged);
    if (_review case final pending?) return pending;
    if (!form.canReviewRoster) {
      return Future.error(
        const ValidationException(
          'Choose the people whose departure you observed.',
        ),
      );
    }
    try {
      _requireReview(form.session);
    } catch (error, stack) {
      state = form._withPhase(
        EventDepartureFormPhase.refreshRequired,
        error: error,
      );
      return Future.error(error, stack);
    }
    final epoch = _write.epoch;
    final completion = Completer<EventAssistanceDepartureRosterReview>();
    final tracked = completion.future;
    _review = tracked;
    final reviewing = EventDepartureForm._(
      session: form.session,
      destination: form.destination,
      selection: form.selection,
      phase: EventDepartureFormPhase.reviewingRoster,
    );
    state = reviewing;
    completion.complete(_reviewRoster(reviewing, epoch));
    return tracked;
  }

  Future<EventAssistanceDepartureRosterReview> _reviewRoster(
    EventDepartureForm reviewing,
    int epoch,
  ) async {
    try {
      final roster = await ref
          .read(eventAssistanceDepartureControllerProvider.notifier)
          .reviewRoster(reviewing.session, reviewing.selection!);
      if (!_write.isCurrent(reviewing.session.account, epoch)) {
        throw departureSessionChanged;
      }
      _requireReview(reviewing.session);
      _review = null;
      state = EventDepartureForm._(
        session: reviewing.session,
        destination: reviewing.destination,
        selection: reviewing.selection,
        roster: roster,
      );
      return roster;
    } catch (error) {
      if (_write.isCurrent(reviewing.session.account, epoch)) {
        _review = null;
        state = reviewing._withPhase(
          isLiveWriteRefusal(error) || !reviewing.session.isCurrent
              ? EventDepartureFormPhase.refreshRequired
              : EventDepartureFormPhase.choosing,
          error: error,
        );
      }
      rethrow;
    }
  }

  /// Retries retain the exact destination, observed roster and operation ID.
  Future<EventAssistanceGroupProgressResult> submit() {
    final form = _form;
    if (form == null) return Future.error(departureSessionChanged);
    if (_write.running case final pending?) return pending;
    if (form.result case final result?) return Future.value(result);
    if (!form.canSubmit) {
      return Future.error(
        const ValidationException(
          'Review the departure details before confirming.',
        ),
      );
    }
    late final EventDeparturePendingAction action;
    try {
      if (_write.pending case final pending?) {
        action = pending;
      } else {
        _requireReview(form.session);
        action = ref
            .read(eventAssistanceDepartureControllerProvider.notifier)
            .prepare(
              session: form.session,
              destination: form.destination!,
              roster: form.roster,
              checkpoint: form.checkpoint,
            );
      }
    } catch (error, stack) {
      state = form._withPhase(
        EventDepartureFormPhase.refreshRequired,
        error: error,
      );
      return Future.error(error, stack);
    }
    void publish(
      EventDepartureFormPhase phase, {
      EventAssistanceGroupProgressResult? result,
      Object? error,
    }) => state = form._withPhase(
      phase,
      action: action,
      result: result,
      error: error,
    );
    return _write.run(
      form.session.account,
      action,
      send: () => ref
          .read(eventAssistanceDepartureControllerProvider.notifier)
          .confirm(action),
      check: action.change.requireResult,
      started: () => publish(EventDepartureFormPhase.submitting),
      saved: (result) => publish(EventDepartureFormPhase.saved, result: result),
      failed: (error, {required refused}) => publish(
        refused
            ? EventDepartureFormPhase.refreshRequired
            : EventDepartureFormPhase.retryRequired,
        error: error,
      ),
    );
  }
}
