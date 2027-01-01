part of '../event_success_companion_screen.dart';

/// The live companion: one night screen with the event in the top bar, the
/// moment as the screen's one spotlight, and the moment's cards below it in
/// the reading lane. The reveal cinematic plays behind the page during the
/// shared reveal.
class CompanionStageScaffold extends StatelessWidget {
  const CompanionStageScaffold._({
    required this.event,
    required this.plan,
    required this.presentation,
    required this._stageTheme,
    required this.momentKey,
    required this.momentKind,
    required this.referenceNow,
    required this.content,
    required this.showHero,
    this.lead,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;
  final String momentKey;
  final EventSuccessAttendeeMomentKind momentKind;
  final DateTime referenceNow;
  final Widget content;

  /// False once the guest's matches say what comes next themselves.
  final bool showHero;
  final CompanionMomentLead? lead;

  @override
  Widget build(BuildContext context) {
    final stageTheme = _stageTheme;
    return CompanionScaffold(
      key: const ValueKey('eventSuccessCompanionStage'),
      fixed: true,
      format: catchFormatForActivity(event.activityKind),
      title: event.title,
      place: event.locationName,
      body: Stack(
        children: [
          // Renders nothing outside the reveal moment.
          Positioned.fill(
            child: RevealCinematicOverlay(
              eventId: event.id,
              plan: plan,
              presentation: presentation.choreography,
              referenceNow: referenceNow,
              momentKind: momentKind,
              accent: stageTheme.accent,
              foreground: stageTheme.foreground,
              checkedInCount: event.checkedInCount ?? 0,
              tickInterval: eventSuccessCeremonyTickInterval,
            ),
          ),
          Positioned.fill(
            child: CatchPane(
              child: CatchPageBody.screen(
                lane: CatchPageBodySize.reading,
                child: CompanionMomentViewport._(
                  event: event,
                  presentation: presentation,
                  momentKey: momentKey,
                  momentKind: momentKind,
                  content: content,
                  showHero: showHero,
                  lead: lead,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The moment's spotlight and, below it, its cards. The spotlight's words
/// and the cards change together when the moment changes.
class CompanionMomentViewport extends StatelessWidget {
  const CompanionMomentViewport._({
    required this.event,
    required this.presentation,
    required this.momentKey,
    required this.momentKind,
    required this.content,
    required this.showHero,
    this.lead,
  });

  final Event event;
  final EventSuccessMomentPresentation presentation;
  final String momentKey;
  final EventSuccessAttendeeMomentKind momentKind;
  final Widget content;

  /// False once the guest's matches say what comes next themselves.
  final bool showHero;
  final CompanionMomentLead? lead;

  /// The arrival count means something only while the room is still
  /// gathering. During the live event the room is known and the count would
  /// only clutter the spotlight.
  bool get _showArrivalCount => switch (momentKind) {
    EventSuccessAttendeeMomentKind.preArrival ||
    EventSuccessAttendeeMomentKind.selfCheckIn ||
    EventSuccessAttendeeMomentKind.firstHelloCheckIn => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: CatchMotion.slow,
      switchInCurve: CatchMotion.standardCurve,
      switchOutCurve: CatchMotion.easeInCubicCurve,
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: CatchMotion.standardCurve,
          reverseCurve: CatchMotion.easeInCubicCurve,
        );
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: offset, child: child),
        );
      },
      child: KeyedSubtree(
        key: ValueKey(momentKey),
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            if (showHero)
              CompanionHeroSection._(
                event: event,
                presentation: presentation,
                showArrivalCount: _showArrivalCount && lead == null,
                lead: lead,
              ),
            content,
          ],
        ),
      ),
    );
  }
}

/// The moment's colored card, from its lead or from the moment's own words.
class CompanionHeroSection extends StatelessWidget {
  const CompanionHeroSection._({
    required this.event,
    required this.presentation,
    required this.showArrivalCount,
    this.lead,
  });

  final Event event;
  final EventSuccessMomentPresentation presentation;
  final bool showArrivalCount;
  final CompanionMomentLead? lead;

  @override
  Widget build(BuildContext context) {
    final lead = this.lead;
    return CompanionMomentSurface(
      color: _companionSpotlightColor(event),
      kicker: presentation.badgeLabel,
      title: lead?.title ?? presentation.headline,
      titleVariant: lead?.titleVariant ?? CatchTextVariant.displayLg,
      body: lead == null ? presentation.body : lead.body,
      privacyLine: lead == null || lead.personal
          ? presentation.privacyLine
          : null,
      child:
          lead?.child ??
          (showArrivalCount
              ? CompanionArrivalProgressIndicator._(
                  checkedInCount: event.checkedInCount ?? 0,
                )
              : null),
    );
  }
}

/// The moment's cards, one above the other.
class CompanionMomentPageBody extends StatelessWidget {
  const CompanionMomentPageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return CatchStack(gap: CatchStackGap.g16, children: children);
  }
}

/// One moment card: a tile.
class CompanionStageSurface extends StatelessWidget {
  const CompanionStageSurface({super.key, required Widget this.child})
    : icon = null,
      kicker = null,
      title = null,
      body = null,
      children = const <Widget>[];

  /// A moment card in the system order: its kicker, its main line and a
  /// quiet line under it, then whatever the card holds.
  const CompanionStageSurface.card({
    super.key,
    required IconData this.icon,
    required String this.kicker,
    required String this.title,
    this.body,
    this.children = const <Widget>[],
  }) : child = null;

  final Widget? child;
  final IconData? icon;
  final String? kicker;
  final String? title;
  final String? body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final child = this.child;
    if (child != null) return CatchSurface(child: child);
    final body = this.body;
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchStack(
            gap: CatchStackGap.g6,
            children: [
              StageSectionHeader(icon: icon!, label: kicker!),
              CatchText(title!, variant: CatchTextVariant.displaySm),
              if (body != null) CatchText(body, tone: CatchTextTone.secondary),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

/// A callout inside a card: the nested block.
class CompanionStageBanner extends StatelessWidget {
  const CompanionStageBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CatchSurface(padding: CatchSurfacePadding.sm, child: child);
}
