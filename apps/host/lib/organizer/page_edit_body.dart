import 'package:catch_host_app/organizer/edit/host_organizer_publication_state.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Which page field a change is for.
enum PageEditField { name, about, area, instagram, phone, email }

final _limits = <Object, CatchFieldLimits>{
  PageEditField.name:
      CatchContractConstraints.updateOrganizerCallablePayloadFieldsName.limits,
  PageEditField.about: CatchContractConstraints
      .updateOrganizerCallablePayloadFieldsDescription
      .limits,
  PageEditField.area:
      CatchContractConstraints.updateOrganizerCallablePayloadFieldsArea.limits,
  PageEditField.instagram: CatchContractConstraints
      .updateOrganizerCallablePayloadFieldsInstagramHandle
      .limits,
  PageEditField.email:
      CatchContractConstraints.updateOrganizerCallablePayloadFieldsEmail.limits,
};

/// The Edit page: whether guests can see it, the logo, the photos, the
/// fields, the kinds of night and the links. It holds no draft: every
/// change goes back to the screen, which keeps it until Save changes.
///
/// Only the owner sees the switch and changes the name and type; a host
/// changes the rest, as far as the owner lets them.
class OrganizerPageEditBody extends StatelessWidget {
  const OrganizerPageEditBody({
    super.key,
    required this.state,
    required this.onField,
    required this.onType,
    required this.onCity,
    required this.onFormat,
    required this.onListed,
    required this.onLogo,
    required this.onAddPhotos,
    required this.onPhoto,
    required this.onRetryUpload,
    required this.onDropUpload,
  });

  final OrganizerPageEditState state;
  final void Function(PageEditField field, String value) onField;
  final ValueChanged<OrganizerType> onType;

  /// The city, as its market id.
  final ValueChanged<String> onCity;
  final ValueChanged<CatchFormat> onFormat;
  final ValueChanged<bool> onListed;

  /// The logo was tapped, to change it or take it off.
  final VoidCallback onLogo;
  final VoidCallback onAddPhotos;

  /// The photo at this place on the page, to move or remove.
  final ValueChanged<int> onPhoto;

  /// Sends a failed upload again, by its id.
  final ValueChanged<String> onRetryUpload;

  /// Lets a failed upload go, by its id.
  final ValueChanged<String> onDropUpload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = state.draft;
    final organizer = state.organizer;
    // A second change would start from the page the first is still changing,
    // so a tap meanwhile does nothing; what is tapped keeps its look.
    void whenFree(VoidCallback change) {
      if (!state.saving && !state.mediaPending) change();
    }

    final kind = HostOrganizerPublicationState.fromOrganizer(organizer).kind;
    final photos = state.photoUrls;
    final tiles = <Widget>[
      for (final (index, url) in photos.indexed)
        CatchSurface(
          key: ValueKey<String>('page-edit-photo-$index'),
          block: CatchSurfaceBlock.plain,
          semanticLabel: l10n.coreOrderedPhotoPickerActionPhotoOptions,
          onPress: state.canEditPage
              ? () => whenFree(() => onPhoto(index))
              : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CatchNetworkImage(
                url,
                aspect: 1,
                corner: CatchNetworkImageSize.md,
                placeholder: _placeholders[index % _placeholders.length],
              ),
              if (index == state.photoPending) const CatchLoadingIndicator(),
            ],
          ),
        ),
      for (final upload in state.uploads)
        CatchSurface(
          key: ValueKey<String>('page-edit-upload-${upload.id}'),
          block: CatchSurfaceBlock.plain,
          child: CatchStack(
            gap: CatchStackGap.g8,
            align: CatchStackAlign.center,
            children: [
              CatchText(
                upload.failed
                    ? l10n.coreOrderedPhotoPickerStatusUploadFailed
                    : l10n.coreOrderedPhotoPickerStatusUploadingProgress(
                        percent: (upload.job.progress * 100).round(),
                      ),
                variant: CatchTextVariant.bodySmall,
                tone: upload.failed
                    ? CatchTextTone.danger
                    : CatchTextTone.secondary,
                align: TextAlign.center,
              ),
              if (upload.failed) ...[
                CatchButton(
                  key: ValueKey<String>('page-edit-retry-${upload.id}'),
                  label: l10n.coreOrderedPhotoPickerActionRetry,
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  onPressed: () => whenFree(() => onRetryUpload(upload.id)),
                ),
                CatchButton(
                  key: ValueKey<String>('page-edit-drop-${upload.id}'),
                  label: l10n.coreOrderedPhotoPickerActionRemove,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  onPressed: () => whenFree(() => onDropUpload(upload.id)),
                ),
              ] else
                CatchMeter(
                  value: (upload.job.progress * 100).round(),
                  label: l10n.coreOrderedPhotoPickerStatusUploading,
                ),
            ],
          ),
        ),
      // As tall as the photos beside it.
      AspectRatio(
        aspectRatio: CatchAspectRatio.square,
        child: CatchChoiceTile(
          key: const ValueKey<String>('page-edit-add-photo'),
          variant: CatchChoiceTileVariant.add,
          title: l10n.hostOrganizerPagePhotoAdd,
          contract: CatchContractConstraints
              .updateOrganizerCallablePayloadFieldsOrganizerPhotos,
          onTap: state.canEditPage ? () => whenFree(onAddPhotos) : null,
        ),
      ),
    ];
    ValueChanged<String>? typing(PageEditField field) =>
        state.canEditPage ? (value) => onField(field, value) : null;
    return CatchFormScope(
      limits: _limits,
      child: CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
          // The switch waits for the words a page needs; off always works.
          if (state.isOwner)
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey<String>('page-edit-listed'),
                  title: l10n.hostOrganizerPageShow,
                  support: draft.listed
                      ? l10n.hostOrganizerPageShowOn
                      : !state.canList
                      ? l10n.hostOrganizerPageShowBlocked
                      : switch (kind) {
                          // The app and the website out of step say which is which.
                          HostOrganizerPublicationKind.catchOnly =>
                            l10n.hostsHostOrganizerPublicationBodyCatchOnly,
                          HostOrganizerPublicationKind.websiteOnly =>
                            l10n.hostsHostOrganizerPublicationBodyWebsiteOnly,
                          HostOrganizerPublicationKind.private ||
                          HostOrganizerPublicationKind.everywhere =>
                            l10n.hostOrganizerPageShowOff,
                        },
                  value: draft.listed,
                  contract: CatchContractConstraints
                      .updateOrganizerCallablePayloadFieldsPublicListingEnabled,
                  onChanged: state.canList
                      ? (listed) => whenFree(() => onListed(listed))
                      : null,
                ),
              ],
            ),
          CatchControlField(
            label: l10n.hostOrganizerPageLogo,
            help: state.logoPending
                ? l10n.coreCatchFieldLabelSaving
                : l10n.hostOrganizerPageLogoNote,
            error: state.logoProblem,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: CatchAvatar.system(
                key: const ValueKey<String>('page-edit-logo'),
                size: CatchAvatarSize.xl,
                name: draft.name,
                imageUrl: organizer.logoPhotoUrl,
                color: _avatarColor(draft.formats),
                variant: CatchAvatarVariant.square,
                editLabel: organizer.logoPhotoUrl == null
                    ? l10n.hostOrganizerPageAddLogo
                    : l10n.hostOrganizerPageChangeLogo,
                onEdit: state.canEditPage ? () => whenFree(onLogo) : null,
              ),
            ),
          ),
          CatchControlField(
            label: l10n.hostOrganizerPagePhotos,
            help: l10n.hostOrganizerPagePhotosNote,
            error: state.mediaProblem,
            child: CatchStack(
              gap: CatchStackGap.g8,
              children: [
                for (var start = 0; start < tiles.length; start += 3)
                  CatchStack.gridLine(
                    gap: CatchStackGap.g8,
                    children: [
                      ...tiles.skip(start).take(3),
                      for (var gap = tiles.length - start; gap < 3; gap += 1)
                        const CatchStack(children: []),
                    ],
                  ),
              ],
            ),
          ),
          CatchTextField(
            key: const ValueKey<String>('page-edit-name'),
            field: PageEditField.name,
            label: l10n.hostOrganizerPageName,
            mode: CatchTextFieldMode.name,
            value: draft.name,
            help: state.isOwner
                ? null
                : l10n.hostOrganizerPageNameOwnerOnly(owner: state.ownerName),
            onChanged: state.isOwner ? typing(PageEditField.name) : null,
          ),
          if (!state.canEditPage)
            // All of it, however long: a locked box would cut it.
            CatchControlField(
              key: const ValueKey<String>('page-edit-about'),
              label: l10n.hostOrganizerPageAbout,
              child: CatchText(draft.about),
            )
          else
            CatchTextField.paragraph(
              key: const ValueKey<String>('page-edit-about'),
              field: PageEditField.about,
              label: l10n.hostOrganizerPageAbout,
              value: draft.about,
              example: l10n.hostOrganizerPageAboutHint,
              lines: 4,
              onChanged: typing(PageEditField.about),
            ),
          CatchTextField(
            key: const ValueKey<String>('page-edit-area'),
            field: PageEditField.area,
            label: l10n.hostOrganizerPageArea,
            mode: CatchTextFieldMode.name,
            value: draft.area,
            example: l10n.hostOrganizerPageAreaHint,
            onChanged: typing(PageEditField.area),
          ),
          CatchChoiceField<String>(
            key: const ValueKey<String>('page-edit-city'),
            label: l10n.hostsHostOrganizerProfileLabelCity,
            value: _cityId(draft.city),
            options: [
              for (final (id, name) in _cityOptions(draft.city))
                CatchSelectionMenuItem(value: id, label: name),
            ],
            onChanged: state.canEditPage
                ? (city) {
                    if (!state.saving) onCity(city!);
                  }
                : null,
          ),
          CatchChoiceField<OrganizerType>(
            key: const ValueKey<String>('page-edit-type'),
            label: l10n.hostsOrganizerTypeLabel,
            value: draft.type,
            options: [
              for (final type in OrganizerType.values)
                CatchSelectionMenuItem(
                  value: type,
                  label: organizerTypeLabel(l10n, type),
                ),
            ],
            onChanged: state.isOwner
                ? (type) {
                    if (!state.saving) onType(type!);
                  }
                : null,
          ),
          CatchControlField(
            label: l10n.hostOrganizerPageFormats,
            child: CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                for (final (format, _) in pageEditFormats)
                  CatchChip.choice(
                    key: ValueKey<String>('page-edit-format-${format.name}'),
                    label: switch (format) {
                      CatchFormat.games => l10n.hostOrganizerFormatGames,
                      CatchFormat.run => l10n.hostOrganizerFormatRun,
                      CatchFormat.dinner => l10n.hostOrganizerFormatDinner,
                      CatchFormat.courts => l10n.hostOrganizerFormatCourts,
                      CatchFormat.nightsOut =>
                        l10n.hostOrganizerFormatNightsOut,
                    },
                    selected: draft.formats.contains(format),
                    mode: CatchChipMode.multiple,
                    dot: format,
                    colourWhenSelected: true,
                    onPressed: state.canEditFormats
                        ? () => whenFree(() => onFormat(format))
                        : null,
                  ),
              ],
            ),
          ),
          CatchSection(
            title: l10n.hostOrganizerPageLinks,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchTextField(
                key: const ValueKey<String>('page-edit-instagram'),
                field: PageEditField.instagram,
                label: l10n.hostOrganizerPageInstagram,
                mode: CatchTextFieldMode.handle,
                value: draft.instagram,
                optional: true,
                onChanged: typing(PageEditField.instagram),
              ),
              WholePhoneField(
                key: const ValueKey<String>('page-edit-phone'),
                label: l10n.hostOrganizerPagePhone,
                dialCode: marketForCityName(draft.city).dialCode,
                phone: draft.phone,
                optional: true,
                onChanged: typing(PageEditField.phone),
              ),
              CatchTextField(
                key: const ValueKey<String>('page-edit-email'),
                field: PageEditField.email,
                label: l10n.hostOrganizerPageEmail,
                mode: CatchTextFieldMode.email,
                value: draft.email,
                optional: true,
                error: draft.emailValid
                    ? null
                    : l10n.hostsValidationEnterValidEmail,
                onChanged: typing(PageEditField.email),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The id [city] has in the list: older organizers hold its name.
  static String _cityId(String city) =>
      cityOptionByName(city)?.effectiveMarketId ?? city;

  /// The cities a host can pick, with the organizer own city kept even when
  /// it is not one of them.
  static List<(String, String)> _cityOptions(String current) => [
    for (final city in hostCityOptions) (city.effectiveMarketId, city.label),
    if (!hostCityOptions.any(
      (city) => city.effectiveMarketId == _cityId(current),
    ))
      (_cityId(current), cityLabel(current)),
  ];

  static const _placeholders = [
    CatchNetworkImageColor.games,
    CatchNetworkImageColor.dinner,
    CatchNetworkImageColor.run,
    CatchNetworkImageColor.courts,
    CatchNetworkImageColor.nightsOut,
  ];

  static CatchAvatarColor? _avatarColor(Set<CatchFormat> formats) =>
      switch (formats.firstOrNull) {
        CatchFormat.games => CatchAvatarColor.games,
        CatchFormat.run => CatchAvatarColor.run,
        CatchFormat.dinner => CatchAvatarColor.dinner,
        CatchFormat.courts => CatchAvatarColor.courts,
        CatchFormat.nightsOut => CatchAvatarColor.nightsOut,
        null => null,
      };
}

/// The label for an organizer type.
String organizerTypeLabel(AppLocalizations l10n, OrganizerType type) =>
    switch (type) {
      OrganizerType.club => l10n.hostsOrganizerTypeClub,
      OrganizerType.community => l10n.hostsOrganizerTypeCommunity,
      OrganizerType.individual => l10n.hostsOrganizerTypeIndividual,
      OrganizerType.eventProducer => l10n.hostsOrganizerTypeEventProducer,
      OrganizerType.venue => l10n.hostsOrganizerTypeVenue,
      OrganizerType.brand => l10n.hostsOrganizerTypeBrand,
    };
