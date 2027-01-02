import 'package:flutter/foundation.dart';

/// What a row or button in Settings asks for.
enum OrganizerSettingsAction {
  editName,
  previewProfile,
  switchOrganizer,
  closeOrganizer,
  help,
  messages,
  shareUsage,
  deleteAccount,
  signOut,
}

/// Settings as plain values: the host's name and number, the organizers
/// they run and the one notification switch with a backend.
@immutable
class OrganizerSettingsState {
  const OrganizerSettingsState({
    this.name,
    this.phone,
    this.organizerNames = const <String>[],
    this.ownedOrganizerName,
    this.messagesOn,
    this.sharesUsage = false,
    this.running,
    this.failed = const {},
    this.hasProfile = false,
    this.profileRead = true,
    this.accountError,
  });

  /// The host profile name, else the account first name.
  final String? name;

  /// The account number with its last five digits hidden.
  final String? phone;
  final List<String> organizerNames;

  /// The chosen organizer when this host owns it, and so may close it.
  final String? ownedOrganizerName;

  /// Push for guest messages; null until the profile is read.
  final bool? messagesOn;

  /// Whether this device shares how the app is used. Off until the host
  /// turns it on, and off again after the choice runs out.
  final bool sharesUsage;

  /// What is being saved, closed, signed out or deleted; nothing else can
  /// start.
  final OrganizerSettingsAction? running;

  /// Why the last try of something did not go through, by what was pressed.
  final Map<OrganizerSettingsAction, String> failed;

  /// Whether the host has a professional profile to preview.
  final bool hasProfile;

  /// Whether the host profile has been read. Until it has, editing would
  /// start from an empty form and could save over the profile there is.
  final bool profileRead;

  /// Why the account or the host profile could not be read.
  final Object? accountError;
}

/// [phone] with its last five digits hidden, as the board prints it.
String? settingsMaskedPhone(String? phone) {
  final value = phone?.trim();
  if (value == null || value.isEmpty) return null;
  if (value.length <= 5) return '·····';
  return '${value.substring(0, value.length - 5)}·····';
}
