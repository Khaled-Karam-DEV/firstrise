import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../data/bakery.dart';

/// Loaded once, before the first frame.
class LoafShader {
  static ui.FragmentProgram? _program;
  static Future<void> load() async => _program ??= await ui.FragmentProgram.fromAsset('shaders/loaf.frag');
  static ui.FragmentShader? make() => _program?.fragmentShader();
}

Path strokes(Mark m, double size) {
  Offset at(Offset p) => (p + const Offset(1, 1)) * (size / 2);
  final path = Path();
  for (final s in m) {
    if (s.isEmpty) continue;
    path.moveTo(at(s.first).dx, at(s.first).dy);
    for (var i = 1; i < s.length - 1; i++) {
      // Few points are corners someone meant. Many are a finger, and get smoothed.
      if (s.length < 8) {
        path.lineTo(at(s[i]).dx, at(s[i]).dy);
      } else {
        final a = at(s[i]), b = at((s[i] + s[i + 1]) / 2);
        path.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
      }
    }
    if (s.length > 1) path.lineTo(at(s.last).dx, at(s.last).dy);
  }
  // Phones skip a path whose box has no width or no height, so one dead straight cut would vanish.
  final b = path.getBounds();
  if (b.width < 1 || b.height < 1) path.relativeLineTo(1, 1);
  return path;
}

ui.Image markImage(Mark m) {
  const size = 384.0;
  final r = ui.PictureRecorder(), c = Canvas(r), path = strokes(m, size);
  c.drawRect(const Rect.fromLTWH(0, 0, size, size), Paint()..color = const Color(0xff000000));
  for (final (color, width, blur) in const [(Color(0xffff0000), 7.0, 1.4), (Color(0xff00ff00), 20.0, 7.0)]) {
    c.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = width..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..blendMode = BlendMode.plus..maskFilter = MaskFilter.blur(BlurStyle.normal, blur));
  }
  final p = r.endRecording(), i = p.toImageSync(size.toInt(), size.toInt());
  p.dispose();
  return i;
}

/// A loaf at any point between dough and bread.
class LoafView extends StatefulWidget {
  const LoafView({super.key, required this.mark, this.kind = Kind.country, this.bake = 0, this.seed = 1, this.cuts = 0});
  final Mark mark;
  final Kind kind;
  final double bake, seed;
  final int cuts; // goes up when `mark` was added to
  @override
  State<LoafView> createState() => _LoafViewState();
}

class _LoafViewState extends State<LoafView> {
  final _shader = LoafShader.make();
  late ui.Image _mark = markImage(widget.mark);
  @override
  void didUpdateWidget(LoafView old) {
    super.didUpdateWidget(old);
    if (old.mark != widget.mark || old.cuts != widget.cuts) {
      _mark.dispose();
      _mark = markImage(widget.mark);
    }
  }

  @override
  void dispose() {
    _mark.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final px = 1 / MediaQuery.devicePixelRatioOf(context);
    return TweenAnimationBuilder(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      tween: Tween<Offset>(end: Offset(widget.kind == Kind.rye ? 1 : 0, widget.kind == Kind.seeded ? 1 : 0)),
      builder: (_, k, _) => RepaintBoundary(child: CustomPaint(painter: _LoafPainter(_shader, _mark, widget.bake, widget.seed, k, px), size: Size.infinite)),
    );
  }
}

class _LoafPainter extends CustomPainter {
  _LoafPainter(this.shader, this.mark, this.bake, this.seed, this.kind, this.px);
  final ui.FragmentShader? shader;
  final ui.Image mark;
  final double bake, seed, px;
  final Offset kind;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide, o = Offset((size.width - s) / 2, (size.height - s) / 2), mid = o + Offset(s / 2, s / 2), sh = shader;
    final rimPath = Path();
    for (var i = 0; i < 48; i++) {
      final a = i * pi / 24, r = (.78 + bake * .10 + .012 * sin(a * 3 + seed) + .010 * sin(a * 5 + seed * 2)) * s / 2, p = mid + Offset(cos(a), sin(a)) * r + Offset(s * .022, s * .045);
      i == 0 ? rimPath.moveTo(p.dx, p.dy) : rimPath.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(rimPath..close(), Paint()..color = const Color(0x8c000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .035));
    if (sh == null) return;
    for (final (i, v) in [o.dx, o.dy, s, px, bake, seed, kind.dx, kind.dy].indexed) {
      sh.setFloat(i, v);
    }
    sh.setImageSampler(0, mark);
    canvas.drawRect(o & Size.square(s), Paint()..shader = sh);
  }

  @override
  bool shouldRepaint(_LoafPainter o) => o.mark != mark || o.bake != bake || o.seed != seed || o.kind != kind || o.px != px;
}
