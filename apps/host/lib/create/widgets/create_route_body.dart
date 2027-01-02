import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What stands in for the event form until it can open: its shape while the
/// event and the organizer are read, or why it can't.
class CreateRouteBody extends StatelessWidget {
  const CreateRouteBody({super.key, required this.data});

  final CatchData<Object?> data;

  @override
  Widget build(BuildContext context) => CatchDataBody<Object?>(
    data: data,
    sample: null,
    lane: CatchPageBodySize.reading,
    sectionsBuilder: (_) => [
      CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          for (final label in [
            context.l10n.hostCreateName,
            context.l10n.hostCreateFormat,
          ])
            CatchPickerField(
              label: label,
              text: CatchSkeleton.sampleRecordTitle,
              onOpen: null,
            ),
          CatchTextField.paragraph(
            // No contract: a grey field while the event loads; nothing is typed.
            label: context.l10n.hostCreateWhatsItLike,
            value: CatchSkeleton.sampleRecordTitle,
            onChanged: null,
          ),
        ],
      ),
    ],
  );
}

/// An event form that can't open here, with the way back.
CatchData<Object?> createRouteUnavailable(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
}) => CatchData.empty(
  CatchEmptyState(
    icon: icon,
    title: title,
    message: message,
    actions: [
      CatchButton(
        label: context.l10n.sharedActionGoBack,
        onPressed: () => hostWorkspaceBack(context),
      ),
    ],
  ),
);
