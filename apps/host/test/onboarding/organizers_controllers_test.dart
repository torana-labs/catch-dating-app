import 'dart:async';
import 'dart:typed_data';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/create_organizer_controller.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_organizers/actions/organizer_follow_controller.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_follow.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/organizer_signup_source.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_pages/organizer/organizer_host_contact_controller.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

part '../../../../test/organizers/organizers_controller_media_reliability_tests.dart';

OrganizerFollow _membership({
  String organizerId = 'club-1',
  String uid = 'runner-1',
  OrganizerFollowStatus status = OrganizerFollowStatus.active,
}) => OrganizerFollow(
  id: organizerFollowId(organizerId: organizerId, uid: uid),
  organizerId: organizerId,
  uid: uid,
  status: status,
  followedAt: DateTime(2026),
);

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  group('OrganizerFollowController', () {
    test('join requires sign-in and forwards the club id', () async {
      final fakeRepository = FakeOrganizersRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          uidProvider.overrideWith((ref) => Stream.value('runner-7')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();
      await container
          .read(organizerFollowControllerProvider.notifier)
          .join('club-7');

      expect(fakeRepository.joinedOrganizerId, 'club-7');
    });

    test('join throws when there is no signed-in user', () async {
      final container = ProviderContainer(
        overrides: [uidProvider.overrideWith((ref) => Stream.value(null))],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      expect(
        () => container
            .read(organizerFollowControllerProvider.notifier)
            .join('club-123'),
        throwsA(isA<SignInRequiredException>()),
      );
    });

    test('leave requires sign-in and forwards the club id', () async {
      final fakeRepository = FakeOrganizersRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          uidProvider.overrideWith((ref) => Stream.value('runner-9')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();
      await container
          .read(organizerFollowControllerProvider.notifier)
          .leave('club-9');

      expect(fakeRepository.leftOrganizerId, 'club-9');
    });

    test('setPushNotifications forwards the club id and preference', () async {
      final fakeRepository = FakeOrganizersRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          uidProvider.overrideWith((ref) => Stream.value('runner-10')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();
      await container
          .read(organizerFollowControllerProvider.notifier)
          .setPushNotifications(organizerId: 'club-10', enabled: true);

      expect(fakeRepository.notificationsOrganizerId, 'club-10');
      expect(fakeRepository.notificationsEnabled, isTrue);
    });
  });

  group('OrganizerHostContactController', () {
    test('starts a host conversation through the repository', () async {
      final fakeRepository = FakeOrganizersRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          uidProvider.overrideWith((ref) => Stream.value('owner-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      final controller = container.read(
        organizerHostContactControllerProvider.notifier,
      );
      final matchId = await controller.startConversation(
        organizerId: 'club-1',
        hostUid: 'host-2',
        eventId: 'event-7',
      );

      expect(fakeRepository.startedConversationOrganizerId, 'club-1');
      expect(fakeRepository.startedConversationHostUid, 'host-2');
      expect(fakeRepository.startedConversationEventId, 'event-7');
      expect(matchId, fakeRepository.nextHostConversationMatchId);
    });
  });

  group('OrganizerDetailViewModel', () {
    final organizer = buildOrganizer();
    AsyncValue<OrganizerDetailViewModel?> build({
      AsyncValue<OrganizerPage?>? page,
      AsyncValue<Organizer?>? organizerAsync,
      AsyncValue<UserProfile?>? profile,
      AsyncValue<String?> uid = const AsyncData('runner-1'),
      AsyncValue<OrganizerFollow?> membership = const AsyncData(null),
      AppRole appRole = AppRole.consumer,
      DateTime? now,
    }) => buildOrganizerDetailViewModel(
      pageAsync: page ?? AsyncData(buildOrganizerPage(organizer)),
      organizerAsync: organizerAsync ?? AsyncData(organizer),
      userProfileAsync: profile ?? AsyncData(buildUser(uid: 'runner-1')),
      uidAsync: uid,
      membershipAsync: membership,
      appRole: appRole,
      now: now,
    );

    test('adds the reader to the page and drops events that are over', () {
      final now = DateTime(2025, 1, 1, 9);
      final result = build(
        page: AsyncData(
          buildOrganizerPage(
            organizer,
            events: [
              buildEvent(
                id: 'past-event',
                startTime: now.subtract(const Duration(hours: 5)),
              ),
              buildEvent(
                id: 'future-event',
                startTime: now.add(const Duration(hours: 1)),
              ),
            ],
            reviews: [buildReview()],
          ),
        ),
        membership: AsyncData(_membership()),
        now: now,
      );

      final vm = result.requireValue!;
      expect(vm.isHost, isFalse);
      expect(vm.isMember, isTrue);
      expect(vm.upcomingEvents.map((event) => event.eventId), ['future-event']);
      expect(vm.page.latestReviews, hasLength(1));
    });

    test('loads while the page or who runs it is still loading', () {
      expect(build(page: const AsyncLoading()).isLoading, isTrue);
      expect(build(organizerAsync: const AsyncLoading()).isLoading, isTrue);
    });

    test('consumer owner relationship suppresses self-directed actions', () {
      final vm = build(
        profile: const AsyncLoading(),
        uid: const AsyncData('host-1'),
        membership: const AsyncLoading(),
      ).requireValue!;
      expect(vm.isHost, isTrue);
      expect(vm.userProfile, isNull);
      expect(vm.isMember, isFalse);
    });

    test('an organizer without a page record opens for no guest', () {
      // Hidden from Explore or not, what decides is the published record.
      expect(build(page: const AsyncData(null)).value, isNull);
    });

    test('the Host app previews a draft to the people who run it only', () {
      final draft = organizer.copyWith(
        appVisibility: OrganizerAppVisibility.hidden,
      );
      final owned = build(
        organizerAsync: AsyncData(draft),
        uid: const AsyncData('host-1'),
        appRole: AppRole.host,
      );
      expect(owned.requireValue!.isHost, isTrue);

      final other = build(
        organizerAsync: AsyncData(buildOrganizer(hostUserId: 'owner-1')),
        uid: const AsyncData('other-host'),
        appRole: AppRole.host,
      );
      expect(other.isLoading || other.hasError, isFalse);
      expect(other.value, isNull);
    });

    test('surfaces page and uid errors', () {
      for (final result in [
        build(page: AsyncError(StateError('page failed'), StackTrace.empty)),
        build(uid: AsyncError(StateError('uid failed'), StackTrace.empty)),
      ]) {
        expect(result.hasError, isTrue);
        expect(result.error, isA<StateError>());
      }
    });

    test('uses null profile when profile stream is unavailable', () {
      final result = build(
        profile: AsyncError(StateError('app user failed'), StackTrace.empty),
      );
      expect(result.requireValue!.userProfile, isNull);
    });
  });

  group('HostOrganizerDetailScreenState', () {
    test('rejects an optimistic organizer for a different route id', () {
      expect(
        organizerDetailInitialOrganizerForRoute(
          organizerId: 'expected-club',
          initialOrganizer: buildOrganizer(id: 'different-club'),
        ),
        isNull,
      );
    });

    test('wraps a live host view model as public preview content', () {
      final organizer = buildOrganizer();
      final state = HostOrganizerDetailScreenState.fromState(
        viewModel: CatchAsyncState<OrganizerDetailViewModel?>.data(
          OrganizerDetailViewModel(
            page: buildOrganizerPage(organizer),
            organizer: organizer,
            isHost: true,
            isMember: false,
            upcomingEvents: const [],
            userProfile: buildUser(uid: 'host-1'),
            uid: 'host-1',
            isAuthenticated: true,
          ),
        ),
        initialOrganizer: null,
        currentUid: 'host-1',
        appRole: AppRole.host,
      );

      expect(state, isA<HostOrganizerDetailContent>());
      final content = state as HostOrganizerDetailContent;
      expect(content.organizer, organizer);
      expect(content.isHost, isTrue);

      final bodyState = OrganizerDetailBodyState.fromContent(
        content,
        appRole: AppRole.host,
      );
      expect(bodyState.followState, isNull);
      expect(bodyState.messageableHostUids, isEmpty);
      expect(
        bodyState.eventRouteTarget,
        OrganizerDetailEventRouteTarget.hostEventDetail,
      );
    });

    test('keeps the tapped organizer on screen while the page loads', () {
      final organizer = buildOrganizer(
        ownerUserId: 'host-1',
        hostUserIds: const ['host-1'],
      );
      final state = HostOrganizerDetailScreenState.fromState(
        viewModel: const CatchAsyncState<OrganizerDetailViewModel?>.loading(),
        initialOrganizer: organizer,
        currentUid: 'host-1',
        appRole: AppRole.host,
      );

      expect((state as HostOrganizerDetailLoading).opening, organizer);
      expect(
        HostOrganizerDetailScreenState.fromState(
          viewModel: const CatchAsyncState<OrganizerDetailViewModel?>.loading(),
          initialOrganizer: organizer,
          currentUid: 'someone-else',
          appRole: AppRole.host,
        ),
        isA<HostOrganizerDetailNotFound>(),
      );
    });

    test('does not derive guest fallback actions before auth resolves', () {
      final state = HostOrganizerDetailScreenState.fromState(
        viewModel: const CatchAsyncState<OrganizerDetailViewModel?>.loading(),
        initialOrganizer: buildOrganizer(),
        currentUid: null,
        appRole: AppRole.consumer,
        authResolved: false,
      );

      expect(state, isA<HostOrganizerDetailLoading>());
    });

    test('maps blocking async branches to loading, error, and not found', () {
      expect(
        HostOrganizerDetailScreenState.fromState(
          viewModel: const CatchAsyncState<OrganizerDetailViewModel?>.loading(),
          initialOrganizer: null,
          currentUid: null,
          appRole: AppRole.consumer,
        ),
        isA<HostOrganizerDetailLoading>(),
      );

      final errorState =
          HostOrganizerDetailScreenState.fromState(
                viewModel: CatchAsyncState<OrganizerDetailViewModel?>.error(
                  StateError('club failed'),
                ),
                initialOrganizer: null,
                currentUid: null,
                appRole: AppRole.consumer,
              )
              as HostOrganizerDetailError;
      expect(
        errorState.retryIntent,
        HostOrganizerDetailRetryIntent.reloadDetail,
      );

      expect(errorState, isA<HostOrganizerDetailError>());

      expect(
        HostOrganizerDetailScreenState.fromState(
          viewModel: const CatchAsyncState<OrganizerDetailViewModel?>.data(
            null,
          ),
          initialOrganizer: null,
          currentUid: null,
          appRole: AppRole.consumer,
        ),
        isA<HostOrganizerDetailNotFound>(),
      );
    });

    test('derives consumer body display policy from domain data', () {
      final organizer = buildOrganizer(
        hostProfiles: const [
          OrganizerHostProfile(uid: 'owner-1', displayName: 'Owner Host'),
          OrganizerHostProfile(uid: 'runner-1', displayName: 'Current Viewer'),
          OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
        ],
        instagramHandle: '@stridesocial',
        phoneNumber: '+15551234567',
        email: 'hello@stridesocial.test',
      );
      final earlierEvent = buildEvent(
        id: 'event-earlier',
        startTime: DateTime(2026, 1, 1, 8),
      );
      final laterEvent = buildEvent(
        id: 'event-later',
        startTime: DateTime(2026, 1, 2, 8),
      );

      final state = OrganizerDetailBodyState.fromPage(
        page: buildOrganizerPage(organizer, events: [earlierEvent, laterEvent]),
        organizer: organizer,
        userProfile: _socialReadyUser('runner-1'),
        uid: 'runner-1',
        isMember: true,
        isAuthenticated: true,
        organizerPushNotificationsEnabled: true,
      );

      expect(state.nextEvent?.eventId, 'event-earlier');
      expect(state.contactActions.map((action) => action.kind), [
        OrganizerContactActionKind.instagram,
        OrganizerContactActionKind.phone,
        OrganizerContactActionKind.email,
      ]);
      expect(state.contactActions.map((action) => action.label), [
        '@stridesocial',
        '+15551234567',
        'hello@stridesocial.test',
      ]);
      final instagramAction = state.contactActions[0];
      expect(instagramAction.uri.scheme, 'https');
      expect(instagramAction.uri.host, 'instagram.com');
      expect(instagramAction.uri.path, '/stridesocial');
      expect(instagramAction.openExternally, isTrue);
      final phoneAction = state.contactActions[1];
      expect(phoneAction.uri.scheme, 'tel');
      expect(phoneAction.uri.path, '+15551234567');
      expect(phoneAction.openExternally, isFalse);
      final emailAction = state.contactActions[2];
      expect(emailAction.uri.scheme, 'mailto');
      expect(emailAction.uri.path, 'hello@stridesocial.test');
      expect(emailAction.openExternally, isFalse);
      expect(state.messageableHostUids, {'owner-1', 'host-2'});
      expect(state.canMessageHost('runner-1'), isFalse);
      expect(
        state.eventRouteTarget,
        OrganizerDetailEventRouteTarget.consumerEventDetail,
      );
      expect(state.followState, isNotNull);
      expect(state.followState!.isMember, isTrue);
      expect(state.followState!.pushNotificationsEnabled, isTrue);
    });

    test(
      'derives host body policy without consumer dock or host messaging',
      () {
        final organizer = buildOrganizer(
          hostProfiles: const [
            OrganizerHostProfile(uid: 'owner-1', displayName: 'Owner Host'),
            OrganizerHostProfile(uid: 'host-2', displayName: 'Co Host'),
          ],
        );

        final state = OrganizerDetailBodyState.fromPage(
          page: buildOrganizerPage(organizer),
          organizer: organizer,
          uid: 'owner-1',
          isHost: true,
          isMember: true,
          isAuthenticated: true,
          appRole: AppRole.host,
        );

        expect(state.messageableHostUids, isEmpty);
        expect(state.followState, isNull);
        expect(
          state.eventRouteTarget,
          OrganizerDetailEventRouteTarget.hostEventDetail,
        );
      },
    );

    test('a page shows without anyone to reach when who runs it is unread', () {
      final state = OrganizerDetailBodyState.fromPage(
        page: buildOrganizerPage(buildOrganizer(instagramHandle: 'stride')),
        uid: 'runner-1',
        userProfile: _socialReadyUser('runner-1'),
        isAuthenticated: true,
      );

      expect(state.hosts, isEmpty);
      expect(state.messageableHostUids, isEmpty);
      expect(state.contactActions.map((action) => action.kind), [
        OrganizerContactActionKind.instagram,
      ]);
      expect(state.followState, isNotNull);
    });
  });

  group('CreateOrganizerController', () {
    _registerOrganizerMediaReliabilityTests();

    test('deduplicates an active organizer submit snapshot', () async {
      final pendingCreate = Completer<String>();
      final fakeRepository = FakeOrganizersRepository()
        ..createOrganizerCompleter = pendingCreate;
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => FakeImageUploadRepository(),
          ),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();
      final controller = container.read(
        createOrganizerControllerProvider.notifier,
      );

      final first = controller.submit(
        name: 'Sunset Striders',
        location: buildOrganizer().location,
        area: 'Bandra',
        description: 'Frozen request',
      );
      final duplicate = controller.submit(
        name: 'Different organizer',
        location: 'Delhi',
        area: 'Hauz Khas',
        description: 'Must not replace the first request',
      );

      expect(identical(first, duplicate), isTrue);
      expect(fakeRepository.createOrganizerCallCount, 1);
      pendingCreate.complete(fakeRepository.generatedId);
      await Future.wait([first, duplicate]);

      fakeRepository.createOrganizerCompleter = null;
      await controller.submit(
        name: 'Next organizer',
        location: buildOrganizer().location,
        area: 'Bandra',
        description: 'New request after completion',
      );
      expect(fakeRepository.createOrganizerCallCount, 2);
    });

    test('picks multiple club photos and reads preview bytes', () async {
      final images = [
        XFile.fromData(Uint8List.fromList(const [1]), name: 'club-a.png'),
        XFile.fromData(Uint8List.fromList(const [2]), name: 'club-b.png'),
      ];
      final fakeImageUploadRepository = FakeImageUploadRepository(
        pickedImages: images,
      );
      final container = ProviderContainer(
        overrides: [
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
        ],
      );
      addTearDown(container.dispose);

      final picked = await container
          .read(createOrganizerControllerProvider.notifier)
          .pickOrganizerPhotos();

      expect(picked.map((photo) => photo.image), images);
      expect(picked.map((photo) => photo.bytes.single), [1, 2]);
    });

    test(
      'creates a club through the repository when there are no club photos',
      () async {
        final fakeRepository = FakeOrganizersRepository();
        final fakeImageUploadRepository = FakeImageUploadRepository();
        final container = ProviderContainer(
          overrides: [
            organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
            imageUploadRepositoryProvider.overrideWith(
              (ref) => fakeImageUploadRepository,
            ),
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
          ],
        );
        addTearDown(container.dispose);
        final uidSubscription = container.listen(
          uidProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(uidSubscription.close);
        await container.pump();

        await container
            .read(createOrganizerControllerProvider.notifier)
            .submit(
              name: 'Sunset Striders',
              location: buildOrganizer().location,
              area: 'Bandra',
              description: 'Easy social club',
              organizerType: OrganizerType.eventProducer,
              signupSource: OrganizerSignupSource.googleSearch,
            );

        expect(fakeRepository.lastCreateCall, isNotNull);
        expect(
          fakeRepository.lastCreateCall!.signupSource,
          OrganizerSignupSource.googleSearch,
        );
        expect(
          fakeRepository.lastCreateCall!.organizerId,
          fakeRepository.generatedId,
        );
        expect(fakeRepository.lastCreateCall!.imageUrl, isNull);
        expect(
          fakeRepository.lastCreateCall!.organizerType,
          OrganizerType.eventProducer,
        );
        expect(fakeImageUploadRepository.lastUploadOrganizerId, isNull);
      },
    );

    test('creates the club before uploading new club media', () async {
      final fakeRepository = FakeOrganizersRepository()
        ..generatedId = 'club-42';
      final fakeImageUploadRepository = FakeImageUploadRepository(
        pickedImage: XFile('/tmp/club-photo.jpg'),
      );
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(buildUser(uid: 'host-1', name: 'Priya')),
          ),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      final userProfileSubscription = container.listen(
        watchUserProfileProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(userProfileSubscription.close);
      await container.pump();
      await container.pump();

      await container
          .read(createOrganizerControllerProvider.notifier)
          .submit(
            name: 'Sunset Striders',
            location: buildOrganizer().location,
            area: 'Bandra',
            description: 'Easy social club',
            organizerPhotoInputs: [
              NewOrganizerPhotoInput(fakeImageUploadRepository.pickedImage!),
            ],
          );

      expect(fakeImageUploadRepository.lastUploadOrganizerId, 'club-42');
      expect(fakeImageUploadRepository.lastUploadUid, 'host-1');
      expect(fakeRepository.lastCreateCall, isNotNull);
      expect(fakeRepository.lastCreateCall!.organizerId, 'club-42');
      expect(fakeRepository.lastCreateCall!.imageUrl, isNull);
      expect(fakeRepository.lastUpdatedOrganizerId, 'club-42');
      expect(
        fakeRepository.lastUpdatedFields,
        containsPair('imageUrl', fakeImageUploadRepository.uploadResult),
      );
    });

    test('creates a club with multiple ordered club photos', () async {
      final fakeRepository = FakeOrganizersRepository()
        ..generatedId = 'club-42';
      final photos = [XFile('/tmp/club-a.jpg'), XFile('/tmp/club-b.jpg')];
      final fakeImageUploadRepository = FakeImageUploadRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await container
          .read(createOrganizerControllerProvider.notifier)
          .submit(
            name: 'Sunset Striders',
            location: buildOrganizer().location,
            area: 'Bandra',
            description: 'Easy social club',
            organizerPhotoInputs: [
              for (final photo in photos) NewOrganizerPhotoInput(photo),
            ],
          );

      expect(fakeImageUploadRepository.lastUploadOrganizerId, 'club-42');
      expect(fakeImageUploadRepository.uploadedOrganizerPhotoPositions, [0, 1]);
      expect(fakeImageUploadRepository.uploadedOrganizerPhotoImages, photos);
      final fields = fakeRepository.lastUpdatedFields!;
      expect(fields['imageUrl'], fakeImageUploadRepository.uploadResult);
      final organizerPhotos = fields['organizerPhotos'] as List<Object?>;
      expect(organizerPhotos, hasLength(2));
      expect(
        organizerPhotos.cast<Map<String, Object?>>().map(
          (photo) => photo['position'],
        ),
        [0, 1],
      );
    });

    test(
      'create cleanup removes uploads when media attachment fails',
      () async {
        final fakeRepository = FakeOrganizersRepository()
          ..generatedId = 'club-42'
          ..updateError = StateError('attach failed');
        final image = XFile('/tmp/club-a.jpg');
        final uploads = FakeImageUploadRepository();
        final container = ProviderContainer(
          overrides: [
            organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
            imageUploadRepositoryProvider.overrideWith((ref) => uploads),
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
          ],
        );
        addTearDown(container.dispose);
        final uidSubscription = container.listen(
          uidProvider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(uidSubscription.close);
        await container.pump();

        await expectLater(
          container
              .read(createOrganizerControllerProvider.notifier)
              .submit(
                name: 'Sunset Striders',
                location: buildOrganizer().location,
                area: 'Bandra',
                description: 'Easy social club',
                organizerPhotoInputs: [NewOrganizerPhotoInput(image)],
              ),
          throwsStateError,
        );

        expect(uploads.deletedStoragePaths, hasLength(1));
        expect(
          uploads.deletedStoragePaths.single,
          startsWith('organizers/club-42/media/'),
        );
      },
    );

    test('creates a club without requiring profile state', () async {
      final fakeRepository = FakeOrganizersRepository();
      final fakeImageUploadRepository = FakeImageUploadRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await container
          .read(createOrganizerControllerProvider.notifier)
          .submit(
            name: 'Sunset Striders',
            location: buildOrganizer().location,
            area: 'Bandra',
            description: 'Easy social club',
          );

      expect(fakeRepository.lastCreateCall, isNotNull);
      expect(
        fakeRepository.lastCreateCall!.organizerId,
        fakeRepository.generatedId,
      );
    });

    test('co-host media edits update only media fields', () async {
      final organizer = buildOrganizer(
        hostUserId: 'owner-1',
        ownerUserId: 'owner-1',
        hostUserIds: const ['owner-1', 'cohost-1'],
        imageUrl: 'https://example.com/old.jpg',
      );
      final fakeRepository = FakeOrganizersRepository();
      final fakeImageUploadRepository = FakeImageUploadRepository(
        pickedImage: XFile('/tmp/club-photo.jpg'),
        uploadResult: 'https://example.com/new.jpg',
      );
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
          uidProvider.overrideWith((ref) => Stream.value('cohost-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await container
          .read(hostOrganizerEditControllerProvider)
          .updateOrganizerMedia(
            organizer: organizer,
            photoInputs: [
              HostNewOrganizerPhotoInput(
                id: 'photo-one',
                image: fakeImageUploadRepository.pickedImage!,
              ),
            ],
          );

      expect(fakeImageUploadRepository.lastUploadUid, 'cohost-1');
      expect(fakeRepository.lastUpdatedOrganizerId, organizer.id);
      final fields = fakeRepository.lastUpdatedFields!;
      expect(fields.keys, unorderedEquals(['imageUrl', 'organizerPhotos']));
      expect(fields['imageUrl'], 'https://example.com/new.jpg');
    });

    test('club logo removal clears both logo projections', () async {
      final organizer = buildOrganizer(
        ownerUserId: 'host-1',
        hostUserIds: const ['host-1'],
        profileImageUrl: 'https://example.com/old-logo.jpg',
      );
      final fakeRepository = FakeOrganizersRepository();
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await container
          .read(hostOrganizerEditControllerProvider)
          .updateOrganizerMedia(organizer: organizer, removeLogo: true);

      expect(fakeRepository.lastUpdatedOrganizerId, organizer.id);
      expect(
        fakeRepository.lastUpdatedFields,
        equals({'profileImageUrl': null, 'logoPhoto': null}),
      );
    });

    test('failed club media writes clean up newly uploaded files', () async {
      final organizer = buildOrganizer(
        ownerUserId: 'host-1',
        hostUserIds: const ['host-1'],
      );
      final fakeRepository = FakeOrganizersRepository()
        ..updateError = StateError('write failed');
      final fakeImageUploadRepository = FakeImageUploadRepository(
        pickedImage: XFile('/tmp/club-photo.jpg'),
      );
      final container = ProviderContainer(
        overrides: [
          organizersRepositoryProvider.overrideWith((ref) => fakeRepository),
          imageUploadRepositoryProvider.overrideWith(
            (ref) => fakeImageUploadRepository,
          ),
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await expectLater(
        container
            .read(hostOrganizerEditControllerProvider)
            .updateOrganizerMedia(
              organizer: organizer,
              photoInputs: [
                HostNewOrganizerPhotoInput(
                  id: 'photo-one',
                  image: fakeImageUploadRepository.pickedImage!,
                ),
              ],
            ),
        throwsStateError,
      );

      expect(fakeImageUploadRepository.deletedStoragePaths, [
        'organizers/${organizer.id}/media/photo-one/original.jpg',
      ]);
    });

    test('club media edits reject non-host users', () async {
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      expect(
        () => container
            .read(hostOrganizerEditControllerProvider)
            .updateOrganizerMedia(
              organizer: buildOrganizer(),
              photoInputs: const <HostOrganizerMediaInput>[],
            ),
        throwsA(isA<BackendOperationException>()),
      );
    });
  });
}

UserProfile _socialReadyUser(String uid) {
  return buildUser(
    uid: uid,
    photoUrls: List.generate(
      minimumProfilePhotoCount,
      (index) => 'https://example.com/$uid-$index.jpg',
    ),
  ).copyWith(
    profilePrompts: [
      for (final promptId in defaultProfilePromptIds)
        ProfilePromptAnswer(
          promptId: promptId,
          prompt: promptId,
          answer: 'Ready for social actions.',
        ),
    ],
  );
}
