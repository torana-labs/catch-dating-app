import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/components/catch_timeline_step_scope.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_marker.dart';
import 'package:flutter/widgets.dart';

/// Where one step of a [CatchTimelineList] stands.
enum CatchSectionStepStatus { done, current, next }

/// The tone of a [CatchSectionStepStatus.current] step that waits on something.
enum CatchSectionStepTone { neutral, warning, danger }

/// One step of a [CatchTimelineList], shared with `@catch/web-ui`'s
/// CatchSectionStep.
class CatchSectionStep {
  const CatchSectionStep({
    required this.title,
    required this.status,
    this.time,
    this.subtitle,
    this.meta,
    this.onTap,
    this.tone = CatchSectionStepTone.neutral,
  });

  final String title;

  /// When it starts, ahead of the title: "7:30". Every step of a list has one
  /// or none has.
  final String? time;
  final String? subtitle;

  /// One short value at the end: the day it happened ("Mon 28 Oct"), "Now".
  final String? meta;

  /// Opens the step, with a chevron at its end.
  final VoidCallback? onTap;
  final CatchSectionStepStatus status;
  final CatchSectionStepTone tone;
}

/// What a screen reader says before each step's title.
class CatchTimelineListCopy {
  const CatchTimelineListCopy({
    required this.done,
    required this.current,
    required this.next,
  });

  final String done;
  final String current;
  final String next;
}

/// The one schedule: what happened, what is on now and what comes next, joined
/// by a line. The plan of a night, a route, a wedding's functions, or how a
/// request got here.
///
/// A step that is over is muted, the step now has a filled dot in its tone, and
/// a step to come has a ring.
class CatchTimelineList extends StatelessWidget {
  const CatchTimelineList({super.key, required this.steps, this.copy});

  final List<CatchSectionStep> steps;

  /// What a screen reader says before each step: done, now or next. Null for a
  /// plan that is still being made, where no step has a status.
  final CatchTimelineListCopy? copy;

  @override
  Widget build(BuildContext context) {
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, step) in steps.indexed)
          CatchTimelineStepScope(
            joinsNext: index < steps.length - 1,
            child: CatchIndexRow(
              title: step.title,
              titleMaxLines: 12,
              time: step.time,
              // Unlike a subtitle, this line wraps and is never cut.
              meta: step.subtitle,
              leading: switch (step.status) {
                CatchSectionStepStatus.done => const CatchMarker(
                  tone: CatchMarkerTone.muted,
                ),
                CatchSectionStepStatus.current => CatchMarker(
                  tone: switch (step.tone) {
                    CatchSectionStepTone.neutral => CatchMarkerTone.ink,
                    CatchSectionStepTone.warning => CatchMarkerTone.warning,
                    CatchSectionStepTone.danger => CatchMarkerTone.danger,
                  },
                ),
                CatchSectionStepStatus.next => const CatchMarker(
                  variant: CatchMarkerVariant.ring,
                ),
              },
              emphasis: step.status == CatchSectionStepStatus.done
                  ? CatchIndexRowEmphasis.done
                  : CatchIndexRowEmphasis.regular,
              semanticLabel: [
                switch (copy) {
                  null => step.title,
                  final copy =>
                    '${switch (step.status) {
                      CatchSectionStepStatus.done => copy.done,
                      CatchSectionStepStatus.current => copy.current,
                      CatchSectionStepStatus.next => copy.next,
                    }}: ${step.title}',
                },
                ?step.time,
                ?step.subtitle,
                ?step.meta,
              ].join(', '),
              onTap: step.onTap,
              end: step.meta != null
                  ? CatchRowEnd.value(step.meta)
                  : step.onTap == null
                  ? const CatchRowEnd.none()
                  : const CatchRowEnd.opens(),
            ),
          ),
      ],
    );
    // One box for all the steps, so the line can run through it.
    return CatchBoxScope.of(context) ? rows : CatchSectionSurface(child: rows);
  }
}
