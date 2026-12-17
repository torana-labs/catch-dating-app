import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_kernel/city_catalog.dart';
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
  group('Explore browse state lives for the signed-in period', () {
    test(
      'Explore city selection keeps manual choice and guard across listeners',
      () async {
        final container = await _signedIn();
        addTearDown(container.dispose);

        final subscription = container.listen(
          selectedExploreCityProvider,
          (_, _) {},
        );
        final delhi = cityOptionByName('delhi')!.toCityData();
        final mumbai = cityOptionByName('mumbai')!.toCityData();

        container.read(selectedExploreCityProvider.notifier).setCity(delhi);
        expect(subscription.read(), delhi);
        expect(
          container.read(selectedExploreCityWasUserSelectedProvider),
          true,
        );

        subscription.close();
        await container.pump();

        container
            .read(selectedExploreCityProvider.notifier)
            .autoSelectCity(mumbai);
        expect(container.read(selectedExploreCityProvider), delhi);
        expect(
          container.read(selectedExploreCityWasUserSelectedProvider),
          true,
        );
      },
    );

    test('Explore search query survives listener disposal', () async {
      final container = await _signedIn();
      addTearDown(container.dispose);

      final subscription = container.listen(
        exploreSearchQueryProvider,
        (_, _) {},
      );
      container.read(exploreSearchQueryProvider.notifier).setQuery('  dinner');
      expect(subscription.read(), 'dinner');

      subscription.close();
      await container.pump();

      expect(container.read(exploreSearchQueryProvider), 'dinner');
    });

    test('Explore filters survive listener disposal', () async {
      final container = await _signedIn();
      addTearDown(container.dispose);

      final subscription = container.listen(exploreFiltersProvider, (_, _) {});
      container
          .read(exploreFiltersProvider.notifier)
          .setTimeFilter(ExploreTimeFilter.thisWeek);
      container
          .read(exploreFiltersProvider.notifier)
          .setDistanceFilter(ExploreDistanceFilter.fiveKm);
      expect(subscription.read().timeFilter, ExploreTimeFilter.thisWeek);
      expect(subscription.read().distanceFilter, ExploreDistanceFilter.fiveKm);

      subscription.close();
      await container.pump();

      final retainedFilters = container.read(exploreFiltersProvider);
      expect(retainedFilters.timeFilter, ExploreTimeFilter.thisWeek);
      expect(retainedFilters.distanceFilter, ExploreDistanceFilter.fiveKm);
    });

    test('Explore browse state ends with the signed-in period', () async {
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
      final defaultCity = container.read(selectedExploreCityProvider);
      final defaultFilters = container.read(exploreFiltersProvider);
      final delhi = cityOptionByName('delhi')!.toCityData();
      container.read(selectedExploreCityProvider.notifier).setCity(delhi);
      container.read(exploreSearchQueryProvider.notifier).setQuery('tempo');
      container
          .read(exploreFiltersProvider.notifier)
          .setTimeFilter(ExploreTimeFilter.thisWeek);
      container
          .read(exploreFiltersProvider.notifier)
          .setDistanceFilter(ExploreDistanceFilter.fiveKm);
      await container.pump();

      expect(container.read(selectedExploreCityProvider), delhi);
      expect(
        container.read(selectedExploreCityWasUserSelectedProvider),
        isTrue,
      );
      expect(container.read(exploreSearchQueryProvider), 'tempo');
      expect(container.read(exploreFiltersProvider), isNot(defaultFilters));

      await signIn(null);
      expect(container.read(exploreSearchQueryProvider), isEmpty);

      await signIn('uid-b');
      expect(container.read(selectedExploreCityProvider), defaultCity);
      expect(
        container.read(selectedExploreCityWasUserSelectedProvider),
        isFalse,
      );
      expect(container.read(exploreSearchQueryProvider), isEmpty);
      expect(container.read(exploreFiltersProvider), defaultFilters);
      expect(
        container.read(exploreFiltersProvider).timeFilter,
        const ExploreFilterSelection().timeFilter,
      );
    });
  });
}
