import 'package:catch_consumer_app/profile/self_profile_inline_edit_patch_factory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('height removal serializes null rather than omitting the patch key', () {
    expect(
      const SelfProfileInlineEditPatchFactory().height(null).toFieldsJson(),
      {'height': null},
    );
  });
}
