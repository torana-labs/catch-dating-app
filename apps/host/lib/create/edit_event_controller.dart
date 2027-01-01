import 'dart:async';

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/event_itinerary.dart';
import 'package:catch_events/domain/event_private_access.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_event_policy_state.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_fields.dart';
import 'package:catch_host_app/create/create_schedule_fields.dart';
import 'package:catch_host_app/create/edit/edit_event_keeping_controller.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/refusal_reason.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'edit_event_controller.g.dart';

/// One edit session: the organizer and the event as it was opened. The
/// screen keeps one instance, so the provider family keys on its identity.
class EditEventArgs {
  EditEventArgs({
    required this.organizer,
    required this.event,
    this.kept,
    this.now,
  });

  final Organizer organizer;
  final Event event;

  /// Changes this phone kept from last time.
  final EventEdit? kept;

  /// A fixed clock for previews and tests.
  final DateTime Function()? now;
}

/// Editing a saved event with the create editor. The event fills the draft;
/// what bookings lock is worked out once, when editing starts; Save checks
/// the draft and hands back the update the backend checks again.
///
/// It reads the event's private access for an invite-only event's code. It
/// uploads picked photos, which join the event with the rest on Publish; it
/// changes nothing on the event itself. What differs from the event is kept
/// on this phone until then.
@riverpod
class EditEventController extends _$EditEventController
    with CreatePolicyFields, CreateScheduleFields, EditEventKeeping {
  ProviderSubscription<AsyncValue<EventPrivateAccess?>>? _invite;
  bool _inviteSeeded = false;

  /// The event as the form first showed it, its invite code included.
  late EventDraft _before;

  /// The photos as edited; null until the host changes one.
  List<UploadedPhoto>? _photos;
  final _photoQueue = EventPhotoQueue();

  DateTime get _now => args.now?.call() ?? DateTime.now();

  @override
  CreateFlowState build(EditEventArgs args) {
    ref.onDispose(() => _invite?.close());
    final event = args.event;
    final now = _now;
    final scheduleLocked = editEventScheduleLocked(event, now);
    final policyLocked = editEventPolicyLocked(event, now);
    _before = editDraftFromEvent(event, savedAt: now);
    startKeeping();
    final kept = args.kept?.over(
      now: _before,
      photos: event.eventPhotos,
      locked: (field) =>
          field.locks &&
          (field == EventEditField.when ? scheduleLocked : policyLocked),
    );
    final draft = kept?.after ?? _before;
    _photos = kept?.photosAfter;
    if (editAdmissionPreset(draft) == EventAdmissionPreset.inviteOnly) {
      Future.microtask(_followInviteCode);
    }
    return CreateFlowState(
      organizer: args.organizer,
      draft: draft,
      eventId: event.id,
      photoUrls: [for (final photo in _eventPhotos) photo.url],
      canAddPhotos: !event.isCancelled,
      edit: CreateEditFacts(
        event: event,
        scheduleLocked: scheduleLocked,
        policyLocked: policyLocked,
        changed: kept?.changed ?? const <EventEditField>{},
        dropped:
            args.kept?.changed.difference(kept!.changed) ??
            const <EventEditField>{},
      ),
    );
  }

  @override
  EventEdit get editToKeep => EventEdit(
    eventId: args.event.id,
    organizerId: args.event.organizerId,
    savedAt: _now,
    before: _before,
    after: state.draft,
    photosBefore: args.event.eventPhotos,
    photosAfter: _photos,
  );

  /// Counts what differs from the event, and keeps it on this phone.
  void _changed() {
    state = state.copyWith(
      edit: state.edit?.copyWith(changed: editToKeep.changed),
    );
    keepSoon();
  }

  // ---- the form ----

  @override
  void edit(EventDraft Function(EventDraft draft) change) {
    if (!state.canChange) return;
    state = state.copyWith(
      draft: change(state.draft),
      problems: const <CreateProblem>{},
      clearError: true,
    );
    _changed();
  }

  void goTo(CreateStep step) {
    if (state.working || step == CreateStep.share) return;
    state = state.copyWith(step: step);
  }

  /// A picked place; its name replaces the shown name when it has one.
  void setPlace(EventMeetingLocation place) => edit(
    (draft) => draft.copyWith(
      meetingPoint: place.name.trim().isEmpty ? draft.meetingPoint : place.name,
      meetingLocationAddress: place.address,
      meetingLocationPlaceId: place.placeId,
      startingPointLat: place.latitude,
      startingPointLng: place.longitude,
    ),
  );

  void useTemplate(List<EventItineraryItem> steps) =>
      edit((draft) => draft.copyWith(itinerary: steps));

  /// Adds or replaces a plan step. Saved plans keep their own start times,
  /// so steps are ordered by when they start rather than re-timed.
  void putStep(EventItineraryItem step) => edit((draft) {
    final steps = [...draft.itinerary];
    final index = steps.indexWhere((item) => item.id == step.id);
    if (index == -1) {
      steps.add(step);
    } else {
      steps[index] = step;
    }
    steps.sort((a, b) => a.offsetMinutes.compareTo(b.offsetMinutes));
    return draft.copyWith(itinerary: steps);
  });

  void removeStep(String id) => edit(
    (draft) => draft.copyWith(
      itinerary: draft.itinerary.where((item) => item.id != id).toList(),
    ),
  );

  /// Sets the route. A step's distance along the route goes with a route that
  /// is no longer drawn: there is nothing left to measure it on.
  void setRoutePlan(RouteEventPlan? plan) => edit(
    (draft) => draft.copyWith(
      routePlan: plan?.toJson(),
      itinerary: (plan?.path.length ?? 0) >= 2
          ? draft.itinerary
          : [
              for (final step in draft.itinerary)
                step.copyWith(routeDistanceMeters: null),
            ],
    ),
  );

  /// Who can book; an invite-only event reads its current code.
  @override
  void setAdmission(EventAdmissionPreset preset) {
    super.setAdmission(preset);
    if (preset == EventAdmissionPreset.inviteOnly) _followInviteCode();
  }

  // ---- photos ----

  /// Picks photos and uploads them. The ones that fail wait for [retryPhotos].
  Future<void> addPhotos() => _photoWork((media, userId) async {
    final picked = await media.pick(userId: userId);
    if (picked.isEmpty) return null;
    _photoQueue.add(picked);
    return _upload(media, userId);
  });

  /// Uploads only the photos that failed.
  Future<void> retryPhotos() => _photoWork(_upload);

  void changePhoto(String url, EventPhotoAction action) {
    if (!state.canChange || state.uploadingPhotos) return;
    final photos = eventPhotosAfter(_eventPhotos, url, action);
    if (photos != null) _setPhotos(photos);
  }

  List<UploadedPhoto> get _eventPhotos => _photos ?? args.event.eventPhotos;

  void _setPhotos(List<UploadedPhoto> photos) {
    _photos = photos;
    state = state.copyWith(photoUrls: [for (final photo in photos) photo.url]);
    _changed();
  }

  Future<Object?> _upload(PrivateEventMediaService media, String userId) async {
    final result = await media.upload(
      userId: userId,
      eventId: args.event.id,
      photos: _photoQueue.toUpload,
    );
    _photoQueue.settle(result);
    if (!ref.mounted) return null;
    if (result.uploaded.isNotEmpty) {
      _setPhotos(numberedEventPhotos([..._eventPhotos, ...result.uploaded]));
      _photoQueue.onEvent(result.uploaded);
    }
    return result.error;
  }

  Future<void> _photoWork(
    Future<Object?> Function(PrivateEventMediaService media, String userId)
    work,
  ) async {
    if (!state.canChange || state.uploadingPhotos) return;
    state = state.copyWith(
      uploadingPhotos: true,
      photosNotAdded: 0,
      clearPhotoError: true,
    );
    Object? failure;
    // Listened to, so the service knows who is signed in until it is done.
    final media = ref.listen(privateEventMediaServiceProvider, (_, _) {});
    try {
      failure = await work(
        media.read(),
        requireSignedInUid(ref, action: 'change event photos'),
      );
    } on Object catch (error) {
      failure = error;
    } finally {
      media.close();
    }
    if (!ref.mounted) return;
    final left = _photoQueue.length;
    state = state.copyWith(
      uploadingPhotos: false,
      photosNotAdded: left,
      // The line under the photos already says what is missing. Only a reason
      // from the server adds to it.
      photoError: failure != null && left > 0 && refusalReason(failure) == null
          ? null
          : failure,
    );
  }

  // ---- saving ----

  /// The update the edit becomes, or null with the problems shown on their
  /// fields. The screen sends it through
  /// [HostEventBookingController.updateHostedEventMutation], so its pending
  /// and error states are the command's own.
  EditEventSaveRequest? checkedRequest() {
    final facts = state.edit;
    if (facts == null || !state.canChange || state.uploadingPhotos) return null;
    final problems = editEventProblems(
      event: facts.event,
      draft: state.draft,
      scheduleLocked: facts.scheduleLocked,
      policyLocked: facts.policyLocked,
      now: _now,
    );
    if (problems.isNotEmpty) {
      state = state.copyWith(problems: problems, step: _stepOf(problems));
      return null;
    }
    final photos = _photos;
    return EditEventSaveRequest.fromDraft(
      event: photos == null
          ? facts.event
          : facts.event.copyWith(
              eventPhotos: photos,
              photoUrl: photos.firstOrNull?.url,
            ),
      draft: state.draft,
      scheduleLocked: facts.scheduleLocked,
      policyLocked: facts.policyLocked,
    );
  }

  /// The first step that shows one of [problems], for the expanded editor.
  CreateStep _stepOf(Set<CreateProblem> problems) {
    bool any(Set<CreateProblem> of) => problems.any(of.contains);
    if (any({CreateProblem.name, CreateProblem.distance})) {
      return CreateStep.basics;
    }
    if (any({
      CreateProblem.schedule,
      CreateProblem.placeName,
      CreateProblem.place,
    })) {
      return CreateStep.when;
    }
    return CreateStep.tickets;
  }

  // ---- the invite code ----

  /// Reads the event's current invite code once and fills an empty field.
  void _followInviteCode() {
    if (!ref.mounted || _invite != null || _inviteSeeded) return;
    state = state.copyWith(edit: state.edit?.copyWith(inviteCodeLoading: true));
    _invite = ref.listen<AsyncValue<EventPrivateAccess?>>(
      watchEventPrivateAccessProvider(args.event.id),
      (_, access) => _onInviteCode(access),
      fireImmediately: true,
    );
  }

  void _onInviteCode(AsyncValue<EventPrivateAccess?> access) {
    if (access.isLoading || _inviteSeeded) return;
    _inviteSeeded = true;
    final code = access.asData?.value?.inviteCode.trim() ?? '';
    final facts = state.edit;
    // The code the event has is no change.
    if (code.isNotEmpty) _before = _before.copyWith(inviteCode: code);
    final fill = code.isNotEmpty && (state.draft.inviteCode ?? '').isEmpty;
    state = state.copyWith(
      draft: fill ? state.draft.copyWith(inviteCode: code) : null,
      edit: facts?.copyWith(
        inviteCodeLoading: false,
        inviteCodeSeed: fill ? facts.inviteCodeSeed + 1 : null,
      ),
    );
    state = state.copyWith(
      edit: state.edit?.copyWith(changed: editToKeep.changed),
    );
    // One read is enough; the field owns the code from here.
    Future.microtask(() {
      _invite?.close();
      _invite = null;
    });
  }
}
