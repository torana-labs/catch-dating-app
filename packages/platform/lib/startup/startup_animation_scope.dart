import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// provider-graph: ownership-listenable:StartupBrandHandoff:reactive-state accepted-exception -- Launch animation mechanics, not business state: the boot screen creates and begins it before initialization finishes and any ProviderScope exists, and the overlay above the router completes it, so no Riverpod container spans both ends. It holds only the pose the launch screen left, the target key and an in-flight flag for one cold start.
/// The wordmark's handover from the launch screen to the first screen.
///
/// The launch screen leaves the wordmark on night ink and records how in
/// [pose]. The app's first frame draws it there again, then carries it into
/// the [StartupBrandTarget] the first screen registers, a sign-in header,
/// while the ink clears; with no target it fades out. The target hides its
/// own wordmark until [complete].
///
/// [variant] is the lockup the launch screen draws: the wordmark alone, or
/// with the Host product line in the Host app.
class StartupBrandHandoff extends ChangeNotifier {
  StartupBrandHandoff({this.variant = CatchBrandReelVariant.wordmark});

  final CatchBrandReelVariant variant;

  CatchBrandReelMode? _pose;
  var _complete = false;
  GlobalKey? _target;
  Color? _targetColor;
  Color? _targetHostColor;

  /// How the launch screen left the wordmark, once it has.
  CatchBrandReelMode? get pose => _pose;

  /// Whether the wordmark is still on its way to a target.
  bool get inFlight => _pose != null && !_complete;

  /// The registered target's key and the colour its wordmark is drawn in.
  GlobalKey? get target => _target;
  Color? get targetColor => _targetColor;

  /// The colour the target draws a Host line in.
  Color? get targetHostColor => _targetHostColor;

  /// Records how the launch screen leaves the wordmark.
  void begin(CatchBrandReelMode pose) {
    if (_complete) return;
    _pose = pose;
    notifyListeners();
  }

  /// Registers the wordmark the handover lands in.
  void attachTarget(GlobalKey key, Color color, {Color? hostColor}) {
    if (_target == key &&
        _targetColor == color &&
        _targetHostColor == hostColor) {
      return;
    }
    _target = key;
    _targetColor = color;
    _targetHostColor = hostColor;
    notifyListeners();
  }

  void detachTarget(GlobalKey key) {
    if (_target != key) return;
    _target = null;
    _targetColor = null;
    _targetHostColor = null;
    notifyListeners();
  }

  /// Ends the handover; every target shows its own wordmark again.
  void complete() {
    if (_complete) return;
    _complete = true;
    notifyListeners();
  }
}

/// Carries the app's [StartupBrandHandoff] to the screens it may land in.
class StartupAnimationScope extends InheritedWidget {
  const StartupAnimationScope({
    required this.handoff,
    required super.child,
    super.key,
  });

  final StartupBrandHandoff handoff;

  /// The app's handover, when a scope is present.
  static StartupBrandHandoff? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StartupAnimationScope>()?.handoff;

  @override
  bool updateShouldNotify(StartupAnimationScope oldWidget) =>
      handoff != oldWidget.handoff;
}

/// Marks the wordmark a handover may land in, such as a sign-in header's.
///
/// While a handover is in flight the child stays hidden, so the wordmark
/// arriving over it is the only one on screen.
class StartupBrandTarget extends StatefulWidget {
  const StartupBrandTarget({
    super.key,
    required this.color,
    this.hostColor,
    required this.child,
  });

  /// The colour [child] draws the wordmark in.
  final Color color;

  /// The colour [child] draws a Host line in, when it has one.
  final Color? hostColor;

  /// The wordmark: its box's top is the line's top and its baseline the
  /// wordmark's.
  final Widget child;

  @override
  State<StartupBrandTarget> createState() => _StartupBrandTargetState();
}

class _StartupBrandTargetState extends State<StartupBrandTarget> {
  final _key = GlobalKey(debugLabel: 'startup-brand-target');
  StartupBrandHandoff? _handoff;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final handoff = StartupAnimationScope.maybeOf(context);
    if (handoff == _handoff) return;
    _handoff?.detachTarget(_key);
    _handoff = handoff;
    _attach();
  }

  @override
  void didUpdateWidget(covariant StartupBrandTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color != widget.color ||
        oldWidget.hostColor != widget.hostColor) {
      _attach();
    }
  }

  void _attach() {
    final handoff = _handoff;
    if (handoff == null || !handoff.inFlight) return;
    // Registering notifies the handover's listeners, which may rebuild; do
    // it after this frame's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        handoff.attachTarget(_key, widget.color, hostColor: widget.hostColor);
      }
    });
  }

  @override
  void dispose() {
    _handoff?.detachTarget(_key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final handoff = _handoff;
    final child = KeyedSubtree(key: _key, child: widget.child);
    if (handoff == null) return child;
    return ListenableBuilder(
      listenable: handoff,
      builder: (context, child) => Visibility(
        visible: !handoff.inFlight,
        maintainState: true,
        maintainAnimation: true,
        maintainSize: true,
        child: child!,
      ),
      child: child,
    );
  }
}
