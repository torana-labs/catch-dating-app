import 'dart:async';
import 'dart:math';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/forms/forms_screen.dart';
import 'package:catch_host_app/live/formats/formats_rules_body.dart';
import 'package:catch_host_app/live/formats/formats_rules_controller.dart';
import 'package:catch_host_app/live/formats/formats_rules_state.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_host_app/live/formats/widgets/formats_rule_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/domain/event_success_assignment_features.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Grouping by form answers, on the day theme: the rules that use booking
/// answers to shape groups, with the rule sheet over them.
///
/// It watches [hostFormatsRulesControllerProvider]. Adding, changing or
/// removing a rule saves the whole set with the existing
/// `configureEventAssignmentFeatures`, fenced by the rules revision, then
/// asks for the preview again: the preview is a callable, not a listener.
/// Rules never grant answer use; each guest still agrees on their own.
class HostFormatsRulesScreen extends ConsumerStatefulWidget {
  const HostFormatsRulesScreen({
    super.key,
    required this.event,
    this.adding = false,
  });

  final Event event;

  /// Opens with the rule sheet up, for previews.
  final bool adding;

  @override
  ConsumerState<HostFormatsRulesScreen> createState() =>
      _HostFormatsRulesScreenState();
}

class _HostFormatsRulesScreenState
    extends ConsumerState<HostFormatsRulesScreen> {
  late bool _sheet = widget.adding;
  HostFormatsRule? _editing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(hostFormatsRulesControllerProvider(event));
    final saving = ref
        .watch(EventSuccessController.configureAssignmentFeaturesMutation)
        .isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [EventSuccessController.configureAssignmentFeaturesMutation],
      errorContext: AppErrorContext.event,
    );
    final open = _sheet && state.status == HostFormatsRulesStatus.ready;
    return PopScope(
      canPop: !open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && open) setState(_close);
      },
      child: CatchRoot(
        format: CatchFormat.courts,
        child: CatchScreen(
          key: const ValueKey<String>('host-formats-rules-screen'),
          topBar: hostFormatsToolTopBar(
            context,
            event: event,
            title: l10n.hostFormatsRulesTitle,
          ),
          body: HostFormatsRulesBody(
            state: state,
            onAdd: () => setState(() {
              _editing = null;
              _sheet = true;
            }),
            onAddQuestion: () => _openForm(state),
            onOpen: (rule) => setState(() {
              _editing = rule;
              _sheet = true;
            }),
            onRetry: () =>
                ref.invalidate(hostFormatsRulesPreviewProvider(event.id)),
          ),
          overlay: open
              ? HostFormatsRuleSheet(
                  key: ValueKey<String?>(_editing?.rule.featureId),
                  sources: state.sources,
                  current: _editing?.rule,
                  coverage: _editing?.coverage,
                  typedAnswers: _editing?.typedAnswers,
                  saving: saving,
                  onSave: (rule, typed) => unawaited(_save(state, rule, typed)),
                  onRemove: () => unawaited(_save(state, null, null)),
                )
              : null,
        ),
      ),
    );
  }

  /// Opens the questions of the event's booking form, or the start of a
  /// new form when the event has none.
  void _openForm(HostFormatsRulesState state) {
    final organizerId = widget.event.organizerId;
    final form = state.sources.firstOrNull;
    if (form == null) {
      openHostNewForm(context, organizerId);
      return;
    }
    context.pushNamed(
      Routes.hostFormBuilderScreen.name,
      pathParameters: {'formId': form.formId},
      queryParameters: {'organizerId': organizerId, 'view': 'questions'},
    );
  }

  void _close() {
    _sheet = false;
    _editing = null;
  }

  /// Saves the rules with [rule] added or put in place of the one being
  /// changed; a null [rule] removes it. [typed] is what its typed answers
  /// were sorted into, or null to leave every rule's sorting alone.
  Future<void> _save(
    HostFormatsRulesState state,
    EventSuccessAssignmentFeatureRule? rule,
    List<EventSuccessTypedAnswerGroup>? typed,
  ) async {
    final replaced = _editing?.rule.featureId;
    final kept = [
      for (final saved in state.rules)
        if (saved.rule.featureId != replaced &&
            saved.rule.featureId != rule?.featureId)
          saved,
    ];
    final rules = [for (final saved in kept) saved.rule, ?rule];
    final random = Random.secure();
    final requestId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final saved = context.l10n.hostFormatsRulesSaved;
    try {
      await EventSuccessController.configureAssignmentFeaturesMutation.run(
        ref,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .configureAssignmentFeatures(
              eventId: widget.event.id,
              expectedRevision: state.revision,
              requestId: 'rules:$requestId',
              rules: rules,
              typedAnswers: rule == null || typed == null
                  ? null
                  : {
                      for (final saved in kept)
                        saved.rule.featureId: ?saved.typedAnswers,
                      rule.featureId: typed,
                    },
            ),
      );
    } on Object {
      // The mutation's error shows as a notice.
      return;
    }
    if (!mounted) return;
    ref.invalidate(hostFormatsRulesPreviewProvider(widget.event.id));
    setState(_close);
    showCatchNotice(context, saved);
  }
}
