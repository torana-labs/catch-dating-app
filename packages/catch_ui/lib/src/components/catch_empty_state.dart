import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_state_layout.dart';
import 'package:material_ui/material_ui.dart';

/// What a page or a section says when there is nothing in it: one sentence and
/// one action that leads somewhere. It looks like an error state, with its icon
/// in grey.
class CatchEmptyState extends StatelessWidget {
  const CatchEmptyState({
    super.key,
    this.icon,
    this.title,
    this.message,
    this.actions = const [],
  });

  final IconData? icon;
  final String? title;
  final String? message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: CatchSpacing.s6),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final state = Center(
          heightFactor: 1,
          child: CatchStateLayout(
            icon: icon,
            failed: false,
            title: title,
            message: message,
            actions: actions,
          ),
        );
        final child = constraints.hasBoundedWidth
            ? SizedBox(width: constraints.maxWidth, child: state)
            : state;
        if (!constraints.hasBoundedHeight) {
          // In a scroll view that holds the page open to its viewport (the
          // screen frame's or a CatchPane's), a page's sole empty state is
          // handed that minimum height and centers in it. Inside a stack or
          // section the minimum is gone, so it keeps its own height.
          return constraints.minHeight > 0 ? Align(child: child) : child;
        }
        return SingleChildScrollView(
          primary: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Align(child: child),
          ),
        );
      },
    ),
  );
}
