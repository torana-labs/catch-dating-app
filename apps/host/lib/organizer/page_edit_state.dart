import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

/// The five kinds of night the page offers, in board order, each with the
/// activity a newly picked kind adds to the organizer's defaults.
const pageEditFormats = <(CatchFormat, ActivityKind)>[
  (CatchFormat.games, ActivityKind.pubQuiz),
  (CatchFormat.run, ActivityKind.socialRun),
  (CatchFormat.dinner, ActivityKind.dinner),
  (CatchFormat.courts, ActivityKind.pickleball),
  (CatchFormat.nightsOut, ActivityKind.barCrawl),
];

/// The page fields as typed, before Save changes sends them.
@immutable
class PageEditDraft {
  const PageEditDraft({
    required this.name,
    required this.type,
    required this.city,
    required this.about,
    required this.area,
    required this.instagram,
    required this.phone,
    required this.email,
    required this.formats,
    required this.womenLed,
    required this.listed,
  });

  /// The draft as the organizer stands.
  factory PageEditDraft.of(Organizer organizer) => PageEditDraft(
    name: organizer.name,
    type: organizer.organizerType,
    city: organizer.location,
    about: organizer.description,
    area: organizer.area,
    instagram: (organizer.instagramHandle ?? '').replaceFirst(RegExp('^@'), ''),
    phone: organizer.phoneNumber ?? '',
    email: organizer.email ?? '',
    formats: pageEditFormatsOf(organizer),
    womenLed: pageEditWomenLed(organizer),
    listed: pageEditListed(organizer),
  );

  final String name;

  /// What kind of organizer this is: a club, a venue, a brand and so on.
  final OrganizerType type;

  /// The city the organizer runs in, as its market id.
  final String city;
  final String about;
  final String area;
  final String instagram;
  final String phone;
  final String email;
  final Set<CatchFormat> formats;

  /// The organizer says women lead or host its events.
  final bool womenLed;

  /// Shown in Catch and on the website.
  final bool listed;

  PageEditDraft copyWith({
    String? name,
    OrganizerType? type,
    String? city,
    String? about,
    String? area,
    String? instagram,
    String? phone,
    String? email,
    Set<CatchFormat>? formats,
    bool? womenLed,
    bool? listed,
  }) => PageEditDraft(
    name: name ?? this.name,
    type: type ?? this.type,
    city: city ?? this.city,
    about: about ?? this.about,
    area: area ?? this.area,
    instagram: instagram ?? this.instagram,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    formats: formats ?? this.formats,
    womenLed: womenLed ?? this.womenLed,
    listed: listed ?? this.listed,
  );

  Map<String, Object?> _fields() => {
    'name': name,
    'type': type.name,
    'city': city,
    'about': about,
    'area': area,
    'instagram': instagram,
    'phone': phone,
    'email': email,
    'formats': [for (final format in formats) format.name]..sort(),
    'womenLed': womenLed,
    'listed': listed,
  };

  /// What this draft changes against [was], to keep on the phone. Only that:
  /// a field left alone follows the page, whoever changes it next.
  Map<String, Object?> changedFrom(PageEditDraft was) {
    final before = was._fields();
    return {
      for (final MapEntry(:key, :value) in _fields().entries)
        if ('$value' != '${before[key]}') key: value,
    };
  }

  /// This draft with the changes [changedFrom] kept.
  PageEditDraft withChanges(Map<String, Object?> kept) {
    String? text(String field) => switch (kept[field]) {
      final String value => value,
      _ => null,
    };
    final formats = switch (kept['formats']) {
      final List<Object?> names => {
        for (final format in CatchFormat.values)
          if (names.contains(format.name)) format,
      },
      _ => const <CatchFormat>{},
    };
    return copyWith(
      name: text('name'),
      type: OrganizerType.values.asNameMap()[text('type')],
      city: text('city'),
      about: text('about'),
      area: text('area'),
      instagram: text('instagram'),
      phone: text('phone'),
      email: text('email'),
      formats: formats.isEmpty ? null : formats,
      womenLed: kept['womenLed'] is bool ? kept['womenLed']! as bool : null,
      listed: kept['listed'] is bool ? kept['listed']! as bool : null,
    );
  }

  /// Picks or drops [format]; the last kind cannot be dropped.
  PageEditDraft toggle(CatchFormat format) {
    final next = {...formats};
    if (!next.remove(format)) next.add(format);
    return next.isEmpty ? this : copyWith(formats: next);
  }

  /// The name is required, and an email, when given, has to look like one.
  bool get valid => name.trim().isNotEmpty && emailValid;

  /// The words the server asks for before a page can be shown.
  bool get readyToShow =>
      ![name, about, city, area].any((words) => words.trim().isEmpty);

  /// Whether the email is empty or shaped like an address.
  bool get emailValid {
    final value = email.trim();
    return value.isEmpty ||
        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }

  /// The update for what changed against [organizer]; empty when nothing did.
  /// The listing switch is sent only for an owner.
  UpdateOrganizerPatch patchFor(Organizer organizer, {required bool isOwner}) {
    final was = PageEditDraft.of(organizer);
    String? changed(String now, String before) =>
        now.trim() == before.trim() ? null : now.trim();
    Object? optional(String now, String before) {
      final value = changed(now, before);
      if (value == null) return _unset;
      return value.isEmpty ? null : value;
    }

    final instagram = optional(
      this.instagram.trim().replaceFirst(RegExp('^@'), ''),
      was.instagram,
    );
    final phone = optional(this.phone, was.phone);
    final email = optional(this.email, was.email);
    return UpdateOrganizerPatch.raw({
      'name': ?changed(name, was.name),
      if (type != was.type) 'organizerType': type.name,
      'location': ?changed(city, was.city),
      'description': ?changed(about, was.about),
      'area': ?changed(area, was.area),
      if (!identical(instagram, _unset)) 'instagramHandle': instagram,
      if (!identical(phone, _unset)) 'phoneNumber': phone,
      if (!identical(email, _unset)) 'email': email,
      if (!setEquals(formats, was.formats))
        'hostDefaults': pageEditDefaults(organizer, formats).toJson(),
      if (womenLed != was.womenLed) 'womenLed': womenLed,
      if (isOwner && listed != was.listed) 'publicListingEnabled': listed,
    });
  }

  /// Whether the words go in a save of their own before the switch: the
  /// server shows a page only once its words are already saved.
  bool savesWordsFirst(Organizer organizer) {
    final was = PageEditDraft.of(organizer);
    return listed && !was.listed && !was.readyToShow;
  }

  @override
  bool operator ==(Object other) =>
      other is PageEditDraft &&
      other.name == name &&
      other.type == type &&
      other.city == city &&
      other.about == about &&
      other.area == area &&
      other.instagram == instagram &&
      other.phone == phone &&
      other.email == email &&
      setEquals(other.formats, formats) &&
      other.womenLed == womenLed &&
      other.listed == listed;

  @override
  int get hashCode => Object.hash(
    name,
    type,
    city,
    about,
    area,
    instagram,
    phone,
    email,
    Object.hashAllUnordered(formats),
    womenLed,
    listed,
  );
}

const Object _unset = Object();

/// The kinds of night the organizer runs, from its activity defaults.
Set<CatchFormat> pageEditFormatsOf(Organizer organizer) => {
  for (final kind in organizer.hostDefaults.effectiveSupportedActivityKinds)
    catchFormatForActivity(kind),
};

/// Whether the organizer says its events are women-led. An admin's lock turns
/// the label off whatever was said before.
bool pageEditWomenLed(Organizer organizer) =>
    organizer.womenLed?.value == true && !pageEditWomenLedLocked(organizer);

/// An admin turned the women-led label off, and only an admin can bring it
/// back.
bool pageEditWomenLedLocked(Organizer organizer) =>
    organizer.womenLed?.lockedByAdmin ?? false;

/// Whether the page shows in Catch and on the website, the pair the
/// listing switch turns on and off together.
bool pageEditListed(Organizer organizer) =>
    organizer.isPubliclyBrowseable &&
    (organizer.publicPage?.isPublicWebsiteEnabled ?? false);

/// The organizer's defaults with [formats] as its kinds of night: it keeps
/// every activity whose kind is still picked, adds one for each newly
/// picked kind, and moves the main activity when its kind was dropped.
@visibleForTesting
OrganizerHostDefaults pageEditDefaults(
  Organizer organizer,
  Set<CatchFormat> formats,
) {
  final defaults = organizer.hostDefaults;
  final kept = [
    for (final kind in defaults.effectiveSupportedActivityKinds)
      if (formats.contains(catchFormatForActivity(kind))) kind,
  ];
  final added = [
    for (final (format, kind) in pageEditFormats)
      if (formats.contains(format) &&
          !kept.any((existing) => catchFormatForActivity(existing) == format))
        kind,
  ];
  final supported = [...kept, ...added];
  final primary = supported.contains(defaults.primaryActivityKind)
      ? defaults.primaryActivityKind
      : supported.first;
  return defaults.copyWith(
    primaryActivityKind: primary,
    supportedActivityKinds: [
      for (final kind in supported)
        if (kind != primary) kind,
    ],
  );
}

/// The page fields and media as the Your page body shows them.
@immutable
class OrganizerPageEditState {
  const OrganizerPageEditState({
    required this.organizer,
    required this.draft,
    required this.revision,
    this.isOwner = false,
    this.can = OrganizerPermission.beforePermissions,
    this.ownerName = '',
    this.saving = false,
    this.mediaPending = false,
    this.logoPending = false,
    this.pageLink,
    this.uploads = const <PageEditUpload>[],
  });

  final Organizer organizer;
  final PageEditDraft draft;

  /// Bumped on Discard and on a new organizer, so the fields start again
  /// from the draft.
  final int revision;
  final bool isOwner;

  /// What a host may do here; the owner may do everything.
  final Set<OrganizerPermission> can;

  /// Who a host asks to change what only the owner changes.
  final String ownerName;
  final bool saving;

  /// A logo or photo is uploading.
  final bool mediaPending;

  /// The logo is what is uploading.
  final bool logoPending;

  /// The page address for the top bar, without its scheme.
  final String? pageLink;

  /// Photos picked but not yet on the page: uploading, or failed and
  /// waiting for Retry.
  final List<PageEditUpload> uploads;

  /// The page's words, links, logo and photos.
  bool get canEditPage => isOwner || can.contains(OrganizerPermission.page);

  /// The kinds of night, which new events start from.
  bool get canEditFormats =>
      isOwner || can.contains(OrganizerPermission.events);

  /// Whether women lead the events: for the page's hosts and the events'.
  bool get canEditWomenLed => canEditPage || canEditFormats;

  bool get womenLedLocked => pageEditWomenLedLocked(organizer);

  /// Whether the page may be shown: turning it off always works.
  bool get canList => draft.listed || draft.readyToShow;

  bool get dirty => draft != PageEditDraft.of(organizer);

  List<String> get photoUrls => [
    for (final photo in [
      ...organizer.organizerPhotos,
    ]..sort((a, b) => a.position.compareTo(b.position)))
      photo.url,
  ];
}

/// One picked photo on its way to the page.
@immutable
class PageEditUpload {
  const PageEditUpload({required this.id, required this.job});

  final String id;
  final ImageUploadJobState job;

  bool get failed => job.canRetry;
}

/// The guest [page] as it would read once [draft] is saved.
///
/// It changes only what a save changes there, by the rules the server builds
/// the page with. A page can carry words of its own from the public listing
/// it began as, such as its summary or what it is called; those stay, since
/// the organizer's fields do not reach guests while they are set.
OrganizerPage pageEditPreview(
  OrganizerPage page, {
  required Organizer organizer,
  required PageEditDraft draft,
  required String Function(String marketId) cityLabel,
  required String Function(OrganizerType type) typeLabel,
}) {
  final was = PageEditDraft.of(organizer);
  final name = draft.name.trim();
  final cityChanged = draft.city != was.city;
  final city = cityChanged ? cityLabel(draft.city) : page.city;
  final area = draft.area.trim();
  final handle = draft.instagram.trim().replaceFirst('@', '').toLowerCase();
  final ownDescription = page.description.trim() == was.about.trim();
  final ownCategory =
      organizer.publicCategoryLabel == null &&
      page.category == typeLabel(was.type);
  return page.withWords(
    name: name.isEmpty ? page.name : name,
    description: ownDescription ? draft.about.trim() : page.description,
    city: city,
    area: !cityChanged && area == was.area.trim()
        ? page.area
        // The city stands alone when the area only repeats it.
        : area.isEmpty || area.toLowerCase() == city.toLowerCase()
        ? null
        : area,
    category: ownCategory ? typeLabel(draft.type) : page.category,
    // An unclaimed page never shows a handle.
    instagramHandle: draft.instagram == was.instagram || !page.isClaimed
        ? page.instagramHandle
        : RegExp(r'^[a-z0-9._]{1,30}$').hasMatch(handle)
        ? handle
        : null,
    womenLed: draft.womenLed == was.womenLed ? page.womenLed : draft.womenLed,
  );
}

/// [organizer] with the phone and email as typed, which the page shows beside
/// its record.
Organizer pageEditPreviewOrganizer(Organizer organizer, PageEditDraft draft) {
  String? typed(String value) => value.trim().isEmpty ? null : value.trim();
  return organizer.copyWith(
    phoneNumber: typed(draft.phone),
    email: typed(draft.email),
  );
}
