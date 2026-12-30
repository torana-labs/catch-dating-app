// catch_ui: internal
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The bands lit in one list right now, the latest last.
class CatchRowLines extends ChangeNotifier {
  /// The list this one sits in: its last row can touch that list's line too.
  CatchRowLines? _outer;

  /// The nearest list around [object]. Read it on attach, when every ancestor
  /// is in place.
  static CatchRowLines? around(RenderObject object) {
    for (var at = object.parent; at != null; at = at.parent) {
      if (at is RenderCatchRowLines) return at.lines;
    }
    return null;
  }

  final _lit = <RenderCatchRowBand>[];

  void _set(RenderCatchRowBand band, {required bool lit}) {
    _lit.remove(band);
    if (lit) _lit.add(band);
    notifyListeners();
    _outer?._set(band, lit: lit);
  }

  /// The band that takes in [line], a box as tall as the line, or null when
  /// no lit row is beside it. [CatchRowLineBand.rect] is in [line]'s own
  /// coordinates.
  CatchRowLineBand? bandOver(RenderBox line) {
    for (final band in _lit.reversed) {
      if (!band.attached || !band.hasSize) continue;
      final rect = MatrixUtils.transformRect(
        band.getTransformTo(line),
        Offset.zero & band.size,
      );
      final beside =
          rect.bottom >= -_slack && rect.top <= line.size.height + _slack;
      // A lit button inside a row is not the row.
      final spans =
          rect.left <= _slack && rect.right >= line.size.width - _slack;
      if (beside && spans) return (rect: rect, fill: band.fill);
    }
    return null;
  }

  static const double _slack = 0.5;
}

/// Where a lit band lies over a line and what continues it there: null when
/// the band ends in round corners, which a line can't continue.
typedef CatchRowLineBand = ({Rect rect, Color? fill});

/// A list whose lines join its lit rows.
class RenderCatchRowLines extends RenderProxyBox {
  final lines = CatchRowLines();

  @override
  void attach(PipelineOwner owner) {
    // Before the rows attach: one that is already lit tells this list too.
    lines._outer = CatchRowLines.around(this);
    super.attach(owner);
  }

  @override
  void dispose() {
    lines.dispose();
    super.dispose();
  }
}

/// The paint of a row's band, kept in [CatchRowLines] while it is lit.
class RenderCatchRowBand extends RenderProxyBox {
  RenderCatchRowBand({required this._lit, required this._fill});

  CatchRowLines? _lines;
  bool _lit;
  Color? _fill;
  Color? get fill => _fill;

  void update({required bool lit, required Color? fill}) {
    if (lit == _lit && fill == _fill) return;
    final wasLit = _lit;
    _lit = lit;
    _fill = fill;
    if (attached && (lit || wasLit)) _lines?._set(this, lit: lit);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _lines = CatchRowLines.around(this);
    if (_lit) _lines?._set(this, lit: true);
  }

  @override
  void detach() {
    if (_lit) _lines?._set(this, lit: false);
    _lines = null;
    super.detach();
  }
}
