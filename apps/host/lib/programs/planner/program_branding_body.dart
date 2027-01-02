import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How it looks (RbProgBranding): a preview of the guest page, the colour,
/// the cover photo, and the credit line with whether it shows.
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
    this.coverError,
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

  /// Why the photo picked last was not uploaded, over the button.
  final String? coverError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final credit = branding.creditLine;
    return CatchFormScope(
      limits: _limits,
      child: CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          if (error != null)
            CatchNotice.inline(
              tone: CatchNoticeTone.danger,
              icon: CatchIcons.error,
              body: error!,
            ),
          CatchSection(
            title: l10n.hostProgramBrandingPreview,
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
            children: [
              CatchChoiceField<ProgramBrandColor>(
                key: const ValueKey<String>('host-programme-branding-color'),
                label: l10n.hostProgramBrandingColour,
                value: branding.color,
                options: [
                  for (final color in ProgramBrandColor.values)
                    CatchSelectionMenuItem(
                      value: color,
                      label: hostProgramBrandColorLabel(l10n, color),
                      format: programBrandFormat(color),
                    ),
                ],
                onChanged: (color) =>
                    onChanged(branding.copyWith(color: color)),
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramBrandingCover,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchStack(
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
                  if (coverError case final error?)
                    CatchNotice.inline(
                      tone: CatchNoticeTone.danger,
                      body: error,
                    ),
                  CatchButton(
                    key: const ValueKey<String>(
                      'host-programme-branding-cover',
                    ),
                    label: l10n.hostProgramBrandingChangeCover,
                    variant: CatchButtonVariant.secondary,
                    leading: CatchIcon(CatchIcons.addPhoto),
                    fullWidth: true,
                    status: uploadingCover
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: uploadingCover ? null : onChangeCover,
                  ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramBrandingCredit,
            children: [
              CatchSettingRow(
                key: const ValueKey<String>('host-programme-branding-show'),
                title: l10n.hostProgramBrandingShowCredit,
                value: showCredit,
                onChanged: onShowCredit,
              ),
            ],
          ),
          CatchTextField(
            key: const ValueKey<String>('host-programme-branding-credit'),
            field: _BrandingField.credit,
            label: l10n.hostProgramBrandingShownAs,
            help: l10n.hostProgramBrandingShownAsHelp,
            mode: CatchTextFieldMode.name,
            value: credit ?? '',
            onChanged: (value) => onChanged(
              value.trim().isEmpty
                  ? branding.copyWith(clearCredit: true)
                  : branding.copyWith(creditLine: value),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BrandingField { credit }

final _limits = {
  _BrandingField.credit: CatchContractConstraints
      .updateOrganizerProgramCallablePayloadBrandingCreditLine
      .limits,
};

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
