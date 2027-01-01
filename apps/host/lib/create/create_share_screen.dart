import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_handlers.dart';
import 'package:catch_host_app/create/create_share_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// After publishing: the tool top bar with Done, and the share body.
class CreateShareScreen extends StatelessWidget {
  const CreateShareScreen({
    super.key,
    required this.state,
    required this.handlers,
    required this.link,
  });

  final CreateFlowState state;
  final CreateHandlers handlers;
  final String link;

  // A brand moment: the event has just gone live, so the step speaks in the
  // brand voice inside quiet Host.
  @override
  Widget build(BuildContext context) => CatchRootScope(
    data: CatchRootScope.of(context).copyWith(register: CatchRegister.app),
    child: CatchScreen(
      key: const ValueKey<String>('create-step-share'),
      topBar: CatchTopBar(
        variant: CatchTopBarVariant.tool,
        action: CatchTopBarAction(
          label: context.l10n.sharedActionDone,
          onPressed: handlers.onDone,
        ),
      ),
      body: CatchPageBody(
        child: CreateShareBody(
          state: state,
          link: link,
          onCopyLink: handlers.onCopyLink,
          onPrint: handlers.onPrint,
          onShareStory: handlers.onShareStory,
          onShareWhatsApp: handlers.onShareWhatsApp,
        ),
      ),
    ),
  );
}
