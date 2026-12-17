import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/brand/catch_wordmark_outline.dart';
import 'package:catch_ui/src/foundations/catch_fonts.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The brand wordmark: lowercase, its letters widening from the first to
/// the last, the t crossed into a plus. No font sets it, so it paints the
/// outline tool/branding/build_wordmark.py draws from Archivo, the same
/// outline the app icons and the site header use.
///
/// A [subBrand] such as Host follows on the same line in lowercase, in the
/// deep coral of the Host icon. The box is one Archivo line of [fontSize]
/// with its alphabetic baseline where the text of that line would have it,
/// so the wordmark lines up beside text. It scales with the text scaler and
/// shrinks to fit a narrower space rather than clip.
class CatchWordmark extends LeafRenderObjectWidget {
  const CatchWordmark({
    super.key,
    required this.label,
    this.subBrand,
    this.fontSize = defaultFontSize,
  });

  /// The size of the display line the wordmark heads a bar in.
  static const double defaultFontSize = 24;

  /// The brand name as screen readers say it, from the brand record.
  final String label;

  /// A product line after the wordmark, such as Host.
  final String? subBrand;

  /// The size of the Archivo line the wordmark stands in for.
  final double fontSize;

  @override
  RenderCatchWordmark createRenderObject(BuildContext context) {
    final tokens = CatchTokens.of(context);
    return RenderCatchWordmark(
      label: label,
      subBrand: subBrand,
      fontSize: MediaQuery.textScalerOf(context).scale(fontSize),
      color: tokens.ink,
      subBrandColor: tokens.deepCoral,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCatchWordmark renderObject,
  ) {
    final tokens = CatchTokens.of(context);
    renderObject
      ..label = label
      ..subBrand = subBrand
      ..fontSize = MediaQuery.textScalerOf(context).scale(fontSize)
      ..color = tokens.ink
      ..subBrandColor = tokens.deepCoral;
  }
}

/// Lays out and paints [CatchWordmark].
class RenderCatchWordmark extends RenderBox {
  RenderCatchWordmark({
    required this._label,
    required this._subBrand,
    required this._fontSize,
    required this._color,
    required this._subBrandColor,
  });

  static final Path _outline = _parseOutline(catchWordmarkOutlinePath);

  final TextPainter _subBrandPainter = TextPainter(
    textDirection: TextDirection.ltr,
    maxLines: 1,
  );

  // The font units to logical pixels, after any shrinking to fit.
  double _scale = 0;

  String get label => _label;
  String _label;
  set label(String value) {
    if (value == _label) return;
    _label = value;
    markNeedsSemanticsUpdate();
  }

  String? get subBrand => _subBrand;
  String? _subBrand;
  set subBrand(String? value) {
    if (value == _subBrand) return;
    _subBrand = value;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  double get fontSize => _fontSize;
  double _fontSize;
  set fontSize(double value) {
    if (value == _fontSize) return;
    _fontSize = value;
    markNeedsLayout();
  }

  Color get color => _color;
  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  Color get subBrandColor => _subBrandColor;
  Color _subBrandColor;
  set subBrandColor(Color value) {
    if (value == _subBrandColor) return;
    _subBrandColor = value;
    markNeedsLayout();
  }

  // The width at full size, in font units.
  double _naturalUnits() {
    final subBrand = _subBrand;
    if (subBrand == null) return catchWordmarkOutlineWidth;
    _subBrandPainter
      ..text = TextSpan(
        text: subBrand.toLowerCase(),
        style: CatchFonts.voice(
          fontSize: 1000,
          height: 1,
          color: _subBrandColor,
          fontWeight: FontWeight.w800,
          letterSpacing: -30,
        ),
      )
      ..layout();
    return catchWordmarkOutlineWidth +
        catchWordmarkTextGap +
        _subBrandPainter.width;
  }

  // The font units to logical pixels: the font size, or less to fit.
  double _scaleFor(BoxConstraints constraints) {
    final units = _naturalUnits();
    final scale = _fontSize / 1000;
    return constraints.hasBoundedWidth && units * scale > constraints.maxWidth
        ? constraints.maxWidth / units
        : scale;
  }

  Size _sizeFor(BoxConstraints constraints, double scale) =>
      constraints.constrain(
        Size(
          _naturalUnits() * scale,
          (catchWordmarkLineAscent + catchWordmarkLineDescent) * scale,
        ),
      );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _naturalUnits() * _fontSize / 1000;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      (catchWordmarkLineAscent + catchWordmarkLineDescent) * _fontSize / 1000;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeFor(constraints, _scaleFor(constraints));

  @override
  double computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => catchWordmarkLineAscent * _scaleFor(constraints);

  @override
  void performLayout() {
    _scale = _scaleFor(constraints);
    size = _sizeFor(constraints, _scale);
  }

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) =>
      catchWordmarkLineAscent * _scale;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy + catchWordmarkLineAscent * _scale)
      ..scale(_scale)
      ..drawPath(_outline, Paint()..color = _color);
    if (_subBrand != null) {
      _subBrandPainter.paint(
        canvas,
        Offset(
          catchWordmarkOutlineWidth + catchWordmarkTextGap,
          -_subBrandPainter.computeDistanceToActualBaseline(
            TextBaseline.alphabetic,
          ),
        ),
      );
    }
    canvas.restore();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final subBrand = _subBrand;
    config
      ..label = subBrand == null ? _label : '$_label $subBrand'
      ..textDirection = TextDirection.ltr;
  }

  @override
  void dispose() {
    _subBrandPainter.dispose();
    super.dispose();
  }
}

/// Reads the generated outline: absolute M, L, Q, C and Z commands.
Path _parseOutline(String data) {
  final tokens = RegExp(
    r'[MLQCZ]|-?[\d.]+',
  ).allMatches(data).map((match) => match[0]!).toList();
  final path = Path();
  var index = 0;
  double next() => double.parse(tokens[index++]);
  var command = '';
  while (index < tokens.length) {
    if (RegExp('[MLQCZ]').hasMatch(tokens[index])) command = tokens[index++];
    switch (command) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), next(), next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
      case 'Z':
        path.close();
      default:
        throw FormatException('Unexpected outline command $command.');
    }
  }
  return path;
}
