// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'form_draft_store.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(formDraftStore)
final formDraftStoreProvider = FormDraftStoreProvider._();

final class FormDraftStoreProvider
    extends $FunctionalProvider<FormDraftStore, FormDraftStore, FormDraftStore>
    with $Provider<FormDraftStore> {
  FormDraftStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'formDraftStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$formDraftStoreHash();

  @$internal
  @override
  $ProviderElement<FormDraftStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  FormDraftStore create(Ref ref) {
    return formDraftStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FormDraftStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FormDraftStore>(value),
    );
  }
}

String _$formDraftStoreHash() => r'e4835db5fe4952d129c3d5db143f5f90fcfb4949';
