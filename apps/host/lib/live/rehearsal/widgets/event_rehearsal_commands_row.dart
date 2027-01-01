import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventRehearsalCommand = ({
  String id,
  String label,
  CatchButtonVariant variant,
  VoidCallback? onPressed,
});

/// The buttons that run a practice command. Only the one that was pressed shows
/// that it is at work; until it is done the others keep their look and do
/// nothing. One without an action can't run now.
class EventRehearsalCommandsRow extends StatefulWidget {
  const EventRehearsalCommandsRow({
    super.key,
    required this.commands,
    required this.busy,
  });

  final List<EventRehearsalCommand> commands;

  /// A practice command is running, from here or from elsewhere on the page.
  final bool busy;

  @override
  State<EventRehearsalCommandsRow> createState() =>
      _EventRehearsalCommandsRowState();
}

class _EventRehearsalCommandsRowState extends State<EventRehearsalCommandsRow> {
  /// The press that came last, in whichever row. A press that ran nothing, such
  /// as one cancelled in a dialog, gives way to the next one elsewhere.
  static Object? _lastPress;

  ({String id, Object press})? _pressed;

  @override
  void didUpdateWidget(covariant EventRehearsalCommandsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy && !widget.busy) _pressed = null;
  }

  bool _running(EventRehearsalCommand command) =>
      widget.busy &&
      _pressed?.id == command.id &&
      identical(_pressed?.press, _lastPress);

  @override
  Widget build(BuildContext context) => CatchStack(
    direction: CatchStackDirection.row,
    gap: CatchStackGap.g8,
    wrap: true,
    children: [
      for (final command in widget.commands)
        CatchButton(
          key: ValueKey(command.id),
          label: command.label,
          size: CatchButtonSize.md,
          variant: command.variant,
          status: _running(command)
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          onPressed: switch (command.onPressed) {
            null => null,
            final run => () {
              if (widget.busy) return;
              _pressed = (id: command.id, press: _lastPress = Object());
              run();
            },
          },
        ),
    ],
  );
}

/// What stands under a practice section: a sentence, the commands, and why the
/// last one did not go through.
class EventRehearsalCommandsBody extends StatelessWidget {
  const EventRehearsalCommandsBody({
    super.key,
    this.body,
    this.commands = const [],
    this.busy = false,
    this.problem,
  });

  final String? body;
  final List<EventRehearsalCommand> commands;
  final bool busy;
  final Widget? problem;

  @override
  Widget build(BuildContext context) => CatchStack(
    children: [
      if (body case final body?)
        CatchText(
          body,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      if (commands.isNotEmpty)
        EventRehearsalCommandsRow(commands: commands, busy: busy),
      ?problem,
    ],
  );
}
