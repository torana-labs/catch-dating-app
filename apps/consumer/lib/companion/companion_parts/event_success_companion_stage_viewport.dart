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
    required this.stepKey,
    required this.momentKind,
    required this.referenceNow,
    required this.content,
    required this.showHero,
    this.matches,
    this.matchesLead = false,
    this.photos,
    this.lead,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;
  final String stepKey;
  final EventSuccessAttendeeMomentKind momentKind;
  final DateTime referenceNow;
  final Widget content;

  /// False once the guest's matches say what comes next themselves.
  final bool showHero;

  /// The guest's matches, above the moment once they [matchesLead] it and
  /// under it before that.
  final Widget? matches;
  final bool matchesLead;
  final Widget? photos;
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
                children: [
                  // These hold what the guest is typing or adding, so the
                  // host's next step must not draw them anew.
                  if (matches case final matches? when matchesLead)
                    KeyedSubtree(
                      key: const ValueKey('companion-matches'),
                      child: matches,
                    ),
                  CompanionMomentViewport._(
                    key: const ValueKey('companion-moment'),
                    event: event,
                    presentation: presentation,
                    stepKey: stepKey,
                    momentKind: momentKind,
                    content: content,
                    showHero: showHero,
                    lead: lead,
                  ),
                  if (matches case final matches? when !matchesLead)
                    KeyedSubtree(
                      key: const ValueKey('companion-matches'),
                      child: matches,
                    ),
                  ?photos,
                ],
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
    super.key,
    required this.event,
    required this.presentation,
    required this.stepKey,
    required this.momentKind,
    required this.content,
    required this.showHero,
    this.lead,
  });

  final Event event;
  final EventSuccessMomentPresentation presentation;

  /// The host's step; a new one brings the spotlight's new words in. The cards
  /// stay while the kind of moment does, with what the guest has typed.
  final String stepKey;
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
        key: ValueKey(momentKind),
        child: CatchStack(
          children: [
            if (showHero)
              CompanionStageTransitionViewport(
                momentKey: stepKey,
                child: CompanionHeroSection._(
                  event: event,
                  presentation: presentation,
                  showArrivalCount: _showArrivalCount && lead == null,
                  lead: lead,
                ),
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
      kicker: presentation.stageLabel,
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
    return CatchStack(children: children);
  }
}

/// What the guest can do in this moment: the tile under the colored card.
class CompanionStageSurface extends StatelessWidget {
  const CompanionStageSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CatchSurface(child: child);
}
