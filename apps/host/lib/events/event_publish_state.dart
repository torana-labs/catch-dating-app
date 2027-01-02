import 'package:flutter/foundation.dart';

/// Where the publication screen is: reading, showing the choice, the
/// server has not written the event's setup view yet, or unable to read.
enum HostEventPublishStatus { loading, ready, missing, error }

/// Who can find the event: everyone (listed), people with its link, or
/// only the organizer's team while it is unpublished.
enum HostEventVisibility { everyone, link, team }

/// Who can book: first come first served, the organiser's followers before
/// everyone else, or the host approves each guest.
enum HostEventBookingMode { anyone, followersFirst, askFirst }

/// Why an unpublished event cannot be published: it was canceled, it has
/// started, the organizer's page is hidden, or its details are not complete.
enum HostEventPublishLock { canceled, started, organizerPage, details }

/// Why who can book stays as it is: the event was canceled, it has ended, or
/// its tickets are sold on another page.
enum HostEventBookingLock { canceled, over, soldElsewhere }

/// Everything the publication screen shows, as plain values.
@immutable
class HostEventPublishState {
  const HostEventPublishState({
    required this.status,
    this.eventTitle,
    this.published = false,
    this.publishLock,
    this.setupRevision,
    this.listing = 'listed',
    this.showGuestList = true,
    this.priceHiddenUntilBookingOpens = false,
    this.bookingMode,
    this.bookingLock,
    this.bookingError,
    this.error,
  });

  const HostEventPublishState.loading()
    : this(status: HostEventPublishStatus.loading);

  final HostEventPublishStatus status;
  final String? eventTitle;

  /// Everyone can find and book the event; otherwise only the team sees it.
  final bool published;

  /// Why the event cannot be published; null once it is, or when it can be.
  final HostEventPublishLock? publishLock;

  /// The fence for the next publication command.
  final int? setupRevision;

  /// `listed` or `link`, with the read-time default applied.
  final String listing;
  final bool showGuestList;
  final bool priceHiddenUntilBookingOpens;

  /// The saved booking choice; null when none is saved.
  final HostEventBookingMode? bookingMode;

  /// Why who can book cannot change; null while it can.
  final HostEventBookingLock? bookingLock;

  /// Why the organizer's defaults, which an unpublished event's booking
  /// choice needs, could not be read.
  final Object? bookingError;
  final Object? error;

  HostEventVisibility get visibility => !published
      ? HostEventVisibility.team
      : listing == 'link'
      ? HostEventVisibility.link
      : HostEventVisibility.everyone;

  /// This state with what the host just picked, shown while it saves.
  HostEventPublishState picking({
    HostEventVisibility? visibility,
    HostEventBookingMode? bookingMode,
    bool? showGuestList,
    bool? priceHiddenUntilBookingOpens,
  }) => HostEventPublishState(
    status: status,
    eventTitle: eventTitle,
    published: visibility == null
        ? published
        : visibility != HostEventVisibility.team,
    publishLock: publishLock,
    setupRevision: setupRevision,
    listing: switch (visibility) {
      HostEventVisibility.everyone => 'listed',
      HostEventVisibility.link => 'link',
      HostEventVisibility.team || null => listing,
    },
    showGuestList: showGuestList ?? this.showGuestList,
    priceHiddenUntilBookingOpens:
        priceHiddenUntilBookingOpens ?? this.priceHiddenUntilBookingOpens,
    bookingMode: bookingMode ?? this.bookingMode,
    bookingLock: bookingLock,
    bookingError: bookingError,
    error: error,
  );
}
