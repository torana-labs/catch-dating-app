import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../../preview_layout_contracts.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchAvatar,
  path: '[Core primitives]/People',
)
Widget catchPersonAvatarContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchAvatar',
    contractId: 'catch.person_avatar',
    states: const [
      'photo',
      'fallback-initials',
      'ring',
      'status-dot',
      'obscured',
      'square',
      'count',
      'monogram',
      'monogram-display',
      'editable',
    ],
    children: [
      const WidgetbookContractStateCard(
        label: 'photo',
        child: CatchAvatar(
          size: 56,
          name: 'Aanya Rao',
          imageUrl: 'https://example.invalid/avatar-aanya.jpg',
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'fallback-initials',
        child: CatchAvatar(size: 56, name: 'Dev Malhotra'),
      ),
      WidgetbookContractStateCard(
        label: 'ring',
        child: CatchAvatar(
          size: 64,
          name: 'Mira Shah',
          borderWidth: CatchStroke.avatarRing,
          borderColor: t.primary,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'status-dot',
        child: CatchAvatar(
          size: 56,
          name: 'Noor Khan',
          status: CatchAvatarStatus.online,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'obscured',
        child: CatchAvatar(size: 56, name: 'Private guest', obscured: true),
      ),
      const WidgetbookContractStateCard(
        label: 'square',
        child: CatchAvatar(
          size: 56,
          name: 'Host team',
          variant: CatchAvatarVariant.square,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'count',
        child: CatchAvatar.count(
          countLabelBuilder: ((count) => '+$count'),
          size: 48,
          count: 19,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'monogram',
        child: CatchAvatar.monogram(
          size: 36,
          name: 'Riya S.',
          ground: CatchBandGround.pink,
        ),
      ),
      const WidgetbookContractStateCard(
        label: 'monogram-display',
        child: CatchAvatar.monogram(
          size: 88,
          name: 'Driftwood Bay Runners',
          initials: 'DB',
          ground: CatchBandGround.coral,
          borderWidth: WidgetbookPreviewLayout.displayAvatarBorderWidth,
          borderColor: CatchTokens.editorialWhite,
        ),
      ),
      WidgetbookContractStateCard(
        label: 'editable',
        child: CatchAvatar.system(
          size: CatchAvatarSize.xl,
          name: 'Host team',
          variant: CatchAvatarVariant.square,
          editLabel: 'Change logo',
          onEdit: () {},
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchAvatarViewport,
  path: '[Core primitives]/People',
)
Widget catchPersonAvatarShellContractStates(BuildContext context) {
  final t = CatchTokens.of(context);

  return WidgetbookContractFrame(
    title: 'CatchAvatarViewport',
    contractId: 'catch.person_avatar.shell',
    states: const [
      'circle',
      'square',
      'label-fit',
      'obscured-circle',
      'obscured-square',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'circle',
        child: CatchAvatarViewport(
          size: 56,
          child: ColoredBox(color: t.primarySoft),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'square',
        child: CatchAvatarViewport(
          size: 56,
          variant: CatchAvatarVariant.square,
          child: ColoredBox(color: t.raised),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'label-fit',
        child: CatchAvatarViewport.label(
          size: WidgetbookPreviewLayout.avatarPreviewExtent,
          child: Text(
            '+199',
            style: CatchTextStyles.avatarCount(
              context,
              size:
                  WidgetbookPreviewLayout.avatarPreviewExtent *
                  CatchLayout.avatarCountFontScale,
              color: t.ink2,
            ),
          ),
        ),
      ),
      for (final variant in CatchAvatarVariant.values)
        WidgetbookContractStateCard(
          label: 'obscured-${variant.name}',
          child: CatchAvatarViewport.obscured(
            size: 56,
            variant: variant,
            child: const CatchAvatarInitialsSurface(
              name: 'Private guest',
              size: 56,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchAvatarInitialsSurface,
  path: '[Core primitives]/People',
)
Widget catchAvatarInitialsSurfaceContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchAvatarInitialsSurface',
    contractId: 'catch.person_avatar.initials',
    states: const ['derived', 'explicit', 'empty'],
    children: [
      WidgetbookContractStateCard(
        label: 'derived',
        child: SizedBox.square(
          dimension: WidgetbookPreviewLayout.avatarPreviewExtent,
          child: CatchAvatarInitialsSurface(name: 'Aanya Rao', size: 56),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'explicit',
        child: SizedBox.square(
          dimension: WidgetbookPreviewLayout.avatarPreviewExtent,
          child: CatchAvatarInitialsSurface(
            name: 'Host team',
            initials: 'HT',
            size: 56,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'empty',
        child: SizedBox.square(
          dimension: WidgetbookPreviewLayout.avatarPreviewExtent,
          child: CatchAvatarInitialsSurface(name: '', size: 56),
        ),
      ),
    ],
  );
}
