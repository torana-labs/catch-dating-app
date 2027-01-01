import 'package:catch_forms/domain/forms/host_form_share.dart';
import 'package:catch_host_app/forms/form_share_body.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/clipboard.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sharing one form: its link and embed code with Copy, WhatsApp, and the
/// phone's own share sheet.
///
/// Reads the form's share assets (its public link and embed snippet) and
/// the form's title.
class HostFormShareScreen extends ConsumerStatefulWidget {
  const HostFormShareScreen({
    super.key,
    required this.organizerId,
    required this.formId,
  });

  final String organizerId;
  final String formId;

  @override
  ConsumerState<HostFormShareScreen> createState() =>
      _HostFormShareScreenState();
}

class _HostFormShareScreenState extends ConsumerState<HostFormShareScreen> {
  String get organizerId => widget.organizerId;
  String get formId => widget.formId;

  /// What the last press could not do.
  (HostFormShareTarget, String)? _failure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final assetsProvider = hostFormShareAssetsControllerProvider(
      organizerId: organizerId,
      formId: formId,
    );
    final assets = catchAsyncStateFromAsyncValue(ref.watch(assetsProvider));
    final title = catchAsyncStateFromAsyncValue(
      ref.watch(hostFormEditorControllerProvider(organizerId, formId)),
    ).value?.editor.definition.title;
    final value = assets.value;
    final body = HostFormShareBody(
      data: value != null
          ? CatchData.ready(value.canonicalUrl)
          : assets.hasError
          ? catchDataFailed(
              context,
              assets.error!,
              failed: l10n.hostFormLinkLoadFailed,
              errorContext: AppErrorContext.forms,
              onRetry: () => ref.invalidate(assetsProvider),
            )
          : const CatchData.loading(),
      failure: _failure,
      onShare: (target) => _share(value!, target, title),
    );
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostFormsShareTitle,
          kicker: title,
          back: CatchTopBarBack(label: l10n.hostFormsBack),
        ),
        body: body,
      ),
    );
  }

  Future<void> _share(
    HostFormShareAssets assets,
    HostFormShareTarget target,
    String? title,
  ) async {
    final l10n = context.l10n;
    final url = assets.canonicalUrl;
    setState(() => _failure = null);
    try {
      switch (target) {
        case HostFormShareTarget.link:
          await _copy(url, l10n.hostFormsShareCopied);
        case HostFormShareTarget.embed:
          await _copy(assets.embedSnippet, l10n.hostFormsShareEmbedCopied);
        case HostFormShareTarget.whatsapp:
          // provider-graph: ownership-widget-async:_HostFormShareScreenState._share:await:externalLinkControllerProvider.openExternal watch CAT156 -- Opens WhatsApp through the platform's link controller. The screen keeps only which way of sharing failed, said over its row until the next try.
          final opened = await ref
              .read(externalLinkControllerProvider)
              .openExternal(
                Uri.https('wa.me', '/', <String, String>{'text': url}),
              );
          if (!opened && mounted) {
            setState(
              () => _failure = (target, l10n.hostFormsShareWhatsappFailed),
            );
          }
        case HostFormShareTarget.apps:
          // provider-graph: ownership-widget-async:_HostFormShareScreenState._share:await:externalShareControllerProvider.shareText watch CAT156 -- Opens the phone's share sheet through the platform's share controller. The screen keeps only which way of sharing failed, said over its row until the next try.
          await ref
              .read(externalShareControllerProvider)
              .shareText(text: url, subject: title);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _failure = (target, appErrorMessage(error, l10n: l10n)));
      }
    }
  }

  Future<void> _copy(String text, String confirmation) async {
    await ref.read(clipboardControllerProvider).copyText(text);
    if (mounted) {
      showCatchNotice(context, confirmation, tone: CatchNoticeTone.success);
    }
  }
}
