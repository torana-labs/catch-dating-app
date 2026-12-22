// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'agent_connections_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(agentConnectionsRepository)
final agentConnectionsRepositoryProvider =
    AgentConnectionsRepositoryProvider._();

final class AgentConnectionsRepositoryProvider
    extends
        $FunctionalProvider<
          AgentConnectionsRepository,
          AgentConnectionsRepository,
          AgentConnectionsRepository
        >
    with $Provider<AgentConnectionsRepository> {
  AgentConnectionsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'agentConnectionsRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$agentConnectionsRepositoryHash();

  @$internal
  @override
  $ProviderElement<AgentConnectionsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AgentConnectionsRepository create(Ref ref) {
    return agentConnectionsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AgentConnectionsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AgentConnectionsRepository>(value),
    );
  }
}

String _$agentConnectionsRepositoryHash() =>
    r'77bfcd879ff46726d4b9a8294088559dbfd586ae';

/// The agents connected to one organizer, newest connection first, read once
/// per visit and again once one is disconnected.

@ProviderFor(agentConnections)
final agentConnectionsProvider = AgentConnectionsFamily._();

/// The agents connected to one organizer, newest connection first, read once
/// per visit and again once one is disconnected.

final class AgentConnectionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AgentConnection>>,
          List<AgentConnection>,
          FutureOr<List<AgentConnection>>
        >
    with
        $FutureModifier<List<AgentConnection>>,
        $FutureProvider<List<AgentConnection>> {
  /// The agents connected to one organizer, newest connection first, read once
  /// per visit and again once one is disconnected.
  AgentConnectionsProvider._({
    required AgentConnectionsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'agentConnectionsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$agentConnectionsHash();

  @override
  String toString() {
    return r'agentConnectionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<AgentConnection>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AgentConnection>> create(Ref ref) {
    final argument = this.argument as String;
    return agentConnections(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AgentConnectionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$agentConnectionsHash() => r'32e0f903abd788199f80fb99a92fbde4d8af4b9a';

/// The agents connected to one organizer, newest connection first, read once
/// per visit and again once one is disconnected.

final class AgentConnectionsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<AgentConnection>>, String> {
  AgentConnectionsFamily._()
    : super(
        retry: null,
        name: r'agentConnectionsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The agents connected to one organizer, newest connection first, read once
  /// per visit and again once one is disconnected.

  AgentConnectionsProvider call(String organizerId) =>
      AgentConnectionsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'agentConnectionsProvider';
}
