import 'dart:async';

import 'package:catch_host_app/create/event_publication_controller.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_preferences_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the create flow waits for the event it already saved: until the setup
/// controllers have an answer, and until each part of the event can be
/// changed. Nothing here polls, and nothing here keeps state.
class CreateSavedEvent {
  const CreateSavedEvent(this.ref, this.scope);

  final Ref ref;

  /// Which saved event the setup controllers are read for.
  final PrivateEventDetailsScope Function(String eventId) scope;

  /// The first details state of [eventId] that [ready] accepts.
  Future<PrivateEventDetailsState> untilDetails(
    String eventId,
    bool Function(PrivateEventDetailsState) ready,
  ) => _until(
    (listener) => ref.listen(
      privateEventDetailsControllerProvider(scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first preferences state of [eventId] that [ready] accepts.
  Future<EventPreferencesEditorState> untilPreferences(
    String eventId,
    bool Function(EventPreferencesEditorState) ready,
  ) => _until(
    (listener) => ref.listen(
      privateEventPreferencesControllerProvider(scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first publication state of [eventId] that [ready] accepts.
  Future<EventPublicationState> untilPublication(
    String eventId,
    bool Function(EventPublicationState) ready,
  ) => _until(
    (listener) => ref.listen(
      eventPublicationControllerProvider(scope(eventId)),
      listener,
      fireImmediately: true,
    ),
    ready,
  );

  /// The first value that [ready] accepts from the subscription [listen]
  /// opens; it closes once answered.
  Future<T> _until<T>(
    ProviderSubscription<T> Function(void Function(T?, T) listener) listen,
    bool Function(T) ready,
  ) {
    final done = Completer<T>();
    ProviderSubscription<T>? subscription;
    subscription = listen((_, next) {
      if (!done.isCompleted && ready(next)) done.complete(next);
    });
    // Close once answered; the first value may already have answered.
    unawaited(done.future.whenComplete(() => subscription?.close()));
    return done.future;
  }

  /// The event once its details can be edited. A save an earlier attempt left
  /// without an answer is sent again first, exactly as it was. An older error
  /// only stops the flow while it still keeps the event from being edited.
  Future<PrivateEventDetailsState> editableDetails(String eventId) async {
    bool settled(PrivateEventDetailsState s) =>
        s.canEdit ||
        (!s.loading &&
            !s.saving &&
            !s.uploading &&
            (s.error != null || (s.event != null && s.defaults != null)));
    var current = await untilDetails(eventId, settled);
    if (current.pending != null) {
      await ref
          .read(privateEventDetailsControllerProvider(scope(eventId)).notifier)
          .retryPending();
      current = await untilDetails(eventId, settled);
    }
    if (!current.canEdit) throw current.error ?? _cannotChange;
    return current;
  }

  /// The ticket preferences, read as [editableDetails] reads the details.
  Future<EventPreferencesEditorState> editablePreferences(
    String eventId,
  ) async {
    bool settled(EventPreferencesEditorState s) =>
        s.canEdit ||
        (!s.loading &&
            !s.saving &&
            !s.previewing &&
            (s.error != null || (s.event != null && s.defaults != null)));
    var current = await untilPreferences(eventId, settled);
    if (current.hasPending) {
      await ref
          .read(
            privateEventPreferencesControllerProvider(scope(eventId)).notifier,
          )
          .retryPending();
      current = await untilPreferences(eventId, settled);
    }
    if (!current.canEdit) throw current.error ?? _cannotChange;
    return current;
  }

  /// The event's visibility, read as [editableDetails] reads the details.
  Future<EventPublicationState> changeablePublication(String eventId) async {
    bool settled(EventPublicationState s) =>
        s.canChange ||
        (!s.loading && !s.saving && (s.error != null || s.event != null));
    var current = await untilPublication(eventId, settled);
    if (current.pending != null) {
      await ref
          .read(eventPublicationControllerProvider(scope(eventId)).notifier)
          .retry();
      current = await untilPublication(eventId, settled);
    }
    if (!current.canChange) throw current.error ?? _cannotChange;
    return current;
  }

  static final _cannotChange = StateError('This event cannot be changed now.');
}
