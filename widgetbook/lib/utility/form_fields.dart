import 'package:catch_platform/forms/saved_when_left.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[P3 utility surfaces]/Form fields';

@widgetbook.UseCase(
  name: 'Phone with its country code',
  type: WholePhoneField,
  path: _path,
)
Widget wholePhoneFieldUseCase(BuildContext context) => CatchPageBody.screen(
  children: [
    WholePhoneField(label: 'Phone', onChanged: (_) {}),
    WholePhoneField(
      label: 'A number kept whole',
      phone: '+447400000003',
      onChanged: (_) {},
    ),
  ],
);

@widgetbook.UseCase(
  name: 'Leave the box empty to see why it waits',
  type: SavedWhenLeft<String>,
  path: _path,
)
Widget savedWhenLeftUseCase(BuildContext context) => CatchPageBody.screen(
  child: SavedWhenLeft<String>(
    value: 'Lantern Lane',
    onSave: (_) {},
    problem: (typed) => typed.isEmpty ? 'Add a name' : null,
    builder: (typed, onChanged, error) => CatchTextField(
      label: 'Name',
      value: typed,
      error: error,
      onChanged: onChanged,
    ),
  ),
);
