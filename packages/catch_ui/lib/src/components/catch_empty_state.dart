import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_empty_reason_rows.dart';
import 'package:catch_ui/src/components/catch_list_section.dart';
import 'package:catch_ui/src/components/catch_message_layout.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The message of a page or pane that loaded and has nothing in it.
///
/// The reason says what has to be there, and what else is on the page decides
/// the layout, so a screen chooses neither.
class CatchEmptyState extends StatelessWidget {
  /// The message of a page or pane with nothing in it.
  ///
  /// How it looks follows from what is around it, never from [reason]:
  /// - alone, it is centered with its [icon];
  /// - with something [next], or ways to start, it is the first thing on
  ///   the page, so it starts at the top on the same edge as what follows;
  /// - an empty section among others is not this: `CatchSection.whenEmpty`
  ///   makes it a row in that section's box.
  const CatchEmptyState.because(
    this.reason, {
    super.key,
    required this.icon,
    this.next = const [],
  });

  final CatchEmptyReason reason;
  final IconData icon;

  /// Real things to pick from under the message, such as events nearby. When
  /// there are none the message is alone, and centers.
  final List<Widget> next;

  @override
  Widget build(BuildContext context) {
    final reason = this.reason;
    final (:message, :action) = catchEmptyWords(reason);
    final button = action == null
        ? null
        : CatchButton(
            key: action.key,
            label: action.label,
            leading: switch (action.icon) {
              null => null,
              final icon => CatchIcon(icon),
            },
            variant: CatchButtonVariant.secondary,
            onPressed: action.onPressed,
          );

    if (next.isNotEmpty || reason is CatchEmptyWaysToStart) {
      return SizedBox(
        width: double.infinity,
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            CatchStack(
              gap: CatchStackGap.g16,
              align: CatchStackAlign.start,
              children: [
                CatchStack(
                  gap: CatchStackGap.g8,
                  align: CatchStackAlign.start,
                  children: [
                    Semantics(
                      header: true,
                      child: CatchText(
                        reason.title,
                        // Host stays plain; the guest app speaks in the
                        // brand's voice.
                        variant:
                            CatchRootScope.registerOf(context) ==
                                CatchRegister.quiet
                            ? CatchTextVariant.displaySm
                            : CatchTextVariant.displaySection,
                      ),
                    ),
                    if (message != null)
                      CatchText(message, tone: CatchTextTone.secondary),
                  ],
                ),
                ?button,
              ],
            ),
            if (reason is CatchEmptyWaysToStart)
              CatchListSection(
                title: reason.waysTitle,
                children: catchEmptyReasonRows(reason),
              ),
            ...next,
          ],
        ),
      );
    }

    return CatchMessageLayout(
      icon: icon,
      title: reason.title,
      message: message,
      actions: [?button],
    );
  }
}
