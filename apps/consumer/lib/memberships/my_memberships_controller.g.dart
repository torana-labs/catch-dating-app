// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'my_memberships_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the change on its way, so only that button spins while the
/// rest wait; null at rest.

@ProviderFor(MyMembershipsController)
final myMembershipsControllerProvider = MyMembershipsControllerProvider._();

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the change on its way, so only that button spins while the
/// rest wait; null at rest.
final class MyMembershipsControllerProvider
    extends $NotifierProvider<MyMembershipsController, MembershipChange?> {
  /// Member self-serve pause, resume and cancel-at-period-end.
  ///
  /// Its state is the change on its way, so only that button spins while the
  /// rest wait; null at rest.
  MyMembershipsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myMembershipsControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myMembershipsControllerHash();

  @$internal
  @override
  MyMembershipsController create() => MyMembershipsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MembershipChange? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MembershipChange?>(value),
    );
  }
}

String _$myMembershipsControllerHash() =>
    r'b71a2ab51c81ff30f42e3e0e375778e6e768512b';

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the change on its way, so only that button spins while the
/// rest wait; null at rest.

abstract class _$MyMembershipsController extends $Notifier<MembershipChange?> {
  MembershipChange? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MembershipChange?, MembershipChange?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MembershipChange?, MembershipChange?>,
              MembershipChange?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
