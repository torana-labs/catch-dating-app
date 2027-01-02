import 'package:catch_ui/src/components/catch_notice.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// What a guest will receive, before it goes out.
///
/// [title] says who gets it and how ("Tara gets this on WhatsApp"), [note] when
/// or what happens next, and [text] is the message word for word. [actions] are
/// the buttons that send or copy it. A message that was already sent or
/// received is a `CatchChatBubble`.
class CatchMessagePreview extends StatelessWidget {
  const CatchMessagePreview({
    super.key,
    required this.title,
    required this.text,
    this.note,
    this.error,
    this.actions = const [],
  });

  final String title;
  final String text;
  final String? note;

  /// Why the last try to send it failed, and what to do, above the buttons.
  final String? error;

  /// Up to two buttons, side by side while they fit.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    final error = this.error;
    return CatchSurface(
      child: CatchStack(
        gap: CatchStackGap.g12,
        children: [
          CatchStack(
            gap: CatchStackGap.g2,
            children: [
              CatchText(title, variant: CatchTextVariant.titleRow),
              if (note != null)
                CatchText(
                  note,
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
          CatchSurface(child: CatchText(text)),
          if (error != null)
            CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
          if (actions.isNotEmpty)
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              equal: true,
              children: actions,
            ),
        ],
      ),
    );
  }
}
