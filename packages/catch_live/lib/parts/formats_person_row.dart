import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One person as a row: their avatar and name, a line about them, and a
/// status or one action at the end. Sitting out on court, not at the
/// stop yet, waiting for a pod. The row draws nothing of its own.
class FormatsPersonRow extends StatelessWidget {
  const FormatsPersonRow({
    super.key,
    required this.name,
    this.subtitle,
    this.end = const CatchRowEnd.none(),
    this.density = CatchIndexRowSize.compact,
  });

  final String name;
  final String? subtitle;

  /// Where they stand ("Plays next") or the one thing to do for them.
  final CatchRowEnd end;
  final CatchIndexRowSize density;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    title: name,
    subtitle: subtitle,
    onTap: null,
    density: density,
    leading: CatchAvatar.system(size: CatchAvatarSize.sm, name: name),
    end: end,
  );
}
