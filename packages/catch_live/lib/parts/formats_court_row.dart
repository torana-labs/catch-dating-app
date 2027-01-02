import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One court this round as a row: "Court 2" and who plays on it, or for
/// doubles one partnership "against" the other. The time left is the same on
/// every court, so the page says it once.
class FormatsCourtRow extends StatelessWidget {
  const FormatsCourtRow({
    super.key,
    required this.index,
    required this.players,
    this.opponents = const <String>[],
  });

  /// Zero-based: court 1 is index 0.
  final int index;
  final List<String> players;

  /// Doubles: the partnership across the net. Empty for one-on-one games.
  final List<String> opponents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = formatsFirstNames(context, players);
    return CatchFactRow(
      label: l10n.hostFormatsCourt(number: index + 1),
      value: opponents.isEmpty
          ? names
          : l10n.hostFormatsAgainst(
              players: names,
              opponents: formatsFirstNames(context, opponents),
            ),
    );
  }
}

/// First names joined for a sentence: "Aanya", "Aanya and Dev", "Aanya,
/// Dev and 2 more".
String formatsFirstNames(BuildContext context, List<String> names) {
  final l10n = context.l10n;
  final first = [
    for (final name in names)
      name.trim().split(RegExp(r'\s+')).firstOrNull ?? name,
  ];
  return switch (first.length) {
    0 => '',
    1 => first.single,
    2 => l10n.hostFormatsTwoNames(first: first[0], second: first[1]),
    _ => l10n.hostFormatsManyNames(
      first: first[0],
      second: first[1],
      count: first.length - 2,
    ),
  };
}
