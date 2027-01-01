import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_saved_event.dart';
import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:catch_platform/errors/refusal_reason.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The create flow's photos: picked onto the form before the event exists,
/// and sent to the event once it does.
mixin CreatePhotoActions {
  Ref get ref;
  CreateFlowArgs get args;
  CreateFlowState get state;
  set state(CreateFlowState value);

  /// The saved event's setup controllers, waited for.
  CreateSavedEvent get savedEvent;
  PrivateEventDetailsScope detailsScope(String eventId);

  bool _pickingPhotos = false;
  final _pickedFiles = PickedPhotoFiles();

  Future<void> addPhotos() => state.eventId == null
      ? _pickPhotos()
      : _photos((details) => details.addPhotos());

  Future<void> retryPhotos() => _photos((details) => details.retryPhotos());

  /// Changes the picked photo with this id, or the event's photo at this
  /// address.
  Future<void> changePhoto(String id, EventPhotoAction action) async {
    final picked = state.pickedPhotos;
    final index = picked.indexWhere((photo) => photo.id == id);
    if (index == -1) {
      return _photos((details) => details.changePhoto(id, action));
    }
    if (state.uploadingPhotos) return;
    state = state.copyWith(pickedPhotos: photosAfter(picked, index, action));
  }

  /// Photos picked before the event exists wait on the form.
  Future<void> _pickPhotos() async {
    if (_pickingPhotos) return;
    _pickingPhotos = true;
    state = state.copyWith(clearPhotoError: true);
    try {
      final images = await ref
          .read(privateEventMediaServiceProvider)
          .pick(userId: args.userId);
      final picked = <CreatePickedPhoto>[];
      for (final image in images) {
        picked.add(await _pickedFiles.hold(image));
      }
      if (!ref.mounted) return;
      state = state.copyWith(pickedPhotos: [...state.pickedPhotos, ...picked]);
    } catch (error) {
      if (ref.mounted) state = state.copyWith(photoError: error);
    } finally {
      _pickingPhotos = false;
    }
  }

  /// Sends the photos picked before the event existed. They stay on the form
  /// until they are on the event or wait for Retry. Next does not wait for
  /// them; the save after it does.
  Future<void> sendPickedPhotos() async {
    final eventId = state.eventId;
    final picked = state.pickedPhotos;
    if (eventId == null || picked.isEmpty || state.uploadingPhotos) return;
    try {
      await savedEvent.editableDetails(eventId);
    } on Object {
      // The next step's save meets the same error and shows it. The photos
      // stay picked and go with that save.
      return;
    }
    if (!ref.mounted) return;
    final files = _pickedFiles.take(picked);
    await _photos((details) => details.addPicked(files));
    if (ref.mounted) state = state.copyWith(pickedPhotos: const []);
  }

  /// Photos go to the event as the host changes them, not with Next. What
  /// can be sent now is the details controller's to say.
  Future<void> _photos(
    Future<void> Function(PrivateEventDetailsController) send,
  ) async {
    final eventId = state.eventId;
    if (eventId == null) return;
    state = state.copyWith(clearPhotoError: true);
    final scope = detailsScope(eventId);
    await send(ref.read(privateEventDetailsControllerProvider(scope).notifier));
    if (!ref.mounted) return;
    final details = ref.read(privateEventDetailsControllerProvider(scope));
    // The line under the photos says what is missing and offers Retry. Only a
    // reason from the server adds to it.
    final error = details.error;
    final said = details.photosNotAdded > 0 || details.photoChangeUnsaved;
    if (error == null || (said && refusalReason(error) == null)) return;
    state = state.copyWith(photoError: error);
  }
}
