import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:flutter/widgets.dart';

/// What holds for the whole app and stays until it changes, such as being
/// offline. Callers supply truthful state and actions; the screen places the
/// strip that shows it.
@immutable
class CatchBannerStatus {
  const CatchBannerStatus({
    required this.id,
    required this.label,
    required this.message,
    this.icon,
    this.tone = CatchNoticeTone.warning,
    this.actions = const [],
  });

  final String id;
  final String label;
  final String message;

  /// The tone's own icon by default.
  final IconData? icon;
  final CatchNoticeTone tone;
  final List<CatchNoticeAction> actions;
}
