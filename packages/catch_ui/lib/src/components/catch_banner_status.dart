import 'package:catch_ui/src/components/catch_banner_action.dart';
import 'package:material_ui/material_ui.dart';

/// Durable context, not a queued notification or a mutation failure.
/// Callers supply truthful state and actions; screen owners choose placement.
@immutable
class CatchBannerStatus {
  const CatchBannerStatus({
    required this.id,
    required this.label,
    required this.message,
    required this.icon,
    required this.color,
    this.actions = const [],
    this.repeatsShownFailure = false,
  });

  final String id;
  final String label;
  final String message;
  final IconData icon;
  final Color color;
  final List<CatchBannerAction> actions;

  /// True for a status that says something did not load. It waits while a piece
  /// on screen says so itself, and shows once that piece is gone.
  final bool repeatsShownFailure;
}
