// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rehearsal_practice_actions.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A practice command is on its way.

@ProviderFor(hostRehearsalPracticeBusy)
final hostRehearsalPracticeBusyProvider = HostRehearsalPracticeBusyFamily._();

/// A practice command is on its way.

final class HostRehearsalPracticeBusyProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// A practice command is on its way.
  HostRehearsalPracticeBusyProvider._({
    required HostRehearsalPracticeBusyFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostRehearsalPracticeBusyProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostRehearsalPracticeBusyHash();

  @override
  String toString() {
    return r'hostRehearsalPracticeBusyProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as String;
    return hostRehearsalPracticeBusy(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostRehearsalPracticeBusyProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostRehearsalPracticeBusyHash() =>
    r'3ca53e396c6269f2555f8d16c5e0e5f50dc00c39';

/// A practice command is on its way.

final class HostRehearsalPracticeBusyFamily extends $Family
    with $FunctionalFamilyOverride<bool, String> {
  HostRehearsalPracticeBusyFamily._()
    : super(
        retry: null,
        name: r'hostRehearsalPracticeBusyProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// A practice command is on its way.

  HostRehearsalPracticeBusyProvider call(String sessionId) =>
      HostRehearsalPracticeBusyProvider._(argument: sessionId, from: this);

  @override
  String toString() => r'hostRehearsalPracticeBusyProvider';
}
