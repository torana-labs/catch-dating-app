import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a page shows someone who is signed out: the way to sign in.
class HostSignInState extends CatchErrorState {
  HostSignInState(BuildContext context, {super.key})
    : super(
        icon: CatchIcons.locked,
        title: context.l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
        message: context.l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
        actions: [
          CatchButton(
            label: context.l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
            onPressed: () => hostSwitchTo(context, Routes.authScreen),
          ),
        ],
      );
}
