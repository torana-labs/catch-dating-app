// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_whatsapp_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostWhatsappRepository)
final hostWhatsappRepositoryProvider = HostWhatsappRepositoryProvider._();

final class HostWhatsappRepositoryProvider
    extends
        $FunctionalProvider<
          HostWhatsappRepository,
          HostWhatsappRepository,
          HostWhatsappRepository
        >
    with $Provider<HostWhatsappRepository> {
  HostWhatsappRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostWhatsappRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostWhatsappRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostWhatsappRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostWhatsappRepository create(Ref ref) {
    return hostWhatsappRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostWhatsappRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostWhatsappRepository>(value),
    );
  }
}

String _$hostWhatsappRepositoryHash() =>
    r'bcdbeca4f97cf2f47e014ce7f5f8b9ea2a4a56d7';

@ProviderFor(hostMessagingSetup)
final hostMessagingSetupProvider = HostMessagingSetupFamily._();

final class HostMessagingSetupProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostMessagingSetup>,
          HostMessagingSetup,
          FutureOr<HostMessagingSetup>
        >
    with
        $FutureModifier<HostMessagingSetup>,
        $FutureProvider<HostMessagingSetup> {
  HostMessagingSetupProvider._({
    required HostMessagingSetupFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostMessagingSetupProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostMessagingSetupHash();

  @override
  String toString() {
    return r'hostMessagingSetupProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<HostMessagingSetup> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostMessagingSetup> create(Ref ref) {
    final argument = this.argument as String;
    return hostMessagingSetup(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostMessagingSetupProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostMessagingSetupHash() =>
    r'e047395211c32a056031e933e9813ba5574df8bd';

final class HostMessagingSetupFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<HostMessagingSetup>, String> {
  HostMessagingSetupFamily._()
    : super(
        retry: null,
        name: r'hostMessagingSetupProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  HostMessagingSetupProvider call(String organizerId) =>
      HostMessagingSetupProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostMessagingSetupProvider';
}

/// The organizer's WhatsApp threads, a page at a time, every row shown
/// live. Threads past their retention are left out.

@ProviderFor(HostWhatsappThreadPages)
final hostWhatsappThreadPagesProvider = HostWhatsappThreadPagesFamily._();

/// The organizer's WhatsApp threads, a page at a time, every row shown
/// live. Threads past their retention are left out.
final class HostWhatsappThreadPagesProvider
    extends
        $StreamNotifierProvider<
          HostWhatsappThreadPages,
          LivePages<HostWhatsappThreadSummary>
        > {
  /// The organizer's WhatsApp threads, a page at a time, every row shown
  /// live. Threads past their retention are left out.
  HostWhatsappThreadPagesProvider._({
    required HostWhatsappThreadPagesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostWhatsappThreadPagesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostWhatsappThreadPagesHash();

  @override
  String toString() {
    return r'hostWhatsappThreadPagesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostWhatsappThreadPages create() => HostWhatsappThreadPages();

  @override
  bool operator ==(Object other) {
    return other is HostWhatsappThreadPagesProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostWhatsappThreadPagesHash() =>
    r'e0e733faced34f3b94b5145d7eb52a7aca621970';

/// The organizer's WhatsApp threads, a page at a time, every row shown
/// live. Threads past their retention are left out.

final class HostWhatsappThreadPagesFamily extends $Family
    with
        $ClassFamilyOverride<
          HostWhatsappThreadPages,
          AsyncValue<LivePages<HostWhatsappThreadSummary>>,
          LivePages<HostWhatsappThreadSummary>,
          Stream<LivePages<HostWhatsappThreadSummary>>,
          String
        > {
  HostWhatsappThreadPagesFamily._()
    : super(
        retry: null,
        name: r'hostWhatsappThreadPagesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's WhatsApp threads, a page at a time, every row shown
  /// live. Threads past their retention are left out.

  HostWhatsappThreadPagesProvider call(String organizerId) =>
      HostWhatsappThreadPagesProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostWhatsappThreadPagesProvider';
}

/// The organizer's WhatsApp threads, a page at a time, every row shown
/// live. Threads past their retention are left out.

abstract class _$HostWhatsappThreadPages
    extends $StreamNotifier<LivePages<HostWhatsappThreadSummary>> {
  late final _$args = ref.$arg as String;
  String get organizerId => _$args;

  Stream<LivePages<HostWhatsappThreadSummary>> build(String organizerId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<LivePages<HostWhatsappThreadSummary>>,
              LivePages<HostWhatsappThreadSummary>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<LivePages<HostWhatsappThreadSummary>>,
                LivePages<HostWhatsappThreadSummary>
              >,
              AsyncValue<LivePages<HostWhatsappThreadSummary>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
