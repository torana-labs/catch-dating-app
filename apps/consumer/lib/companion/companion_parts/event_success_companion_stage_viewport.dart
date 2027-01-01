part of '../event_success_companion_screen.dart';

/// What a moment is about, for its spotlight: the person, the group or the
/// prompt itself, in place of a line that only announces it.
@immutable
class CompanionMomentLead {
  const CompanionMomentLead({required this.headline, this.body, this.child});

  final String headline;
  final String? body;

  /// What belongs to it: faces, or the question to ask.
  final Widget? child;
}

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
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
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
  final bool attended;
  final bool showSelfCheckIn;
  final bool eventEnded;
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
                  stageTheme: stageTheme,
                  attended: attended,
                  showSelfCheckIn: showSelfCheckIn,
                  eventEnded: eventEnded,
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
    required this._stageTheme,
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.momentKey,
    required this.momentKind,
    required this.content,
    required this.showHero,
    this.lead,
  });

  final Event event;
  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;
  final bool attended;
  final bool showSelfCheckIn;
  final bool eventEnded;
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
                stageTheme: _stageTheme,
                attended: attended,
                showSelfCheckIn: showSelfCheckIn,
                eventEnded: eventEnded,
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

/// The spotlight: where the guest stands, what the moment is, and who can
/// see it. The moment's motif plays faintly behind the words.
class CompanionHeroSection extends StatelessWidget {
  const CompanionHeroSection._({
    required this.event,
    required this.presentation,
    required this._stageTheme,
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.showArrivalCount,
    this.lead,
  });

  final Event event;
  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;
  final bool attended;
  final bool showSelfCheckIn;
  final bool eventEnded;
  final bool showArrivalCount;
  final CompanionMomentLead? lead;

  @override
  Widget build(BuildContext context) {
    final stageTheme = _stageTheme;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: _companionSpotlightColor(event),
      child: CatchStack(
        children: [
          CompanionStageNavigationRow._(
            presentation: presentation,
            stageTheme: stageTheme,
          ),
          CatchStack(
            gap: CatchStackGap.g6,
            children: [
              CatchText(
                lead?.headline ?? presentation.headline,
                variant: CatchTextVariant.displayLg,
              ),
              if (lead == null)
                CatchText(presentation.body)
              else if (lead?.body case final body?)
                CatchText(body),
            ],
          ),
          ?lead?.child,
          if (showArrivalCount)
            CompanionArrivalProgressIndicator._(
              checkedInCount: event.checkedInCount ?? 0,
            ),
          CompanionPrivacyText._(text: presentation.privacyLine),
        ],
      ),
    );
  }
}

/// The head of the spotlight: the moment's name, with its motif in the empty
/// corner, clear of the words.
class CompanionStageNavigationRow extends StatelessWidget {
  const CompanionStageNavigationRow._({
    required this.presentation,
    required this._stageTheme,
  });

  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;

  @override
  Widget build(BuildContext context) {
    final stageTheme = _stageTheme;
    return CatchStack(
      direction: CatchStackDirection.row,
      align: CatchStackAlign.center,
      children: [
        CatchBadge(
          label: presentation.badgeLabel,
          tone: presentation.badgeTone,
        ),
        const Spacer(),
        IgnorePointer(
          child: SizedBox.square(
            dimension: CatchSpacing.s10,
            child: CompanionStageMotifImage._(
              accent: stageTheme.accent,
              foreground: stageTheme.foreground,
              visualAsset: stageTheme.visualAsset,
              idlePulsePeriodMs: presentation.choreography.idlePulsePeriodMs,
            ),
          ),
        ),
      ],
    );
  }
}

/// Who can see this moment, at the foot of the spotlight.
class CompanionPrivacyText extends StatelessWidget {
  const CompanionPrivacyText._({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      children: [
        CatchIcon(CatchIcons.locked, size: CatchIconSize.xs),
        Expanded(child: CatchText(text, variant: CatchTextVariant.bodySmall)),
      ],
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

/// A card's actions, below its words.
class CompanionStageActionSection extends StatelessWidget {
  const CompanionStageActionSection({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CatchSurface(block: CatchSurfaceBlock.plain, child: child);
}

/// A callout inside a card: the nested block.
class CompanionStageBanner extends StatelessWidget {
  const CompanionStageBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CatchSurface(padding: CatchSurfacePadding.sm, child: child);
}
