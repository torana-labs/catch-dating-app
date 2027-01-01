// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_today_unfinished_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What this host started for [organizer] and has not finished. Contacts
/// picked for a wedding lead, because only this row leads back to them. Then
/// the drafts on this phone, the ones saved for the team and changes to
/// published events that guests do not see yet, the nearest day
/// first and those without one after, last touched first.
///
/// It is a reminder, not a task, so a read that is missing or failed leaves
/// its drafts out; the Events tab says when drafts could not be read.

@ProviderFor(hostTodayUnfinished)
final hostTodayUnfinishedProvider = HostTodayUnfinishedFamily._();

/// What this host started for [organizer] and has not finished. Contacts
/// picked for a wedding lead, because only this row leads back to them. Then
/// the drafts on this phone, the ones saved for the team and changes to
/// published events that guests do not see yet, the nearest day
/// first and those without one after, last touched first.
///
/// It is a reminder, not a task, so a read that is missing or failed leaves
/// its drafts out; the Events tab says when drafts could not be read.

final class HostTodayUnfinishedProvider
    extends
        $FunctionalProvider<
          List<HostTodayUnfinished>,
          List<HostTodayUnfinished>,
          List<HostTodayUnfinished>
        >
    with $Provider<List<HostTodayUnfinished>> {
  /// What this host started for [organizer] and has not finished. Contacts
  /// picked for a wedding lead, because only this row leads back to them. Then
  /// the drafts on this phone, the ones saved for the team and changes to
  /// published events that guests do not see yet, the nearest day
  /// first and those without one after, last touched first.
  ///
  /// It is a reminder, not a task, so a read that is missing or failed leaves
  /// its drafts out; the Events tab says when drafts could not be read.
  HostTodayUnfinishedProvider._({
    required HostTodayUnfinishedFamily super.from,
    required ({Organizer organizer, DateTime day}) super.argument,
  }) : super(
         retry: null,
         name: r'hostTodayUnfinishedProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostTodayUnfinishedHash();

  @override
  String toString() {
    return r'hostTodayUnfinishedProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<List<HostTodayUnfinished>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<HostTodayUnfinished> create(Ref ref) {
    final argument = this.argument as ({Organizer organizer, DateTime day});
    return hostTodayUnfinished(
      ref,
      organizer: argument.organizer,
      day: argument.day,
    );
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<HostTodayUnfinished> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<HostTodayUnfinished>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostTodayUnfinishedProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostTodayUnfinishedHash() =>
    r'a4bb2988480ca7a2be512889ff3475ad6611897d';

/// What this host started for [organizer] and has not finished. Contacts
/// picked for a wedding lead, because only this row leads back to them. Then
/// the drafts on this phone, the ones saved for the team and changes to
/// published events that guests do not see yet, the nearest day
/// first and those without one after, last touched first.
///
/// It is a reminder, not a task, so a read that is missing or failed leaves
/// its drafts out; the Events tab says when drafts could not be read.

final class HostTodayUnfinishedFamily extends $Family
    with
        $FunctionalFamilyOverride<
          List<HostTodayUnfinished>,
          ({Organizer organizer, DateTime day})
        > {
  HostTodayUnfinishedFamily._()
    : super(
        retry: null,
        name: r'hostTodayUnfinishedProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What this host started for [organizer] and has not finished. Contacts
  /// picked for a wedding lead, because only this row leads back to them. Then
  /// the drafts on this phone, the ones saved for the team and changes to
  /// published events that guests do not see yet, the nearest day
  /// first and those without one after, last touched first.
  ///
  /// It is a reminder, not a task, so a read that is missing or failed leaves
  /// its drafts out; the Events tab says when drafts could not be read.

  HostTodayUnfinishedProvider call({
    required Organizer organizer,
    required DateTime day,
  }) => HostTodayUnfinishedProvider._(
    argument: (organizer: organizer, day: day),
    from: this,
  );

  @override
  String toString() => r'hostTodayUnfinishedProvider';
}
