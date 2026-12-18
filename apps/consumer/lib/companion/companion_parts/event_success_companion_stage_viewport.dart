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
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.momentKey,
    required this.momentKind,
    required this.referenceNow,
    required this.content,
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

  @override
  Widget build(BuildContext context) {
    final stageTheme = _stageTheme;
    return CompanionScaffold(
      key: const ValueKey('eventSuccessCompanionStage'),
      format: catchFormatForActivity(event.activityKind),
      title: event.title,
      kicker: context.l10n
          .eventSuccessEventSuccessCompanionSharedTextTitleLocationname29e462(
            title: plan.playbook.title,
            locationName: event.locationName,
          ),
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
            child: CatchScrollView(
              scrollViewKey: EventSuccessCompanionKeys.scrollView,
              child: CatchPageBody.screen(
                variant: CatchPageBodyVariant.fixed,
                lane: CatchPageBodySize.reading,
                child: CompanionMomentViewport._(
                  event: event,
                  plan: plan,
                  presentation: presentation,
                  stageTheme: stageTheme,
                  attended: attended,
                  showSelfCheckIn: showSelfCheckIn,
                  eventEnded: eventEnded,
                  momentKey: momentKey,
                  momentKind: momentKind,
                  content: content,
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
    required this.plan,
    required this.presentation,
    required this._stageTheme,
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.momentKey,
    required this.momentKind,
    required this.content,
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
  final Widget content;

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
            CompanionHeroSection._(
              event: event,
              plan: plan,
              presentation: presentation,
              stageTheme: _stageTheme,
              attended: attended,
              showSelfCheckIn: showSelfCheckIn,
              eventEnded: eventEnded,
              showArrivalCount: _showArrivalCount,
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
    required this.plan,
    required this.presentation,
    required this._stageTheme,
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
    required this.showArrivalCount,
  });

  final Event event;
  final EventSuccessPlan plan;
  final EventSuccessMomentPresentation presentation;
  final _CompanionStageTheme _stageTheme;
  final bool attended;
  final bool showSelfCheckIn;
  final bool eventEnded;
  final bool showArrivalCount;

  @override
  Widget build(BuildContext context) {
    final stageTheme = _stageTheme;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: _companionSpotlightColor(event),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CompanionStageMotifImage._(
                accent: stageTheme.accent,
                foreground: stageTheme.foreground,
                visualAsset: stageTheme.visualAsset,
                idlePulsePeriodMs: presentation.choreography.idlePulsePeriodMs,
              ),
            ),
          ),
          CatchStack(
            children: [
              CompanionStageNavigationRow._(
                presentation: presentation,
                attended: attended,
                showSelfCheckIn: showSelfCheckIn,
                eventEnded: eventEnded,
              ),
              CatchText(
                presentation.headline,
                variant: CatchTextVariant.displayLg,
              ),
              CatchText(presentation.body),
              if (showArrivalCount)
                CompanionArrivalProgressIndicator._(
                  checkedInCount: event.checkedInCount ?? 0,
                ),
              CompanionPrivacyText._(text: presentation.privacyLine),
            ],
          ),
        ],
      ),
    );
  }
}

/// Where the guest stands, at the head of the spotlight: the moment's
/// glyph, their booking state and the moment's name.
class CompanionStageNavigationRow extends StatelessWidget {
  const CompanionStageNavigationRow._({
    required this.presentation,
    required this.attended,
    required this.showSelfCheckIn,
    required this.eventEnded,
  });

  final EventSuccessMomentPresentation presentation;
  final bool attended;
  final bool showSelfCheckIn;
  final bool eventEnded;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      wrap: true,
      gap: CatchStackGap.g8,
      align: CatchStackAlign.center,
      children: [
        CompanionStageImage._(icon: presentation.icon),
        CatchBadge(
          label: _heroBadgeLabel(
            attended: attended,
            showSelfCheckIn: showSelfCheckIn,
            eventEnded: eventEnded,
          ),
          tone: attended ? CatchBadgeTone.success : CatchBadgeTone.brand,
          icon: attended ? CatchIcons.check : CatchIcons.qrCode,
        ),
        CatchBadge(
          label: presentation.badgeLabel,
          tone: presentation.badgeTone,
        ),
      ],
    );
  }
}

/// The moment's glyph.
class CompanionStageImage extends StatelessWidget {
  const CompanionStageImage._({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => CatchIcon(icon, size: CatchIconSize.lg);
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
