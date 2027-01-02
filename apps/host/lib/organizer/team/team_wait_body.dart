import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What stands where the switches go before there are any: their shapes while
/// they are read, or why there are none.
class OrganizerTeamWaitBody extends StatelessWidget {
  const OrganizerTeamWaitBody(this.data, {super.key});

  final CatchData<int> data;

  @override
  Widget build(BuildContext context) => CatchDataBody<int>(
    data: data,
    sample: 4,
    sectionsBuilder: (rows) => [
      CatchSection(
        title: CatchSkeleton.samplePersonName,
        children: [
          for (var row = 0; row < rows; row += 1)
            const CatchSettingRow(
              title: CatchSkeleton.sampleRecordTitle,
              support: CatchSkeleton.sampleDescriptionText,
              value: false,
              onChanged: null,
            ),
        ],
      ),
    ],
  );
}
