import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// How it looks (RbProgBranding): the credit line, the colour, the cover
/// photo, a preview of the guest page and whether the credit shows.
class HostProgramBrandingBody extends StatelessWidget {
  const HostProgramBrandingBody({
    super.key,
    required this.program,
    required this.branding,
    required this.showCredit,
    required this.onChanged,
    required this.onShowCredit,
    required this.onChangeCover,
    this.coverUrl,
    this.uploadingCover = false,
    this.error,
  });

  final OrganizerProgramSettings program;
  final ProgramBranding branding;
  final bool showCredit;
  final ValueChanged<ProgramBranding> onChanged;
  final ValueChanged<bool> onShowCredit;

  /// Picks and uploads a new cover photo.
  final VoidCallback onChangeCover;

  /// The saved cover, signed for a few minutes; null before one is saved
  /// or while a new one waits to be saved.
  final String? coverUrl;
  final bool uploadingCover;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final credit = branding.creditLine;
    return CatchPageBody.screen(
      children: [
        if (error != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error!,
          ),
        CatchFieldLanes.single(
          child: CatchField.input(
            key: const ValueKey<String>('host-programme-branding-credit'),
            copy: catchFieldCopy(l10n),
            title: l10n.hostProgramBrandingShownAs,
            helperText: l10n.hostProgramBrandingShownAsHelp,
            contract: CatchContractConstraints
                .updateOrganizerProgramCallablePayloadBrandingCreditLine,
            initialValue: credit ?? '',
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            onChanged: (value) => onChanged(
              value.trim().isEmpty
                  ? branding.copyWith(clearCredit: true)
                  : branding.copyWith(creditLine: value.trim()),
            ),
          ),
        ),
        CatchSection(
          title: l10n.hostProgramBrandingColour,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              gap: CatchStackGap.g8,
              align: CatchStackAlign.stretch,
              children: [
                for (var i = 0; i < ProgramBrandColor.values.length; i += 2)
                  CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g8,
                    equal: true,
                    children: [
                      for (final color
                          in ProgramBrandColor.values.skip(i).take(2))
                        CatchChoiceTile(
                          key: ValueKey<String>(
                            'host-programme-branding-${color.name}',
                          ),
                          variant: CatchChoiceTileVariant.tile,
                          contractExemption:
                              'A colour of the program branding.',
                          title: hostProgramBrandColorLabel(l10n, color),
                          format: programBrandFormat(color),
                          // The tile takes its color once picked; the dot shows it before.
                          trailing: CatchMarker(
                            size: CatchMarkerSize.lg,
                            tone: CatchMarkerTone.format,
                            format: programBrandFormat(color),
                          ),
                          selected: branding.color == color,
                          onTap: () =>
                              onChanged(branding.copyWith(color: color)),
                        ),
                      // An empty share keeps a last tile alone at its width.
                      if (i + 1 >= ProgramBrandColor.values.length)
                        const SizedBox.shrink(),
                    ],
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramBrandingCover,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchNetworkImage(
              coverUrl ?? '',
              aspect: 16 / 9,
              corner: CatchNetworkImageSize.lg,
              placeholder: CatchNetworkImageColor.tile,
              semanticLabel: branding.coverImagePath == null
                  ? l10n.hostProgramBrandingNoCover
                  : l10n.hostProgramBrandingHasCover,
            ),
            CatchButton(
              key: const ValueKey<String>('host-programme-branding-cover'),
              label: l10n.hostProgramBrandingChangeCover,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.sm,
              leading: CatchIcon(CatchIcons.addPhoto),
              status: uploadingCover
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: uploadingCover ? null : onChangeCover,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramBrandingPreview,
          note: l10n.hostProgramBrandingPreviewNote,
          dividers: CatchSectionPlacement.none,
          children: [
            // What guests see, in the guests' voice.
            CatchRootScope(
              data: CatchRootScope.of(
                context,
              ).copyWith(register: CatchRegister.app),
              child: CatchSurface(
                block: CatchSurfaceBlock.spotlight,
                color: programBrandSurface(branding.color),
                child: CatchStack(
                  children: [
                    CatchText(
                      l10n.hostProgramBrandingPreviewKicker,
                      variant: CatchTextVariant.labelKicker,
                    ),
                    CatchText(
                      program.title,
                      variant: CatchTextVariant.displayLg,
                    ),
                    if (showCredit && credit != null)
                      CatchText(
                        l10n.hostProgramBrandingBy(name: credit),
                        variant: CatchTextVariant.bodySmall,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramBrandingCredit,
          children: [
            CatchIndexRow(
              title: l10n.hostProgramBrandingShowCredit,
              onTap: null,
              density: CatchIndexRowSize.roomy,
              end: CatchRowEnd.control(
                CatchToggleInput(
                  key: const ValueKey<String>('host-programme-branding-show'),
                  value: showCredit,
                  semanticLabel: l10n.hostProgramBrandingShowCredit,
                  contractExemption:
                      'Controls presence of the optional branding.creditLine string; it is not a persisted boolean.',
                  onChanged: onShowCredit,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// What [color] looks like. Three stored words name another color than the one
/// drawn; guests already have pages in those colors, so the names follow them.
String hostProgramBrandColorLabel(
  AppLocalizations l10n,
  ProgramBrandColor color,
) => switch (color) {
  ProgramBrandColor.rani => l10n.hostProgramBrandingRani,
  ProgramBrandColor.marigold => l10n.hostProgramBrandingRose,
  ProgramBrandColor.mehendi => l10n.hostProgramBrandingMehendi,
  ProgramBrandColor.rose => l10n.hostProgramBrandingHaldi,
  ProgramBrandColor.haldi => l10n.hostProgramBrandingMarigold,
};
