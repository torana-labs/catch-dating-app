// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'form_draft_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The draft of one form: what this device kept from last time, and a way to
/// keep what is typed now. A device that cannot keep it leaves the form as
/// it was before there were drafts, and logs why.
///
/// [form] names the form and what it is about, such as the event a message
/// goes to, so two of them never share a draft.

@ProviderFor(FormDraftController)
final formDraftControllerProvider = FormDraftControllerFamily._();

/// The draft of one form: what this device kept from last time, and a way to
/// keep what is typed now. A device that cannot keep it leaves the form as
/// it was before there were drafts, and logs why.
///
/// [form] names the form and what it is about, such as the event a message
/// goes to, so two of them never share a draft.
final class FormDraftControllerProvider
    extends $AsyncNotifierProvider<FormDraftController, Map<String, Object?>?> {
  /// The draft of one form: what this device kept from last time, and a way to
  /// keep what is typed now. A device that cannot keep it leaves the form as
  /// it was before there were drafts, and logs why.
  ///
  /// [form] names the form and what it is about, such as the event a message
  /// goes to, so two of them never share a draft.
  FormDraftControllerProvider._({
    required FormDraftControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: noAutomaticRetry,
         name: r'formDraftControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$formDraftControllerHash();

  @override
  String toString() {
    return r'formDraftControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  FormDraftController create() => FormDraftController();

  @override
  bool operator ==(Object other) {
    return other is FormDraftControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$formDraftControllerHash() =>
    r'defb833b9288af390fa553709ae2aea254a78780';

/// The draft of one form: what this device kept from last time, and a way to
/// keep what is typed now. A device that cannot keep it leaves the form as
/// it was before there were drafts, and logs why.
///
/// [form] names the form and what it is about, such as the event a message
/// goes to, so two of them never share a draft.

final class FormDraftControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          FormDraftController,
          AsyncValue<Map<String, Object?>?>,
          Map<String, Object?>?,
          FutureOr<Map<String, Object?>?>,
          String
        > {
  FormDraftControllerFamily._()
    : super(
        retry: noAutomaticRetry,
        name: r'formDraftControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The draft of one form: what this device kept from last time, and a way to
  /// keep what is typed now. A device that cannot keep it leaves the form as
  /// it was before there were drafts, and logs why.
  ///
  /// [form] names the form and what it is about, such as the event a message
  /// goes to, so two of them never share a draft.

  FormDraftControllerProvider call(String form) =>
      FormDraftControllerProvider._(argument: form, from: this);

  @override
  String toString() => r'formDraftControllerProvider';
}

/// The draft of one form: what this device kept from last time, and a way to
/// keep what is typed now. A device that cannot keep it leaves the form as
/// it was before there were drafts, and logs why.
///
/// [form] names the form and what it is about, such as the event a message
/// goes to, so two of them never share a draft.

abstract class _$FormDraftController
    extends $AsyncNotifier<Map<String, Object?>?> {
  late final _$args = ref.$arg as String;
  String get form => _$args;

  FutureOr<Map<String, Object?>?> build(String form);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<Map<String, Object?>?>, Map<String, Object?>?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<Map<String, Object?>?>,
                Map<String, Object?>?
              >,
              AsyncValue<Map<String, Object?>?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
