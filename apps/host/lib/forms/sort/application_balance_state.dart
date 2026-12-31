import 'package:catch_forms/domain/host_application_balance.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:flutter/foundation.dart';

/// How many people stand where: let in already, in the In pile, and in the
/// Maybe pile.
@immutable
class HostBalanceCount {
  const HostBalanceCount({this.alreadyIn = 0, this.letIn = 0, this.maybe = 0});

  final int alreadyIn;
  final int letIn;
  final int maybe;

  /// Who comes if everyone in the In pile is let in.
  int get coming => alreadyIn + letIn;

  /// The count once the In pile is let in and nobody else is.
  HostBalanceCount once() => HostBalanceCount(alreadyIn: coming);

  /// Who comes if every Maybe is let in too.
  int get most => coming + maybe;

  HostBalanceCount add(HostBalancePerson person, HostApplicationPile? pile) =>
      HostBalanceCount(
        alreadyIn: alreadyIn + (person.alreadyIn ? 1 : 0),
        letIn:
            letIn +
            (!person.alreadyIn && pile == HostApplicationPile.letIn ? 1 : 0),
        maybe:
            maybe +
            (!person.alreadyIn && pile == HostApplicationPile.maybe ? 1 : 0),
      );
}

/// One answer's count. [label] is null for answers the form no longer
/// offers and those people typed themselves.
typedef HostBalanceGroup = ({String? label, HostBalanceCount count, int? goal});

/// The running count beside the piles. It follows every move at once: the
/// answers come from the server, the piles from the list on show.
@immutable
class HostApplicationTally {
  const HostApplicationTally({
    required this.everyone,
    this.groups = const <HostBalanceGroup>[],
    this.noAnswer = 0,
    this.places,
    this.booked = 0,
    this.partOf,
  });

  factory HostApplicationTally.of(
    HostApplicationBalanceRead read,
    HostApplicationSortState sort,
  ) {
    final listed = {
      for (final entry in sort.entries)
        entry.application!.applicationId: sort.pileOf(entry),
      ...sort.moves,
    };
    final question = read.question;
    var everyone = const HostBalanceCount();
    var noAnswer = 0;
    final byAnswer = <String?, HostBalanceCount>{
      for (final value in question?.options.keys ?? const <String>[])
        value: const HostBalanceCount(),
    };
    for (final MapEntry(key: id, value: person) in read.people.entries) {
      final pile = listed.containsKey(id) ? listed[id] : person.pile;
      final counted = const HostBalanceCount().add(person, pile);
      if (counted.most == 0) continue;
      everyone = everyone.add(person, pile);
      if (question == null) continue;
      final answer = person.answer;
      if (answer == null) {
        noAnswer++;
        continue;
      }
      final group = question.options.containsKey(answer) ? answer : null;
      byAnswer[group] = (byAnswer[group] ?? const HostBalanceCount()).add(
        person,
        pile,
      );
    }
    return HostApplicationTally(
      everyone: everyone,
      groups: [
        for (final MapEntry(key: value, value: count) in byAnswer.entries)
          if (byAnswer.length <= _allShown ||
              count.most > 0 ||
              read.balance!.goals.containsKey(value))
            (
              label: value == null ? null : question!.options[value],
              count: count,
              goal: read.balance!.goals[value],
            ),
      ],
      noAnswer: noAnswer,
      places: read.event?.capacity,
      booked: read.event?.booked ?? 0,
      partOf: read.morePeople ? read.people.length : null,
    );
  }

  /// A question with more answers than this shows only those someone gave.
  static const _allShown = 4;

  final HostBalanceCount everyone;

  /// By answer, in the form's order; empty while nothing is counted by.
  final List<HostBalanceGroup> groups;

  /// People in a counted pile who left the question out.
  final int noAnswer;

  /// The event's places; null when the form is not for one event.
  final int? places;
  final int booked;

  /// How many people were counted, when the form has more.
  final int? partOf;

  /// The count once the In pile is let in, without the maybes.
  HostApplicationTally once() => HostApplicationTally(
    everyone: everyone.once(),
    groups: [
      for (final group in groups)
        (label: group.label, count: group.count.once(), goal: group.goal),
    ],
    places: places,
  );

  /// What a bar with no goal is drawn against, so they compare.
  int get widest => groups.fold(
    1,
    (widest, group) => group.count.most > widest ? group.count.most : widest,
  );
}
