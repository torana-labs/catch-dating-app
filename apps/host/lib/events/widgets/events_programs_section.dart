import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/host_events_program_tile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Programs section of the Events tab: one tile per program, standing
/// apart because each is its own card, and New program where it can start
/// one. It draws nothing of its own.
class HostEventsProgramsSection extends StatelessWidget {
  const HostEventsProgramsSection({
    super.key,
    required this.programs,
    required this.onOpen,
    this.onNew,
    this.empty,
  });

  final List<OrganizerProgramListRow> programs;
  final ValueChanged<OrganizerProgramListRow> onOpen;

  /// Null offers no New program, as in Past.
  final VoidCallback? onNew;

  /// What the section says with no programs; null says nothing.
  final String? empty;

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
      dividers: CatchSectionPlacement.none,
      empty: empty,
      children: [
        if (programs.isNotEmpty)
          Padding(
            padding: CatchInsets.hostEventsProgramsEnd,
            child: CatchStack(
              children: [
                for (final program in programs)
                  HostEventsProgramTile(
                    key: ValueKey<String>(
                      'host-events-programme-${program.programId}',
                    ),
                    program: program,
                    onTap: () => onOpen(program),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
