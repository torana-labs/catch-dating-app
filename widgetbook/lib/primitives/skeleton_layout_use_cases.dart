import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  name: 'Derived content',
  type: CatchSkeleton,
  path: '[Core catalog]/Loading compositions',
)
Widget catchSkeletonContentCatalogState(BuildContext context) {
  return Scaffold(
    body: CatchSkeleton.content(
      child: CatchPageBody.sections([
        CatchSection(
          title: 'Customer details',
          children: [
            CatchFactRow(label: 'Name', value: 'Customer name'),
            CatchFactRow(label: 'Mobile number', value: '+919876543210'),
            CatchFactRow(label: 'Email', value: 'customer@example.com'),
          ],
        ),
        CatchSection(
          title: 'Attendance',
          children: [
            Text(
              'Two events attended out of three expected.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ]),
    ),
  );
}
