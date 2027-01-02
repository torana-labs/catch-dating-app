import 'package:flutter/widgets.dart';

/// Takes [sent] out of a chat's box once it is posted, or Send would post it
/// again; what was written since stays. A word that only begins like it is
/// another message.
void clearSentText(TextEditingController draft, String sent) {
  final now = draft.text.trim();
  if (!now.startsWith(sent)) return;
  final since = now.substring(sent.length);
  if (since.isNotEmpty && !since.startsWith(RegExp(r'[\s,.;:!?]'))) return;
  draft.text = since.replaceFirst(RegExp(r'^[\s,.;:!?]+'), '');
}
