import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'const input labels keep one line by default and allow caller wrapping',
    () {
      const defaultInput = CatchField.input(title: 'Label');
      const wrappedInput = CatchField.input(
        title: 'A longer dependent input label',
        titleMaxLines: 3,
      );
      expect(defaultInput.titleMaxLines, 1);
      expect(wrappedInput.titleMaxLines, 3);
    },
  );

  test(
    'row modes retain const construction and distinct behavior defaults',
    () {
      final fields = [
        CatchField.read(title: 'Title'),
        CatchField.content(title: 'Title', body: 'Body'),
        CatchField.nav(title: 'Title'),
        CatchField.action(title: 'Title', onTap: _activate),
        CatchField.add(title: 'Title', onTap: _activate),
      ];
      for (final field in fields) {
        expect(field.status, CatchFieldStatus.idle);
        expect(field.enabled, isTrue);
        expect(field.contract, isNull);
      }
      expect(fields[0].titleMaxLines, 1);
      expect(fields[0].bodyMaxLines, 2);
      expect(fields[1].titleMaxLines, 2);
      expect(fields[1].bodyMaxLines, 3);
      expect(fields[2].showChevron, isNull);
      expect(fields[3].showChevron, isNull);
      expect(fields[4].add, isTrue);
      expect(fields[4].tone, CatchFieldTone.primary);
    },
  );

  test(
    'row forwarding preserves supplied slots, limits and disabled actions',
    () {
      const key = ValueKey('custom-action');
      final action = CatchField.action(
        key: key,
        title: 'Title',
        body: 'Body',
        onTap: _activate,
        states: {WidgetState.disabled},
        titleMaxLines: 3,
        bodyMaxLines: 4,
        valueText: 'Value',
        placeholder: 'Placeholder',
        errorText: 'Error text',
        leading: Icon(CatchIcons.person),
        leadingExtent: 48,
        tone: CatchFieldTone.primary,
      );
      expect(action.key, key);
      expect(action.title, 'Title');
      expect(action.body, 'Body');
      expect(action.onTap, same(_activate));
      expect(action.enabled, isFalse);
      expect(action.titleMaxLines, 3);
      expect(action.bodyMaxLines, 4);
      expect(action.valueText, 'Value');
      expect(action.placeholder, 'Placeholder');
      expect(action.errorText, 'Error text');
      expect(action.leadingExtent, 48);
      expect(action.tone, CatchFieldTone.primary);
    },
  );
}

void _activate() {}
