// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_contest_scores.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Sends match scores, for the people playing and for the host. One entered
/// without a connection stays on the device and sends once there is one; the
/// state is what has not reached the server yet, oldest first.

@ProviderFor(EventContestScores)
final eventContestScoresProvider = EventContestScoresFamily._();

/// Sends match scores, for the people playing and for the host. One entered
/// without a connection stays on the device and sends once there is one; the
/// state is what has not reached the server yet, oldest first.
final class EventContestScoresProvider
    extends $NotifierProvider<EventContestScores, List<EventContestUnsent>> {
  /// Sends match scores, for the people playing and for the host. One entered
  /// without a connection stays on the device and sends once there is one; the
  /// state is what has not reached the server yet, oldest first.
  EventContestScoresProvider._({
    required EventContestScoresFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'eventContestScoresProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventContestScoresHash();

  @override
  String toString() {
    return r'eventContestScoresProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  EventContestScores create() => EventContestScores();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<EventContestUnsent> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<EventContestUnsent>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EventContestScoresProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventContestScoresHash() =>
    r'1006f7c0652130016581a108a5b4c5261352fefb';

/// Sends match scores, for the people playing and for the host. One entered
/// without a connection stays on the device and sends once there is one; the
/// state is what has not reached the server yet, oldest first.

final class EventContestScoresFamily extends $Family
    with
        $ClassFamilyOverride<
          EventContestScores,
          List<EventContestUnsent>,
          List<EventContestUnsent>,
          List<EventContestUnsent>,
          String
        > {
  EventContestScoresFamily._()
    : super(
        retry: null,
        name: r'eventContestScoresProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Sends match scores, for the people playing and for the host. One entered
  /// without a connection stays on the device and sends once there is one; the
  /// state is what has not reached the server yet, oldest first.

  EventContestScoresProvider call(String eventId) =>
      EventContestScoresProvider._(argument: eventId, from: this);

  @override
  String toString() => r'eventContestScoresProvider';
}

/// Sends match scores, for the people playing and for the host. One entered
/// without a connection stays on the device and sends once there is one; the
/// state is what has not reached the server yet, oldest first.

abstract class _$EventContestScores
    extends $Notifier<List<EventContestUnsent>> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  List<EventContestUnsent> build(String eventId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<List<EventContestUnsent>, List<EventContestUnsent>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<EventContestUnsent>, List<EventContestUnsent>>,
              List<EventContestUnsent>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
