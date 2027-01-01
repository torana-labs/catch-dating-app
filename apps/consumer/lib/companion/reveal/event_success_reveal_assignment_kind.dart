import 'package:catch_l10n/l10n.dart';

import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum EventSuccessRevealAssignmentKind {
  microPods,
  rotations,
  standings;

  String label(AppLocalizations l10n) => switch (this) {
    EventSuccessRevealAssignmentKind.microPods =>
      l10n.eventSuccessEventSuccessLiveRevealCardLabelPodReveal,
    EventSuccessRevealAssignmentKind.rotations =>
      l10n.eventSuccessEventSuccessLiveRevealCardLabelRotationReveal,
    EventSuccessRevealAssignmentKind.standings =>
      l10n.eventSuccessLiveControlStandingsRevealLabel,
  };

  String get assignmentNoun => switch (this) {
    EventSuccessRevealAssignmentKind.microPods => 'group',
    EventSuccessRevealAssignmentKind.rotations => 'partner',
    EventSuccessRevealAssignmentKind.standings => 'results',
  };

  String get assignmentNounPlural => switch (this) {
    EventSuccessRevealAssignmentKind.microPods => 'groups',
    EventSuccessRevealAssignmentKind.rotations => 'partners',
    EventSuccessRevealAssignmentKind.standings => 'results',
  };

  IconData get icon => switch (this) {
    EventSuccessRevealAssignmentKind.microPods => CatchIcons.people,
    EventSuccessRevealAssignmentKind.rotations => CatchIcons.swap,
    EventSuccessRevealAssignmentKind.standings => CatchIcons.insights,
  };
}
