import 'dart:math';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_departure_draft.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Searchable, bounded observation choices. Nothing is selected by attendance.
class EventAssistanceDepartureRosterSection extends StatefulWidget {
  const EventAssistanceDepartureRosterSection({
    super.key,
    required this.guests,
    required this.selectedIds,
    required this.onChanged,
  });
  final List<EventAssistanceDepartureGuest> guests;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onChanged;
  @override
  State<EventAssistanceDepartureRosterSection> createState() =>
      _EventAssistanceDepartureRosterSectionState();
}

class _EventAssistanceDepartureRosterSectionState
    extends State<EventAssistanceDepartureRosterSection> {
  String _search = '';
  int _page = 0;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final matches = widget.guests
        .where(
          (g) => g.name.toLowerCase().contains(_search.trim().toLowerCase()),
        )
        .toList();
    final page = min(_page, max(0, (matches.length - 1) ~/ 12));
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(
          l10n.eventAssistanceDepartureRosterBody,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchText(
          l10n.eventAssistanceDepartureSelected(
            count: widget.selectedIds.length,
          ),
          variant: CatchTextVariant.titleRow,
          numeric: true,
        ),
        if (widget.guests.isNotEmpty)
          CatchSearchField(
            copy: catchSearchFieldCopy(l10n),
            value: _search,
            placeholder: l10n.eventAssistanceDepartureSearch,
            contractExemption:
                'Local filtering of the already authorized departure roster; no query or command is sent.',
            onChanged: (value) => setState(() {
              _search = value;
              _page = 0;
            }),
          ),
        CatchSection(
          whenEmpty: widget.guests.isEmpty
              ? CatchEmptyReason.fillsItself(title: l10n.emptyGroupsSweepTitle)
              : CatchEmptyReason.noMatch(
                  title: l10n.emptyGroupsVisitsTitle,
                  clear: CatchEmptyAction(
                    label: l10n.emptyChatsSearchWithNoMatchAction,
                    onPressed: () => setState(() {
                      _search = '';
                      _page = 0;
                    }),
                  ),
                ),
          children: [
            for (final guest in matches.skip(page * 12).take(12))
              CatchField.action(
                key: ValueKey('departure.guest.${guest.id}'),
                copy: catchFieldCopy(l10n),
                title: guest.name,
                states: widget.selectedIds.contains(guest.id)
                    ? const {WidgetState.selected}
                    : const {},
                leading: CatchIcon(
                  widget.selectedIds.contains(guest.id)
                      ? CatchIcons.success
                      : CatchIcons.unselected,
                ),
                leadingExtent: CatchSpacing.s10,
                onTap:
                    widget.selectedIds.length < 1000 ||
                        widget.selectedIds.contains(guest.id)
                    ? () => _toggle(guest.id)
                    : null,
              ),
          ],
        ),
        if (matches.length > 12)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              CatchButton(
                label: l10n.eventAssistanceDeparturePreviousPeople,
                variant: CatchButtonVariant.quiet,
                onPressed: page == 0
                    ? null
                    : () => setState(() => _page = page - 1),
              ),
              CatchButton(
                label: l10n.eventAssistanceDepartureNextPeople,
                variant: CatchButtonVariant.quiet,
                onPressed: (page + 1) * 12 >= matches.length
                    ? null
                    : () => setState(() => _page = page + 1),
              ),
            ],
          ),
      ],
    );
  }

  void _toggle(String id) {
    final selected = {...widget.selectedIds};
    if (!selected.remove(id)) {
      if (selected.length >= 1000) return;
      selected.add(id);
    }
    widget.onChanged(selected);
  }
}
