import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// An invitation that is gone, or that belongs to someone else.
class CrossPathsInvitationUnavailableState extends StatelessWidget {
  const CrossPathsInvitationUnavailableState({super.key});

  @override
  Widget build(BuildContext context) => CatchErrorState(
    title: context.l10n.crossPathsInvitationScreenUnavailableTitle,
    message: context.l10n.crossPathsInvitationScreenUnavailableBody,
    actions: const [CatchErrorBackButton()],
  );
}
