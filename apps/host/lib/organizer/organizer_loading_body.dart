import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An organizer page before it is read: the shape of a box of rows, which most
/// of these pages start with.
class OrganizerLoadingBody extends StatelessWidget {
  const OrganizerLoadingBody({super.key});

  @override
  Widget build(BuildContext context) => CatchDataBody<int>(
    data: const CatchData.loading(),
    sample: 4,
    sectionsBuilder: (rows) => [
      CatchSection(
        children: [
          for (var row = 0; row < rows; row++)
            const CatchFactRow(
              label: CatchSkeleton.sampleRecordTitle,
              value: null,
            ),
        ],
      ),
    ],
  );
}
