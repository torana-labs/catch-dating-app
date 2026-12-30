import 'dart:async';

import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CelebrationDetail {
  const CelebrationDetail({
    required this.label,
    required this.value,
    this.icon,
  });

  final String label;
  final String value;
  final IconData? icon;
}

class CelebrationAction {
  const CelebrationAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = CatchButtonVariant.primary,
  });

  final Key? key;
  final String label;
  final VoidCallback onPressed;

  /// A role from `CatchIcons` for the dock button.
  final IconData? icon;
  final CatchButtonVariant variant;
}

class CelebrationScreen extends ConsumerStatefulWidget {
  const CelebrationScreen({
    super.key,
    required this.kind,
    required this.title,
    required this.message,
    required this.primaryAction,
    this.eyebrow,
    this._icon,
    this.visual,
    this.details = const [],
    this.note,
    this.supplementalChildren = const [],
    this.secondaryAction,
    this.onClose,
    this.showCloseButton,
    this.playEffects = true,
  });

  final CelebrationMomentKind kind;
  final String? eyebrow;
  final String title;
  final String message;
  final IconData? _icon;
  final Widget? visual;
  final List<CelebrationDetail> details;
  final String? note;
  final List<Widget> supplementalChildren;
  final CelebrationAction primaryAction;
  final CelebrationAction? secondaryAction;
  final VoidCallback? onClose;
  final bool? showCloseButton;
  final bool playEffects;

  IconData get icon => _icon ?? CatchIcons.check;

  @override
  ConsumerState<CelebrationScreen> createState() =>
      _CatchCelebrationScreenState();
}

class _CatchCelebrationScreenState extends ConsumerState<CelebrationScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.playEffects) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(celebrationEffectsControllerProvider).play(widget.kind),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final onClose = widget.onClose;
    final showClose =
        (widget.showCloseButton ?? onClose != null) && onClose != null;
    final secondary = widget.secondaryAction;
    final note = widget.note;
    final eyebrow = widget.eyebrow;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('celebration-moment'),
        topBar: showClose
            ? CatchTopBar(
                variant: CatchTopBarVariant.moment,
                back: CatchTopBarBack(close: true, onPressed: onClose),
              )
            : null,
        dock: CatchDock(
          secondary: secondary == null ? null : _dockAction(secondary),
          primary: _dockAction(widget.primaryAction),
        ),
        body: CatchPageBody.screen(
          lane: CatchPageBodySize.reading,
          children: [
            widget.visual ?? CelebrationIcon(icon: widget.icon),
            CatchStack(
              gap: CatchStackGap.g2,
              children: [
                if (eyebrow != null)
                  CatchText(
                    eyebrow,
                    variant: CatchTextVariant.labelKicker,
                    tone: CatchTextTone.secondary,
                  ),
                CatchText(widget.title, variant: CatchTextVariant.pageTitle),
                CatchText(
                  widget.message,
                  variant: CatchTextVariant.bodyLead,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
            if (widget.details.isNotEmpty)
              CelebrationDetailsCard(details: widget.details),
            if (note != null) CelebrationNotice(note: note),
            ...widget.supplementalChildren,
          ],
        ),
      ),
    );
  }
}

CatchDockAction _dockAction(CelebrationAction action) => CatchDockAction(
  key: action.key,
  label: action.label,
  onPressed: action.onPressed,
  icon: action.icon,
);

/// The moment's mark: the moment's icon on an empty-state tile.
class CelebrationIcon extends StatelessWidget {
  const CelebrationIcon({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CatchIconTile.empty(
        icon: icon,
        variant: CatchIconTileVariant.bubble,
      ),
    );
  }
}

/// What the moment confirms, one system row per fact.
class CelebrationDetailsCard extends StatelessWidget {
  const CelebrationDetailsCard({super.key, required this.details});

  final List<CelebrationDetail> details;

  @override
  Widget build(BuildContext context) {
    final filled = CatchFilled.of(details);
    if (filled == null) return const SizedBox.shrink();
    return CatchSection(
      dividers: CatchSectionPlacement.all,
      children: [
        for (final detail in filled)
          CatchIndexRow(
            title: detail.value,
            subtitle: detail.label,
            icon: detail.icon,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

/// A tip under the moment.
class CelebrationNotice extends StatelessWidget {
  const CelebrationNotice({super.key, required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    return CatchNotice.inline(body: note, icon: CatchIcons.instant);
  }
}
