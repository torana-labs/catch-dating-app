// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_key_connection_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HostKeyConnectionController)
final hostKeyConnectionControllerProvider =
    HostKeyConnectionControllerFamily._();

final class HostKeyConnectionControllerProvider
    extends
        $AsyncNotifierProvider<
          HostKeyConnectionController,
          HostKeyConnectionState
        > {
  HostKeyConnectionControllerProvider._({
    required HostKeyConnectionControllerFamily super.from,
    required (String, OrganizerKeyPaymentProvider) super.argument,
  }) : super(
         retry: null,
         name: r'hostKeyConnectionControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostKeyConnectionControllerHash();

  @override
  String toString() {
    return r'hostKeyConnectionControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HostKeyConnectionController create() => HostKeyConnectionController();

  @override
  bool operator ==(Object other) {
    return other is HostKeyConnectionControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostKeyConnectionControllerHash() =>
    r'd4178ca8f871f319bdb5e3419fc096c3b2351fd3';

final class HostKeyConnectionControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostKeyConnectionController,
          AsyncValue<HostKeyConnectionState>,
          HostKeyConnectionState,
          FutureOr<HostKeyConnectionState>,
          (String, OrganizerKeyPaymentProvider)
        > {
  HostKeyConnectionControllerFamily._()
    : super(
        retry: null,
        name: r'hostKeyConnectionControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  HostKeyConnectionControllerProvider call(
    String organizerId,
    OrganizerKeyPaymentProvider provider,
  ) => HostKeyConnectionControllerProvider._(
    argument: (organizerId, provider),
    from: this,
  );

  @override
  String toString() => r'hostKeyConnectionControllerProvider';
}

abstract class _$HostKeyConnectionController
    extends $AsyncNotifier<HostKeyConnectionState> {
  late final _$args = ref.$arg as (String, OrganizerKeyPaymentProvider);
  String get organizerId => _$args.$1;
  OrganizerKeyPaymentProvider get provider => _$args.$2;

  FutureOr<HostKeyConnectionState> build(
    String organizerId,
    OrganizerKeyPaymentProvider provider,
  );
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<HostKeyConnectionState>, HostKeyConnectionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<HostKeyConnectionState>,
                HostKeyConnectionState
              >,
              AsyncValue<HostKeyConnectionState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
