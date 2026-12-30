import 'package:catch_forms/data/host_form_template_catalog.dart';
import 'package:catch_host_app/forms/form_new_body.dart';
import 'package:catch_host_app/forms/form_new_state.dart';
import 'package:catch_host_app/forms/forms_controller.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A new form: choose what happens after someone answers, or a template. One
/// tap makes the form from the templates shipped in the app, through the
/// existing create command, and replaces this page with its questions.
class HostFormNewScreen extends ConsumerStatefulWidget {
  const HostFormNewScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<HostFormNewScreen> createState() => _HostFormNewScreenState();
}

class _HostFormNewScreenState extends ConsumerState<HostFormNewScreen> {
  bool _templates = false;

  /// The template tapped last.
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final create = ref.watch(hostFormCreateMutation);
    final all = hostFormTemplateCatalog;
    return CatchRoot(
      child: PopScope(
        // Back from the templates is back to the question.
        canPop: !_templates,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => _templates = false);
        },
        child: CatchScreen(
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostFormsNewTitle,
            back: CatchTopBarBack(
              label: _templates ? l10n.hostFormsBack : l10n.hostFormsClose,
              close: !_templates,
              onPressed: () => _templates
                  ? setState(() => _templates = false)
                  : hostWorkspaceBack(
                      context,
                      fallback: Routes.hostFormsLegacyScreen.path,
                    ),
            ),
          ),
          body: HostFormNewBody(
            state: HostFormNewState(
              choices: _templates
                  ? HostFormNewState.templateChoices(all)
                  : HostFormNewState.kinds(all),
              templates: _templates,
              creatingTemplateId: create.isPending ? _chosen : null,
              failed: create.hasError,
            ),
            onChoose: _create,
            onTemplates: () => setState(() => _templates = true),
            onRetry: () => setState(() {}),
          ),
        ),
      ),
    );
  }

  Future<void> _create(String templateId) async {
    setState(() => _chosen = templateId);
    try {
      final editor = await hostFormCreateMutation.run(
        ref,
        (tx) => tx
            .get(hostFormsControllerProvider)
            .create(
              organizerId: widget.organizerId,
              templateId: templateId,
              requestId:
                  'create_${templateId}_${DateTime.now().microsecondsSinceEpoch}',
            ),
      );
      if (!mounted) return;
      context.pushReplacementNamed(
        Routes.hostFormBuilderScreen.name,
        pathParameters: {'formId': editor.form.formId},
        queryParameters: {
          'organizerId': widget.organizerId,
          'view': 'questions',
        },
      );
    } on Object catch (error) {
      if (!mounted) return;
      showCatchNoticeError(context, error, errorContext: AppErrorContext.forms);
    }
  }
}
