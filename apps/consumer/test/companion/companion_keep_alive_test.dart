import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/event_success/event_success_companion_launcher.dart';
import 'package:catch_dating_app/event_success/presentation/event_success_live_effects_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A container with `uid-a` signed in, so session-lifetime providers hold
/// their lease.
Future<ProviderContainer> _signedIn() async {
  final container = ProviderContainer(
    overrides: [uidProvider.overrideWith((ref) => Stream.value('uid-a'))],
  );
  // A provider with no listener is paused, so the sign-in is listened to.
  container.listen(uidProvider, (_, _) {});
  await container.read(uidProvider.future);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('guest companion kept-alive providers', () {
    test(
      'companion launch registry retains de-dupe state without listeners',
      () async {
        final container = await _signedIn();
        addTearDown(container.dispose);

        final subscription = container.listen(
          eventSuccessCompanionLaunchRegistryProvider,
          (_, _) {},
        );
        final registry = subscription.read();

        expect(
          registry.claimLaunch(
            eventId: 'event-1',
            moment: EventSuccessCompanionLaunchMoment.checkedIn,
          ),
          isTrue,
        );

        subscription.close();
        await container.pump();

        final retainedRegistry = container.read(
          eventSuccessCompanionLaunchRegistryProvider,
        );
        expect(identical(retainedRegistry, registry), isTrue);
        expect(
          retainedRegistry.claimLaunch(
            eventId: 'event-1',
            moment: EventSuccessCompanionLaunchMoment.checkedIn,
          ),
          isFalse,
        );
      },
    );

    test(
      'live effects controller keeps imperative controller instance',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final subscription = container.listen(
          eventSuccessLiveEffectsControllerProvider,
          (_, _) {},
        );
        final controller = subscription.read();

        subscription.close();
        await container.pump();

        expect(
          identical(
            container.read(eventSuccessLiveEffectsControllerProvider),
            controller,
          ),
          isTrue,
        );
      },
    );

    test(
      'companion launch registry resets with the signed-in period',
      () async {
        final auth = StreamController<String?>();
        addTearDown(auth.close);
        final container = ProviderContainer(
          overrides: [uidProvider.overrideWith((ref) => auth.stream)],
        );
        addTearDown(container.dispose);
        final uidSubscription = container.listen(uidProvider, (_, _) {});
        addTearDown(uidSubscription.close);

        Future<void> signIn(String? uid) async {
          auth.add(uid);
          await container.pump();
        }

        await signIn('uid-a');
        container
            .read(eventSuccessCompanionLaunchRegistryProvider)
            .claimLaunch(
              eventId: 'event-1',
              moment: EventSuccessCompanionLaunchMoment.checkedIn,
            );
        await container.pump();

        await signIn(null);
        await signIn('uid-b');
        expect(
          container
              .read(eventSuccessCompanionLaunchRegistryProvider)
              .claimLaunch(
                eventId: 'event-1',
                moment: EventSuccessCompanionLaunchMoment.checkedIn,
              ),
          isTrue,
        );
      },
    );
  });
}
