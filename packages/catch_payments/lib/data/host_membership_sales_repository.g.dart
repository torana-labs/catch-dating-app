// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_membership_sales_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostMembershipSalesRepository)
final hostMembershipSalesRepositoryProvider =
    HostMembershipSalesRepositoryProvider._();

final class HostMembershipSalesRepositoryProvider
    extends
        $FunctionalProvider<
          HostMembershipSalesRepository,
          HostMembershipSalesRepository,
          HostMembershipSalesRepository
        >
    with $Provider<HostMembershipSalesRepository> {
  HostMembershipSalesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostMembershipSalesRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostMembershipSalesRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostMembershipSalesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostMembershipSalesRepository create(Ref ref) {
    return hostMembershipSalesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostMembershipSalesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostMembershipSalesRepository>(
        value,
      ),
    );
  }
}

String _$hostMembershipSalesRepositoryHash() =>
    r'fc3b300a45583710931105581241f493e58901ab';

/// One month's membership payments, read when the month is shown.

@ProviderFor(hostMembershipSales)
final hostMembershipSalesProvider = HostMembershipSalesFamily._();

/// One month's membership payments, read when the month is shown.

final class HostMembershipSalesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<HostMembershipSales>>,
          List<HostMembershipSales>,
          FutureOr<List<HostMembershipSales>>
        >
    with
        $FutureModifier<List<HostMembershipSales>>,
        $FutureProvider<List<HostMembershipSales>> {
  /// One month's membership payments, read when the month is shown.
  HostMembershipSalesProvider._({
    required HostMembershipSalesFamily super.from,
    required ({String organizerId, HostSalesMonth month}) super.argument,
  }) : super(
         retry: null,
         name: r'hostMembershipSalesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostMembershipSalesHash();

  @override
  String toString() {
    return r'hostMembershipSalesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<HostMembershipSales>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<HostMembershipSales>> create(Ref ref) {
    final argument =
        this.argument as ({String organizerId, HostSalesMonth month});
    return hostMembershipSales(
      ref,
      organizerId: argument.organizerId,
      month: argument.month,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostMembershipSalesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostMembershipSalesHash() =>
    r'3ed7830245e0e9f856b8da6ecd47b3c8a5ccb9ec';

/// One month's membership payments, read when the month is shown.

final class HostMembershipSalesFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<HostMembershipSales>>,
          ({String organizerId, HostSalesMonth month})
        > {
  HostMembershipSalesFamily._()
    : super(
        retry: null,
        name: r'hostMembershipSalesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One month's membership payments, read when the month is shown.

  HostMembershipSalesProvider call({
    required String organizerId,
    required HostSalesMonth month,
  }) => HostMembershipSalesProvider._(
    argument: (organizerId: organizerId, month: month),
    from: this,
  );

  @override
  String toString() => r'hostMembershipSalesProvider';
}
