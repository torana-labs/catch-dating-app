// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_onboarded_connection_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reads an organizer's onboarded account through the provider's refresh
/// callable, which asks the provider and rewrites the connection document,
/// and opens the provider's hosted onboarding. Returning from the browser is
/// no proof onboarding finished, so the account is read again each time the
/// app comes back to the front until it is ready.

@ProviderFor(HostOnboardedConnectionController)
final hostOnboardedConnectionControllerProvider =
    HostOnboardedConnectionControllerFamily._();

/// Reads an organizer's onboarded account through the provider's refresh
/// callable, which asks the provider and rewrites the connection document,
/// and opens the provider's hosted onboarding. Returning from the browser is
/// no proof onboarding finished, so the account is read again each time the
/// app comes back to the front until it is ready.
final class HostOnboardedConnectionControllerProvider
    extends
        $AsyncNotifierProvider<
          HostOnboardedConnectionController,
          HostOnboardedConnectionState
        > {
  /// Reads an organizer's onboarded account through the provider's refresh
  /// callable, which asks the provider and rewrites the connection document,
  /// and opens the provider's hosted onboarding. Returning from the browser is
  /// no proof onboarding finished, so the account is read again each time the
  /// app comes back to the front until it is ready.
  HostOnboardedConnectionControllerProvider._({
    required HostOnboardedConnectionControllerFamily super.from,
    required (String, HostPaymentProvider) super.argument,
  }) : super(
         retry: null,
         name: r'hostOnboardedConnectionControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() =>
      _$hostOnboardedConnectionControllerHash();

  @override
  String toString() {
    return r'hostOnboardedConnectionControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HostOnboardedConnectionController create() =>
      HostOnboardedConnectionController();

  @override
  bool operator ==(Object other) {
    return other is HostOnboardedConnectionControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostOnboardedConnectionControllerHash() =>
    r'ac24018156ae11671c9a4d60e6b56f3c3c23eeb8';

/// Reads an organizer's onboarded account through the provider's refresh
/// callable, which asks the provider and rewrites the connection document,
/// and opens the provider's hosted onboarding. Returning from the browser is
/// no proof onboarding finished, so the account is read again each time the
/// app comes back to the front until it is ready.

final class HostOnboardedConnectionControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostOnboardedConnectionController,
          AsyncValue<HostOnboardedConnectionState>,
          HostOnboardedConnectionState,
          FutureOr<HostOnboardedConnectionState>,
          (String, HostPaymentProvider)
        > {
  HostOnboardedConnectionControllerFamily._()
    : super(
        retry: null,
        name: r'hostOnboardedConnectionControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Reads an organizer's onboarded account through the provider's refresh
  /// callable, which asks the provider and rewrites the connection document,
  /// and opens the provider's hosted onboarding. Returning from the browser is
  /// no proof onboarding finished, so the account is read again each time the
  /// app comes back to the front until it is ready.

  HostOnboardedConnectionControllerProvider call(
    String organizerId,
    HostPaymentProvider provider,
  ) => HostOnboardedConnectionControllerProvider._(
    argument: (organizerId, provider),
    from: this,
  );

  @override
  String toString() => r'hostOnboardedConnectionControllerProvider';
}

/// Reads an organizer's onboarded account through the provider's refresh
/// callable, which asks the provider and rewrites the connection document,
/// and opens the provider's hosted onboarding. Returning from the browser is
/// no proof onboarding finished, so the account is read again each time the
/// app comes back to the front until it is ready.

abstract class _$HostOnboardedConnectionController
    extends $AsyncNotifier<HostOnboardedConnectionState> {
  late final _$args = ref.$arg as (String, HostPaymentProvider);
  String get organizerId => _$args.$1;
  HostPaymentProvider get provider => _$args.$2;

  FutureOr<HostOnboardedConnectionState> build(
    String organizerId,
    HostPaymentProvider provider,
  );
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<HostOnboardedConnectionState>,
              HostOnboardedConnectionState
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<HostOnboardedConnectionState>,
                HostOnboardedConnectionState
              >,
              AsyncValue<HostOnboardedConnectionState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
