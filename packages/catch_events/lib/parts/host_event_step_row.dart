import 'package:catch_formats/formats.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Where a step stands in a rehearsal: practised, the one to do now, or
/// still to come.
enum HostEventStepProgress { done, now, next }

/// One run-of-show step as a compact list row. In the plan it shows the
/// clock time it starts and, under it, what guests see; the list says once
/// that this is what the line is. In a rehearsal it shows its number (or a
/// tick once practised) and what the host does. It draws nothing of its own.
class HostEventStepRow extends StatelessWidget {
  /// A step of the event's plan, starting at [startsAt]. [onTap] opens its
  /// editor; null while the steps are locked.
  const HostEventStepRow.plan({
    super.key,
    required this.step,
    required DateTime this.startsAt,
    this.onTap,
  }) : number = null,
       progress = null;

  /// The [number]th step of a rehearsal and where it stands.
  const HostEventStepRow.rehearsal({
    super.key,
    required this.step,
    required int this.number,
    required HostEventStepProgress this.progress,
  }) : startsAt = null,
       onTap = null;

  final EventRunOfShowStep step;
  final DateTime? startsAt;
  final int? number;
  final HostEventStepProgress? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final startsAt = this.startsAt;
    final progress = this.progress;
    if (startsAt != null || progress == null) {
      return CatchIndexRow(
        title: step.title,
        subtitle: step.attendeeExperience.trim().isEmpty
            ? null
            : step.attendeeExperience.trim(),
        time: startsAt == null
            ? null
            : DateFormat(
                'h:mm',
                Localizations.localeOf(context).toLanguageTag(),
              ).format(startsAt),
        density: CatchIndexRowSize.compact,
        onTap: onTap,
        end: onTap == null
            ? const CatchRowEnd.none()
            : const CatchRowEnd.opens(),
      );
    }
    return CatchIndexRow(
      title: step.title,
      subtitle: step.hostInstruction.trim().isEmpty
          ? null
          : step.hostInstruction,
      leading: switch (progress) {
        HostEventStepProgress.done => const CatchMarker(
          variant: CatchMarkerVariant.check,
          tone: CatchMarkerTone.success,
        ),
        HostEventStepProgress.now => CatchMarker.number(number!),
        HostEventStepProgress.next => CatchMarker.number(
          number!,
          tone: CatchMarkerTone.muted,
        ),
      },
      emphasis: progress == HostEventStepProgress.next
          ? CatchIndexRowEmphasis.done
          : CatchIndexRowEmphasis.regular,
      density: CatchIndexRowSize.compact,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
  }
}
