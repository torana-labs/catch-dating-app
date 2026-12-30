// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'conversation_program_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The program an Inbox scope names, once its own view says it belongs to
/// this organizer.
///
/// The latest-50 program menu is a navigation convenience, not authority.
/// This reads the exact program's view, which rules admit only its setup
/// readers to. Only its identity and title are watched, so a setup-list
/// change does not run it again.

@ProviderFor(hostInboxProgram)
final hostInboxProgramProvider = HostInboxProgramFamily._();

/// The program an Inbox scope names, once its own view says it belongs to
/// this organizer.
///
/// The latest-50 program menu is a navigation convenience, not authority.
/// This reads the exact program's view, which rules admit only its setup
/// readers to. Only its identity and title are watched, so a setup-list
/// change does not run it again.

final class HostInboxProgramProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrganizerProgramSummary>,
          OrganizerProgramSummary,
          FutureOr<OrganizerProgramSummary>
        >
    with
        $FutureModifier<OrganizerProgramSummary>,
        $FutureProvider<OrganizerProgramSummary> {
  /// The program an Inbox scope names, once its own view says it belongs to
  /// this organizer.
  ///
  /// The latest-50 program menu is a navigation convenience, not authority.
  /// This reads the exact program's view, which rules admit only its setup
  /// readers to. Only its identity and title are watched, so a setup-list
  /// change does not run it again.
  HostInboxProgramProvider._({
    required HostInboxProgramFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostInboxProgramProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostInboxProgramHash();

  @override
  String toString() {
    return r'hostInboxProgramProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<OrganizerProgramSummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OrganizerProgramSummary> create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostInboxProgram(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is HostInboxProgramProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostInboxProgramHash() => r'dee38cd4dba62d9b0127b58b4004570097a2180e';

/// The program an Inbox scope names, once its own view says it belongs to
/// this organizer.
///
/// The latest-50 program menu is a navigation convenience, not authority.
/// This reads the exact program's view, which rules admit only its setup
/// readers to. Only its identity and title are watched, so a setup-list
/// change does not run it again.

final class HostInboxProgramFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<OrganizerProgramSummary>,
          (String, String)
        > {
  HostInboxProgramFamily._()
    : super(
        retry: null,
        name: r'hostInboxProgramProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The program an Inbox scope names, once its own view says it belongs to
  /// this organizer.
  ///
  /// The latest-50 program menu is a navigation convenience, not authority.
  /// This reads the exact program's view, which rules admit only its setup
  /// readers to. Only its identity and title are watched, so a setup-list
  /// change does not run it again.

  HostInboxProgramProvider call(String organizerId, String programId) =>
      HostInboxProgramProvider._(
        argument: (organizerId, programId),
        from: this,
      );

  @override
  String toString() => r'hostInboxProgramProvider';
}
