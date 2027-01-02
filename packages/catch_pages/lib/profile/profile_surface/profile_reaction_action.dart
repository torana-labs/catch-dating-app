import 'dart:async';

import 'package:catch_connections/domain/swipe.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

typedef ProfileReactionCallback =
    FutureOr<void> Function(ProfileReactionTarget target, String? comment);

enum ProfileReactionActionVariant { surface, overlay }

class ProfileReactionAction extends StatelessWidget {
  const ProfileReactionAction({
    super.key,
    required this.target,
    required this.onReact,
    this.style = ProfileReactionActionVariant.surface,
    this.axis = Axis.horizontal,
    this.enabled = true,
    this.isPending = false,
  });

  final ProfileReactionTarget target;
  final ProfileReactionCallback onReact;
  final ProfileReactionActionVariant style;
  final Axis axis;
  final bool enabled;
  final bool isPending;

  @override
  Widget build(BuildContext context) {
    final actionsEnabled = enabled && !isPending;
    final children = [
      ProfileReactionButton(
        tooltip: context.l10n.swipesProfileReactionControlsTooltipLikeLabel(
          label: target.label,
        ),
        icon: CatchIcons.like,
        onPressed: actionsEnabled
            ? () => unawaited(Future.sync(() => onReact(target, null)))
            : null,
        style: style,
        isPending: isPending,
      ),
      ProfileReactionButton(
        tooltip: context.l10n
            .swipesProfileReactionControlsTooltipCommentOnLabel(
              label: target.label,
            ),
        icon: CatchIcons.chat,
        onPressed: actionsEnabled
            ? () => unawaited(_commentThenReact(context))
            : null,
        style: style,
        isPending: isPending,
      ),
    ];

    return CatchStack(
      direction: axis == Axis.horizontal
          ? CatchStackDirection.row
          : CatchStackDirection.column,
      align: CatchStackAlign.start,
      // Over a photo the controls sit in the top end corner.
      justify: style == ProfileReactionActionVariant.overlay
          ? CatchStackJustify.end
          : null,
      children: children,
    );
  }

  Future<void> _commentThenReact(BuildContext context) async {
    final comment = await showProfileReactionCommentSheet(
      context: context,
      target: target,
    );
    if (comment == null) return;
    await onReact(target, comment);
  }
}

Future<String?> showProfileReactionCommentSheet({
  required BuildContext context,
  required ProfileReactionTarget target,
}) {
  return showCatchBottomSheet<String>(
    context: context,
    builder: (_) => ProfileReactionCommentSheet(target: target),
  );
}

class ProfileReactionCommentSheet extends StatefulWidget {
  const ProfileReactionCommentSheet({
    super.key,
    required this.target,
    this.initialComment,
  });

  final ProfileReactionTarget target;
  final String? initialComment;

  @override
  State<ProfileReactionCommentSheet> createState() =>
      _ProfileReactionCommentSheetState();
}

class _ProfileReactionCommentSheetState
    extends State<ProfileReactionCommentSheet> {
  late String _text = widget.initialComment ?? '';

  String get _comment => _text.trim();
  bool get _canSend => _comment.isNotEmpty;

  void _submit() {
    if (!_canSend) return;
    Navigator.of(context).pop(_comment);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          CatchText(
            widget.target.preview,
            tone: CatchTextTone.secondary,
            maxLines: 3,
          ),
          CatchTextField.paragraph(
            field: _ReactionField.comment,
            label: l10n.swipesProfileReactionControlsTitleComment,
            example: l10n
                .swipesProfileReactionControlsPlaceholderWriteSomethingSpecific,
            value: _text,
            autofocus: true,
            onChanged: (text) => setState(() => _text = text),
          ),
        ],
        title: l10n.swipesProfileReactionControlsTitleStartWithLabel(
          label: widget.target.label,
        ),
        subtitle: l10n.swipesProfileReactionControlsSubtitleSendACommentWith,
        primary: CatchDockAction(
          label: l10n.swipesProfileReactionControlsLabelSendLike,
          icon: CatchIcons.like,
          onPressed: _canSend ? _submit : null,
        ),
        secondary: CatchDockAction(
          label: l10n.swipesProfileReactionControlsLabelCancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

enum _ReactionField { comment }

final _limits = {
  _ReactionField.comment: CatchContractConstraints
      .createProfileDecisionClientWriteDataComment
      .limits
      .needed,
};

class ProfileReactionButton extends StatelessWidget {
  const ProfileReactionButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    required this.style,
    this.isPending = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final ProfileReactionActionVariant style;
  final bool isPending;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isPending;
    return CatchIconAction.icon(
      icon: icon,
      tooltip: tooltip,
      variant: style == ProfileReactionActionVariant.overlay
          ? CatchIconActionVariant.float
          : CatchIconActionVariant.bordered,
      status: isEnabled
          ? CatchIconActionStatus.enabled
          : CatchIconActionStatus.disabled,
      onPressed: isEnabled ? onPressed : null,
    );
  }
}
