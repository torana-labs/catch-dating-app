// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_alert_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The command that resolves live alerts.

@ProviderFor(hostStaffAlertActions)
final hostStaffAlertActionsProvider = HostStaffAlertActionsProvider._();

/// The command that resolves live alerts.

final class HostStaffAlertActionsProvider
    extends
        $FunctionalProvider<
          HostStaffAlertActions,
          HostStaffAlertActions,
          HostStaffAlertActions
        >
    with $Provider<HostStaffAlertActions> {
  /// The command that resolves live alerts.
  HostStaffAlertActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostStaffAlertActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostStaffAlertActionsHash();

  @$internal
  @override
  $ProviderElement<HostStaffAlertActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostStaffAlertActions create(Ref ref) {
    return hostStaffAlertActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostStaffAlertActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostStaffAlertActions>(value),
    );
  }
}

String _$hostStaffAlertActionsHash() =>
    r'987b6c54ff43ffc8b114f937b5690720120f039d';
