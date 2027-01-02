// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'guest_form_check_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(guestFormCheck)
final guestFormCheckProvider = GuestFormCheckProvider._();

final class GuestFormCheckProvider
    extends $FunctionalProvider<GuestFormCheck, GuestFormCheck, GuestFormCheck>
    with $Provider<GuestFormCheck> {
  GuestFormCheckProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'guestFormCheckProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$guestFormCheckHash();

  @$internal
  @override
  $ProviderElement<GuestFormCheck> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  GuestFormCheck create(Ref ref) {
    return guestFormCheck(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GuestFormCheck value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GuestFormCheck>(value),
    );
  }
}

String _$guestFormCheckHash() => r'e8add0bfa3c07afa2b5b94010fc51ddd18929950';
