import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// An invitation that is gone, or that belongs to someone else.
class CrossPathsInvitationUnavailableState extends StatelessWidget {
  const CrossPathsInvitationUnavailableState({super.key});

  @override
  Widget build(BuildContext context) => CatchPageBody.screen(
    body: CatchEmptyState.because(
      CatchEmptyReason.gone(
        title: context.l10n.crossPathsInvitationScreenUnavailableTitle,
        message: context.l10n.crossPathsInvitationScreenUnavailableBody,
        back: CatchEmptyAction(
          label: context.l10n.emptySomeonesProfileGoneAction,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      icon: CatchIcons.event,
    ),
    children: const [],
  );
}
