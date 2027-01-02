import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_visibility_scope.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/patterns/catch_screen.dart';
import 'package:catch_ui/src/patterns/catch_tab_viewport_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Scrolls a [CatchMessageList]: whether the reader is at the newest message,
/// and the move back to it once they send.
///
/// The list is reversed, so the newest message sits at offset 0.
class CatchMessageListController extends ScrollController {
  CatchMessageListController() {
    addListener(_track);
  }

  /// How far from the newest message still counts as reading it.
  static const double _atNewestWithin = CatchSpacing.s12;

  final ValueNotifier<bool> _atNewest = ValueNotifier<bool>(true);

  /// True while the newest message is in view: a thread marks itself read
  /// only then.
  ValueListenable<bool> get atNewest => _atNewest;

  void _track() {
    if (!hasClients) return;
    _atNewest.value = position.pixels <= _atNewestWithin;
  }

  /// Brings the newest message into view, as after the reader sends one.
  /// Does nothing while the list is not on screen.
  Future<void> showNewest() async {
    if (!hasClients) return;
    await animateTo(
      0,
      duration: CatchMotion.chatScroll,
      curve: CatchMotion.easeOutCurve,
    );
  }

  @override
  void dispose() {
    removeListener(_track);
    _atNewest.dispose();
    super.dispose();
  }
}

/// Builds one message from the message, the one before it and the one after
/// it in time, so a run from one sender can draw as one group.
typedef CatchMessageBuilder<T> =
    Widget Function(BuildContext context, T message, T? older, T? newer);

/// A conversation's messages, newest at the bottom.
///
/// It opens on the newest message and stays on it as new ones arrive while
/// the reader is there; reading back keeps their place. [header] sits above
/// the oldest message and scrolls with them: notes, or a button for earlier
/// messages. Pass a [CatchMessageListController] to know whether the reader is
/// at the newest message and to bring them back to it.
class CatchMessageList<T> extends StatelessWidget {
  const CatchMessageList({
    super.key,
    required this.messages,
    required this.itemBuilder,
    this.header,
    this.controller,
    this.storageKey,
  });

  /// Oldest first.
  final List<T> messages;
  final CatchMessageBuilder<T> itemBuilder;
  final Widget? header;
  final CatchMessageListController? controller;

  /// Keeps the reader's place when the list is rebuilt for the same thread.
  final PageStorageKey<String>? storageKey;

  @override
  Widget build(BuildContext context) {
    assert(
      CatchScreen.framesThread(context),
      "On a phone a conversation's screen is a CatchScreen.thread: any other "
      "frame leaves its composer under the shell's bottom bar.",
    );
    final header = this.header;
    final gutter = CatchRootScope.gutterOf(context);
    final count = messages.length;
    final gutter = CatchRootScope.gutterOf(context);
    return ListView.builder(
      key: storageKey,
      controller: controller,
      reverse: true,
      // Reversed, the newest message sits at the visual bottom; it ends clear
      // of whatever covers the page there, as every page scroll does, and the
      // oldest starts clear of a bar over the list.
      padding: CatchInsets.pageBody
          .copyWith(left: gutter, right: gutter)
          .add(
            EdgeInsets.only(
              top: CatchFieldVisibilityScope.topObstructionOf(context),
              bottom: CatchTabViewportScope.scrollTerminalClearanceOf(context),
            ),
          ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: count + (header == null ? 0 : 1),
      itemBuilder: (context, index) {
        // In the middle, where a conversation has everything nobody wrote.
        if (index == count) return Center(child: header);
        final at = count - 1 - index;
        return itemBuilder(
          context,
          messages[at],
          at > 0 ? messages[at - 1] : null,
          at < count - 1 ? messages[at + 1] : null,
        );
      },
    );
  }
}
