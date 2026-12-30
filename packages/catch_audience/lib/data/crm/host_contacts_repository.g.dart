// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_contacts_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostContactsRepository)
final hostContactsRepositoryProvider = HostContactsRepositoryProvider._();

final class HostContactsRepositoryProvider
    extends
        $FunctionalProvider<
          HostContactsRepository,
          HostContactsRepository,
          HostContactsRepository
        >
    with $Provider<HostContactsRepository> {
  HostContactsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostContactsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostContactsRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostContactsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostContactsRepository create(Ref ref) {
    return hostContactsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostContactsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostContactsRepository>(value),
    );
  }
}

String _$hostContactsRepositoryHash() =>
    r'cc18dbe45dd8e9915daf115164bdddbc0f0d674d';

/// The organizer's contact directory document, as a listener.

@ProviderFor(hostContactDirectory)
final hostContactDirectoryProvider = HostContactDirectoryFamily._();

/// The organizer's contact directory document, as a listener.

final class HostContactDirectoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactDirectory>,
          HostContactDirectory,
          Stream<HostContactDirectory>
        >
    with
        $FutureModifier<HostContactDirectory>,
        $StreamProvider<HostContactDirectory> {
  /// The organizer's contact directory document, as a listener.
  HostContactDirectoryProvider._({
    required HostContactDirectoryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostContactDirectoryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactDirectoryHash();

  @override
  String toString() {
    return r'hostContactDirectoryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<HostContactDirectory> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostContactDirectory> create(Ref ref) {
    final argument = this.argument as String;
    return hostContactDirectory(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactDirectoryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactDirectoryHash() =>
    r'6a73de7a831d7ff8e7be21d9a4c6802b942169cf';

/// The organizer's contact directory document, as a listener.

final class HostContactDirectoryFamily extends $Family
    with $FunctionalFamilyOverride<Stream<HostContactDirectory>, String> {
  HostContactDirectoryFamily._()
    : super(
        retry: null,
        name: r'hostContactDirectoryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's contact directory document, as a listener.

  HostContactDirectoryProvider call(String organizerId) =>
      HostContactDirectoryProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostContactDirectoryProvider';
}

/// Everyone's summary, kept current by the directory listener.

@ProviderFor(hostCrmSummary)
final hostCrmSummaryProvider = HostCrmSummaryFamily._();

/// Everyone's summary, kept current by the directory listener.

final class HostCrmSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostCrmSummary>,
          HostCrmSummary,
          FutureOr<HostCrmSummary>
        >
    with $FutureModifier<HostCrmSummary>, $FutureProvider<HostCrmSummary> {
  /// Everyone's summary, kept current by the directory listener.
  HostCrmSummaryProvider._({
    required HostCrmSummaryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostCrmSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostCrmSummaryHash();

  @override
  String toString() {
    return r'hostCrmSummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<HostCrmSummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostCrmSummary> create(Ref ref) {
    final argument = this.argument as String;
    return hostCrmSummary(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostCrmSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostCrmSummaryHash() => r'c816b090d512c742234b7623a62eedec194291e5';

/// Everyone's summary, kept current by the directory listener.

final class HostCrmSummaryFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<HostCrmSummary>, String> {
  HostCrmSummaryFamily._()
    : super(
        retry: null,
        name: r'hostCrmSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Everyone's summary, kept current by the directory listener.

  HostCrmSummaryProvider call(String organizerId) =>
      HostCrmSummaryProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostCrmSummaryProvider';
}

/// The door's roster label read owner. It is a Firestore listener: it
/// declares no cache tags or lifetime, and writes never invalidate it; the
/// attendee writes the door makes reach it through the server's triggers.

@ProviderFor(hostEventRosterInsights)
final hostEventRosterInsightsProvider = HostEventRosterInsightsFamily._();

/// The door's roster label read owner. It is a Firestore listener: it
/// declares no cache tags or lifetime, and writes never invalidate it; the
/// attendee writes the door makes reach it through the server's triggers.

final class HostEventRosterInsightsProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostEventRosterInsights>,
          HostEventRosterInsights,
          Stream<HostEventRosterInsights>
        >
    with
        $FutureModifier<HostEventRosterInsights>,
        $StreamProvider<HostEventRosterInsights> {
  /// The door's roster label read owner. It is a Firestore listener: it
  /// declares no cache tags or lifetime, and writes never invalidate it; the
  /// attendee writes the door makes reach it through the server's triggers.
  HostEventRosterInsightsProvider._({
    required HostEventRosterInsightsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostEventRosterInsightsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventRosterInsightsHash();

  @override
  String toString() {
    return r'hostEventRosterInsightsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<HostEventRosterInsights> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostEventRosterInsights> create(Ref ref) {
    final argument = this.argument as String;
    return hostEventRosterInsights(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventRosterInsightsProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventRosterInsightsHash() =>
    r'3c26d5fd3bae89424278d1b8dfb41d1dc91140ac';

/// The door's roster label read owner. It is a Firestore listener: it
/// declares no cache tags or lifetime, and writes never invalidate it; the
/// attendee writes the door makes reach it through the server's triggers.

final class HostEventRosterInsightsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<HostEventRosterInsights>, String> {
  HostEventRosterInsightsFamily._()
    : super(
        retry: null,
        name: r'hostEventRosterInsightsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The door's roster label read owner. It is a Firestore listener: it
  /// declares no cache tags or lifetime, and writes never invalidate it; the
  /// attendee writes the door makes reach it through the server's triggers.

  HostEventRosterInsightsProvider call(String eventId) =>
      HostEventRosterInsightsProvider._(argument: eventId, from: this);

  @override
  String toString() => r'hostEventRosterInsightsProvider';
}

/// One person's directory row: name, endpoints, tags and revision. It is a
/// Firestore listener: writes never invalidate it, the server's projector
/// delivers them.

@ProviderFor(hostContactSummaryRow)
final hostContactSummaryRowProvider = HostContactSummaryRowFamily._();

/// One person's directory row: name, endpoints, tags and revision. It is a
/// Firestore listener: writes never invalidate it, the server's projector
/// delivers them.

final class HostContactSummaryRowProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactSummaryRow>,
          HostContactSummaryRow,
          Stream<HostContactSummaryRow>
        >
    with
        $FutureModifier<HostContactSummaryRow>,
        $StreamProvider<HostContactSummaryRow> {
  /// One person's directory row: name, endpoints, tags and revision. It is a
  /// Firestore listener: writes never invalidate it, the server's projector
  /// delivers them.
  HostContactSummaryRowProvider._({
    required HostContactSummaryRowFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactSummaryRowProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactSummaryRowHash();

  @override
  String toString() {
    return r'hostContactSummaryRowProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<HostContactSummaryRow> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostContactSummaryRow> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostContactSummaryRow(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactSummaryRowProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactSummaryRowHash() =>
    r'631ce02ec5ef319e464571b28f59d78ed076d786';

/// One person's directory row: name, endpoints, tags and revision. It is a
/// Firestore listener: writes never invalidate it, the server's projector
/// delivers them.

final class HostContactSummaryRowFamily extends $Family
    with
        $FunctionalFamilyOverride<
          Stream<HostContactSummaryRow>,
          (String, String)
        > {
  HostContactSummaryRowFamily._()
    : super(
        retry: null,
        name: r'hostContactSummaryRowProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One person's directory row: name, endpoints, tags and revision. It is a
  /// Firestore listener: writes never invalidate it, the server's projector
  /// delivers them.

  HostContactSummaryRowProvider call(String organizerId, String contactId) =>
      HostContactSummaryRowProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostContactSummaryRowProvider';
}

/// One person's traits, revenue and newest event rows, as a listener on
/// the contact detail read model.

@ProviderFor(hostContactDetailFacts)
final hostContactDetailFactsProvider = HostContactDetailFactsFamily._();

/// One person's traits, revenue and newest event rows, as a listener on
/// the contact detail read model.

final class HostContactDetailFactsProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactDetailFacts>,
          HostContactDetailFacts,
          Stream<HostContactDetailFacts>
        >
    with
        $FutureModifier<HostContactDetailFacts>,
        $StreamProvider<HostContactDetailFacts> {
  /// One person's traits, revenue and newest event rows, as a listener on
  /// the contact detail read model.
  HostContactDetailFactsProvider._({
    required HostContactDetailFactsFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactDetailFactsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactDetailFactsHash();

  @override
  String toString() {
    return r'hostContactDetailFactsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<HostContactDetailFacts> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostContactDetailFacts> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostContactDetailFacts(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactDetailFactsProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactDetailFactsHash() =>
    r'9ddce7d08b74994f69faa6a837eec5a61ee56dab';

/// One person's traits, revenue and newest event rows, as a listener on
/// the contact detail read model.

final class HostContactDetailFactsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          Stream<HostContactDetailFacts>,
          (String, String)
        > {
  HostContactDetailFactsFamily._()
    : super(
        retry: null,
        name: r'hostContactDetailFactsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One person's traits, revenue and newest event rows, as a listener on
  /// the contact detail read model.

  HostContactDetailFactsProvider call(String organizerId, String contactId) =>
      HostContactDetailFactsProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostContactDetailFactsProvider';
}

/// The team's newest notes on one person, as a listener.

@ProviderFor(hostContactNotes)
final hostContactNotesProvider = HostContactNotesFamily._();

/// The team's newest notes on one person, as a listener.

final class HostContactNotesProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactNotes>,
          HostContactNotes,
          Stream<HostContactNotes>
        >
    with $FutureModifier<HostContactNotes>, $StreamProvider<HostContactNotes> {
  /// The team's newest notes on one person, as a listener.
  HostContactNotesProvider._({
    required HostContactNotesFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactNotesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactNotesHash();

  @override
  String toString() {
    return r'hostContactNotesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<HostContactNotes> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostContactNotes> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostContactNotes(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactNotesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactNotesHash() => r'89c21620e8d4b1fe461a556dba556fded8f82faf';

/// The team's newest notes on one person, as a listener.

final class HostContactNotesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<HostContactNotes>, (String, String)> {
  HostContactNotesFamily._()
    : super(
        retry: null,
        name: r'hostContactNotesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team's newest notes on one person, as a listener.

  HostContactNotesProvider call(String organizerId, String contactId) =>
      HostContactNotesProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostContactNotesProvider';
}

/// The newest calls logged with one person, as a listener.

@ProviderFor(hostContactCalls)
final hostContactCallsProvider = HostContactCallsFamily._();

/// The newest calls logged with one person, as a listener.

final class HostContactCallsProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactCalls>,
          HostContactCalls,
          Stream<HostContactCalls>
        >
    with $FutureModifier<HostContactCalls>, $StreamProvider<HostContactCalls> {
  /// The newest calls logged with one person, as a listener.
  HostContactCallsProvider._({
    required HostContactCallsFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactCallsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactCallsHash();

  @override
  String toString() {
    return r'hostContactCallsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<HostContactCalls> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostContactCalls> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostContactCalls(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactCallsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactCallsHash() => r'dd3161f447b9fa5e9a6f33401b13e09c35b1bebe';

/// The newest calls logged with one person, as a listener.

final class HostContactCallsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<HostContactCalls>, (String, String)> {
  HostContactCallsFamily._()
    : super(
        retry: null,
        name: r'hostContactCallsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The newest calls logged with one person, as a listener.

  HostContactCallsProvider call(String organizerId, String contactId) =>
      HostContactCallsProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostContactCallsProvider';
}

/// One person's whole record with its history, read each time their page
/// opens.

@ProviderFor(hostContactRecord)
final hostContactRecordProvider = HostContactRecordFamily._();

/// One person's whole record with its history, read each time their page
/// opens.

final class HostContactRecordProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostAudienceContactDetail>,
          HostAudienceContactDetail,
          FutureOr<HostAudienceContactDetail>
        >
    with
        $FutureModifier<HostAudienceContactDetail>,
        $FutureProvider<HostAudienceContactDetail> {
  /// One person's whole record with its history, read each time their page
  /// opens.
  HostContactRecordProvider._({
    required HostContactRecordFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactRecordProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactRecordHash();

  @override
  String toString() {
    return r'hostContactRecordProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<HostAudienceContactDetail> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostAudienceContactDetail> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostContactRecord(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactRecordProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactRecordHash() => r'9f9a63ea0c4b2201f893f536f80c74efd969373a';

/// One person's whole record with its history, read each time their page
/// opens.

final class HostContactRecordFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<HostAudienceContactDetail>,
          (String, String)
        > {
  HostContactRecordFamily._()
    : super(
        retry: null,
        name: r'hostContactRecordProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One person's whole record with its history, read each time their page
  /// opens.

  HostContactRecordProvider call(String organizerId, String contactId) =>
      HostContactRecordProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostContactRecordProvider';
}

/// The people removed from People, read when their list opens.

@ProviderFor(hostRemovedPeople)
final hostRemovedPeopleProvider = HostRemovedPeopleFamily._();

/// The people removed from People, read when their list opens.

final class HostRemovedPeopleProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostRemovedPeople>,
          HostRemovedPeople,
          FutureOr<HostRemovedPeople>
        >
    with
        $FutureModifier<HostRemovedPeople>,
        $FutureProvider<HostRemovedPeople> {
  /// The people removed from People, read when their list opens.
  HostRemovedPeopleProvider._({
    required HostRemovedPeopleFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostRemovedPeopleProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostRemovedPeopleHash();

  @override
  String toString() {
    return r'hostRemovedPeopleProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<HostRemovedPeople> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostRemovedPeople> create(Ref ref) {
    final argument = this.argument as String;
    return hostRemovedPeople(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostRemovedPeopleProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostRemovedPeopleHash() => r'8b2a02ea04dc85f7d8adc8bab9d1a2751c48914c';

/// The people removed from People, read when their list opens.

final class HostRemovedPeopleFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<HostRemovedPeople>, String> {
  HostRemovedPeopleFamily._()
    : super(
        retry: null,
        name: r'hostRemovedPeopleProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The people removed from People, read when their list opens.

  HostRemovedPeopleProvider call(String organizerId) =>
      HostRemovedPeopleProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostRemovedPeopleProvider';
}

/// What one person was sent with others or automatically, read when their
/// conversation opens.

@ProviderFor(hostContactMessages)
final hostContactMessagesProvider = HostContactMessagesFamily._();

/// What one person was sent with others or automatically, read when their
/// conversation opens.

final class HostContactMessagesProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostContactMessages>,
          HostContactMessages,
          FutureOr<HostContactMessages>
        >
    with
        $FutureModifier<HostContactMessages>,
        $FutureProvider<HostContactMessages> {
  /// What one person was sent with others or automatically, read when their
  /// conversation opens.
  HostContactMessagesProvider._({
    required HostContactMessagesFamily super.from,
    required (String, {String? contactId, String? linkedUid}) super.argument,
  }) : super(
         retry: null,
         name: r'hostContactMessagesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostContactMessagesHash();

  @override
  String toString() {
    return r'hostContactMessagesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<HostContactMessages> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostContactMessages> create(Ref ref) {
    final argument =
        this.argument as (String, {String? contactId, String? linkedUid});
    return hostContactMessages(
      ref,
      argument.$1,
      contactId: argument.contactId,
      linkedUid: argument.linkedUid,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostContactMessagesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostContactMessagesHash() =>
    r'7070b3ba1dc2570f8585d6f5a723bd1a1b0b075a';

/// What one person was sent with others or automatically, read when their
/// conversation opens.

final class HostContactMessagesFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<HostContactMessages>,
          (String, {String? contactId, String? linkedUid})
        > {
  HostContactMessagesFamily._()
    : super(
        retry: null,
        name: r'hostContactMessagesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What one person was sent with others or automatically, read when their
  /// conversation opens.

  HostContactMessagesProvider call(
    String organizerId, {
    String? contactId,
    String? linkedUid,
  }) => HostContactMessagesProvider._(
    argument: (organizerId, contactId: contactId, linkedUid: linkedUid),
    from: this,
  );

  @override
  String toString() => r'hostContactMessagesProvider';
}
