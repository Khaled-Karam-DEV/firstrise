import 'dart:math';
import 'package:flutter/material.dart';
import '../data/bakery.dart';
import 'loaf.dart';
import 'look.dart';

/// The mouth of the oven: a brick arch, the loaves on their places, and the door.
class OvenView extends StatefulWidget {
  const OvenView({super.key, required this.oven, required this.stage, required this.baker, required this.onLoaf, this.onFree});
  final Oven oven;
  final Stage stage;
  final bool baker;
  final void Function(Loaf) onLoaf;
  final VoidCallback? onFree;
  @override
  State<OvenView> createState() => _OvenViewState();
}

class _OvenViewState extends State<OvenView> with TickerProviderStateMixin {
  static const _warm = .42; // how far it is while you look through the glass
  double get _door0 => widget.stage == Stage.shut ? 1 : 0;
  double get _bake0 => switch (widget.stage) { Stage.open => 0, Stage.shut => _warm, Stage.out => 1 };
  late final _door = AnimationController(vsync: this, value: _door0), _bake = AnimationController(vsync: this, value: _bake0);
  int _turn = 0;
  late Set<String> _known = {for (final l in widget.oven.loaves) l.id}; // the rest are arriving
  @override
  void didUpdateWidget(OvenView old) {
    super.didUpdateWidget(old);
    if (old.oven.day != widget.oven.day) _known = {for (final l in widget.oven.loaves) l.id};
    if (old.oven.day != widget.oven.day || MediaQuery.disableAnimationsOf(context)) {
      _turn++;
      _door.value = _door0;
      _bake.value = _bake0;
    } else if (old.stage != widget.stage) {
      _play();
    }
  }

  Future<void> _play() async {
    final t = ++_turn;
    try {
      if (widget.stage == Stage.open) {
        _bake.value = 0;
        await _door.animateTo(0, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic).orCancel;
      } else {
        if (_door.value < 1 && _bake.value < _warm) await _door.animateTo(1, duration: const Duration(milliseconds: 820), curve: const _Drop()).orCancel;
        if (t != _turn) return;
        final out = widget.stage == Stage.out;
        await _bake.animateTo(out ? 1 : _warm, duration: Duration(milliseconds: out ? 1700 : 2200), curve: Curves.easeInOut).orCancel;
        if (t != _turn || !out) return;
        await _door.animateTo(0, duration: const Duration(milliseconds: 1000), curve: Curves.easeInOutCubic).orCancel;
      }
    } on TickerCanceled catch (_) {}
  }

  @override
  void dispose() {
    _door.dispose();
    _bake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final o = widget.oven, cols = box.maxWidth > 560 ? 6 : o.places > 16 ? 4 : 3, rows = (o.places / cols).ceil(), w = box.maxWidth, names = widget.baker;
    final cell = (w - 28) / cols, tall = cell + (names ? 22 : 2), top = w * .085 + 12, h = top + rows * tall + 18;
    return SizedBox(
      width: w,
      height: h,
      child: ClipPath(
        clipper: const _Arch(),
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: _Inside())),
          for (var i = 0; i < o.places; i++) Positioned(left: 14 + (i % cols) * cell, top: top + (i ~/ cols) * tall, width: cell, height: tall, child: _slot(i, cell)),
          Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(animation: Listenable.merge([_door, _bake]), builder: (_, _) => _door.value == 0 ? const SizedBox() : CustomPaint(painter: _Door(_door.value, _bake.value))))),
        ]),
      ),
    );
  });

  Widget _slot(int i, double cell) {
    final l = widget.oven.loaves.where((l) => l.place == i).firstOrNull, live = widget.stage == Stage.open;
    if (l == null || l.collected) {
      return Semantics(
        button: live && l == null && widget.onFree != null,
        label: l != null ? 'Collected' : live ? 'A free place' : 'Empty',
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: live && l == null ? widget.onFree : null, child: Align(alignment: Alignment.topCenter, child: SizedBox.square(dimension: cell, child: const CustomPaint(painter: _Dust())))),
      );
    }
    final who = widget.baker ? l.name! : l.mine ? 'Your loaf' : 'Someone’s loaf';
    return Semantics(
      button: true,
      label: '$who, ${l.kind.label.toLowerCase()}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onLoaf(l),
        child: Column(children: [
          SizedBox.square(
            dimension: cell,
            child: Stack(fit: StackFit.expand, children: [
              if (l.mine && !widget.baker) const CustomPaint(painter: _Yours()),
              Padding(
                padding: const EdgeInsets.all(1),
                child: Hero(tag: 'loaf-${l.id}', child: _Arrive(key: ValueKey(l.id), still: _known.contains(l.id) || l.mine || MediaQuery.disableAnimationsOf(context), child: AnimatedBuilder(animation: _bake, builder: (_, _) => LoafView(mark: l.mark, kind: l.kind, seed: l.seed, bake: (_bake.value * (1.06 - (i % 4) * .02)).clamp(0, 1))))),
              ),
            ]),
          ),
          if (widget.baker) SizedBox(height: 22, child: Text(l.name!, maxLines: 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: type(15.5, weight: 650, height: 1.1))),
        ]),
      ),
    );
  }
}

/// Set down on its place: it comes from above, lands and settles.
class _Arrive extends StatelessWidget {
  const _Arrive({super.key, required this.still, required this.child});
  final bool still;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: still ? 1.0 : 0.0, end: 1.0),
    duration: const Duration(milliseconds: 520),
    curve: Curves.easeOutBack,
    child: child,
    builder: (_, v, child) => v == 1 ? child! : Opacity(opacity: (v * 3).clamp(0, 1), child: Transform.scale(scale: 1.7 - .7 * v, child: child)),
  );
}

/// Falls, lands and gives a little, like iron on brick.
class _Drop extends Curve {
  const _Drop();
  @override
  double transformInternal(double t) => t < .62 ? pow(t / .62, 2.2).toDouble() : 1 - .035 * sin((t - .62) / .38 * pi) * (1 - (t - .62) / .38);
}

Path arch(Size s, [double inset = 0]) {
  final rise = s.width * .085, r = Rect.fromLTWH(inset, inset, s.width - inset * 2, s.height - inset * 2);
  return Path()..moveTo(r.left, r.top + rise + 14)..quadraticBezierTo(r.left, r.top + rise, r.left + 12, r.top + rise - 4)..quadraticBezierTo(r.center.dx, r.top - rise * .8, r.right - 12, r.top + rise - 4)..quadraticBezierTo(r.right, r.top + rise, r.right, r.top + rise + 14)..lineTo(r.right, r.bottom - 10)..quadraticBezierTo(r.right, r.bottom, r.right - 10, r.bottom)..lineTo(r.left + 10, r.bottom)..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - 10)..close();
}
class _Arch extends CustomClipper<Path> {
  const _Arch();
  @override
  Path getClip(Size size) => arch(size);
  @override
  bool shouldReclip(_) => false;
}

class _Inside extends CustomPainter {
  const _Inside();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = deep);
    final brick = Paint()..color = const Color(0xff3a1217); // the floor is brick
    for (var y = 0, r = 0; y < s.height; y += 38, r++) {
      for (var x = r.isEven ? -40.0 : -4.0; x < s.width; x += 76) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 1.5, y + 1.5, 73, 35), const Radius.circular(3)), brick);
      }
    }
  }
  @override
  bool shouldRepaint(_) => false;
}

/// Flour where a loaf could go.
class _Dust extends CustomPainter {
  const _Dust();
  @override
  void paint(Canvas c, Size s) {
    final r = Random(4), m = s.center(Offset.zero), p = Paint()..color = soft.withValues(alpha: .5);
    for (var i = 0; i < 170; i++) {
      final a = r.nextDouble() * pi * 2, d = s.width * (.34 + (r.nextDouble() - .5) * .07 * (1 + r.nextDouble()));
      c.drawCircle(m + Offset(cos(a), sin(a)) * d, .5 + r.nextDouble() * .9, p);
    }
  }
  @override
  bool shouldRepaint(_) => false;
}
class _Yours extends CustomPainter {
  const _Yours();
  @override
  void paint(Canvas c, Size s) => c.drawCircle(s.center(Offset.zero), s.width * .475, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 3);
  @override
  bool shouldRepaint(_) => false;
}

/// Iron, with a pane to watch through.
class _Door extends CustomPainter {
  const _Door(this.down, this.bake);
  final double down, bake;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.translate(0, -s.height * (1 - down) * 1.04);
    final pane = arch(s, 15), glow = ((bake / .3).clamp(0, 1) * (1 - ((bake - .8) / .2).clamp(0, 1) * .5)).toDouble();
    c.drawPath(pane, Paint()..color = Color.lerp(const Color(0xc4140807), const Color(0x66ff8a1f), glow)!);
    c.drawPath(pane, Paint()..blendMode = BlendMode.plus..shader = RadialGradient(center: const Alignment(0, 1.1), radius: 1.1, colors: [const Color(0xffff7a14).withValues(alpha: .42 * glow), const Color(0x00ff7a14)]).createShader(Offset.zero & s));
    c.drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), pane), Paint()..color = iron);
    c.drawPath(pane, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = const Color(0xff54403c));
    final bolt = Paint()..color = const Color(0xff6d5650);
    for (final p in [Offset(7.5, s.height * .3), Offset(7.5, s.height * .7), Offset(s.width - 7.5, s.height * .3), Offset(s.width - 7.5, s.height * .7)]) {
      c.drawCircle(p, 3, bolt);
    }
    final bar = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, s.height - 31), width: s.width * .46, height: 17), const Radius.circular(9));
    c.drawRRect(bar.shift(const Offset(0, 5)), Paint()..color = const Color(0x99000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    c.drawRRect(bar, Paint()..color = const Color(0xff3a2a27));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bar.left + 8, bar.top + 3, bar.width - 16, 3), const Radius.circular(2)), Paint()..color = const Color(0xff7d655e));
    c.restore();
  }
  @override
  bool shouldRepaint(_Door o) => o.down != down || o.bake != bake;
}
