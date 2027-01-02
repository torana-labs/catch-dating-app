import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Whether the form was deleted. Its lists are read live, so they only look
/// empty then.
bool hostFormIsGone(CatchAsyncState<Object?>? form) =>
    form != null && form.hasError && form.error is DocumentNotFoundException;

/// What a page about one form shows while it has no form: its shape on the
/// way, a failed read with a way to try again, or that the form is gone,
/// which trying again would not change. [failed] names what did not load when
/// it is not the form itself.
CatchData<T> hostFormUnread<T>(
  BuildContext context,
  CatchAsyncState<Object?> read, {
  String? failed,
  required VoidCallback onRetry,
}) => switch (read.error) {
  _ when !read.hasError => const CatchData.loading(),
  DocumentNotFoundException() => CatchData.empty(
    CatchEmptyState(
      key: const ValueKey<String>('host-form-gone'),
      icon: CatchIcons.document,
      title: context.l10n.hostFormGone,
      actions: const [CatchErrorBackButton()],
    ),
  ),
  final error => catchDataFailed(
    context,
    error!,
    failed: failed ?? context.l10n.hostFormLoadFailed,
    errorContext: AppErrorContext.forms,
    onRetry: onRetry,
  ),
};

/// The page of a form that is gone, where the page's own body is several.
class HostFormGoneBody extends StatelessWidget {
  const HostFormGoneBody(this.read, {super.key});

  final CatchAsyncState<Object?> read;

  @override
  Widget build(BuildContext context) => CatchDataBody<void>(
    data: hostFormUnread(context, read, onRetry: () {}),
    sample: null,
    sectionsBuilder: (_) => const [],
  );
}
