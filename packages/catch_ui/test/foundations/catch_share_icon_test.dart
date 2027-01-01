import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Share has one picture on a phone, its own', (tester) async {
    expect(CatchIcons.share, CatchIcons.platformShare());
    expect(
      CatchIcons.platformShare(platform: TargetPlatform.iOS),
      isNot(CatchIcons.platformShare(platform: TargetPlatform.android)),
    );
  }, variant: TargetPlatformVariant.mobile());
}
