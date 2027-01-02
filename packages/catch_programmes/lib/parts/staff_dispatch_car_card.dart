import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One party in a suggested car, named from the greeter's roster.
@immutable
class StaffDispatchParty {
  const StaffDispatchParty({
    required this.title,
    required this.passengers,
    required this.ready,
  });

  final String title;
  final int passengers;

  /// Out at the curb; otherwise landed or landing and not out yet.
  final bool ready;
}

/// Where a suggested car stands: still to send, sent and waiting on this phone,
/// refused by the server, sent, or no longer suggested this way.
enum StaffDispatchCarStage { open, saved, refused, sent, changed }

/// A car the plan suggests: the vehicle and its seats, where it goes, how
/// full it is, the parties in it and Send it, or Waiting for N more while
/// someone in it is still inside the terminal.
class StaffDispatchCarCard extends StatelessWidget {
  const StaffDispatchCarCard({
    super.key,
    required this.group,
    required this.parties,
    required this.onDispatch,
    this.action,
    this.seats,
    this.stage = StaffDispatchCarStage.open,
    this.next = false,
  });

  final TransportGroupSuggestion group;
  final List<StaffDispatchParty> parties;

  /// The vehicle's passenger seats, when the class is known.
  final int? seats;

  final StaffDispatchCarStage stage;

  /// The first car that can leave, whose button stands out.
  final bool next;
  final VoidCallback onDispatch;

  /// What stands at the end of the heading, over the first car of a page.
  final CatchSectionAction? action;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final waiting = [
      for (final party in parties)
        if (!party.ready) party.passengers,
    ].fold(0, (sum, count) => sum + count);
    final ready = group.readiness == TransportGroupReadiness.ready;
    return CatchSection(
      key: ValueKey<String>('staff-dispatch-car-${group.legIds.join('-')}'),
      title: seats == null
          ? group.vehicleClassLabel
          : l10n.hostStaffDispatchCarTitle(
              vehicle: group.vehicleClassLabel,
              seats: seats!,
            ),
      action: action,
      note: seats == null
          ? '${group.passengers}'
          : l10n.hostStaffDispatchSeats(taken: group.passengers, seats: seats!),
      // A car that is gone keeps a button's place, so the next car's button
      // never slides under the finger that sent this one.
      footer: CatchButton(
        label: switch (stage) {
          StaffDispatchCarStage.saved => l10n.hostStaffDispatchSaved,
          StaffDispatchCarStage.refused => l10n.hostStaffRefused,
          StaffDispatchCarStage.sent => l10n.hostStaffDispatchSent,
          StaffDispatchCarStage.changed => l10n.hostStaffDispatchChanged,
          StaffDispatchCarStage.open when ready || waiting == 0 =>
            l10n.hostStaffDispatchAction,
          StaffDispatchCarStage.open => l10n.hostStaffDispatchWaiting(
            count: waiting,
          ),
        },
        variant: next
            ? CatchButtonVariant.primary
            : CatchButtonVariant.secondary,
        fullWidth: true,
        onPressed: ready && stage == StaffDispatchCarStage.open
            ? onDispatch
            : null,
      ),
      children: [
        CatchFactRow(
          label: l10n.hostStaffDispatchTo(destination: group.destinationLabel),
          value: switch (group.dispatchBy) {
            final at? when group.waitOverdue => l10n.hostStaffDispatchOverdue(
              time: AppTimeFormatters.time(at.toLocal()),
            ),
            final at? => l10n.hostStaffDispatchBy(
              time: AppTimeFormatters.time(at.toLocal()),
            ),
            null => null,
          },
        ),
        for (final party in parties)
          CatchFactRow(
            label: l10n.hostStaffDispatchParty(
              party: party.title,
              count: party.passengers,
            ),
            value: party.ready
                ? l10n.hostStaffDispatchAtCurb
                : l10n.hostStaffDispatchNotOut,
          ),
      ],
    );
  }
}
