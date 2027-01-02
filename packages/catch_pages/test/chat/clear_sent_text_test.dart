import 'package:catch_pages/chat/clear_sent_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what was sent leaves the box, what was written since stays', () {
    for (final (typed, left) in [
      ('Hi', ''),
      ('Hi there', 'there'),
      ('Hi\nthere', 'there'),
      ('Hi, there', 'there'),
      ('Hi!', ''),
      ('Hiking?', 'Hiking?'),
      ('See you', 'See you'),
    ]) {
      final draft = TextEditingController(text: typed);
      addTearDown(draft.dispose);
      clearSentText(draft, 'Hi');
      expect(draft.text, left);
    }
  });
}
