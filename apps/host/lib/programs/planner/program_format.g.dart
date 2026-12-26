// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_format.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program.
///
/// The color only adds a detail, so the page shows the default color while
/// the program loads and also when that read fails. The page's own content
/// reads carry its loading and failed states.

@ProviderFor(hostProgramFormat)
final hostProgramFormatProvider = HostProgramFormatFamily._();

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program.
///
/// The color only adds a detail, so the page shows the default color while
/// the program loads and also when that read fails. The page's own content
/// reads carry its loading and failed states.

final class HostProgramFormatProvider
    extends $FunctionalProvider<CatchFormat, CatchFormat, CatchFormat>
    with $Provider<CatchFormat> {
  /// The color the planner picked for [programId], for a page that reads its
  /// own view rather than the program.
  ///
  /// The color only adds a detail, so the page shows the default color while
  /// the program loads and also when that read fails. The page's own content
  /// reads carry its loading and failed states.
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

String _$hostProgramFormatHash() => r'1107bb37071eae17b5e6471007d3e52f9efdf865';

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program.
///
/// The color only adds a detail, so the page shows the default color while
/// the program loads and also when that read fails. The page's own content
/// reads carry its loading and failed states.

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
  /// own view rather than the program.
  ///
  /// The color only adds a detail, so the page shows the default color while
  /// the program loads and also when that read fails. The page's own content
  /// reads carry its loading and failed states.

  HostProgramFormatProvider call(String programId) =>
      HostProgramFormatProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramFormatProvider';
}
