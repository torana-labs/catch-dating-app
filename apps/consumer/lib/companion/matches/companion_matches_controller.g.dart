// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'companion_matches_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Who the guest plays for in one draw. A new [draw] can change it; a result
/// never does.

@ProviderFor(companionPlaying)
final companionPlayingProvider = CompanionPlayingFamily._();

/// Who the guest plays for in one draw. A new [draw] can change it; a result
/// never does.

final class CompanionPlayingProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<EventEntryPlaying>>,
          List<EventEntryPlaying>,
          FutureOr<List<EventEntryPlaying>>
        >
    with
        $FutureModifier<List<EventEntryPlaying>>,
        $FutureProvider<List<EventEntryPlaying>> {
  /// Who the guest plays for in one draw. A new [draw] can change it; a result
  /// never does.
  CompanionPlayingProvider._({
    required CompanionPlayingFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'companionPlayingProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$companionPlayingHash();

  @override
  String toString() {
    return r'companionPlayingProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<List<EventEntryPlaying>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<EventEntryPlaying>> create(Ref ref) {
    final argument = this.argument as (String, String);
    return companionPlaying(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is CompanionPlayingProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$companionPlayingHash() => r'b91de371e04af8ec1b8faca421e3f47fade731fe';

/// Who the guest plays for in one draw. A new [draw] can change it; a result
/// never does.

final class CompanionPlayingFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<EventEntryPlaying>>,
          (String, String)
        > {
  CompanionPlayingFamily._()
    : super(
        retry: null,
        name: r'companionPlayingProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Who the guest plays for in one draw. A new [draw] can change it; a result
  /// never does.

  CompanionPlayingProvider call(String eventId, String draw) =>
      CompanionPlayingProvider._(argument: (eventId, draw), from: this);

  @override
  String toString() => r'companionPlayingProvider';
}

/// One guest's matches, or their turn when [turns].

@ProviderFor(companionMatches)
final companionMatchesProvider = CompanionMatchesFamily._();

/// One guest's matches, or their turn when [turns].

final class CompanionMatchesProvider
    extends
        $FunctionalProvider<
          CompanionMatchesState,
          CompanionMatchesState,
          CompanionMatchesState
        >
    with $Provider<CompanionMatchesState> {
  /// One guest's matches, or their turn when [turns].
  CompanionMatchesProvider._({
    required CompanionMatchesFamily super.from,
    required (String, {bool turns}) super.argument,
  }) : super(
         retry: null,
         name: r'companionMatchesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$companionMatchesHash();

  @override
  String toString() {
    return r'companionMatchesProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<CompanionMatchesState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CompanionMatchesState create(Ref ref) {
    final argument = this.argument as (String, {bool turns});
    return companionMatches(ref, argument.$1, turns: argument.turns);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CompanionMatchesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CompanionMatchesState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CompanionMatchesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$companionMatchesHash() => r'369d11796ca96e244230bdd3c25d9a22e2c86dea';

/// One guest's matches, or their turn when [turns].

final class CompanionMatchesFamily extends $Family
    with
        $FunctionalFamilyOverride<
          CompanionMatchesState,
          (String, {bool turns})
        > {
  CompanionMatchesFamily._()
    : super(
        retry: null,
        name: r'companionMatchesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One guest's matches, or their turn when [turns].

  CompanionMatchesProvider call(String eventId, {required bool turns}) =>
      CompanionMatchesProvider._(argument: (eventId, turns: turns), from: this);

  @override
  String toString() => r'companionMatchesProvider';
}
