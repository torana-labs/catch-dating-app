// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_landing.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether Host has already sent [uid] to its landing this session.
///
/// Host routes there once, after sign-in or at launch. "How will you host?"
/// is a place to arrive, not a lock: leaving it for Today stays on Today's
/// empty state until the next session.

@ProviderFor(HostLandingRouted)
final hostLandingRoutedProvider = HostLandingRoutedFamily._();

/// Whether Host has already sent [uid] to its landing this session.
///
/// Host routes there once, after sign-in or at launch. "How will you host?"
/// is a place to arrive, not a lock: leaving it for Today stays on Today's
/// empty state until the next session.
final class HostLandingRoutedProvider
    extends $NotifierProvider<HostLandingRouted, bool> {
  /// Whether Host has already sent [uid] to its landing this session.
  ///
  /// Host routes there once, after sign-in or at launch. "How will you host?"
  /// is a place to arrive, not a lock: leaving it for Today stays on Today's
  /// empty state until the next session.
  HostLandingRoutedProvider._({
    required HostLandingRoutedFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostLandingRoutedProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostLandingRoutedHash();

  @override
  String toString() {
    return r'hostLandingRoutedProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostLandingRouted create() => HostLandingRouted();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostLandingRoutedProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostLandingRoutedHash() => r'adae34adb733619ec036c6b7ed2e5a41eaaf4585';

/// Whether Host has already sent [uid] to its landing this session.
///
/// Host routes there once, after sign-in or at launch. "How will you host?"
/// is a place to arrive, not a lock: leaving it for Today stays on Today's
/// empty state until the next session.

final class HostLandingRoutedFamily extends $Family
    with $ClassFamilyOverride<HostLandingRouted, bool, bool, bool, String> {
  HostLandingRoutedFamily._()
    : super(
        retry: null,
        name: r'hostLandingRoutedProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether Host has already sent [uid] to its landing this session.
  ///
  /// Host routes there once, after sign-in or at launch. "How will you host?"
  /// is a place to arrive, not a lock: leaving it for Today stays on Today's
  /// empty state until the next session.

  HostLandingRoutedProvider call(String uid) =>
      HostLandingRoutedProvider._(argument: uid, from: this);

  @override
  String toString() => r'hostLandingRoutedProvider';
}

/// Whether Host has already sent [uid] to its landing this session.
///
/// Host routes there once, after sign-in or at launch. "How will you host?"
/// is a place to arrive, not a lock: leaving it for Today stays on Today's
/// empty state until the next session.

abstract class _$HostLandingRouted extends $Notifier<bool> {
  late final _$args = ref.$arg as String;
  String get uid => _$args;

  bool build(String uid);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// The signed-in account's verified number, as an organizer would type it to
/// add the account to a team; null while signed out or without a number.
///
/// The number is a detail of the join panel: it stays hidden, with its share
/// button, until the auth read answers, and the panel's note still tells the
/// person what to do without it.

@ProviderFor(hostSignedInPhone)
final hostSignedInPhoneProvider = HostSignedInPhoneProvider._();

/// The signed-in account's verified number, as an organizer would type it to
/// add the account to a team; null while signed out or without a number.
///
/// The number is a detail of the join panel: it stays hidden, with its share
/// button, until the auth read answers, and the panel's note still tells the
/// person what to do without it.

final class HostSignedInPhoneProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  /// The signed-in account's verified number, as an organizer would type it to
  /// add the account to a team; null while signed out or without a number.
  ///
  /// The number is a detail of the join panel: it stays hidden, with its share
  /// button, until the auth read answers, and the panel's note still tells the
  /// person what to do without it.
  HostSignedInPhoneProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostSignedInPhoneProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostSignedInPhoneHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return hostSignedInPhone(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$hostSignedInPhoneHash() => r'd3b0204889402ead15aeba23551c58652bd00743';
