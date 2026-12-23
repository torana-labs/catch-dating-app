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

/// What the signed-in member's agents ask them to approve, for any organizer
/// they manage. Requests arrive while Today or Connected agents is hidden, so
/// every return reads them again. Keyed by the signed-in period.

@ProviderFor(agentApprovals)
final agentApprovalsProvider = AgentApprovalsFamily._();

/// What the signed-in member's agents ask them to approve, for any organizer
/// they manage. Requests arrive while Today or Connected agents is hidden, so
/// every return reads them again. Keyed by the signed-in period.

final class AgentApprovalsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<AgentApproval>>,
          List<AgentApproval>,
          FutureOr<List<AgentApproval>>
        >
    with
        $FutureModifier<List<AgentApproval>>,
        $FutureProvider<List<AgentApproval>> {
  /// What the signed-in member's agents ask them to approve, for any organizer
  /// they manage. Requests arrive while Today or Connected agents is hidden, so
  /// every return reads them again. Keyed by the signed-in period.
  AgentApprovalsProvider._({
    required AgentApprovalsFamily super.from,
    required AuthenticatedSession super.argument,
  }) : super(
         retry: null,
         name: r'agentApprovalsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$agentApprovalsHash();

  @override
  String toString() {
    return r'agentApprovalsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<AgentApproval>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<AgentApproval>> create(Ref ref) {
    final argument = this.argument as AuthenticatedSession;
    return agentApprovals(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AgentApprovalsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$agentApprovalsHash() => r'01d809542497e4aaa701d33d391851318dd5afca';

/// What the signed-in member's agents ask them to approve, for any organizer
/// they manage. Requests arrive while Today or Connected agents is hidden, so
/// every return reads them again. Keyed by the signed-in period.

final class AgentApprovalsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<AgentApproval>>,
          AuthenticatedSession
        > {
  AgentApprovalsFamily._()
    : super(
        retry: null,
        name: r'agentApprovalsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What the signed-in member's agents ask them to approve, for any organizer
  /// they manage. Requests arrive while Today or Connected agents is hidden, so
  /// every return reads them again. Keyed by the signed-in period.

  AgentApprovalsProvider call(AuthenticatedSession session) =>
      AgentApprovalsProvider._(argument: session, from: this);

  @override
  String toString() => r'agentApprovalsProvider';
}

/// What one connected agent did in the last 30 days, a page at a time.

@ProviderFor(AgentActivity)
final agentActivityProvider = AgentActivityFamily._();

/// What one connected agent did in the last 30 days, a page at a time.
final class AgentActivityProvider
    extends $AsyncNotifierProvider<AgentActivity, AgentActivityLog> {
  /// What one connected agent did in the last 30 days, a page at a time.
  AgentActivityProvider._({
    required AgentActivityFamily super.from,
    required ({String organizerId, String connectionId}) super.argument,
  }) : super(
         retry: null,
         name: r'agentActivityProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$agentActivityHash();

  @override
  String toString() {
    return r'agentActivityProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  AgentActivity create() => AgentActivity();

  @override
  bool operator ==(Object other) {
    return other is AgentActivityProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$agentActivityHash() => r'2bbfd7a00dc0a366a2a6e43e4d326b8cda316032';

/// What one connected agent did in the last 30 days, a page at a time.

final class AgentActivityFamily extends $Family
    with
        $ClassFamilyOverride<
          AgentActivity,
          AsyncValue<AgentActivityLog>,
          AgentActivityLog,
          FutureOr<AgentActivityLog>,
          ({String organizerId, String connectionId})
        > {
  AgentActivityFamily._()
    : super(
        retry: null,
        name: r'agentActivityProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What one connected agent did in the last 30 days, a page at a time.

  AgentActivityProvider call({
    required String organizerId,
    required String connectionId,
  }) => AgentActivityProvider._(
    argument: (organizerId: organizerId, connectionId: connectionId),
    from: this,
  );

  @override
  String toString() => r'agentActivityProvider';
}

/// What one connected agent did in the last 30 days, a page at a time.

abstract class _$AgentActivity extends $AsyncNotifier<AgentActivityLog> {
  late final _$args = ref.$arg as ({String organizerId, String connectionId});
  String get organizerId => _$args.organizerId;
  String get connectionId => _$args.connectionId;

  FutureOr<AgentActivityLog> build({
    required String organizerId,
    required String connectionId,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<AgentActivityLog>, AgentActivityLog>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<AgentActivityLog>, AgentActivityLog>,
              AsyncValue<AgentActivityLog>,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(
        organizerId: _$args.organizerId,
        connectionId: _$args.connectionId,
      ),
    );
  }
}
