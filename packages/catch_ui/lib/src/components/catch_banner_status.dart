import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:flutter/widgets.dart';

/// What holds for the whole app and stays until it changes, such as being
/// offline. It is a line of text in the top bar, so it has room for a few
/// words: the [label], then either a short [message] or one [action].
@immutable
class CatchBannerStatus {
  const CatchBannerStatus({
    required this.id,
    required this.label,
    this.message,
    this.failure,
    this.icon,
    this.tone = CatchNoticeTone.warning,
    this.action,
  });

  final String id;

  /// One or a few words, in the tone's color.
  final String label;

  /// What it means for the page.
  final String? message;

  /// What to try on a page that didn't load while this holds, in place of the
  /// page's own words: "Check your internet and try again."
  final String? failure;

  /// The tone's own icon by default.
  final IconData? icon;
  final CatchNoticeTone tone;
  final CatchNoticeAction? action;
}
