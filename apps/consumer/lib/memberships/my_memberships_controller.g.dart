// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'my_memberships_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the changes asked for and not done yet, one after the other,
/// so only their buttons spin.

@ProviderFor(MyMembershipsController)
final myMembershipsControllerProvider = MyMembershipsControllerProvider._();

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the changes asked for and not done yet, one after the other,
/// so only their buttons spin.
final class MyMembershipsControllerProvider
    extends $NotifierProvider<MyMembershipsController, List<MembershipChange>> {
  /// Member self-serve pause, resume and cancel-at-period-end.
  ///
  /// Its state is the changes asked for and not done yet, one after the other,
  /// so only their buttons spin.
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
  Override overrideWithValue(List<MembershipChange> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<MembershipChange>>(value),
    );
  }
}

String _$myMembershipsControllerHash() =>
    r'0cb5230705a5c946edb8fb261d98a4bcb26ddc46';

/// Member self-serve pause, resume and cancel-at-period-end.
///
/// Its state is the changes asked for and not done yet, one after the other,
/// so only their buttons spin.

abstract class _$MyMembershipsController
    extends $Notifier<List<MembershipChange>> {
  List<MembershipChange> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<List<MembershipChange>, List<MembershipChange>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<MembershipChange>, List<MembershipChange>>,
              List<MembershipChange>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
