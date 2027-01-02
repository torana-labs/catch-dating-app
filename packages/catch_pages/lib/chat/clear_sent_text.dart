import 'package:flutter/widgets.dart';

/// Takes [sent] out of a chat's box once it is posted, or Send would post it
/// again; what was written since stays.
void clearSentText(TextEditingController draft, String sent) {
  final now = draft.text.trim();
  if (now == sent) {
    draft.clear();
  } else if (now.startsWith('$sent ') || now.startsWith('$sent\n')) {
    draft.text = now.substring(sent.length).trimLeft();
  }
}
