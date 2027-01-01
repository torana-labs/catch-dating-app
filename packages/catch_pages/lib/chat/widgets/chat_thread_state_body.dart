import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What stands where a chat's messages would: that there are none yet, that
/// they didn't load, or that the chat is gone. [header] stays above it.
///
/// The messages themselves are a list that grows upwards and not a page of
/// sections, so they and their loading shape (`ChatLoadingBody`) stand alone.
class ChatThreadStateBody extends StatelessWidget {
  const ChatThreadStateBody(this.data, {super.key, this.header});

  final CatchData<void> data;
  final Widget? header;

  @override
  Widget build(BuildContext context) => CatchPane(
    child: CatchDataBody<void>(
      data: data,
      sample: null,
      header: header,
      sectionsBuilder: (_) => const [],
    ),
  );
}
