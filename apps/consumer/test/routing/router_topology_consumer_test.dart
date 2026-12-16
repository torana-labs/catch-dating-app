import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:catch_test_support/router_topology.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// The behaviour gate for the Phase 4 router split (issue #2373): the consumer
// router's routes, flattened, against its committed snapshot. Moving the
// router files must leave the snapshot byte for byte as it is.
void main() {
  testWidgets('the consumer router keeps its route topology', (tester) async {
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(MockFirebaseAuth()),
        appAnalyticsProvider.overrideWithValue(
          AppAnalytics(
            reporter: RecordingAnalyticsReporter(),
            shouldCollect: false,
          ),
        ),
        uidProvider.overrideWithValue(const AsyncData(null)),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);

    expectRouterTopology(
      container.read(consumerGoRouterProvider),
      'test/routing/router_topology_consumer.json',
    );
  });
}
