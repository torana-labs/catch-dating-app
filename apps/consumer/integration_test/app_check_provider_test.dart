import 'package:catch_consumer_app/main.dart' as app;
import 'package:catch_test_support/app_check/app_check_provider_check.dart';

/// The App Check provider check for the Consumer app's iOS build. Run it on a
/// simulator with `tool/ci/ios_app_check_provider_check.sh <dev|prod> consumer`.
void main() {
  defineAppCheckProviderCheck(launchApp: app.main);
}
