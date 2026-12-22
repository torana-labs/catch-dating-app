import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Presentation-only visual taxonomy for event activity surfaces.
///
/// This is intentionally separate from the persisted event schema. Production
/// events stay keyed by [ActivityKind], while the colors, patterns, labels, and
/// glyph choices here can evolve as the Explore direction matures.
class EventActivityVisualSpec {
  const EventActivityVisualSpec({
    required this.activityKind,
    required this.label,
    required this.colors,
    required this.pattern,
  });

  final ActivityKind activityKind;
  final String label;
  final List<Color> colors;
  final CatchActivityCoverVariant pattern;

  Color get accent => colors.first;
  Color get deep => colors.length > 1 ? colors[1] : colors.first;
  Color get soft => colors.last;
  IconData get icon => activityKindGlyph(activityKind);
}

IconData activityKindGlyph(ActivityKind activityKind) {
  return ActivityPalette.glyphs[activityKind] ??
      ActivityPalette.glyphs[ActivityKind.openActivity]!;
}

const primaryBrowseActivityKinds = <ActivityKind>[
  ActivityKind.socialRun,
  ActivityKind.walking,
  ActivityKind.pickleball,
  ActivityKind.padel,
  ActivityKind.tennis,
  ActivityKind.badminton,
  ActivityKind.cycling,
  ActivityKind.spinClass,
  ActivityKind.yoga,
  ActivityKind.dinner,
  ActivityKind.pubQuiz,
  ActivityKind.barCrawl,
  ActivityKind.singlesMixer,
  ActivityKind.openActivity,
];

const allActivityKindsForVisuals = <ActivityKind>[
  ActivityKind.socialRun,
  ActivityKind.running,
  ActivityKind.walking,
  ActivityKind.pickleball,
  ActivityKind.padel,
  ActivityKind.tennis,
  ActivityKind.badminton,
  ActivityKind.cycling,
  ActivityKind.spinClass,
  ActivityKind.yoga,
  ActivityKind.strengthTraining,
  ActivityKind.dinner,
  ActivityKind.pubQuiz,
  ActivityKind.barCrawl,
  ActivityKind.singlesMixer,
  ActivityKind.openActivity,
];

/// Resolves the presentation spec for [kind]. Colors come from the centralized,
/// dark-aware [ActivityPalette] (`docs/ui_rules.md` R9); label + pattern are
/// mode-independent metadata. The required [context] resolves both the active
/// palette and locale at the presentation boundary.
EventActivityVisualSpec eventActivityVisual(
  ActivityKind kind, {
  required BuildContext context,
}) {
  final swatch = ActivityPalette.of(context).forKind(kind);
  final meta = _activityMeta(kind, context.l10n);
  return EventActivityVisualSpec(
    activityKind: kind,
    label: meta.label,
    colors: <Color>[swatch.accent, swatch.deep, swatch.soft],
    pattern: meta.pattern,
  );
}

typedef _ActivityMeta = ({String label, CatchActivityCoverVariant pattern});

_ActivityMeta _activityMeta(ActivityKind kind, AppLocalizations l10n) =>
    switch (kind) {
      ActivityKind.socialRun => (
        label: l10n.coreEventActivityVisualsLabelSocialRun,
        pattern: CatchActivityCoverVariant.routeDots,
      ),
      ActivityKind.running => (
        label: l10n.coreEventActivityVisualsLabelRunning,
        pattern: CatchActivityCoverVariant.routeDashes,
      ),
      ActivityKind.walking => (
        label: l10n.coreEventActivityVisualsLabelWalking,
        pattern: CatchActivityCoverVariant.stepDots,
      ),
      ActivityKind.pickleball => (
        label: l10n.coreEventActivityVisualsLabelPickleball,
        pattern: CatchActivityCoverVariant.courtLines,
      ),
      ActivityKind.padel => (
        label: l10n.coreEventActivityVisualsLabelPadel,
        pattern: CatchActivityCoverVariant.glassGrid,
      ),
      ActivityKind.tennis => (
        label: l10n.coreEventActivityVisualsLabelTennis,
        pattern: CatchActivityCoverVariant.courtArcs,
      ),
      ActivityKind.badminton => (
        label: l10n.coreEventActivityVisualsLabelBadminton,
        pattern: CatchActivityCoverVariant.shuttleStrokes,
      ),
      ActivityKind.cycling => (
        label: l10n.coreEventActivityVisualsLabelCycling,
        pattern: CatchActivityCoverVariant.wheelArcs,
      ),
      ActivityKind.spinClass => (
        label: l10n.coreEventActivityVisualsLabelSpinClass,
        pattern: CatchActivityCoverVariant.rhythmRings,
      ),
      ActivityKind.yoga => (
        label: l10n.coreEventActivityVisualsLabelYoga,
        pattern: CatchActivityCoverVariant.mandalaArcs,
      ),
      ActivityKind.strengthTraining => (
        label: l10n.coreEventActivityVisualsLabelStrength,
        pattern: CatchActivityCoverVariant.barMarks,
      ),
      ActivityKind.dinner => (
        label: l10n.coreEventActivityVisualsLabelDinner,
        pattern: CatchActivityCoverVariant.plateCircles,
      ),
      ActivityKind.pubQuiz => (
        label: l10n.coreEventActivityVisualsLabelPubQuiz,
        pattern: CatchActivityCoverVariant.quizCards,
      ),
      ActivityKind.barCrawl => (
        label: l10n.coreEventActivityVisualsLabelBarCrawl,
        pattern: CatchActivityCoverVariant.neonDots,
      ),
      ActivityKind.singlesMixer => (
        label: l10n.coreEventActivityVisualsLabelSinglesMixer,
        pattern: CatchActivityCoverVariant.overlapCircles,
      ),
      ActivityKind.openActivity => (
        label: l10n.coreEventActivityVisualsLabelOpenFormat,
        pattern: CatchActivityCoverVariant.stampGrid,
      ),
    };
