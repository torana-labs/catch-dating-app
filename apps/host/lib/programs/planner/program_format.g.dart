// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_format.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program. The program page underneath already
/// holds this read; until it lands the page shows the default color.

@ProviderFor(hostProgramFormat)
final hostProgramFormatProvider = HostProgramFormatFamily._();

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program. The program page underneath already
/// holds this read; until it lands the page shows the default color.

final class HostProgramFormatProvider
    extends $FunctionalProvider<CatchFormat, CatchFormat, CatchFormat>
    with $Provider<CatchFormat> {
  /// The color the planner picked for [programId], for a page that reads its
  /// own view rather than the program. The program page underneath already
  /// holds this read; until it lands the page shows the default color.
  HostProgramFormatProvider._({
    required HostProgramFormatFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramFormatProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramFormatHash();

  @override
  String toString() {
    return r'hostProgramFormatProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<CatchFormat> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CatchFormat create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramFormat(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CatchFormat value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CatchFormat>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramFormatProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramFormatHash() => r'0ef5cc9fa0cf4ee05b5214257d27a94119271a09';

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program. The program page underneath already
/// holds this read; until it lands the page shows the default color.

final class HostProgramFormatFamily extends $Family
    with $FunctionalFamilyOverride<CatchFormat, String> {
  HostProgramFormatFamily._()
    : super(
        retry: null,
        name: r'hostProgramFormatProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The color the planner picked for [programId], for a page that reads its
  /// own view rather than the program. The program page underneath already
  /// holds this read; until it lands the page shows the default color.

  HostProgramFormatProvider call(String programId) =>
      HostProgramFormatProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramFormatProvider';
}
