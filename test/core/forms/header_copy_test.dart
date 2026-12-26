import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app formatters preserve full and compact catalog counters', () {
    final l10n = AppLocalizationsEn();
    expect(
      catchStepHeaderLabelBuilder(l10n)(2, 5),
      l10n.coreCatchStepFlowHeaderTextStepClampedstepOfTotal(
        clampedStep: 2,
        total: 5,
      ),
    );
  });
}
