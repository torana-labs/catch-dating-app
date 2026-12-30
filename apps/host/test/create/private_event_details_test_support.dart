import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/private_event_details_journal.dart';
import 'package:catch_events/data/private_event_details_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_host_app/create/private_event_details_controller.dart';
import 'package:catch_host_app/create/private_event_media_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import '../support/event_controller_test_support.dart';
import '../support/read_model_feeds.dart';

typedef ReadPrivateEventForDetails = ReadPrivateEventForPreferences;
typedef ReadDefaultsForPrivateDetails = ReadManagerEventSetupDefaults;

/// Test-only seed access; production changes immutable state through commands.
class _SeededDetailsController extends PrivateEventDetailsController {
  PrivateEventDetailsState readSnapshot() => state;
  void seed(PrivateEventDetailsState value) => state = value;
}

class TestPrivateEventDetailsController {
  TestPrivateEventDetailsController._(
    this._notifier,
    this.container,
    this.eventFeed,
    this.defaultsFeed,
  );
  final _SeededDetailsController _notifier;
  final ProviderContainer container;
  final SetupViewFeed eventFeed;
  final ReadModelFeed<ManagerEventSetupDefaultsView> defaultsFeed;
  PrivateEventDetailsController get notifier => _notifier;
  PrivateEventDetailsScope get scope => _notifier.scope;
  PrivateEventDetailsState get state => _notifier.readSnapshot();
  set state(PrivateEventDetailsState value) => _notifier.seed(value);
  Future<void> load() => _notifier.load();
  Future<void> save(PrivateEventDetailsPatch patch) => _notifier.save(patch);
  Future<void> retryPending() => _notifier.retryPending();
  Future<void> addPhotos() => _notifier.addPhotos();
  void invalidateActor() => _notifier.invalidateActor();

  PrivateEventBasicSummary? get event => state.event;
  ManagerEventSetupDefaults? get defaults => state.defaults;
  PrivateEventDetailsUpdateRequest? get pending => state.pending;
  Object? get error => state.error;
  bool get loading => state.loading;
  bool get saving => state.saving;
  bool get uploading => state.uploading;
  bool get actorAvailable => state.actorAvailable;
  bool get canEdit => state.canEdit;
  bool get canEditFormat => state.canEditFormat;

  set event(PrivateEventBasicSummary? value) =>
      state = state.copyWith(event: value);
  set defaults(ManagerEventSetupDefaults? value) =>
      state = state.copyWith(defaults: value);
  set pending(PrivateEventDetailsUpdateRequest? value) =>
      state = state.copyWith(pending: value);
  void dispose() => container.dispose();
  PrivateEventDetailsState get snapshot => state;
}

TestPrivateEventDetailsController createDetailsController({
  required String userId,
  required String organizerId,
  required String eventId,
  required ReadPrivateEventForDetails readEvent,
  required ReadDefaultsForPrivateDetails readDefaults,
  required WritePrivateEventDetails write,
  PrivateEventDetailsJournal journal = const PrivateEventDetailsJournal(),
  String? Function()? currentUserId,
  Future<List<XFile>> Function()? pickPhotos,
  Future<EventPhotoUploads> Function(List<XFile>)? uploadPhotos,
}) {
  final notifier = _SeededDetailsController();
  final scope = (userId: userId, organizerId: organizerId, eventId: eventId);
  final provider = privateEventDetailsControllerProvider(scope);
  final eventFeed = setupViewFeed(
    readEvent,
    organizerId: organizerId,
    eventId: eventId,
  );
  final defaultsFeed = defaultsViewFeed(readDefaults, organizerId);
  final container = ProviderContainer(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value(userId)),
      privateEventSetupViewProvider(
        organizerId: organizerId,
        eventId: eventId,
      ).overrideWith((ref) => eventFeed.stream),
      managerEventSetupDefaultsViewProvider(
        organizerId,
      ).overrideWith((ref) => defaultsFeed.stream),
      privateEventDetailsDependenciesProvider.overrideWithValue(
        PrivateEventDetailsDependencies(
          write: refreshingAfter(write, [eventFeed]),
          journal: journal,
          currentUserId: currentUserId,
          pickPhotos: pickPhotos == null ? null : (_) => pickPhotos(),
          uploadPhotos: uploadPhotos == null
              ? null
              : (_, photos) => uploadPhotos(photos),
        ),
      ),
      provider.overrideWith(() => notifier),
    ],
  );
  final controller = TestPrivateEventDetailsController._(
    notifier,
    container,
    eventFeed,
    defaultsFeed,
  );
  container.listen(provider, (_, _) {});
  container.read(provider.notifier);
  addTearDown(container.dispose);
  return controller;
}
