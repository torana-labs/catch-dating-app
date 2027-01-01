import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Guests to go through in a sheet: twelve at a time, with a search once there
/// are more than that.
class EventAssistancePeopleSection extends StatefulWidget {
  const EventAssistancePeopleSection({
    super.key,
    required this.people,
    this.title,
    this.note,
  });

  /// Each guest's name, which the search looks in, and their row.
  final List<({String name, Widget row})> people;
  final String? title;
  final String? note;

  @override
  State<EventAssistancePeopleSection> createState() =>
      _EventAssistancePeopleSectionState();
}

class _EventAssistancePeopleSectionState
    extends State<EventAssistancePeopleSection> {
  static const _step = 12;
  String _search = '';
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wanted = _search.trim().toLowerCase();
    final matches = [
      for (final person in widget.people)
        if (person.name.toLowerCase().contains(wanted)) person.row,
    ];
    final left = matches.length - _shown;
    return CatchSection(
      title: widget.title,
      note: widget.note,
      empty: l10n.eventAssistanceDepartureNoGuests,
      more: left > 0
          ? CatchSectionMore(
              label: l10n.eventAssistanceShowMore(
                count: left < _step ? left : _step,
              ),
              onPressed: () => setState(() => _shown += _step),
            )
          : null,
      children: [
        if (widget.people.length > _step)
          CatchSearchField(
            copy: catchSearchFieldCopy(l10n),
            value: _search,
            placeholder: l10n.eventAssistanceDepartureSearch,
            contractExemption: 'Looks through the guests already in view.',
            onChanged: (value) => setState(() {
              _search = value;
              _shown = _step;
            }),
          ),
        ...matches.take(_shown),
      ],
    );
  }
}
