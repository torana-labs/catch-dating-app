import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// People on an expanded window: the list in its pane beside the person it
/// selects, in a pane that scrolls on its own.
class HostPeopleDesktopBody extends StatelessWidget {
  const HostPeopleDesktopBody({
    super.key,
    required this.list,
    required this.person,
  });

  final HostPeopleBody list;

  /// The selected person's pane; null when nobody is selected yet.
  final Widget? person;

  @override
  Widget build(BuildContext context) => CatchPaneLayout(
    pattern: CatchPaneLayoutMode.listDetail,
    children: [
      CatchPane(child: list),
      CatchPane(
        child:
            person ??
            CatchEmptyState(
              icon: CatchIcons.people,
              title: context.l10n.hostPeopleNobodySelected,
            ),
      ),
    ],
  );
}
