import 'dart:io';
import 'source_roots.dart';

bool migrationScope(String relative) =>
    (relative.startsWith('lib/') ||
        isPagesSource(relative) ||
        relative.startsWith('packages/platform/lib/') ||
        RegExp(r'^apps/[^/]+/lib/').hasMatch(relative) ||
        relative.startsWith('tool/catch_ui_lints_probe/') ||
        isContextPackageSource(relative)) &&
    !relative.startsWith('packages/platform/lib/theme/') &&
    !relative.startsWith('packages/platform/lib/schema_contracts/generated/') &&
    !relative.endsWith('.g.dart') &&
    !relative.endsWith('.freezed.dart');

// A lint fixture stands for the path under its run folder.
final _probeRun = RegExp(r'^(tool/catch_ui_lints_probe/[^/]+)/\d+/(?:arch/)?');
// The D24 roots: paths that hold the same rules as an app package. One entry
// per line, each a regex prefix of a repository-relative path (a folder ending
// in `/`, or a single file), so lanes that redraw in parallel add their own
// lines and merge cleanly.
const _newRootPatterns = <String>[
  r'apps/[^/]+/lib/',
  r'packages/catch_pages/lib/',
  // Host destinations redrawn in place until the host router moves into
  // apps/host. apps/host/lib/events keeps its legacy presentation folder, which
  // still holds the routed moments screens.
  r'apps/host/lib/today/',
  r'apps/host/lib/create/',
  r'apps/host/lib/insights/',
  r'apps/host/lib/live/',
  r'apps/host/lib/onboarding/',
  r'apps/host/lib/door/',
  r'apps/host/lib/organizer/',
  r'apps/host/lib/forms/',
  r'apps/host/lib/people/',
  r'apps/host/lib/programs/',
  r'apps/host/lib/events/(?!presentation/)',
  // Consumer screens redrawn in place (P6, #1460) until the consumer router
  // moves into apps/consumer. Add a line when a screen is redrawn, never
  // before: a listed path must already meet every new-root rule.
  r'apps/consumer/lib/onboarding/setup/',
  r'apps/consumer/lib/onboarding/shared/setup_step_screen\.dart',
  r'apps/consumer/lib/payments/payment_confirmation_',
  r'apps/consumer/lib/payments/payment_history_',
  r'apps/consumer/lib/payments/payment_receipt_sheet\.dart',
  r'apps/consumer/lib/memberships/my_memberships_',
  r'apps/consumer/lib/memberships/host_membership_section\.dart',
  r'apps/consumer/lib/settings/settings_screen\.dart',
  r'apps/consumer/lib/settings/settings_preference_section\.dart',
  r'apps/consumer/lib/settings/blocked_account_tile\.dart',
  r'apps/consumer/lib/reviews/',
  r'apps/consumer/lib/profile/profile_screen\.dart',
  r'apps/consumer/lib/profile/profile_edit_screen\.dart',
  r'apps/consumer/lib/profile/you_',
  r'apps/consumer/lib/home/activity_screen\.dart',
  r'apps/consumer/lib/home/dashboard_home_body\.dart',
  r'apps/consumer/lib/home/dashboard_screen\.dart',
  r'apps/consumer/lib/home/widgets/activity_section\.dart',
  r'apps/consumer/lib/home/your_plans_body\.dart',
  r'apps/consumer/lib/home/your_plans_screen\.dart',
  r'apps/consumer/lib/chats/',
  r'apps/consumer/lib/catches/filters_',
  r'apps/consumer/lib/catches/event_(?:recap|host_photo)',
  r'apps/consumer/lib/catches/shared/profile_surface/',
  r'apps/consumer/lib/profile/form_profiles_screen\.dart',
  r'apps/consumer/lib/profile/form_profile_review_screen\.dart',
  // Explore's browse state and filters.
  r'apps/consumer/lib/explore/explore\.dart',
  r'apps/consumer/lib/explore/explore_(?:view_model|filter_logic)\.',
  r'apps/consumer/lib/calendar/',
  // Host live mode and rehearsal (P6, #1460): the guest companion, reveal,
  // overrides and assistance sections live mode composes.
  r'apps/consumer/lib/companion/reveal/',
  r'apps/host/lib/live/assistance/assignments/',
  r'apps/host/lib/live/assistance/host_setup/',
  r'apps/host/lib/live/assistance/host_components/',
  r'apps/host/lib/live/assistance/host_live/',
  // The reveal cinematic (event_success_reveal_cinematic_overlay.dart)
  // keeps its recorded drawing debt (CAT-227) until the library has a
  // cinematic component, so it stays off this list.
  r'apps/consumer/lib/companion',
  // Rehearsal: the sections and sheets that read providers sit beside the
  // screens; widgets/ holds only provider-free drawing.
  r'apps/host/lib/live/rehearsal/',
];

final _newRoot = RegExp('^(?:${_newRootPatterns.join('|')})');

/// Whether a repository-relative path sits under a D24 root.
bool newRootPath(String relative) =>
    _newRoot.hasMatch(relative.replaceFirst(_probeRun, ''));

String? _repositoryPath(String path) {
  final normalized = path.replaceAll(r'\', '/');
  final root = migrationRepositoryRoot(normalized);
  if (root == null) return null;
  return normalized.substring(root.length + 1).replaceFirst(_probeRun, '');
}

/// Whether this absolute path is handwritten code under a D24 root: D24 holds
/// it at zero drawing.
bool newRootSourcePath(String path) {
  final relative = _repositoryPath(path);
  return relative != null &&
      newRootPath(relative) &&
      !relative.endsWith('.g.dart') &&
      !relative.endsWith('.freezed.dart');
}

String? migrationRepositoryRoot(String path) {
  var directory = File(path).parent;
  while (directory.parent.path != directory.path) {
    if (File('${directory.path}/.git').existsSync() ||
        Directory('${directory.path}/.git').existsSync()) {
      return directory.path;
    }
    directory = directory.parent;
  }
  return null;
}
