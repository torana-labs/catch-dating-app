import 'package:catch_host_app/organizer/edit/host_organizer_publication_state.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Which page field a change is for.
enum PageEditField { name, about, area, instagram, phone, email }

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
    required this.onWomenLed,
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
  final ValueChanged<bool> onWomenLed;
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
    final copy = catchFieldCopy(l10n);
    final draft = state.draft;
    final organizer = state.organizer;
    final busy = state.saving || state.mediaPending;
    final kind = HostOrganizerPublicationState.fromOrganizer(organizer).kind;
    final cities = _cityOptions(draft.city);
    final photos = state.photoUrls;
    final tiles = <Widget>[
      for (final (index, url) in photos.indexed)
        CatchSurface(
          key: ValueKey<String>('page-edit-photo-$index'),
          block: CatchSurfaceBlock.plain,
          semanticLabel: l10n.coreOrderedPhotoPickerActionPhotoOptions,
          onPress: busy || !state.canEditPage ? null : () => onPhoto(index),
          child: CatchNetworkImage(
            url,
            aspect: 1,
            corner: CatchNetworkImageSize.md,
            placeholder: _placeholders[index % _placeholders.length],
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
                  onPressed: state.mediaPending
                      ? null
                      : () => onRetryUpload(upload.id),
                ),
                CatchButton(
                  key: ValueKey<String>('page-edit-drop-${upload.id}'),
                  label: l10n.coreOrderedPhotoPickerActionRemove,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  onPressed: state.mediaPending
                      ? null
                      : () => onDropUpload(upload.id),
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
          onTap: busy || !state.canEditPage ? null : onAddPhotos,
        ),
      ),
    ];
    final revision = '${organizer.id}-${state.revision}';
    CatchField field(
      PageEditField id,
      String title,
      String value, {
      int? minLines,
      TextInputType? keyboardType,
      String? prefixText,
      String? placeholder,
    }) => CatchField.input(
      key: ValueKey<String>('page-edit-${id.name}-$revision'),
      copy: copy,
      title: title,
      contract: switch (id) {
        PageEditField.name =>
          CatchContractConstraints.updateOrganizerCallablePayloadFieldsName,
        PageEditField.about =>
          CatchContractConstraints
              .updateOrganizerCallablePayloadFieldsDescription,
        PageEditField.area =>
          CatchContractConstraints.updateOrganizerCallablePayloadFieldsArea,
        PageEditField.instagram =>
          CatchContractConstraints
              .updateOrganizerCallablePayloadFieldsInstagramHandle,
        PageEditField.phone =>
          CatchContractConstraints
              .updateOrganizerCallablePayloadFieldsPhoneNumber,
        PageEditField.email =>
          CatchContractConstraints.updateOrganizerCallablePayloadFieldsEmail,
      },
      initialValue: value,
      minLines: minLines,
      keyboardType: keyboardType,
      prefixText: prefixText,
      placeholder: placeholder,
      helperText: id == PageEditField.name && !state.isOwner
          ? l10n.hostOrganizerPageNameOwnerOnly(owner: state.ownerName)
          : null,
      inputMode: (id == PageEditField.name ? state.isOwner : state.canEditPage)
          ? CatchTextInputMode.editable
          : CatchTextInputMode.readOnly,
      errorText: id == PageEditField.email && !draft.emailValid
          ? l10n.hostsValidationEnterValidEmail
          : null,
      onChanged: (value) => onField(id, value),
    );
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        // The switch waits for the words a page needs; off always works.
        if (state.isOwner)
          CatchSection(
            children: [
              CatchIndexRow(
                title: l10n.hostOrganizerPageShow,
                subtitle: draft.listed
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
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: const ValueKey<String>('page-edit-listed'),
                    value: draft.listed,
                    semanticLabel: l10n.hostOrganizerPageShow,
                    contract: CatchContractConstraints
                        .updateOrganizerCallablePayloadFieldsPublicListingEnabled,
                    onChanged: busy || !state.canList ? null : onListed,
                  ),
                ),
                onTap: null,
              ),
            ],
          ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g16,
          align: CatchStackAlign.center,
          children: [
            CatchAvatar.system(
              key: const ValueKey<String>('page-edit-logo'),
              size: CatchAvatarSize.xl,
              name: draft.name,
              imageUrl: organizer.logoPhotoUrl,
              color: _avatarColor(draft.formats),
              variant: CatchAvatarVariant.square,
              editLabel: organizer.logoPhotoUrl == null
                  ? l10n.hostOrganizerPageAddLogo
                  : l10n.hostOrganizerPageChangeLogo,
              onEdit: busy || !state.canEditPage ? null : onLogo,
            ),
            Expanded(
              child: CatchText(
                state.logoPending
                    ? l10n.coreOrderedPhotoPickerStatusUploading
                    : organizer.logoPhotoUrl == null
                    ? l10n.hostOrganizerPageLogoAddNote
                    : l10n.hostOrganizerPageLogoNote,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.hostOrganizerPagePhotos,
              variant: CatchTextVariant.labelAction,
            ),
            for (var start = 0; start < tiles.length; start += 3)
              CatchStack.gridLine(
                gap: CatchStackGap.g8,
                children: [
                  ...tiles.skip(start).take(3),
                  for (var gap = tiles.length - start; gap < 3; gap += 1)
                    const CatchStack(children: []),
                ],
              ),
            CatchText(
              l10n.hostOrganizerPagePhotosNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        field(PageEditField.name, l10n.hostOrganizerPageName, draft.name),
        field(
          PageEditField.about,
          l10n.hostOrganizerPageAbout,
          draft.about,
          minLines: 4,
          placeholder: l10n.hostOrganizerPageAboutHint,
        ),
        field(
          PageEditField.area,
          l10n.hostOrganizerPageArea,
          draft.area,
          placeholder: l10n.hostOrganizerPageAreaHint,
        ),
        CatchFieldLanes.single(
          child: CatchField<String>.select(
            key: ValueKey<String>('page-edit-city-$revision'),
            copy: copy,
            title: l10n.hostsHostOrganizerProfileLabelCity,
            contract: CatchContractConstraints
                .updateOrganizerCallablePayloadFieldsLocation,
            values: [for (final (id, _) in cities) id],
            itemLabelBuilder: (id) =>
                cities.firstWhere((city) => city.$1 == id).$2,
            value: _cityId(draft.city),
            onChanged: state.canEditPage && !state.saving
                ? (city) {
                    if (city != null) onCity(city);
                  }
                : null,
          ),
        ),
        CatchFieldLanes.single(
          child: CatchField<OrganizerType>.select(
            key: ValueKey<String>('page-edit-type-$revision'),
            copy: copy,
            title: l10n.hostsOrganizerTypeLabel,
            contract: CatchContractConstraints
                .updateOrganizerCallablePayloadFieldsOrganizerType,
            contractValueBuilder: (type) => type.name,
            values: OrganizerType.values,
            itemLabelBuilder: (type) => organizerTypeLabel(l10n, type),
            value: draft.type,
            onChanged: state.isOwner && !state.saving
                ? (type) {
                    if (type != null) onType(type);
                  }
                : null,
          ),
        ),
        CatchStack(
          children: [
            CatchText(
              l10n.hostOrganizerPageFormats,
              variant: CatchTextVariant.labelAction,
            ),
            CatchStack(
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
                    onPressed: busy || !state.canEditFormats
                        ? null
                        : () => onFormat(format),
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('page-edit-women-led-row'),
              title: l10n.hostWomenLedTitle,
              subtitle: state.womenLedLocked
                  ? l10n.hostWomenLedLocked
                  : l10n.hostWomenLedPageNote,
              end: state.womenLedLocked
                  ? const CatchRowEnd.none()
                  : CatchRowEnd.control(
                      CatchToggleInput(
                        key: const ValueKey<String>('page-edit-women-led'),
                        value: draft.womenLed,
                        semanticLabel: l10n.hostWomenLedTitle,
                        contract: CatchContractConstraints
                            .updateOrganizerCallablePayloadFieldsWomenLed,
                        onChanged: busy || !state.canEditWomenLed
                            ? null
                            : onWomenLed,
                      ),
                    ),
              onTap: null,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerPageLinks,
          dividers: CatchSectionPlacement.none,
          children: [
            field(
              PageEditField.instagram,
              l10n.hostOrganizerPageInstagram,
              draft.instagram,
              prefixText: '@',
            ),
            field(
              PageEditField.phone,
              l10n.hostOrganizerPagePhone,
              draft.phone,
              keyboardType: TextInputType.phone,
            ),
            field(
              PageEditField.email,
              l10n.hostOrganizerPageEmail,
              draft.email,
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
      ],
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
