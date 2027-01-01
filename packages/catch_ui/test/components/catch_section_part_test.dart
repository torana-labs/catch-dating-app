import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a part says itself what it is to its section', () {
    expect(
      {
        for (final (name, part) in <(String, Widget)>[
          ('row', const CatchLinkRow(title: 'Help', onTap: null)),
          ('text', const CatchText('Nothing here yet')),
          ('notice', CatchNotice.inline(body: 'That didn’t save')),
          (
            'field',
            const CatchPickerField(
              label: 'Where',
              text: null,
              placeholder: 'Choose',
              icon: null,
              onOpen: null,
            ),
          ),
          (
            'lanes',
            const CatchFieldLanes.single(child: CatchText('In a lane')),
          ),
        ])
          name: CatchSectionPartRole.of(part),
      },
      {
        'row': CatchSectionPartRole.row,
        'text': CatchSectionPartRole.text,
        'notice': CatchSectionPartRole.notice,
        'field': CatchSectionPartRole.field,
        'lanes': CatchSectionPartRole.text,
      },
    );
  });
}
