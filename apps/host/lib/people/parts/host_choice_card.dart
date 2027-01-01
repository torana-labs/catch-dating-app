import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A page that asks one question: its heading, then a card per answer. One tap
/// on a card opens the next screen, so there is nothing to confirm. New form
/// and New message are both this.
class HostChoiceSection extends StatelessWidget {
  const HostChoiceSection({
    super.key,
    required this.question,
    required this.children,
  });

  final String question;

  /// The [HostChoiceCard]s, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: question,
    dividers: CatchSectionPlacement.spaced,
    children: children,
  );
}

/// One answer on a [HostChoiceSection]: what it does, a line on what happens
/// next, and an icon where the answers are different things. It draws nothing
/// of its own: the box and the row are the kit's.
class HostChoiceCard extends StatelessWidget {
  const HostChoiceCard({
    super.key,
    required this.title,
    required this.body,
    required this.onTap,
    this.icon,
    this.loading = false,
  });

  final String title;
  final String body;
  final IconData? icon;

  /// Null when it can't start now; [body] then says why.
  final VoidCallback? onTap;

  /// The next screen is being made ready.
  final bool loading;

  @override
  Widget build(BuildContext context) => CatchSection(
    children: [
      // A link row keeps its chevron; an answer that can't start has none.
      if (onTap == null && !loading)
        CatchIndexRow(
          title: title,
          titleMaxLines: 2,
          meta: body,
          icon: icon,
          onTap: null,
          end: const CatchRowEnd.none(),
        )
      else
        CatchLinkRow(
          title: title,
          support: body,
          icon: icon,
          busy: loading,
          onTap: loading ? null : onTap,
        ),
    ],
  );
}
