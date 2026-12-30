import 'package:flutter/widgets.dart';

/// The one thing to do from an empty state.
@immutable
class CatchEmptyAction {
  const CatchEmptyAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.key,
  });

  /// Names what it makes or opens: "New event", never "New". In a section it
  /// is a row's chip, so it has at most
  /// `CatchRowEndAction.maxLabelLength` characters there.
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  /// The key of the button or chip drawn for this action.
  final Key? key;
}

/// One of several ways to fill an empty screen, drawn as a row that opens.
@immutable
class CatchEmptyWay {
  const CatchEmptyWay({
    required this.icon,
    required this.title,
    required this.message,
    required this.onTap,
    this.key,
  });

  final IconData icon;
  final String title;

  /// How this way fills the screen.
  final String message;
  final VoidCallback onTap;
  final Key? key;
}

/// Why there is nothing here.
///
/// The reason chooses the layout, so a screen never does, and each reason asks
/// for what that layout needs: a first visit cannot be written without a next
/// step, and a search with no match cannot be written without a way to clear
/// it. Every reader switches over all of them.
@immutable
sealed class CatchEmptyReason {
  const CatchEmptyReason({required this.title});

  /// Nothing has been made yet, and the person can make the first one.
  const factory CatchEmptyReason.firstUse({
    required String title,
    String? message,
    required CatchEmptyAction action,
    List<Widget> more,
  }) = CatchEmptyFirstUse;

  /// Nothing has been made yet, and there are several ways to start.
  const factory CatchEmptyReason.waysToStart({
    required String title,
    required String message,
    required String waysTitle,
    required CatchEmptyWay first,
    required CatchEmptyWay second,
    List<CatchEmptyWay> others,
  }) = CatchEmptyWaysToStart;

  /// It fills by itself, and nothing the person does here would speed it up:
  /// guests write reviews, a planner hands out jobs.
  const factory CatchEmptyReason.fillsItself({
    required String title,
    String? message,
    IconData? icon,
  }) = CatchEmptyFillsItself;

  /// Something else has to exist first; [CatchEmptyNeedsFirst.action] makes it
  /// or opens the place that does.
  const factory CatchEmptyReason.needsFirst({
    required String title,
    String? message,
    required IconData icon,
    required CatchEmptyAction action,
  }) = CatchEmptyNeedsFirst;

  /// There are things here, but none match the search or the filters.
  const factory CatchEmptyReason.noMatch({
    required String title,
    required CatchEmptyAction clear,
    String? message,
  }) = CatchEmptyNoMatch;

  /// Everything has been dealt with. Good news, so nothing to do.
  const factory CatchEmptyReason.allClear({
    required String title,
    String? message,
  }) = CatchEmptyAllClear;

  /// The person may not see this. [CatchEmptyLocked.message] says who can
  /// change that.
  const factory CatchEmptyReason.locked({
    required String title,
    String? message,
    CatchEmptyAction? action,
  }) = CatchEmptyLocked;

  /// It was here and is not any more, or never was.
  const factory CatchEmptyReason.gone({
    required String title,
    required CatchEmptyAction back,
    String? message,
    IconData? icon,
  }) = CatchEmptyGone;

  /// The pane beside a list, before anything in the list is picked.
  const factory CatchEmptyReason.pickOne({
    required String title,
    IconData? icon,
  }) = CatchEmptyPickOne;

  /// What is missing, in a few words. On its own it is enough for a section
  /// among full ones; a page usually says a little more under it.
  final String title;

  /// Whether this gives the person something to do.
  bool get offersAction => switch (this) {
    CatchEmptyFirstUse() ||
    CatchEmptyWaysToStart() ||
    CatchEmptyNeedsFirst() ||
    CatchEmptyNoMatch() ||
    CatchEmptyGone() => true,
    CatchEmptyLocked(:final action) => action != null,
    CatchEmptyFillsItself() ||
    CatchEmptyAllClear() ||
    CatchEmptyPickOne() => false,
  };
}

final class CatchEmptyFirstUse extends CatchEmptyReason {
  const CatchEmptyFirstUse({
    required super.title,
    this.message,
    required this.action,
    this.more = const <Widget>[],
  });

  /// What will be here, and what puts it here.
  final String? message;
  final CatchEmptyAction action;

  /// Real things to pick from under the button, such as events nearby. Shown
  /// only when this is the page's one message.
  final List<Widget> more;
}

final class CatchEmptyWaysToStart extends CatchEmptyReason {
  const CatchEmptyWaysToStart({
    required super.title,
    required this.message,
    required this.waysTitle,
    required this.first,
    required this.second,
    this.others = const <CatchEmptyWay>[],
  });

  final String message;

  /// The heading over the rows: "Three ways to start".
  final String waysTitle;

  /// Two at least: with one way, use [CatchEmptyReason.firstUse].
  final CatchEmptyWay first;
  final CatchEmptyWay second;
  final List<CatchEmptyWay> others;
}

final class CatchEmptyFillsItself extends CatchEmptyReason {
  const CatchEmptyFillsItself({required super.title, this.message, this.icon});

  /// Who or what fills it, and when.
  final String? message;
  final IconData? icon;
}

final class CatchEmptyNeedsFirst extends CatchEmptyReason {
  const CatchEmptyNeedsFirst({
    required super.title,
    this.message,
    required this.icon,
    required this.action,
  });

  final String? message;
  final IconData icon;
  final CatchEmptyAction action;
}

final class CatchEmptyNoMatch extends CatchEmptyReason {
  const CatchEmptyNoMatch({
    required super.title,
    required this.clear,
    this.message,
  });

  final CatchEmptyAction clear;
  final String? message;
}

final class CatchEmptyAllClear extends CatchEmptyReason {
  const CatchEmptyAllClear({required super.title, this.message});

  final String? message;
}

final class CatchEmptyLocked extends CatchEmptyReason {
  const CatchEmptyLocked({required super.title, this.message, this.action});

  final String? message;
  final CatchEmptyAction? action;
}

final class CatchEmptyGone extends CatchEmptyReason {
  const CatchEmptyGone({
    required super.title,
    required this.back,
    this.message,
    this.icon,
  });

  final CatchEmptyAction back;
  final String? message;
  final IconData? icon;
}

final class CatchEmptyPickOne extends CatchEmptyReason {
  const CatchEmptyPickOne({required super.title, this.icon});

  final IconData? icon;
}
