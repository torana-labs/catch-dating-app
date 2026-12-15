import 'dart:convert';
import 'dart:io';

bool migrationScope(String relative) =>
    (relative.startsWith('lib/') ||
        relative.startsWith('packages/platform/lib/') ||
        RegExp(r'^apps/[^/]+/lib/').hasMatch(relative) ||
        relative.startsWith('tool/catch_ui_lints_probe/')) &&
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
  r'lib/pages/',
  // Host destinations redrawn in place until the host router moves into
  // apps/host. lib/hosts/events keeps its legacy presentation folder, which
  // still holds the routed moments screens.
  r'lib/hosts/today/',
  r'lib/hosts/create/',
  r'lib/hosts/insights/',
  r'lib/hosts/live/',
  r'lib/hosts/onboarding/',
  r'lib/hosts/door/',
  r'lib/hosts/organizer/',
  r'lib/hosts/forms/',
  r'lib/hosts/people/',
  r'lib/hosts/programmes/',
  r'lib/hosts/events/(?!presentation/)',
  // Consumer screens redrawn in place (P6, #1460) until the consumer router
  // moves into apps/consumer. Add a line when a screen is redrawn, never
  // before: a listed path must already meet every new-root rule.
  r'lib/onboarding/presentation/setup/',
  r'lib/onboarding/shared/setup_step_screen\.dart',
  r'lib/payments/presentation/payment_history_',
  r'lib/payments/presentation/payment_receipt_sheet\.dart',
  r'lib/host_memberships/presentation/my_memberships_',
  r'lib/host_memberships/presentation/host_membership_section\.dart',
  r'lib/host_memberships/presentation/host_membership_profile_section\.dart',
  r'lib/safety/presentation/settings_screen\.dart',
  r'lib/safety/presentation/settings_preference_section\.dart',
  r'lib/safety/presentation/blocked_account_tile\.dart',
  r'lib/reviews/presentation/',
  r'lib/user_profile/presentation/profile_screen\.dart',
  r'lib/user_profile/presentation/profile_edit_screen\.dart',
  r'lib/user_profile/presentation/you_',
  r'lib/dashboard/presentation/activity_screen\.dart',
  r'lib/dashboard/presentation/dashboard_home_body\.dart',
  r'lib/dashboard/presentation/dashboard_screen\.dart',
  r'lib/dashboard/presentation/widgets/activity_section\.dart',
  r'lib/dashboard/presentation/your_plans_body\.dart',
  r'lib/dashboard/presentation/your_plans_screen\.dart',
  r'lib/user_profile/presentation/form_profiles_screen\.dart',
  r'lib/user_profile/presentation/form_profile_review_screen\.dart',
  r'lib/chats/presentation/inbox/',
  r'lib/swipes/presentation/filters_',
  r'lib/swipes/presentation/event_(?:recap|host_photo)',
  // Explore, except three old widgets kept until their replacements land:
  // the recommendation card and section (Home's Widgetbook page) and the
  // cover story poster (catch.cover_story, retired with the event card cover).
  r'lib/explore/explore\.dart',
  r'lib/explore/presentation/(?!widgets/)',
  r'lib/explore/presentation/widgets/explore_(?:city_picker|filter_rail)\.dart',
  // Host live mode and rehearsal (P6, #1460): the guest companion, reveal,
  // overrides and assistance sections live mode composes.
  r'lib/event_success/presentation/reveal/',
  r'lib/event_success/presentation/assignments/',
  r'lib/event_success/presentation/event_success_conversation_cue_card\.dart',
  r'lib/event_success/presentation/host_setup/',
  r'lib/event_success/presentation/host_components/',
  r'lib/event_success/presentation/host_live/',
  r'lib/event_success/presentation/event_success_setup_body\.dart',
  r'lib/event_success/presentation/event_success_room_setup_section\.dart',
  r'lib/event_success/presentation/event_assistance_',
  // Rehearsal widgets that read providers stay off the list until their
  // reads move to the screens; the provider-free ones join one by one.
  r'lib/event_rehearsal/presentation/(?!widgets/)',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_choice_tile\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_customise_sheet\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_entry_page_body\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_entry_scaffold\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_guest_link_section\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_runtime_preview_section\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_setup_section\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_simulator_body\.dart',
  r'lib/event_rehearsal/presentation/widgets/event_rehearsal_source_sheet\.dart',
];

final _newRoot = RegExp('^(?:${_newRootPatterns.join('|')})');

/// The carried list: files under the new roots that still hold the rules of
/// the legacy path they came from. Only the Phase 4 codemod adds entries, and
/// `catch_arch_stale_carry` reports an entry the file no longer needs.
const carriedScreensPath = 'tool/architecture/carried_screens.json';

/// Whether a repository-relative path sits under a D24 root.
bool newRootPath(String relative) =>
    _newRoot.hasMatch(relative.replaceFirst(_probeRun, ''));

String? _repositoryPath(String path) {
  final normalized = path.replaceAll(r'\', '/');
  final root = migrationRepositoryRoot(normalized);
  if (root == null) return null;
  return normalized.substring(root.length + 1).replaceFirst(_probeRun, '');
}

/// The legacy path whose rules the carried file at this absolute path keeps,
/// or null when the file is not carried. A lint fixture is carried when its
/// run folder's own `carried_screens.json` or the repository's list names the
/// path it stands for.
String? carriedFrom(String path) {
  final normalized = path.replaceAll(r'\', '/');
  final root = migrationRepositoryRoot(normalized);
  if (root == null) return null;
  final relative = normalized.substring(root.length + 1);
  final probe = _probeRun.firstMatch(relative);
  final key = relative.replaceFirst(_probeRun, '');
  if (probe != null) {
    final run = _carriedList(File('$root/${probe[1]}/carried_screens.json'));
    if (run[key] case final from?) return from;
  }
  return _carriedList(File('$root/$carriedScreensPath'))[key];
}

/// Whether this absolute path is on the carried list.
bool carriedPath(String path) => carriedFrom(path) != null;

/// Whether D24 holds this absolute path at zero drawing.
bool zeroDrawingPath(String path) =>
    newRootSourcePath(path) && !carriedPath(path);

/// Whether this absolute path is handwritten code under a D24 root, carried or
/// not: what `catch_arch_stale_carry` holds a carried file to.
bool newRootSourcePath(String path) {
  final relative = _repositoryPath(path);
  return relative != null &&
      newRootPath(relative) &&
      !relative.endsWith('.g.dart') &&
      !relative.endsWith('.freezed.dart');
}

final _carriedCache =
    <String, ({DateTime modified, Map<String, String> map})>{};

/// The `{path: from}` entries of one carried list, reread when it changes. A
/// missing or malformed list carries nothing, so every file meets the new-root
/// rules and the mistake is loud.
Map<String, String> _carriedList(File file) {
  if (!file.existsSync()) return const {};
  final modified = file.statSync().modified;
  final cached = _carriedCache[file.path];
  if (cached != null && cached.modified == modified) return cached.map;
  final map = parseCarriedScreens(file.readAsStringSync());
  _carriedCache[file.path] = (modified: modified, map: map);
  return map;
}

/// Parses `{"carried": [{"path": ..., "from": ...}]}` into `{path: from}`.
Map<String, String> parseCarriedScreens(String source) {
  try {
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic> || json['carried'] is! List) {
      return const {};
    }
    return {
      for (final entry in (json['carried'] as List).whereType<Map>())
        if (entry['path'] case final String path)
          if (entry['from'] case final String from) path: from,
    };
  } on FormatException {
    return const {};
  }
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
