import 'package:catch_consumer_app/main.dart' as app;
import 'package:catch_test_support/app_check/app_check_provider_probe.dart';

/// The App Check provider probe for the Consumer app's iOS build: the app's real
/// entrypoint, then a forced App Check refresh. Not a test suite; run it with
/// `tool/ci/ios_app_check_provider_check.sh <dev|prod> consumer`.
Future<void> main() => runAppCheckProviderProbe(launchApp: app.main);
