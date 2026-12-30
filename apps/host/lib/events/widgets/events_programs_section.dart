import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_program_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Programs section of the Events tab: one row per program, and New
/// program where it can start one. It draws nothing of its own.
class HostEventsProgramsSection extends StatelessWidget {
  const HostEventsProgramsSection({
    super.key,
    required this.programs,
    required this.onOpen,
    this.onNew,
  });

  final List<OrganizerProgramListRow> programs;
  final ValueChanged<OrganizerProgramListRow> onOpen;

  /// Null offers no New program, as in Past.
  final VoidCallback? onNew;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostEventsProgramsTitle,
      action: onNew == null
          ? null
          : CatchSectionAction(
              label: l10n.hostEventsNewProgram,
              onPressed: onNew,
            ),
      whenEmpty: switch (onNew) {
        null => CatchEmptyReason.fillsItself(
          title: l10n.emptyEventsProgramsTitle,
        ),
        final onNew => CatchEmptyReason.firstUse(
          title: l10n.emptyEventsProgramsTitle,
          action: CatchEmptyAction(
            label: l10n.hostProgramsHomeNew,
            onPressed: onNew,
          ),
        ),
      },
      children: [
        for (final program in programs)
          HostEventsProgramRow(
            key: ValueKey<String>('host-events-programme-${program.programId}'),
            program: program,
            onTap: () => onOpen(program),
          ),
      ],
    );
  }
}
