import 'package:flutter/foundation.dart';

/// What a row or button in Settings asks for.
enum OrganizerSettingsAction {
  editName,
  previewProfile,
  switchOrganizer,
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
    this.messagesOn,
    this.sharesUsage = false,
    this.busy = false,
    this.hasProfile = false,
    this.profileRead = true,
    this.accountError,
    this.messagesFailure,
    this.sharingFailure,
    this.deletingFailure,
    this.deleting = false,
    this.signingOut = false,
    this.signOutFailure,
  });

  /// The host profile name, else the account first name.
  final String? name;

  /// The account number with its last five digits hidden.
  final String? phone;
  final List<String> organizerNames;

  /// Push for guest messages; null until the profile is read.
  final bool? messagesOn;

  /// Whether this device shares how the app is used. Off until the host
  /// turns it on, and off again after the choice runs out.
  final bool sharesUsage;

  /// Signing out or deleting the account.
  final bool busy;

  /// Whether the host has a professional profile to preview.
  final bool hasProfile;

  /// Whether the host profile has been read. Until it has, editing would
  /// start from an empty form and could save over the profile there is.
  final bool profileRead;

  /// Why the account or the host profile could not be read.
  final Object? accountError;

  /// The account is being deleted.
  final bool deleting;

  /// Why the switch for guest messages did not save.
  final Object? messagesFailure;

  /// Why the switch for sharing how the app is used did not save.
  final Object? sharingFailure;

  /// Why asking to delete the account did not go through.
  final Object? deletingFailure;
  final bool signingOut;
  final Object? signOutFailure;
}

/// [phone] with its last five digits hidden, as the board prints it.
String? settingsMaskedPhone(String? phone) {
  final value = phone?.trim();
  if (value == null || value.isEmpty) return null;
  if (value.length <= 5) return '·····';
  return '${value.substring(0, value.length - 5)}·····';
}
