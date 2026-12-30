import 'dart:math';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_details_journal.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_model_follower.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'private_event_details_controller.freezed.dart';
part 'private_event_details_controller.g.dart';

typedef PrivateEventDetailsScope = ({
  String userId,
  String organizerId,
  String eventId,
});

@freezed
abstract class PrivateEventDetailsState with _$PrivateEventDetailsState {
  const PrivateEventDetailsState._();
  const factory PrivateEventDetailsState({
    PrivateEventBasicSummary? event,
    ManagerEventSetupDefaults? defaults,
    PrivateEventDetailsUpdateRequest? pending,
    Object? error,
    @Default(false) bool loading,
    @Default(false) bool saving,
    @Default(false) bool uploading,
    @Default(true) bool actorAvailable,
    @Default(false) bool photoUploadAvailable,

    /// Picked photos that failed and wait for a retry.
    @Default(0) int photosWaiting,
  }) = _PrivateEventDetailsState;

  bool get canEdit =>
      actorAvailable &&
      event?.status == 'active' &&
      event?.publicationState == 'private' &&
      defaults != null &&
      pending == null &&
      !loading &&
      !saving &&
      !uploading;
  bool get canEditFormat => canEdit && event?.canEditBasics == true;
  bool get canAddPhotos => canEdit && photoUploadAvailable;

  /// A photo change that was sent and got no answer.
  bool get photoChangeUnsaved =>
      !saving && pending?.details.eventPhotos != null;

  /// Photos the host picked that are not known to be on the event, also after
  /// a restart, when only the unanswered change is left of them.
  int get photosNotAdded {
    final sent = photoChangeUnsaved
        ? pending!.details.eventPhotos!
        : const <UploadedPhoto>[];
    final onEvent = {
      for (final photo
          in event?.eventDetails.eventPhotos ?? const <UploadedPhoto>[])
        photo.url,
    };
    return max(
      photosWaiting,
      sent.where((photo) => !onEvent.contains(photo.url)).length,
    );
  }
}

/// Commands and services. The event and the organizer defaults are read
/// through their listener read owners, `privateEventSetupViewProvider` and
/// `managerEventSetupDefaultsViewProvider`.
class PrivateEventDetailsDependencies {
  const PrivateEventDetailsDependencies({
    required this.write,
    this.journal = const PrivateEventDetailsJournal(),
    this.currentUserId,
    this.pickPhotos,
    this.uploadPhotos,
  });
  final WritePrivateEventDetails write;
  final PrivateEventDetailsJournal journal;
  final String? Function()? currentUserId;
  final Future<List<XFile>> Function(PrivateEventDetailsScope)? pickPhotos;
  final Future<EventPhotoUploads> Function(
    PrivateEventDetailsScope,
    List<XFile>,
  )?
  uploadPhotos;
}

@riverpod
PrivateEventDetailsDependencies privateEventDetailsDependencies(Ref ref) {
  final functions = ref.watch(firebaseFunctionsProvider);
  final details = PrivateEventDetailsRepository(functions);
  final media = ref.watch(privateEventMediaServiceProvider);
  return PrivateEventDetailsDependencies(
    write: details.update,
    currentUserId: ref.readSignedInUid,
    pickPhotos: (scope) => media.pick(userId: scope.userId),
    uploadPhotos: (scope, photos) => media.upload(
      userId: scope.userId,
      eventId: scope.eventId,
      photos: photos,
    ),
  );
}

typedef WritePrivateEventDetails =
    Future<PrivateEventCreateReceipt> Function(
      PrivateEventDetailsUpdateRequest request,
    );

/// Exact-command journal makes a lost details response safe to retry after
/// app restart or manager access changes, without creating another mutation.
@riverpod
class PrivateEventDetailsController extends _$PrivateEventDetailsController {
  late ReadModelFollower<PrivateEventSetupView> _eventView;
  late ReadModelFollower<ManagerEventSetupDefaultsView> _defaultsView;
  bool _journalLoaded = false;
  Object? _listenerError;
  final _photos = EventPhotoQueue();

  @override
  PrivateEventDetailsState build(PrivateEventDetailsScope scope) {
    // Keep repository/service dependencies alive for this controller scope.
    final dependencies = ref.watch(privateEventDetailsDependenciesProvider);
    _eventView = ReadModelFollower(
      onValue: _onEventView,
      onError: _onListenerError,
      reject: (view) => privateEventSetupViewMismatch(view, scope),
    );
    _defaultsView = ReadModelFollower(
      onValue: _onDefaultsView,
      onError: _onListenerError,
      reject: (view) => defaultsViewMismatch(view, scope.organizerId),
    );
    ref.onDispose(() {
      _eventView.close();
      _defaultsView.close();
    });
    ref.listen(uidProvider, (previous, next) {
      if (next.asData?.value != scope.userId) invalidateActor();
    });
    return PrivateEventDetailsState(
      photoUploadAvailable: dependencies.pickPhotos != null,
    );
  }

  PrivateEventDetailsDependencies get _dependencies =>
      ref.read(privateEventDetailsDependenciesProvider);
  String get _userId => scope.userId;
  String get _organizerId => scope.organizerId;
  String get _eventId => scope.eventId;
  WritePrivateEventDetails get _write => _dependencies.write;
  PrivateEventDetailsJournal get _journal => _dependencies.journal;
  PrivateEventBasicSummary? get _event => state.event;
  ManagerEventSetupDefaults? get _defaults => state.defaults;
  PrivateEventDetailsUpdateRequest? get _pending => state.pending;
  bool get _loading => state.loading;
  bool get _saving => state.saving;
  bool get _uploading => state.uploading;
  bool get _actorAvailable {
    if (!ref.mounted || !state.actorAvailable) return false;
    final currentUser = _dependencies.currentUserId;
    if (currentUser != null && currentUser() != _userId) {
      invalidateActor();
      return false;
    }
    return true;
  }

  void _update(
    PrivateEventDetailsState Function(PrivateEventDetailsState) update,
  ) {
    if (ref.mounted) state = update(state);
  }

  void invalidateActor() {
    _eventView.close();
    _defaultsView.close();
    _photos.clear();
    _update(
      (s) => s.copyWith(
        actorAvailable: false,
        event: null,
        defaults: null,
        photosWaiting: 0,
      ),
    );
  }

  // Venue and duration can be completed after guests or offers exist. Only
  // a format change remains subject to the basic-event commitment guard.
  bool get _canEdit => _actorAvailable && state.canEdit;
  bool get _canEditFormat => _canEdit && state.canEditFormat;

  void reportValidationError(Object cause) {
    _update((s) => s.copyWith(error: cause));
  }

  /// Listens to the event and the organizer defaults (before the journal
  /// read) and stays loading until both have delivered. A missing view keeps
  /// the step loading; an invalid one is a typed error.
  Future<void> load() async {
    if (!_actorAvailable || _loading || _saving || _uploading) return;
    _journalLoaded = false;
    _listenerError = null;
    _update(
      (s) =>
          s.copyWith(loading: true, error: null, event: null, defaults: null),
    );
    _followEvent();
    _defaultsView.follow(
      ref,
      managerEventSetupDefaultsViewProvider(_organizerId),
    );
    try {
      final savedPending = await _journal.load(
        userId: _userId,
        organizerId: _organizerId,
        eventId: _eventId,
      );
      if (!_actorAvailable) return;
      _update((s) => s.copyWith(pending: savedPending));
    } catch (cause) {
      _update((s) => s.copyWith(error: cause));
    } finally {
      _journalLoaded = true;
      _settleLoading();
    }
    // Returns once every listener has answered, loaded or not.
    await Future.wait([_eventView.firstDelivery, _defaultsView.firstDelivery]);
  }

  void _followEvent() => _eventView.follow(
    ref,
    privateEventSetupViewProvider(organizerId: _organizerId, eventId: _eventId),
  );

  void _onEventView(PrivateEventSetupView view) {
    if (!_actorAvailable) return;
    if (view.sourceCoverage == PrivateEventSetupCoverage.invalidSource) {
      _onListenerError(
        PrivateEventSetupViewUnavailable(
          view.sourceCoverage,
          source: view.incompleteSource,
        ),
      );
      return;
    }
    if (view.isComplete) {
      final event = view.summary;
      if (event != null) _photos.onEvent(event.eventDetails.eventPhotos);
      _update(
        (s) => s.copyWith(
          event: event,
          photosWaiting: min(s.photosWaiting, _photos.length),
        ),
      );
      _clearListenerError();
    }
    _settleLoading();
  }

  void _onDefaultsView(ManagerEventSetupDefaultsView view) {
    if (!_actorAvailable) return;
    if (view.sourceCoverage ==
        ManagerEventSetupDefaultsCoverage.invalidSource) {
      _onListenerError(
        ManagerEventSetupDefaultsUnavailable(
          view.sourceCoverage,
          source: view.incompleteSource,
        ),
      );
      return;
    }
    if (view.isComplete) {
      _update((s) => s.copyWith(defaults: view.defaults));
      _clearListenerError();
    }
    _settleLoading();
  }

  void _onListenerError(Object error) {
    if (!_actorAvailable) return;
    _listenerError = error;
    final eventFailed = !(_eventView.latest?.isComplete ?? false);
    final defaultsFailed = !(_defaultsView.latest?.isComplete ?? false);
    _update(
      (s) => s.copyWith(
        error: error,
        event: eventFailed ? null : s.event,
        defaults: defaultsFailed ? null : s.defaults,
      ),
    );
    _settleLoading();
  }

  void _clearListenerError() {
    if (_listenerError != null && identical(state.error, _listenerError)) {
      _update((s) => s.copyWith(error: null));
    }
    _listenerError = null;
  }

  /// Loading ends when the journal and both listeners have answered.
  void _settleLoading() {
    if (!ref.mounted) return;
    if (!_loading) return;
    final answered =
        _listenerError != null ||
        (state.event != null && state.defaults != null);
    if (_journalLoaded && answered) {
      _update((s) => s.copyWith(loading: false));
    }
  }

  /// Picks photos and puts them on the event. The ones that fail stay in
  /// the queue for [retryPhotos]; the others are added without them.
  Future<void> addPhotos() async {
    final pick = _dependencies.pickPhotos;
    if (!_canEdit || pick == null) return;
    await _photoWork(() async {
      final picked = await pick(scope);
      if (!_actorAvailable || picked.isEmpty) return null;
      _photos.add(picked);
      return _uploadAndAttach();
    });
  }

  /// Puts photos the host picked before the event existed on it, as
  /// [addPhotos] does with the ones it picks.
  Future<void> addPicked(List<XFile> picked) async {
    if (!_canEdit || picked.isEmpty) return;
    await _photoWork(() {
      _photos.add(picked);
      return _uploadAndAttach();
    });
  }

  /// Sends what is still missing: a photo change that got no answer first,
  /// exactly as it was, then only the photos that are not on the event.
  Future<void> retryPhotos() async {
    if (_pending != null) {
      await retryPending();
      if (_pending != null || state.error != null) return;
    }
    if (!_canEdit || _photos.isEmpty) return;
    await _photoWork(_uploadAndAttach);
  }

  /// Moves the photo at [url], makes it the cover or takes it off the event.
  /// The server keeps the file of a photo that was taken off.
  Future<void> changePhoto(String url, EventPhotoAction action) async {
    if (!_canEdit) return;
    final photos = eventPhotosAfter(
      _event!.eventDetails.eventPhotos,
      url,
      action,
    );
    if (photos == null) return;
    await save(PrivateEventDetailsPatch(eventPhotos: photos));
  }

  /// Runs [work], which answers with a failure to show, if any. It ends in one
  /// change of state, so a save waiting for it starts from a settled event.
  Future<void> _photoWork(Future<Object?> Function() work) async {
    // The host may leave the page meanwhile. Listening from the container
    // keeps this controller and its own listeners running until it is done.
    final running = ref.container.listen(
      privateEventDetailsControllerProvider(scope),
      (_, _) {},
    );
    _update((s) => s.copyWith(uploading: true, photosWaiting: 0, error: null));
    Object? failure;
    try {
      failure = await work();
    } on Object catch (cause) {
      failure = cause;
    } finally {
      _update(
        (s) => s.copyWith(
          uploading: false,
          saving: false,
          photosWaiting: _photos.length,
          error: failure ?? s.error,
        ),
      );
      running.close();
    }
  }

  Future<Object?> _uploadAndAttach() async {
    final upload = _dependencies.uploadPhotos;
    if (upload == null) return null;
    final result = await upload(scope, _photos.toUpload);
    if (!_actorAvailable) return null;
    _photos.settle(result);
    if (_photos.uploaded.isEmpty) return result.error;
    final event = _event;
    if (event == null || _defaults == null || _pending != null) {
      return state.error ?? StateError('This event cannot be changed now.');
    }
    _update((s) => s.copyWith(uploading: false, saving: true));
    // Added to the photos the event has now, which may have changed since the
    // upload began. Never delete uploaded media after an uncertain write: a
    // replay may already own it.
    await _commit(
      PrivateEventDetailsPatch(
        eventPhotos: numberedEventPhotos([
          ...event.eventDetails.eventPhotos,
          ..._photos.uploaded,
        ]),
      ),
    );
    return result.error;
  }

  Future<void> save(PrivateEventDetailsPatch details) async {
    if (!_canEdit) return;
    if (details.eventFormat != null && !_canEditFormat) {
      reportValidationError(
        StateError('Event format is locked by commitments.'),
      );
      return;
    }
    _update((s) => s.copyWith(saving: true, error: null));

    try {
      await _commit(details);
    } catch (cause) {
      _update((s) => s.copyWith(error: cause));
    } finally {
      _update((s) => s.copyWith(saving: false));
    }
  }

  /// Journals the exact command before it is sent, against the event and the
  /// defaults as they are now.
  Future<void> _commit(PrivateEventDetailsPatch details) async {
    final request = PrivateEventDetailsUpdateRequest(
      organizerId: _organizerId,
      eventId: _eventId,
      requestId: _newRequestId(),
      expectedSetupRevision: _event!.setupRevision,
      reviewedDefaultsHash: _defaults!.preferencesHash,
      details: details,
    );
    if (!request.isValid) throw ArgumentError.value(details, 'details');
    await _journal.save(userId: _userId, request: request);
    _update((s) => s.copyWith(pending: request));
    if (!_actorAvailable) return;
    await _sendPending(request);
  }

  Future<void> retryPending() async {
    if (!_actorAvailable || _pending == null || _saving) return;
    _update((s) => s.copyWith(saving: true));
    _update((s) => s.copyWith(error: null));

    try {
      await _sendPending(_pending!);
    } catch (cause) {
      // A later denial cannot prove an earlier send did not commit.
      _update((s) => s.copyWith(error: cause));
    } finally {
      _update((s) => s.copyWith(saving: false));
    }
  }

  Future<void> _sendPending(PrivateEventDetailsUpdateRequest request) async {
    if (!_actorAvailable) return;
    final PrivateEventCreateReceipt receipt;
    try {
      receipt = await _write(request);
    } catch (cause) {
      if (_actorAvailable && isDefinitiveDetailsRejection(cause, request)) {
        await _journal.clear(userId: _userId, request: request);
        _update((s) => s.copyWith(pending: null));
        // The listeners already hold the current event to review against.
      }
      rethrow;
    }
    if (!_actorAvailable) return;
    if (receipt.eventId != _eventId ||
        receipt.setupRevision != request.expectedSetupRevision + 1) {
      throw const FormatException('Invalid event details receipt');
    }
    await _journal.clear(userId: _userId, request: request);
    _update((s) => s.copyWith(pending: null));
    if (!_actorAvailable) return;
    // No reread: saving ends when the listener delivers the committed
    // revision (an older replay revision is already reflected).
    final revision = receipt.setupRevision;
    if (!_eventView.following) _followEvent();
    await _eventView.until(
      (view) =>
          view.reflects(revision) ||
          view.sourceCoverage == PrivateEventSetupCoverage.invalidSource,
    );
    if (!_actorAvailable) return;
    final reflected = _eventView.latest;
    if (reflected != null && !reflected.isComplete) {
      throw PrivateEventSetupViewUnavailable(
        reflected.sourceCoverage,
        source: reflected.incompleteSource,
      );
    }
    _update((s) => s.copyWith(error: null));
  }
}

String _newRequestId() {
  final random = Random.secure();
  return List<int>.generate(
    24,
    (_) => random.nextInt(256),
  ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();
}
