import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Picks who travels together, by name, with a search once the list is long.
/// Rows stay where they are while someone picks; clearing the search brings
/// everyone picked so far to the top.
class HostProgramJourneyGuestsSection extends StatefulWidget {
  const HostProgramJourneyGuestsSection({
    super.key,
    required this.guests,
    required this.picked,
    required this.onChanged,
    this.leaving = false,
  });

  final List<ProgramGuestRow> guests;
  final Set<String> picked;
  final void Function(String guestId, bool picked) onChanged;

  /// Whether they are leaving rather than arriving.
  final bool leaving;

  @override
  State<HostProgramJourneyGuestsSection> createState() =>
      _HostProgramJourneyGuestsSectionState();
}

class _HostProgramJourneyGuestsSectionState
    extends State<HostProgramJourneyGuestsSection> {
  static const _shown = 8;
  String _query = '';
  Set<String> _onTop = const {};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final query = _query.trim().toLowerCase();
    final matches =
        [
          for (final guest in widget.guests)
            if (query.isEmpty ||
                guest.displayName.toLowerCase().contains(query))
              guest,
        ]..sort((a, b) {
          final picked = (_onTop.contains(a.guestId) ? 0 : 1).compareTo(
            _onTop.contains(b.guestId) ? 0 : 1,
          );
          return query.isNotEmpty || picked == 0
              ? a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                )
              : picked;
        });
    return CatchSection(
      title: widget.leaving
          ? l10n.hostProgramDepartureWho
          : l10n.hostProgramJourneyWho,
      note: widget.picked.isEmpty
          ? null
          : l10n.hostProgramPeople(count: widget.picked.length),
      dividers: CatchSectionPlacement.none,
      children: [
        if (widget.guests.length > 8)
          CatchSearchField(
            key: const ValueKey<String>('host-program-journey-search'),
            copy: catchSearchFieldCopy(l10n),
            value: _query,
            placeholder: l10n.hostProgramHouseholdSearch,
            contractExemption:
                'Client-side filter over the loaded guests; never saved.',
            onChanged: (value) => setState(() {
              _query = value;
              _onTop = {...widget.picked};
            }),
          ),
        if (matches.isEmpty)
          CatchText(
            widget.guests.isEmpty
                ? widget.leaving
                      ? l10n.hostProgramDepartureNobody
                      : l10n.hostProgramJourneyNobody
                : l10n.hostProgramHouseholdNoMatch,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        for (final guest in matches.take(_shown))
          CatchCheckboxInput(
            key: ValueKey<String>(
              'host-program-journey-guest-${guest.guestId}',
            ),
            value: widget.picked.contains(guest.guestId),
            label: guest.displayName,
            onChanged: (value) => widget.onChanged(guest.guestId, value),
          ),
        if (matches.length > _shown)
          CatchText(
            l10n.hostProgramHouseholdMore(count: matches.length - _shown),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }
}
