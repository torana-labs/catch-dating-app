import 'dart:async';

import 'package:catch_host_app/organizer/page_proof_body.dart';
import 'package:catch_host_app/organizer/page_proof_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_page_proof.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Proving that the Instagram or Luma page this one was filled from is the
/// owner's, which publishing waits for: the ways that work for this page, then
/// a code and what to do with it. Closes with true once it is proven.
class OrganizerPageProofSheet extends ConsumerStatefulWidget {
  const OrganizerPageProofSheet({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<OrganizerPageProofSheet> createState() =>
      _OrganizerPageProofSheetState();
}

class _OrganizerPageProofSheetState
    extends ConsumerState<OrganizerPageProofSheet> {
  /// Why the code could not be copied.
  Object? _copyFailure;

  /// The way just picked.
  OrganizerProofMethod? _starting;

  /// Instagram did not open.
  bool _linkFailed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider = organizerPageProofControllerProvider(widget.organizerId);
    final controller = ref.read(provider.notifier);

    // A new try, or another way, leaves old failures behind.
    void start(OrganizerProofMethod method) {
      setState(() {
        _starting = method;
        _copyFailure = null;
        _linkFailed = false;
      });
      unawaited(controller.start(method));
    }

    Future<void> copy(BuildContext context, String code) async {
      setState(() => _copyFailure = null);
      try {
        // provider-graph: ownership-widget-async:_OrganizerPageProofSheetState.build:await:clipboardControllerProvider.copyText watch CAT156 -- Copying through the platform clipboard controller; the widget holds only why the last copy failed, to show it beside the button until the next try.
        await ref.read(clipboardControllerProvider).copyText(code);
        if (context.mounted) {
          showCatchNotice(
            context,
            context.l10n.hostPageProofCopied,
            tone: CatchNoticeTone.success,
          );
        }
      } on Object catch (error) {
        if (mounted) setState(() => _copyFailure = error);
      }
    }

    Future<void> openInstagram(String handle) async {
      setState(() => _linkFailed = false);
      var opened = false;
      try {
        // provider-graph: ownership-widget-async:_OrganizerPageProofSheetState.build:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opening the chat through the platform link controller; the widget holds only that it did not open, to say so until the next try.
        opened = await ref
            .read(externalLinkControllerProvider)
            .openExternal(Uri.https('ig.me', '/m/$handle'));
      } on Object {
        // Said in the sheet, like a link that did not open.
      }
      if (!opened && mounted) setState(() => _linkFailed = true);
    }

    ref.listen(provider, (previous, next) {
      if (next.asData?.value.verified ?? false) {
        Navigator.of(context).pop(true);
      }
    });
    final value = ref.watch(provider);
    final state = catchAsyncStateFromAsyncValue(value).value;
    final (next, otherWay) = _actions(
      l10n,
      state,
      onStart: start,
      onCheck: () => unawaited(controller.check()),
      onChooseAgain: () {
        setState(() {
          _copyFailure = null;
          _linkFailed = false;
        });
        controller.chooseAgain();
      },
      onOpenInstagram: (handle) => unawaited(openInstagram(handle)),
    );
    return CatchSheet.sections(
      [
        CatchAsyncBoundary<OrganizerPageProofState>(
          value: value,
          onRetry: () => ref.invalidate(provider),
          // As the ways stand once they are here.
          loadingBuilder: (_) => CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var way = 0; way < 2; way++)
                  CatchLinkRow(
                    title: CatchSkeleton.sampleRecordTitle,
                    support: CatchSkeleton.sampleDescriptionText,
                    onTap: () {},
                  ),
              ],
            ),
          ),
          errorBuilder: (_, error, _, onRetry) => CatchLocalizedErrorBanner(
            error,
            title: l10n.hostPageProofLoadFailed,
            context: AppErrorContext.organizer,
            onRetry: onRetry,
          ),
          builder: (context, state) => OrganizerPageProofBody(
            state: state,
            onStart: start,
            onCopy: (code) => unawaited(copy(context, code)),
            starting: _starting,
            copyFailure: _copyFailure,
          ),
        ),
        if (_linkFailed)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: l10n.safetySettingsScreenExternalLinkOpenFailed,
          ),
      ],
      title: l10n.hostPageProofTitle,
      subtitle: l10n.hostPageProofBody,
      primary: next,
      secondary: otherWay,
    );
  }

  /// The next thing to do, over the way back to the other choices.
  (CatchDockAction?, CatchDockAction?) _actions(
    AppLocalizations l10n,
    OrganizerPageProofState? state, {
    required ValueChanged<OrganizerProofMethod> onStart,
    required VoidCallback onCheck,
    required VoidCallback onChooseAgain,
    required ValueChanged<String> onOpenInstagram,
  }) {
    final attempt = state?.attempt;
    if (state == null || attempt == null) return (null, null);
    void restart() => onStart(attempt.method);
    final account = state.catchInstagramHandle;
    final (name, label, action) = state.ended
        ? ('new-code', l10n.hostPageProofNewCode, restart)
        : attempt.method == OrganizerProofMethod.lumaDescription
        ? ('check', l10n.hostPageProofCheckLuma, onCheck)
        : state.failed || account == null
        ? ('check-again', l10n.hostPageProofCheckAgain, restart)
        : (
            'open-instagram',
            l10n.hostPageProofOpenInstagram,
            () => onOpenInstagram(account),
          );
    return (
      CatchDockAction(
        key: ValueKey<String>('page-proof-$name'),
        label: label,
        loading: state.pending,
        onPressed: action,
      ),
      state.ways.options.length > 1
          ? CatchDockAction(
              key: const ValueKey<String>('page-proof-other-way'),
              label: l10n.hostPageProofOtherWay,
              onPressed: onChooseAgain,
            )
          : null,
    );
  }
}
