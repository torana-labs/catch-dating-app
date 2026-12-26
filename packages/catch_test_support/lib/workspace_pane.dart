import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A workspace pane under test: a measured header over a body, as the apps
/// build one from [CatchPaneHeader] and [CatchPane].
class WorkspacePane extends StatelessWidget {
  const WorkspacePane({
    super.key,
    required this.title,
    required this.body,
    this.actions,
  });

  final Widget title;
  final CatchPrimaryRail? actions;
  final Widget body;

  @override
  Widget build(BuildContext context) => CatchWorkspacePaneScope(
    isSinglePane:
        context
            .dependOnInheritedWidgetOfExactType<CatchWorkspacePaneScope>()
            ?.isSinglePane ??
        true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CatchWorkspaceHeader(child: title),
        if (actions case final actions?)
          SizedBox(
            height: switch (actions) {
              final CatchScaledPreferredSize scaled =>
                scaled.preferredSizeFor(context).height,
              _ => CatchPageTabBar.heightFor(context),
            },
            child: actions,
          ),
        Expanded(child: body),
      ],
    ),
  );
}
