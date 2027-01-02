import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_interaction_plane_scope.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_input.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether a send is in flight.
enum CatchComposerInputStatus { ready, sending }

/// What the next message does beyond its own words: the message it answers, or
/// that it is an announcement. It is a line over the field, and its close makes
/// the next message an ordinary one again.
@immutable
class CatchComposerNext {
  const CatchComposerNext({
    this.key,
    required this.title,
    this.clearLabel = '',
    this.onClear,
    this.quote,
    this.support,
  }) : assert(onClear == null || clearLabel != '');

  final Key? key;
  final String title;

  /// The words it answers, cut after two lines: they stand whole in the chat.
  final String? quote;

  /// What to know before sending, such as who will hear of it. Never cut.
  final String? support;

  /// What the close does, for a screen reader: "Cancel reply".
  final String clearLabel;

  /// Null where the next message can't be anything else.
  final VoidCallback? onClear;
}

/// The system ChatComposer: the message field at the foot of a chat.
///
/// A rounded field on the tile with the send button after it, beside the last
/// line as the text wraps. The button stays disabled until there is text;
/// [onSend] gets the trimmed text and the field clears. [next] says over the
/// field what that message does beyond its words. A null [onSend] disables sending. [leading] goes before the
/// field (add a photo). [controller] keeps the draft with the caller; without
/// one the composer owns it. A [closedNote] replaces the field in a chat that
/// no longer takes messages. [placeholder] and [sendLabel] are
/// caller-localized.
///
/// [status] sending shows the send button working and holds it until the send
/// settles; the field stays editable. With [clearOnSend] off the caller
/// clears the draft itself, once the message is saved, so a failed send
/// keeps it. [maxLength] caps the draft at the contract's limit. The field
/// grows with what is typed, up to four lines.
class CatchComposerInput extends StatefulWidget {
  const CatchComposerInput({
    super.key,
    required this.placeholder,
    required this.sendLabel,
    this.onSend,
    this.controller,
    this.leading,
    this.next,
    this.closedNote,
    this.status = CatchComposerInputStatus.ready,
    this.clearOnSend = true,
    this.maxLength,
    this.autofocus = false,
  });

  /// The send button, for tests that tap it.
  static const Key sendButtonKey = ValueKey<String>(
    'catch_composer_input.send',
  );

  final String placeholder;

  /// The send button tooltip and screen reader label: "Send".
  final String sendLabel;
  final ValueChanged<String>? onSend;
  final TextEditingController? controller;
  final Widget? leading;
  final CatchComposerNext? next;

  /// The chat is closed: "This chat closed when the event ended."
  final String? closedNote;
  final CatchComposerInputStatus status;
  final bool clearOnSend;
  final int? maxLength;
  final bool autofocus;

  @override
  State<CatchComposerInput> createState() => _CatchComposerInputState();
}

class _CatchComposerInputState extends State<CatchComposerInput> {
  static const _mostLines = 4;

  TextEditingController? _owned;

  bool get _sending => widget.status == CatchComposerInputStatus.sending;

  TextEditingController get _controller =>
      widget.controller ?? (_owned ??= TextEditingController());

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  void _send() {
    final onSend = widget.onSend;
    final text = _controller.text.trim();
    if (onSend == null || _sending || text.isEmpty) return;
    onSend(text);
    if (widget.clearOnSend) _controller.clear();
  }

  /// On a keyboard with keys Enter sends, as the phone's own send key does, and
  /// Shift and Enter starts a new line. While a word is being composed, as in
  /// Hindi, Enter picks it.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final value = _controller.value;
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.enter ||
        !value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    if (!HardwareKeyboard.instance.isShiftPressed) {
      _send();
    } else if (value.selection.isValid &&
        value.text.characters.length < (widget.maxLength ?? double.infinity)) {
      _controller.value = value.replaced(value.selection, '\n');
    }
    return KeyEventResult.handled;
  }

  /// A browser on a computer does the field's action on Enter too, so there
  /// the field has none.
  static bool get _hasSendKey => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.android => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    // Inside a page its sides are the page's.
    final inPage =
        CatchFieldInteractionPlaneScope.outsetsOf(context) != EdgeInsets.zero;
    final gutter = inPage ? 0.0 : CatchRootScope.gutterOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final closedNote = widget.closedNote;
    final leading = widget.leading;
    final next = widget.next;
    final Widget content = closedNote != null
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s2),
            child: Row(
              spacing: CatchSpacing.s2,
              children: [
                Icon(CatchIcons.info, size: CatchIconSize.sm, color: t.ink2),
                Expanded(
                  child: CatchText(
                    closedNote,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
                ),
              ],
            ),
          )
        : ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              final canSend =
                  widget.onSend != null &&
                  !_sending &&
                  value.text.trim().isNotEmpty;
              // Fixed corners: round ends on one line, and a box, not an oval,
              // once the text wraps.
              const box = OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(CatchRadius.lg)),
                borderSide: BorderSide.none,
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: CatchSpacing.s2,
                children: [
                  ?leading,
                  Expanded(
                    // As tall as the buttons' tap area, so one line of text
                    // stands level with them.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: CatchSpacing.s12,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: Focus(
                          canRequestFocus: false,
                          skipTraversal: true,
                          onKeyEvent: _onKey,
                          child: CatchTextInput(
                            controller: _controller,
                            autofocus: widget.autofocus,
                            maxLength: widget.maxLength,
                            minLines: 1,
                            maxLines: _mostLines,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: _hasSendKey
                                ? TextInputAction.send
                                : TextInputAction.newline,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: widget.placeholder,
                              counterText: '',
                              isDense: true,
                              filled: true,
                              fillColor: t.tile,
                              constraints: const BoxConstraints(
                                minHeight: GeneratedCatchSizeTokens.controlMd,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: CatchSpacing.s4,
                                vertical: CatchSpacing.micro10,
                              ),
                              border: box,
                              enabledBorder: box,
                              focusedBorder: box.copyWith(
                                borderSide: BorderSide(
                                  color: t.focus,
                                  width: CatchStroke.focus,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  CatchIconAction(
                    key: CatchComposerInput.sendButtonKey,
                    variant: CatchIconActionVariant.plain,
                    backgroundColor: t.primary,
                    size: GeneratedCatchSizeTokens.controlMd,
                    status: canSend || _sending
                        ? CatchIconActionStatus.enabled
                        : CatchIconActionStatus.disabled,
                    onPressed: canSend ? _send : null,
                    tooltip: widget.sendLabel,
                    liveRegion: _sending,
                    child: _sending
                        ? SizedBox.square(
                            dimension: CatchIconSize.md,
                            child: CatchLoadingIndicator(color: t.primaryInk),
                          )
                        : Icon(
                            CatchIcons.send,
                            size: CatchIconSize.md,
                            color: t.primaryInk,
                          ),
                  ),
                ],
              );
            },
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.ground,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter,
          CatchSpacing.s2,
          gutter,
          safeBottom + CatchSpacing.s2,
        ),
        child: next == null || closedNote != null
            ? content
            : Column(
                mainAxisSize: MainAxisSize.min,
                spacing: CatchSpacing.s1,
                children: [
                  Row(
                    key: next.key,
                    spacing: CatchSpacing.s2,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CatchText(
                              next.title,
                              variant: CatchTextVariant.labelAction,
                            ),
                            if (next.quote case final quote?)
                              CatchText(
                                quote,
                                variant: CatchTextVariant.bodyMeta,
                                tone: CatchTextTone.secondary,
                                maxLines: 2,
                              ),
                            if (next.support case final support?)
                              CatchText(
                                support,
                                variant: CatchTextVariant.bodyMeta,
                                tone: CatchTextTone.secondary,
                              ),
                          ],
                        ),
                      ),
                      if (next.onClear case final onClear?)
                        CatchIconAction.icon(
                          icon: CatchIcons.close,
                          tooltip: next.clearLabel,
                          variant: CatchIconActionVariant.plain,
                          onPressed: onClear,
                        ),
                    ],
                  ),
                  content,
                ],
              ),
      ),
    );
  }
}
