// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_today_unfinished_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What this host started for [organizer] and has not finished: the drafts on
/// this phone and the ones saved for the team, the nearest day first and
/// those without one after, last touched first.
///
/// It is a reminder, not a task, so a read that is missing or failed leaves
/// its drafts out; the Events tab says when drafts could not be read.

@ProviderFor(hostTodayUnfinished)
final hostTodayUnfinishedProvider = HostTodayUnfinishedFamily._();

/// What this host started for [organizer] and has not finished: the drafts on
/// this phone and the ones saved for the team, the nearest day first and
/// those without one after, last touched first.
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
  /// What this host started for [organizer] and has not finished: the drafts on
  /// this phone and the ones saved for the team, the nearest day first and
  /// those without one after, last touched first.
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
    r'42ab2a7962cb1b54305e7d17a53e9690a8b630db';

/// What this host started for [organizer] and has not finished: the drafts on
/// this phone and the ones saved for the team, the nearest day first and
/// those without one after, last touched first.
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

  /// What this host started for [organizer] and has not finished: the drafts on
  /// this phone and the ones saved for the team, the nearest day first and
  /// those without one after, last touched first.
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
