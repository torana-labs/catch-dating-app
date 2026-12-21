// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_payment_account_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(hostPaymentAccountRepository)
final hostPaymentAccountRepositoryProvider =
    HostPaymentAccountRepositoryProvider._();

final class HostPaymentAccountRepositoryProvider
    extends
        $FunctionalProvider<
          HostPaymentAccountRepository,
          HostPaymentAccountRepository,
          HostPaymentAccountRepository
        >
    with $Provider<HostPaymentAccountRepository> {
  HostPaymentAccountRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostPaymentAccountRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostPaymentAccountRepositoryHash();

  @$internal
  @override
  $ProviderElement<HostPaymentAccountRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostPaymentAccountRepository create(Ref ref) {
    return hostPaymentAccountRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPaymentAccountRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPaymentAccountRepository>(value),
    );
  }
}

String _$hostPaymentAccountRepositoryHash() =>
    r'3f140c91a7555cfd0d87c95886efb2a8b0f9adf3';
