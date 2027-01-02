import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A chat while its messages are first read: a few bubbles as grey shapes,
/// where the newest messages will be.
class ChatLoadingBody extends StatelessWidget {
  const ChatLoadingBody({super.key});

  static const _sample = [
    (CatchSkeleton.sampleDescriptionText, CatchChatBubbleVariant.theirs),
    (
      '${CatchSkeleton.sampleDescriptionText} '
          '${CatchSkeleton.sampleSupportingText}',
      CatchChatBubbleVariant.theirs,
    ),
    (CatchSkeleton.sampleSupportingText, CatchChatBubbleVariant.mine),
    (CatchSkeleton.sampleDescriptionText, CatchChatBubbleVariant.theirs),
  ];

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: CatchMessageList<(String, CatchChatBubbleVariant)>(
      messages: _sample,
      itemBuilder: (_, message, _, _) =>
          CatchChatBubble(text: message.$1, variant: message.$2),
    ),
  );
}
