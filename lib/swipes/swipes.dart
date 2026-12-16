// ignore_for_file: directives_ordering

/// After-event feature (picks, the recap and people filters) — public API
/// barrel.
///
/// Re-exports the primary domain types, repositories, screens, and key
/// presentation artifacts consumers outside `lib/swipes/` rely on.
///
/// Prefer importing this barrel from outside the feature. Code within
/// `lib/swipes/` should import specific files to keep dependency edges
/// explicit.
library;

// ── Domain models ───────────────────────────────────────────────────────────
export 'package:catch_dating_app/contexts/connections/domain/swipe.dart';
export 'package:catch_dating_app/contexts/connections/domain/swipe_extensions.dart';
export 'package:catch_dating_app/contexts/connections/domain/swipe_window.dart';

// ── Data ────────────────────────────────────────────────────────────────────
export 'package:catch_dating_app/contexts/connections/data/swipe_candidate_repository.dart';
export 'package:catch_dating_app/contexts/connections/data/swipe_repository.dart';

// ── Presentation — screens ──────────────────────────────────────────────────

// ── Presentation — view models & controllers ────────────────────────────────

// ── Presentation — widgets commonly reused outside the feature ──────────────

// ── Presentation — value types & formatters ─────────────────────────────────
