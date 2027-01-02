import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest's chat composer: the system ChatComposer with the photo button,
/// the message contract and Catch's sending rules.
///
/// The draft stays with [controller]; the screen clears it once the message
/// is saved, so a failed send keeps it. [sending] holds the send button while
/// a message goes out and [sendingImage] holds the photo button while a photo
/// uploads, each without blocking the other or the field. A
/// [disabledReason] (or a null [onSend]) replaces the field with the reason.
class ChatInput extends StatelessWidget {
  const ChatInput({
    super.key,
    required this.controller,
    required this.sending,
    required this.onSend,
    this.onSendImage,
    this.sendingImage = false,
    this.disabledReason,
    this.showImageButton = true,
    this.leading,
    this.next,
    this.placeholder,
    this.autofocus = false,
    this.contract =
        CatchContractConstraints.createChatMessageClientWriteDataText,
  });

  static const Key fieldLaneKey = ValueKey('chat_input.composer');
  static const Key imageButtonKey = ValueKey('chat_input.image_button');
  final TextEditingController controller;
  final bool sending;
  final VoidCallback? onSend;
  final VoidCallback? onSendImage;
  final bool sendingImage;
  final String? disabledReason;
  final bool showImageButton;

  /// What stands before the field in a chat without photos.
  final Widget? leading;

  /// What the next message does beyond its own words.
  final CatchComposerNext? next;

  /// What the field asks for; "Message" without one.
  final String? placeholder;
  final bool autofocus;
  final CatchContractFieldConstraints contract;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onSend = this.onSend;
    final onSendImage = this.onSendImage;
    final closed = disabledReason != null || onSend == null;
    return CatchComposerInput(
      key: fieldLaneKey,
      next: next,
      controller: controller,
      placeholder: placeholder ?? l10n.chatsChatInputBarPlaceholderMessage,
      sendLabel: sending
          ? l10n.chatsChatInputBarLabelSendingMessage
          : l10n.chatsChatInputBarMessageSendMessage,
      closedNote: closed
          ? disabledReason ?? l10n.chatsChatInputBarPlaceholderMessage
          : null,
      onSend: closed ? null : (_) => onSend(),
      status: sending
          ? CatchComposerInputStatus.sending
          : CatchComposerInputStatus.ready,
      clearOnSend: false,
      maxLength: contract.maxLength,
      maxLines: 4,
      autofocus: autofocus,
      leading: showImageButton
          ? CatchIconAction(
              key: imageButtonKey,
              variant: CatchIconActionVariant.plain,
              tooltip: sendingImage
                  ? l10n.chatsChatInputBarLabelUploadingImage
                  : l10n.chatsChatInputBarMessageSendAnImage,
              liveRegion: sendingImage,
              onPressed: sendingImage || onSendImage == null
                  ? null
                  : onSendImage,
              child: sendingImage
                  ? const CatchLoadingIndicator()
                  : CatchIcon(CatchIcons.addPhoto),
            )
          : leading,
    );
  }
}
