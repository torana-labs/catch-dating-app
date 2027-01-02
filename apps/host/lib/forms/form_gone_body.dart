import 'package:catch_host_app/forms/form_unread.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
