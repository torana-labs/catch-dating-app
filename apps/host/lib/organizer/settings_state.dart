import 'package:flutter/foundation.dart';

/// What a row or button in Settings asks for.
enum OrganizerSettingsAction {
  editName,
  previewProfile,
  switchOrganizer,
  closeOrganizer,
  help,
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
    this.closeError,
    this.messagesOn,
    this.sharesUsage = false,
    this.busy = false,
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

  /// Why closing it just failed, until the next try.
  final Object? closeError;

  /// Push for guest messages; null until the profile is read.
  final bool? messagesOn;

  /// Whether this device shares how the app is used. Off until the host
  /// turns it on, and off again after the choice runs out.
  final bool sharesUsage;

  /// Signing out, closing an organizer or deleting the account.
  final bool busy;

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
