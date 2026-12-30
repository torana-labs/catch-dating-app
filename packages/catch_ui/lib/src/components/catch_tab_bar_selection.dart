part of 'catch_tab_bar.dart';

/// The bottom bar's slots and its press, hover, focus and drag-to-select
/// state: which slot is previewed or touched, and what a commit selects.
mixin _CatchTabBarSelection<T> on State<CatchTabBar<T>> {
  int? _pressedIndex;
  int? _dragIndex;
  int? _hoveredIndex;
  int? _focusedIndex;
  bool _dragging = false;
  bool _dragProducedHaptic = false;

  bool get _enabled => widget.onChanged != null && widget.items.isNotEmpty;

  void _handlePressStart(int index) {
    if (!_enabled || _dragging) return;
    setState(() => _pressedIndex = index);
  }

  void _handlePressCancel(int index) {
    if (_dragging || _pressedIndex != index) return;
    setState(() => _pressedIndex = null);
  }

  void _handleTap(int index) {
    if (!_enabled) return;
    catchSelectionHaptic();
    _select(index);
    if (mounted) setState(() => _pressedIndex = null);
  }

  void _handleLongPress(int index) {
    _clearTransientState(notify: true);
    widget.items[index].onLongPress?.call();
  }

  void _handleHover(int index, bool hovered) {
    if (!_enabled) return;
    if (hovered) {
      if (_hoveredIndex != index) setState(() => _hoveredIndex = index);
    } else if (_hoveredIndex == index) {
      setState(() => _hoveredIndex = null);
    }
  }

  void _handleFocus(int index, bool focused) {
    if (!_enabled) return;
    if (focused) {
      if (_focusedIndex != index) setState(() => _focusedIndex = index);
    } else if (_focusedIndex == index) {
      setState(() => _focusedIndex = null);
    }
  }

  void _handleDragStart(
    DragStartDetails details,
    _CatchTabBarGeometry geometry,
  ) {
    final index = geometry.indexForPosition(
      details.localPosition,
      currentIndex: _pressedIndex,
    );
    setState(() {
      _dragging = true;
      _dragIndex = index;
      _pressedIndex = null;
      _dragProducedHaptic = false;
    });
  }

  void _handleDragUpdate(
    DragUpdateDetails details,
    _CatchTabBarGeometry geometry,
  ) {
    final index = geometry.indexForPosition(
      details.localPosition,
      currentIndex: _dragIndex,
    );
    if (index == _dragIndex) return;
    setState(() => _dragIndex = index);
    if (index != null) {
      _dragProducedHaptic = true;
      catchSelectionHaptic();
    }
  }

  void _handleDragEnd(DragEndDetails _) {
    final index = _dragIndex;
    final needsCommitHaptic = !_dragProducedHaptic;
    setState(() {
      _dragging = false;
      _dragIndex = null;
      _pressedIndex = null;
      _dragProducedHaptic = false;
    });
    if (index == null || !_enabled) return;
    if (needsCommitHaptic) catchSelectionHaptic();
    _select(index);
  }

  void _select(int index) => widget.onChanged!(widget.items[index].id);

  void _handleDragCancel() => _clearTransientState(notify: true);

  void _clearTransientState({bool notify = false}) {
    void clear() {
      _pressedIndex = null;
      _dragIndex = null;
      _dragging = false;
      _dragProducedHaptic = false;
    }

    if (notify && mounted) {
      setState(clear);
    } else {
      clear();
    }
  }
}
