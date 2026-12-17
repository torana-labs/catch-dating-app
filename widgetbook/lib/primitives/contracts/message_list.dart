import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/primitives/contracts/shell_preview.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

typedef _Message = ({String id, String text, bool mine, String day});

const _thread = <_Message>[
  (
    id: '1',
    text: 'Is the route beginner friendly?',
    mine: false,
    day: 'Sun 21 Jun',
  ),
  (
    id: '2',
    text: 'It is. We regroup at every turn.',
    mine: true,
    day: 'Sun 21 Jun',
  ),
  (id: '3', text: 'And there is coffee after.', mine: true, day: 'Sun 21 Jun'),
  (
    id: '4',
    text: 'Perfect, see you at the jetty.',
    mine: false,
    day: 'Mon 22 Jun',
  ),
  (
    id: '5',
    text: 'I will be ten minutes early.',
    mine: false,
    day: 'Mon 22 Jun',
  ),
];

/// A thread on a screen, scrolled back by [readBack] once it lays out.
class _Thread extends StatefulWidget {
  const _Thread({this.header, this.readBack = false});

  final Widget? header;
  final bool readBack;

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final _controller = CatchMessageListController();

  @override
  void initState() {
    super.initState();
    if (widget.readBack) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) _controller.jumpTo(120);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatchScreen(
    bodyScrolls: false,
    topBar: const CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: 'Aarav',
      back: CatchTopBarBack(),
    ),
    body: CatchMessageList<_Message>(
      controller: _controller,
      messages: _thread,
      header: widget.header,
      itemBuilder: (context, message, older, newer) {
        final bubble = CatchChatBubble(
          key: ValueKey<String>(message.id),
          text: message.text,
          variant: message.mine
              ? CatchChatBubbleVariant.mine
              : CatchChatBubbleVariant.theirs,
          continued: older != null && older.mine == message.mine,
        );
        if (older?.day == message.day) return bubble;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            CatchChatBubble(
              text: message.day,
              variant: CatchChatBubbleVariant.system,
            ),
            bubble,
          ],
        );
      },
    ),
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMessageList,
  path: '[Core primitives]/Feedback',
)
Widget catchMessageListContractStates(BuildContext context) {
  final states = <(String, String, Widget)>[
    (
      'at-newest',
      'Opens on the newest message, at the bottom, with each day under its date.',
      const _Thread(),
    ),
    (
      'read-back',
      'A reader scrolled back keeps their place as messages arrive.',
      const _Thread(readBack: true),
    ),
    (
      'header',
      'A header sits above the oldest message: notes, or earlier messages.',
      _Thread(
        header: CatchButton(
          label: 'Earlier messages',
          variant: CatchButtonVariant.quiet,
          size: CatchButtonSize.sm,
          onPressed: () {},
        ),
      ),
    ),
  ];
  return WidgetbookContractFrame(
    title: 'CatchMessageList',
    contractId: 'catch.message_list',
    states: const ['at-newest', 'read-back', 'header'],
    children: [
      for (final (label, description, screen) in states)
        WidgetbookContractStateCard(
          label: label,
          description: description,
          child: WidgetbookShellWindow(
            width: WidgetbookShellLayout.phone,
            height: WidgetbookShellLayout.screenHeight,
            sizeClass: CatchWindowSize.compact,
            child: screen,
          ),
        ),
    ],
  );
}
