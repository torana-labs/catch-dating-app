import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/components/catch_top_bar_parts.dart';
import 'package:catch_ui/src/components/catch_top_bar_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/patterns/catch_workspace_back_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Back or close in a top bar's circle: what every `CatchTopBar` starts with.
/// A screen builds one only where its own row takes the bar's place, such as
/// a search field over a map.
class CatchTopBarBackAction extends StatelessWidget {
  const CatchTopBarBackAction(this.back, {super.key});

  final CatchTopBarBack back;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return CatchTopBarScope(
      child: CatchTopBarCapsuleSurface(
        child: CatchIconAction.toolbar(
          icon: back.close ? CatchIcons.close : CatchIcons.back,
          tooltip:
              back.label ??
              (back.close
                  ? localizations.closeButtonTooltip
                  : localizations.backButtonTooltip),
          onPressed:
              back.onPressed ?? () => CatchWorkspaceBackScope.goBack(context),
        ),
      ),
    );
  }
}
