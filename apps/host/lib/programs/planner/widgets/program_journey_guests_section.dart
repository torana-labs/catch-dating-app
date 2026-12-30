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
    this.error,
    this.onRetry,
    this.onAddGuests,
  });

  /// Everyone with no journey yet; null until the guest list is read, which
  /// is not the same as nobody being left.
  final List<ProgramGuestRow>? guests;

  /// Why the guest list could not be read, and reading it again.
  final Object? error;
  final VoidCallback? onRetry;

  /// Opens the page for adding guests, when there is nobody on the list at
  /// all; null when everyone on it has a journey already.
  final VoidCallback? onAddGuests;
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
    final title = widget.leaving
        ? l10n.hostProgramDepartureWho
        : l10n.hostProgramJourneyWho;
    final guests = widget.guests;
    if (guests == null) {
      return widget.error == null
          ? CatchSection.loading(title: title, rows: 3)
          : CatchSection.failed(
              key: const ValueKey<String>('host-program-journey-failed'),
              title: title,
              message: l10n.loadFailedTheGuestList,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: widget.onRetry,
            );
    }
    final matches =
        [
          for (final guest in guests)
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
    void search(String value) => setState(() {
      _query = value;
      _onTop = {...widget.picked};
    });
    final searchable = guests.length > 8;
    final note = widget.picked.isEmpty
        ? null
        : l10n.hostProgramPeople(count: widget.picked.length);
    final rows = CatchSection(
      title: searchable ? null : title,
      note: searchable ? null : note,
      dividers: CatchSectionPlacement.none,
      whenEmpty: guests.isNotEmpty
          ? CatchEmptyReason.noMatch(
              title: l10n.emptyNewHouseholdSearchWithNoMatchTitle,
              clear: CatchEmptyAction(
                key: const ValueKey<String>('host-program-journey-clear'),
                label: l10n.emptyChatsSearchWithNoMatchAction,
                onPressed: () => search(''),
              ),
            )
          : switch (widget.onAddGuests) {
              final add? => CatchEmptyReason.needsFirst(
                title: l10n.emptyNewHouseholdNobodyToAddTitle,
                action: CatchEmptyAction(
                  key: const ValueKey<String>(
                    'host-program-journey-add-guests',
                  ),
                  label: l10n.hostProgramAddGuests,
                  onPressed: add,
                ),
              ),
              null => CatchEmptyReason.allClear(
                title: widget.leaving
                    ? l10n.hostProgramDepartureNobody
                    : l10n.hostProgramJourneyNobody,
              ),
            },
      children: [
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
    if (!searchable) return rows;
    return CatchStack(
      children: [
        CatchSection(
          title: title,
          note: note,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchSearchField(
              key: const ValueKey<String>('host-program-journey-search'),
              copy: catchSearchFieldCopy(l10n),
              value: _query,
              placeholder: l10n.hostProgramHouseholdSearch,
              contractExemption:
                  'Client-side filter over the loaded guests; never saved.',
              onChanged: search,
            ),
          ],
        ),
        rows,
      ],
    );
  }
}
