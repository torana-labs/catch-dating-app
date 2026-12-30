/// Where Your activity stands.
enum YouActivityStatus { loading, error, empty, content }

/// The ranges Your activity offers, in chip order, and how finely each is
/// split into bars. "This month" is left out: it repeats the last 30 days and
/// pushes the chips onto a second line.
enum YouActivityRange {
  week(YouActivityPeriod.day),
  month(YouActivityPeriod.week),
  quarter(YouActivityPeriod.month);

  const YouActivityRange(this.period);

  /// The span of one bar in this range's chart.
  final YouActivityPeriod period;
}

/// The span of one bar in Your activity's chart.
enum YouActivityPeriod { day, week, month }

/// The coaching tips Your activity shows. The others turn on interest from
/// other people, which this screen leaves out.
enum YouActivityTip { firstEvent, keepShowingUp, viewsStarting }

/// What Your activity shows for one range: the guest's own nights out,
/// profile views and chats, nights out by period, and one tip. Interest from
/// other people (picks, mutual picks, follow-through) is left out on purpose.
class YouActivityState {
  const YouActivityState({
    required this.status,
    required this.range,
    this.eventsAttended = 0,
    this.chatsStarted = 0,
    this.profileViews = 0,
    this.uniqueViewers = 0,
    this.viewsComing = false,
    this.eventsByPeriod = const [],
    this.tip,
    this.error,
    this.attendedBefore = false,
  });

  final YouActivityStatus status;
  final YouActivityRange range;
  final int eventsAttended;
  final int chatsStarted;
  final int profileViews;

  /// How many different people viewed the profile.
  final int uniqueViewers;

  /// Whether profile views are still being collected for this range.
  final bool viewsComing;

  /// Nights out in each period, oldest first.
  final List<(DateTime, int)> eventsByPeriod;
  final YouActivityTip? tip;

  /// Whether the guest has been to any event, in this range or before it.
  final bool attendedBefore;
  final Object? error;
}
