import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_assignment_features.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What guests typed under "Other", each with what it means: one of the
/// question's own answers, a group of its own, or not sorted. Answers still
/// to sort come first. Nothing is sorted until the host picks, and nothing is
/// kept until the rule is saved.
class HostFormatsTypedAnswersSection extends StatefulWidget {
  const HostFormatsTypedAnswersSection({
    super.key,
    required this.options,
    required this.groups,
    required this.unsortedGuestCount,
    required this.unsorted,
    required this.onChanged,
  });

  final List<EventSuccessAssignmentFeatureOption> options;
  final List<EventSuccessTypedAnswerGroup> groups;
  final int unsortedGuestCount;

  /// Null when this host may not read guests' answers.
  final List<EventSuccessUnsortedAnswer>? unsorted;
  final ValueChanged<List<EventSuccessTypedAnswerGroup>> onChanged;

  @override
  State<HostFormatsTypedAnswersSection> createState() =>
      _HostFormatsTypedAnswersSectionState();
}

class _HostFormatsTypedAnswersSectionState
    extends State<HostFormatsTypedAnswersSection> {
  static const String _none = '';
  static const String _new = 'new';

  /// Every answer in the order first shown, so a row stays put once sorted.
  late final List<String> _answers = [
    for (final item in widget.unsorted ?? const <EventSuccessUnsortedAnswer>[])
      item.answer,
    for (final group in widget.groups) ...group.answers,
  ];
  late final Map<String, int> _counts = {
    for (final item in widget.unsorted ?? const <EventSuccessUnsortedAnswer>[])
      item.answer: item.guestCount,
  };

  bool _isOption(String id) =>
      widget.options.any((option) => option.optionId == id);

  String _groupOf(String answer) =>
      widget.groups
          .where((group) => group.answers.contains(answer))
          .firstOrNull
          ?.groupId ??
      _none;

  /// An id that says nothing about the answer.
  String _newId() {
    var next = 1;
    while (widget.groups.any((group) => group.groupId == 'typed_$next') ||
        _isOption('typed_$next')) {
      next++;
    }
    return 'typed_$next';
  }

  void _sort(String answer, String target) {
    final id = target == _new ? _newId() : target;
    final groups = [
      for (final group in widget.groups)
        EventSuccessTypedAnswerGroup(
          groupId: group.groupId,
          label: group.label,
          answers: [
            ...group.answers.where((item) => item != answer),
            if (group.groupId == id) answer,
          ],
        ),
      if (id != _none && !widget.groups.any((group) => group.groupId == id))
        EventSuccessTypedAnswerGroup(
          groupId: id,
          label:
              widget.options
                  .where((option) => option.optionId == id)
                  .firstOrNull
                  ?.label ??
              answer,
          answers: [answer],
        ),
    ];
    // A group nobody's answer is in any more has nothing to say.
    widget.onChanged(
      List.unmodifiable(groups.where((group) => group.answers.isNotEmpty)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hidden = widget.unsorted == null && widget.unsortedGuestCount > 0;
    final answers = CatchFilled.of(_answers);
    if (answers == null) {
      if (hidden) {
        return CatchText(
          l10n.hostFormatsTypedHidden(count: widget.unsortedGuestCount),
          variant: CatchTextVariant.bodySmall,
        );
      }
      return CatchSection(
        title: l10n.hostFormatsTypedTitle,
        whenEmpty: CatchEmptyReason.fillsItself(
          title: l10n.emptyGroupRulesTypedAnswersTitle,
        ),
        children: const [],
      );
    }
    final labels = {
      for (final group in widget.groups) group.groupId: group.label,
      for (final option in widget.options) option.optionId: option.label,
    };
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchSection(
          title: l10n.hostFormatsTypedTitle,
          note: l10n.hostFormatsTypedNote,
          children: [
            for (final answer in answers)
              CatchField<String>.select(
                key: ValueKey<String>('formats-typed-$answer'),
                copy: catchFieldCopy(l10n),
                title: answer,
                helperText: _counts[answer] == null
                    ? null
                    : l10n.hostFormatsTypedGuests(count: _counts[answer]!),
                contractExemption:
                    'Picks a group for a typed answer; the saved rule is '
                    'validated by the server.',
                values: [
                  _none,
                  for (final option in widget.options) option.optionId,
                  for (final group in widget.groups)
                    if (!_isOption(group.groupId)) group.groupId,
                  _new,
                ],
                value: _groupOf(answer),
                itemLabelBuilder: (id) => switch (id) {
                  _none => l10n.hostFormatsTypedUnsorted,
                  _new => l10n.hostFormatsTypedNewGroup,
                  _ => labels[id] ?? id,
                },
                onChanged: (id) {
                  if (id != null) _sort(answer, id);
                },
              ),
          ],
        ),
        if (hidden)
          CatchText(
            l10n.hostFormatsTypedHidden(count: widget.unsortedGuestCount),
            variant: CatchTextVariant.bodySmall,
          ),
      ],
    );
  }
}
