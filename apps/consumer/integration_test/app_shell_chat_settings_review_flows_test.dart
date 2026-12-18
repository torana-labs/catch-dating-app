// Flutter runs device integration tests only from the current project's
// integration_test/ directory, so the Consumer macOS runner hosts the shared
// app-shell suite through this entrypoint.
import 'settings/app_shell_chat_settings_review_flows_test.dart' as suite;

void main() => suite.main();
