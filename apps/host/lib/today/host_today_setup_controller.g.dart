// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_today_setup_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether this account hid the optional setup for this organizer on this
/// device.

@ProviderFor(hostTodaySetupPreference)
final hostTodaySetupPreferenceProvider = HostTodaySetupPreferenceFamily._();

/// Whether this account hid the optional setup for this organizer on this
/// device.

final class HostTodaySetupPreferenceProvider
    extends
        $FunctionalProvider<
          AsyncValue<HostTodayPreference>,
          HostTodayPreference,
          FutureOr<HostTodayPreference>
        >
    with
        $FutureModifier<HostTodayPreference>,
        $FutureProvider<HostTodayPreference> {
  /// Whether this account hid the optional setup for this organizer on this
  /// device.
  HostTodaySetupPreferenceProvider._({
    required HostTodaySetupPreferenceFamily super.from,
    required HostTodayPreferenceScope super.argument,
  }) : super(
         retry: null,
         name: r'hostTodaySetupPreferenceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostTodaySetupPreferenceHash();

  @override
  String toString() {
    return r'hostTodaySetupPreferenceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<HostTodayPreference> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<HostTodayPreference> create(Ref ref) {
    final argument = this.argument as HostTodayPreferenceScope;
    return hostTodaySetupPreference(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostTodaySetupPreferenceProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostTodaySetupPreferenceHash() =>
    r'7c0dde6f4ac55c6eb387d762787460f496e6570d';

/// Whether this account hid the optional setup for this organizer on this
/// device.

final class HostTodaySetupPreferenceFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<HostTodayPreference>,
          HostTodayPreferenceScope
        > {
  HostTodaySetupPreferenceFamily._()
    : super(
        retry: null,
        name: r'hostTodaySetupPreferenceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether this account hid the optional setup for this organizer on this
  /// device.

  HostTodaySetupPreferenceProvider call(HostTodayPreferenceScope scope) =>
      HostTodaySetupPreferenceProvider._(argument: scope, from: this);

  @override
  String toString() => r'hostTodaySetupPreferenceProvider';
}

/// Whether the organizer has finished a practice event, as a listener.

@ProviderFor(hostTodayPracticeDone)
final hostTodayPracticeDoneProvider = HostTodayPracticeDoneFamily._();

/// Whether the organizer has finished a practice event, as a listener.

final class HostTodayPracticeDoneProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the organizer has finished a practice event, as a listener.
  HostTodayPracticeDoneProvider._({
    required HostTodayPracticeDoneFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostTodayPracticeDoneProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostTodayPracticeDoneHash();

  @override
  String toString() {
    return r'hostTodayPracticeDoneProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    final argument = this.argument as String;
    return hostTodayPracticeDone(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is HostTodayPracticeDoneProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostTodayPracticeDoneHash() =>
    r'7d800d617fcf403a6c46a26e24e3c2906a136ce5';

/// Whether the organizer has finished a practice event, as a listener.

final class HostTodayPracticeDoneFamily extends $Family
    with $FunctionalFamilyOverride<Stream<bool>, String> {
  HostTodayPracticeDoneFamily._()
    : super(
        retry: null,
        name: r'hostTodayPracticeDoneProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the organizer has finished a practice event, as a listener.

  HostTodayPracticeDoneProvider call(String organizerId) =>
      HostTodayPracticeDoneProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostTodayPracticeDoneProvider';
}

/// The optional setup the organizer still has to do, in the order it is
/// listed, or none once it is hidden. Today offers it and the Organizer tab
/// asks for the page, so hiding it hides both.
///
/// A step is offered only when the server says it is not done. While a read
/// is on its way, or when it failed, its step is left out: not knowing is no
/// reason to ask a host for work they may have done.

@ProviderFor(hostTodaySetup)
final hostTodaySetupProvider = HostTodaySetupFamily._();

/// The optional setup the organizer still has to do, in the order it is
/// listed, or none once it is hidden. Today offers it and the Organizer tab
/// asks for the page, so hiding it hides both.
///
/// A step is offered only when the server says it is not done. While a read
/// is on its way, or when it failed, its step is left out: not knowing is no
/// reason to ask a host for work they may have done.

final class HostTodaySetupProvider
    extends
        $FunctionalProvider<
          List<HostAttentionItem>,
          List<HostAttentionItem>,
          List<HostAttentionItem>
        >
    with $Provider<List<HostAttentionItem>> {
  /// The optional setup the organizer still has to do, in the order it is
  /// listed, or none once it is hidden. Today offers it and the Organizer tab
  /// asks for the page, so hiding it hides both.
  ///
  /// A step is offered only when the server says it is not done. While a read
  /// is on its way, or when it failed, its step is left out: not knowing is no
  /// reason to ask a host for work they may have done.
  HostTodaySetupProvider._({
    required HostTodaySetupFamily super.from,
    required OrganizerTabRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostTodaySetupProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostTodaySetupHash();

  @override
  String toString() {
    return r'hostTodaySetupProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<HostAttentionItem>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<HostAttentionItem> create(Ref ref) {
    final argument = this.argument as OrganizerTabRequest;
    return hostTodaySetup(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<HostAttentionItem> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<HostAttentionItem>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostTodaySetupProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostTodaySetupHash() => r'097fd41852611cd5db93bd98f26cad44e9f2793b';

/// The optional setup the organizer still has to do, in the order it is
/// listed, or none once it is hidden. Today offers it and the Organizer tab
/// asks for the page, so hiding it hides both.
///
/// A step is offered only when the server says it is not done. While a read
/// is on its way, or when it failed, its step is left out: not knowing is no
/// reason to ask a host for work they may have done.

final class HostTodaySetupFamily extends $Family
    with
        $FunctionalFamilyOverride<
          List<HostAttentionItem>,
          OrganizerTabRequest
        > {
  HostTodaySetupFamily._()
    : super(
        retry: null,
        name: r'hostTodaySetupProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The optional setup the organizer still has to do, in the order it is
  /// listed, or none once it is hidden. Today offers it and the Organizer tab
  /// asks for the page, so hiding it hides both.
  ///
  /// A step is offered only when the server says it is not done. While a read
  /// is on its way, or when it failed, its step is left out: not knowing is no
  /// reason to ask a host for work they may have done.

  HostTodaySetupProvider call(OrganizerTabRequest request) =>
      HostTodaySetupProvider._(argument: request, from: this);

  @override
  String toString() => r'hostTodaySetupProvider';
}

/// Hides the optional setup.

@ProviderFor(HostTodaySetupController)
final hostTodaySetupControllerProvider = HostTodaySetupControllerProvider._();

/// Hides the optional setup.
final class HostTodaySetupControllerProvider
    extends $NotifierProvider<HostTodaySetupController, void> {
  /// Hides the optional setup.
  HostTodaySetupControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostTodaySetupControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostTodaySetupControllerHash();

  @$internal
  @override
  HostTodaySetupController create() => HostTodaySetupController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostTodaySetupControllerHash() =>
    r'0723f6de4de852b3c668a73b58ebbb5ebdb604e1';

/// Hides the optional setup.

abstract class _$HostTodaySetupController extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
