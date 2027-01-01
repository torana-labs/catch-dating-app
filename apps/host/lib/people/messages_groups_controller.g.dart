// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'messages_groups_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The group threads of one organizer, from the live send history, the words
/// of its follower updates and its events. A failed read of the words only
/// leaves them out.

@ProviderFor(hostGroupThreads)
final hostGroupThreadsProvider = HostGroupThreadsFamily._();

/// The group threads of one organizer, from the live send history, the words
/// of its follower updates and its events. A failed read of the words only
/// leaves them out.

final class HostGroupThreadsProvider
    extends
        $FunctionalProvider<
          HostGroupThreads,
          HostGroupThreads,
          HostGroupThreads
        >
    with $Provider<HostGroupThreads> {
  /// The group threads of one organizer, from the live send history, the words
  /// of its follower updates and its events. A failed read of the words only
  /// leaves them out.
  HostGroupThreadsProvider._({
    required HostGroupThreadsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostGroupThreadsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostGroupThreadsHash();

  @override
  String toString() {
    return r'hostGroupThreadsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostGroupThreads> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostGroupThreads create(Ref ref) {
    final argument = this.argument as String;
    return hostGroupThreads(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostGroupThreads value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostGroupThreads>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostGroupThreadsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostGroupThreadsHash() => r'f36ff5ae318820d7813afe738ffe795116feb74e';

/// The group threads of one organizer, from the live send history, the words
/// of its follower updates and its events. A failed read of the words only
/// leaves them out.

final class HostGroupThreadsFamily extends $Family
    with $FunctionalFamilyOverride<HostGroupThreads, String> {
  HostGroupThreadsFamily._()
    : super(
        retry: null,
        name: r'hostGroupThreadsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The group threads of one organizer, from the live send history, the words
  /// of its follower updates and its events. A failed read of the words only
  /// leaves them out.

  HostGroupThreadsProvider call(String organizerId) =>
      HostGroupThreadsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostGroupThreadsProvider';
}
