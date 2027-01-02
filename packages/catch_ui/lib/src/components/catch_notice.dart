import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_failure_marker.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_notice_data.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/components/catch_settings_entry.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/foundations/catch_section_part.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

class CatchNotice extends StatelessWidget
    with CatchSettingsEntry
    implements CatchSectionPart {
  /// A short message over the page, such as "Link copied": white with a
  /// shadow, like everything that floats, and its tone in a round icon. The
  /// app shows these one at a time.
  const CatchNotice({
    super.key,
    required this.notice,
    required this.dismissLabel,
    this.onDismiss,
  }) : _inline = false,
       _actions = const [];

  /// A message in the page about what is around it: help, a warning, a
  /// result, or why a save failed. The icon comes first, in the tone's deep
  /// color, then an optional [title] and the [body].
  ///
  /// On the page or on a format's color it is a box in its tone. In a grey box
  /// it has none of its own: its icon alone carries the tone there, and it
  /// stands among the box's rows as one of them.
  ///
  /// [CatchNoticeTone.status] is the system's info tone, in indigo, and
  /// [CatchNoticeTone.neutral] the grey tile. The notice draws its [actions]
  /// itself, each as the button a row ends in, so they look the same under
  /// every message. One or two, the likeliest first.
  CatchNotice.inline({
    super.key,
    required String body,
    String? title,
    CatchNoticeTone tone = CatchNoticeTone.status,
    IconData? icon,
    List<CatchNoticeAction> actions = const [],
  }) : assert(actions.length <= 2, 'A notice takes one or two actions.'),
       notice = title == null
           ? CatchNoticeData(id: body, title: body, tone: tone, icon: icon)
           : CatchNoticeData(
               id: title,
               title: title,
               message: body,
               tone: tone,
               icon: icon,
             ),
       dismissLabel = '',
       onDismiss = null,
       // The public argument stays `actions`; the field is private.
       // ignore: prefer_initializing_formals
       _actions = actions,
       _inline = true;

  @override
  CatchSectionPartVariant get sectionRole => CatchSectionPartVariant.notice;

  final CatchNoticeData notice;
  final bool _inline;
  final List<CatchNoticeAction> _actions;

  /// A message over the page is short, so its title is a label: as tall as the
  /// sentence under it, and bold.
  static const CatchTextVariant _titleRole = CatchTextVariant.labelAction;
  static const EdgeInsets _floatingInset = EdgeInsets.all(CatchSpacing.s3);

  /// Caller-resolved accessibility copy for the optional dismiss control.
  final String dismissLabel;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    if (_inline) {
      return CatchFailureMarker(
        failed: _actions.any((action) => action.reloads),
        child: _inlineNotice(context),
      );
    }
    final person = notice.person;
    final message = notice.message;
    final actionLabel = notice.actionLabel;
    final onAction = notice.onAction;
    final action = actionLabel == null || onAction == null
        ? null
        : CatchButton.row(label: actionLabel, onPressed: onAction);
    final dismiss = onDismiss == null || notice.onOpen != null
        ? null
        : CatchIconAction(
            variant: CatchIconActionVariant.plain,
            size: CatchSpacing.s12,
            tooltip: dismissLabel,
            onPressed: onDismiss,
            child: Icon(
              CatchIcons.close,
              color: CatchTokens.of(context).ink2,
              size: CatchIconSize.md,
            ),
          );

    return Semantics(
      container: true,
      liveRegion: true,
      onDismiss: notice.onOpen != null ? onDismiss : null,
      label: [notice.title, ?message].join('. '),
      child: CatchSurface(
        block: CatchSurfaceBlock.floating,
        padding: CatchSurfacePadding.none,
        onPress: notice.onOpen == null
            ? null
            : () {
                onDismiss?.call();
                notice.onOpen!();
              },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tone = notice.tone.colors(
              CatchTokens.of(context),
              on: CatchRootScope.groundOf(context),
            );
            // The button stands at the end of the first line, or under the
            // words where that would break the title.
            final actionBelow =
                action != null &&
                CatchComponentLayout.noticeCopyInset +
                        CatchText.lineWidth(context, notice.title, _titleRole) +
                        CatchSpacing.s2 +
                        math.max(
                          CatchPlatformTokens.minimumInteractiveExtent,
                          CatchText.lineWidth(
                                context,
                                actionLabel!,
                                CatchTextVariant.labelAction,
                              ) +
                              CatchButtonTokens.rowPaddingX * 2,
                        ) +
                        (dismiss == null
                            ? 0
                            : CatchSpacing.s1 +
                                  CatchIconAction.targetExtentFor(
                                    CatchSpacing.s12,
                                  )) >
                    constraints.deflate(_floatingInset).maxWidth;
            final slack = actionBelow
                ? CatchButton.rowTargetSlackOf(context)
                : 0.0;
            return Padding(
              padding: _floatingInset - EdgeInsets.only(bottom: slack),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (person != null)
                        CatchAvatar(
                          size: CatchLayout.noticeIconExtent,
                          name: person.name,
                          imageUrl: person.imageUrl,
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: tone.fill,
                            borderRadius: BorderRadius.circular(
                              CatchRadius.pill,
                            ),
                          ),
                          child: SizedBox.square(
                            dimension: CatchLayout.noticeIconExtent,
                            child: Icon(
                              notice.icon,
                              color: tone.icon,
                              size: CatchIconSize.control,
                            ),
                          ),
                        ),
                      const SizedBox(width: CatchSpacing.s3),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CatchText(
                              notice.title,
                              variant: _titleRole,
                              tone: CatchTextTone.primary,
                            ),
                            if (message != null) ...[
                              const SizedBox(
                                height: CatchLayout.noticeTitleMessageGap,
                              ),
                              CatchText(
                                message,
                                variant: CatchTextVariant.bodySmall,
                                tone: CatchTextTone.secondary,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (action != null && !actionBelow) ...[
                        const SizedBox(width: CatchSpacing.s2),
                        action,
                      ],
                      if (dismiss != null) ...[
                        const SizedBox(width: CatchSpacing.s1),
                        dismiss,
                      ],
                    ],
                  ),
                  if (action != null && actionBelow)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: CatchComponentLayout.noticeCopyInset,
                        top: CatchSpacing.s3 - slack,
                      ),
                      child: action,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _inlineNotice(BuildContext context) {
    final t = CatchTokens.of(context);
    final ground = CatchRootScope.groundOf(context);
    final tone = notice.tone.colors(t, on: ground);
    final boxed = !CatchBoxScope.of(context) || ground == CatchGround.colour;
    final actions = _actions;
    // The clear part of a button's tap target counts as space around it.
    final slack = CatchButton.rowTargetSlackOf(context);
    final message = notice.message;
    final title = message == null ? null : notice.title;
    final body = message ?? notice.title;
    return Semantics(
      container: true,
      liveRegion: notice.tone == CatchNoticeTone.danger,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: boxed ? tone.fill : null,
          borderRadius: BorderRadius.circular(CatchRadius.md),
        ),
        child: Padding(
          padding: !boxed
              ? EdgeInsets.zero
              : EdgeInsets.fromLTRB(
                  CatchSpacing.s4,
                  CatchSpacing.s3,
                  CatchSpacing.s4,
                  actions.isEmpty ? CatchSpacing.s3 : CatchSpacing.s4 - slack,
                ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: t.ink),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: CatchSpacing.s3,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: CatchStroke.hairline),
                  child: Icon(
                    notice.icon,
                    size: CatchIconSize.control,
                    color: tone.icon,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (title != null) ...[
                        CatchText(title, variant: CatchTextVariant.titleRow),
                        const SizedBox(height: CatchSpacing.micro2),
                      ],
                      CatchText(body, variant: CatchTextVariant.bodySmall),
                      if (actions.isNotEmpty) ...[
                        SizedBox(height: CatchSpacing.s3 - slack),
                        CatchRootScope(
                          data: CatchRootScope.dataOn(
                            context,
                            boxed ? tone.ground : ground,
                          ),
                          child: Wrap(
                            spacing: CatchSpacing.s2,
                            // At large text a button fills its tap target.
                            runSpacing: math.max(
                              0,
                              CatchSpacing.s2 - slack * 2,
                            ),
                            children: [
                              for (final action in actions)
                                CatchButton.row(
                                  key: action.key,
                                  label: action.label,
                                  onPressed: action.onPressed,
                                  status: action.status,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
