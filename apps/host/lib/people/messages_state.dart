import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/messages_groups.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:flutter/foundation.dart';

/// What the filter's Show group can answer: every conversation, the ones
/// waiting on the host, and the ones about tonight.
enum HostMessagesFilter { all, unread, tonight }

/// Where Messages is: still reading, showing conversations, or unable to
/// read them.
enum HostMessagesStatus { loading, ready, error }

/// One person's conversations with the organizer, Catch and WhatsApp
/// together, as Messages lists them.
@immutable
class HostMessageThread {
  const HostMessageThread({
    required this.personId,
    required this.name,
    required this.preview,
    required this.at,
    this.photoUrl,
    this.unread = false,
    this.tonight = false,
    this.eventId,
    this.eventIds = const <String>[],
    this.booked,
  });

  /// `uid:` for a Catch account, `contact:` for a WhatsApp-only contact;
  /// the inbox opens the conversation by it.
  final String personId;
  final String name;
  final String preview;
  final DateTime at;
  final String? photoUrl;

  /// The last message is theirs and waits on the host.
  final bool unread;

  /// The conversation is about an event happening today.
  final bool tonight;

  /// The latest event the conversation is about; null for a general one.
  final String? eventId;

  /// Every event the conversation is about.
  final List<String> eventIds;

  /// In an event scope, whether the person is booked for it; null when
  /// that is unknown (a WhatsApp-only contact, or the bookings are still
  /// reading) or outside an event scope.
  final bool? booked;
}

/// What the filter's Event group offers: the organizer's events (live, then
/// upcoming, then past), their programs and General inquiries.
@immutable
class HostMessagesScopes {
  const HostMessagesScopes({
    this.events = const <Event>[],
    this.programs = const <OrganizerProgramSummary>[],
  });

  final List<Event> events;
  final List<OrganizerProgramSummary> programs;
}

/// A program scope: its verified title, or why it cannot be shown.
@immutable
class HostMessagesProgram {
  const HostMessagesProgram({this.title, this.loading = false, this.error});

  final String? title;
  final bool loading;
  final Object? error;
}

/// Everything Messages shows, as plain values.
@immutable
class HostMessagesState {
  const HostMessagesState({
    required this.status,
    this.filter = HostMessagesFilter.all,
    this.threads = const <HostMessageThread>[],
    this.groups = const <HostGroupThread>[],
    this.unreadCount = 0,
    this.error,
    this.scope,
    this.segment = HostInboxAudienceSegment.booked,
    this.query = '',
    this.scopes = const HostMessagesScopes(),
    this.bookedCount,
    this.prospectiveCount,
    this.unclassifiedCount = 0,
    this.partial = false,
    this.partialFailed = false,
    this.moreCatch = HostMessagesMore.none,
    this.moreWhatsapp = HostMessagesMore.none,
    this.moreSends = HostMessagesMore.none,
    this.program,
  });

  final HostMessagesStatus status;
  final HostMessagesFilter filter;

  /// The conversations the filters leave, newest first.
  final List<HostMessageThread> threads;

  /// The group threads the filters leave, newest first; the list places
  /// them among [threads] by time.
  final List<HostGroupThread> groups;

  /// Conversations waiting on the host, whatever the filter shows.
  final int unreadCount;

  final Object? error;

  /// The event, program or General inquiries the list is narrowed to;
  /// null lists every conversation.
  final HostInboxScope? scope;

  /// In an event scope: booked people or prospective ones.
  final HostInboxAudienceSegment segment;

  /// The name search.
  final String query;
  final HostMessagesScopes scopes;

  /// In an event scope, people known booked and known not booked; null
  /// until every source has loaded.
  final int? bookedCount;
  final int? prospectiveCount;

  /// In an event scope, people whose booking cannot be told.
  final int unclassifiedCount;

  /// A source is still loading, failed or has more pages, so the list may
  /// be missing conversations.
  final bool partial;

  /// A source failed, so Try again is offered.
  final bool partialFailed;
  final HostMessagesMore moreCatch;
  final HostMessagesMore moreWhatsapp;

  /// Older sends, which may hold further group threads.
  final HostMessagesMore moreSends;

  /// Set in a program scope.
  final HostMessagesProgram? program;

  /// The sources together: what the list's last row offers.
  HostMessagesMore get more {
    final sources = {moreCatch, moreWhatsapp, moreSends};
    return [
      HostMessagesMore.loading,
      HostMessagesMore.failed,
      HostMessagesMore.more,
    ].firstWhere(sources.contains, orElse: () => HostMessagesMore.none);
  }

  /// The program this is narrowed to is still being checked.
  bool get checkingProgram =>
      (program?.loading ?? false) && program?.error == null;

  /// Nothing was ever written, so there is nothing to search or filter.
  bool get neverWritten =>
      status == HostMessagesStatus.ready &&
      program == null &&
      threads.isEmpty &&
      groups.isEmpty &&
      filtersOn == 0 &&
      query.trim().isEmpty &&
      !partial &&
      more == HostMessagesMore.none;

  /// How many filters are away from their default: what to show, and which
  /// event.
  int get filtersOn =>
      (filter == HostMessagesFilter.all ? 0 : 1) + (scope == null ? 0 : 1);
}

/// Whether a source has older conversations to load: none, more, loading
/// them, or the last page failed.
enum HostMessagesMore { none, more, loading, failed }
