// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_sales_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostSalesRepository)
final hostSalesRepositoryProvider = HostSalesRepositoryProvider._();

final class HostSalesRepositoryProvider
    extends
        $FunctionalProvider<
          HostSalesRepository,
          HostSalesRepository,
          HostSalesRepository
        >
    with $Provider<HostSalesRepository> {
  HostSalesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostSalesRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostSalesRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostSalesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostSalesRepository create(Ref ref) {
    return hostSalesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostSalesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostSalesRepository>(value),
    );
  }
}

String _$hostSalesRepositoryHash() =>
    r'26240c5f7c600d23a4d7eb8ec2f5266ad415e0f8';

/// A month's sales listener, newest first. It is a Firestore listener: it
/// declares no cache lifetime, and refunds arrive on their own.

@ProviderFor(hostSalesPage)
final hostSalesPageProvider = HostSalesPageFamily._();

/// A month's sales listener, newest first. It is a Firestore listener: it
/// declares no cache lifetime, and refunds arrive on their own.

final class HostSalesPageProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostSalesPage>,
          HostSalesPage,
          Stream<HostSalesPage>
        >
    with $FutureModifier<HostSalesPage>, $StreamProvider<HostSalesPage> {
  /// A month's sales listener, newest first. It is a Firestore listener: it
  /// declares no cache lifetime, and refunds arrive on their own.
  HostSalesPageProvider._({
    required HostSalesPageFamily super.from,
    required ({
      String organizerId,
      HostSalesMonth month,
      HostSalesFilter filter,
      int limit,
    })
    super.argument,
  }) : super(
         retry: null,
         name: r'hostSalesPageProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostSalesPageHash();

  @override
  String toString() {
    return r'hostSalesPageProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $StreamProviderElement<HostSalesPage> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HostSalesPage> create(Ref ref) {
    final argument =
        this.argument
            as ({
              String organizerId,
              HostSalesMonth month,
              HostSalesFilter filter,
              int limit,
            });
    return hostSalesPage(
      ref,
      organizerId: argument.organizerId,
      month: argument.month,
      filter: argument.filter,
      limit: argument.limit,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostSalesPageProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostSalesPageHash() => r'7a8e082878eb086cf7d374dbbbbb1b176ebb9274';

/// A month's sales listener, newest first. It is a Firestore listener: it
/// declares no cache lifetime, and refunds arrive on their own.

final class HostSalesPageFamily extends $Family
    with
        $FunctionalFamilyOverride<
          Stream<HostSalesPage>,
          ({
            String organizerId,
            HostSalesMonth month,
            HostSalesFilter filter,
            int limit,
          })
        > {
  HostSalesPageFamily._()
    : super(
        retry: null,
        name: r'hostSalesPageProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A month's sales listener, newest first. It is a Firestore listener: it
  /// declares no cache lifetime, and refunds arrive on their own.

  HostSalesPageProvider call({
    required String organizerId,
    required HostSalesMonth month,
    required HostSalesFilter filter,
    required int limit,
  }) => HostSalesPageProvider._(
    argument: (
      organizerId: organizerId,
      month: month,
      filter: filter,
      limit: limit,
    ),
    from: this,
  );

  @override
  String toString() => r'hostSalesPageProvider';
}

/// Whether the organizer has sold anything yet, for Sales before the first
/// paid booking.

@ProviderFor(hostHasSales)
final hostHasSalesProvider = HostHasSalesFamily._();

/// Whether the organizer has sold anything yet, for Sales before the first
/// paid booking.

final class HostHasSalesProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether the organizer has sold anything yet, for Sales before the first
  /// paid booking.
  HostHasSalesProvider._({
    required HostHasSalesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostHasSalesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostHasSalesHash();

  @override
  String toString() {
    return r'hostHasSalesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    final argument = this.argument as String;
    return hostHasSales(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostHasSalesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostHasSalesHash() => r'1ab70bea67187f3c868d6cb5395848ae12180c3f';

/// Whether the organizer has sold anything yet, for Sales before the first
/// paid booking.

final class HostHasSalesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<bool>, String> {
  HostHasSalesFamily._()
    : super(
        retry: null,
        name: r'hostHasSalesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the organizer has sold anything yet, for Sales before the first
  /// paid booking.

  HostHasSalesProvider call(String organizerId) =>
      HostHasSalesProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostHasSalesProvider';
}

/// One month's totals, kept apart per currency when the server can; else
/// added up from the sales themselves. The screen refetches it when that month's sales
/// listener changes.

@ProviderFor(hostSalesSummary)
final hostSalesSummaryProvider = HostSalesSummaryFamily._();

/// One month's totals, kept apart per currency when the server can; else
/// added up from the sales themselves. The screen refetches it when that month's sales
/// listener changes.

final class HostSalesSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostSalesSummary>,
          HostSalesSummary,
          FutureOr<HostSalesSummary>
        >
    with $FutureModifier<HostSalesSummary>, $FutureProvider<HostSalesSummary> {
  /// One month's totals, kept apart per currency when the server can; else
  /// added up from the sales themselves. The screen refetches it when that month's sales
  /// listener changes.
  HostSalesSummaryProvider._({
    required HostSalesSummaryFamily super.from,
    required ({String organizerId, HostSalesMonth month}) super.argument,
  }) : super(
         retry: null,
         name: r'hostSalesSummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostSalesSummaryHash();

  @override
  String toString() {
    return r'hostSalesSummaryProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<HostSalesSummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostSalesSummary> create(Ref ref) {
    final argument =
        this.argument as ({String organizerId, HostSalesMonth month});
    return hostSalesSummary(
      ref,
      organizerId: argument.organizerId,
      month: argument.month,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostSalesSummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostSalesSummaryHash() => r'd44127a91d065d0b68bb91bd33e0d75a10fdd719';

/// One month's totals, kept apart per currency when the server can; else
/// added up from the sales themselves. The screen refetches it when that month's sales
/// listener changes.

final class HostSalesSummaryFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<HostSalesSummary>,
          ({String organizerId, HostSalesMonth month})
        > {
  HostSalesSummaryFamily._()
    : super(
        retry: null,
        name: r'hostSalesSummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One month's totals, kept apart per currency when the server can; else
  /// added up from the sales themselves. The screen refetches it when that month's sales
  /// listener changes.

  HostSalesSummaryProvider call({
    required String organizerId,
    required HostSalesMonth month,
  }) => HostSalesSummaryProvider._(
    argument: (organizerId: organizerId, month: month),
    from: this,
  );

  @override
  String toString() => r'hostSalesSummaryProvider';
}
