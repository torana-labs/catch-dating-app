import 'package:flutter_test/flutter_test.dart';

import '../../tool/design/check_kit_rules.dart';

void main() {
  Map<String, List<String>> breaks(String kit, [String screen = '']) =>
      findKitRuleBreaks(
        kit: {'kit.dart': kit},
        callers: {'kit.dart': kit, 'screen.dart': screen},
      );

  test('a colour or a size written as a number is listed', () {
    final found = breaks('''
final a = Color(0xFF112233);
final b = Colors.white;
final c = Color.lerp(one, two, 0.5);
final d = Colors.transparent;
const _gap = 6.0;
const _scale = 1.3;
final e = EdgeInsets.only(top: 8);
final f = SizedBox(height: CatchSpacing.s2, width: 1);
final g = TextStyle(height: 1.3);
final EdgeInsets h = .all(12);
void i({double iconSize = 21}) {}
''');
    expect(found['color'], [
      'kit.dart:1 Color(0xFF112233)',
      'kit.dart:2 Colors.white',
    ]);
    expect(found['size'], [
      'kit.dart:5 _gap = 6.0',
      'kit.dart:7 top: 8',
      'kit.dart:10 12',
      'kit.dart:11 iconSize = 21',
    ]);
  });

  test('an option counts as set however it is passed', () {
    const kit = '''
class CatchThing {
  const CatchThing({this.a, this.b, this._c, this.spare});
  const CatchThing.small({this.a, this.spare});
  const CatchThing._({this.hidden});
}
class CatchOther extends CatchThing {
  const CatchOther({super.b});
}
''';
    const screen = '''
final x = CatchThing(a: 1, c: 2);
final y = CatchOther(b: 2);
final CatchThing z = .small(a: 1);
''';
    expect(breaks(kit, screen)['unset'], [
      'kit.dart:2 CatchThing spare',
      'kit.dart:3 CatchThing.small spare',
    ]);
  });

  test('a constructor with more than 20 options is listed', () {
    String thing(int n) =>
        'class CatchThing { CatchThing({'
        '${[for (var i = 0; i < n; i++) 'this.o$i'].join(', ')}}); }';
    expect(breaks(thing(20))['options'], isEmpty);
    expect(breaks(thing(21))['options'], ['kit.dart:1 CatchThing has 21']);
  });

  test('what is kept is named by its file and what is there', () {
    expect(
      keptName('packages/catch_ui/lib/src/a.dart:12 CatchThing spare'),
      'a.dart CatchThing spare',
    );
  });
}
