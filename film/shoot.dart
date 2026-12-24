// Films the real app at 60 frames a second:
//   FFMPEG=path/to/ffmpeg FOOTAGE=folder flutter test film/shoot.dart --plain-name "cut"
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:firstrise/data/bakery.dart';
import 'package:firstrise/data/demo.dart';
import 'package:firstrise/ui/loaf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'kit.dart';

final _env = Platform.environment;
class Camera {
  Camera(this.t, this.name, this.ratio);
  final WidgetTester t;
  final String name;
  final double ratio;
  late final Process _p;
  int n = 0;
  final touches = <List<num>>[]; // frame, x, y, down
  final marks = <String, int>{};
  Offset? finger;
  Future<void> roll() => t.runAsync(() async {
    final s = t.view.physicalSize / t.view.devicePixelRatio * ratio;
    _p = await Process.start(_env['FFMPEG']!, ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${s.width.ceil()}x${s.height.ceil()}', '-r', '60', '-i', '-', '-vf', 'pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-c:v', 'libx264', '-preset', 'fast', '-crf', '12', '-g', '10', '${_env['FOOTAGE']}/$name.mp4']);
    _p.stderr.transform(utf8.decoder).listen(stdout.write);
  });
  Future<void> shoot(int frames) async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(whole));
    for (var i = 0; i < frames; i++) {
      await t.pump(frame);
      await t.runAsync(() async {
        final im = await b.toImage(pixelRatio: ratio), d = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
        im.dispose();
        _p.stdin.add(d!.buffer.asUint8List());
        if (n % 8 == 0) await _p.stdin.flush();
      });
      if (finger != null) touches.add([n, finger!.dx.round(), finger!.dy.round()]);
      n++;
    }
  }
  Future<void> tap(Finder f, String mark) async {
    finger = t.getCenter(f);
    final g = await t.startGesture(finger!);
    marks[mark] = n;
    await shoot(6);
    await g.up();
    finger = null;
  }
  Future<void> done() => t.runAsync(() async {
    await _p.stdin.close();
    if (await _p.exitCode != 0) throw StateError('ffmpeg stopped');
    File('${_env['FOOTAGE']}/$name.json').writeAsStringSync(jsonEncode({'frames': n, 'marks': marks, 'touches': touches}));
  });
}

void main() {
  void film(String name, Future<void> Function(WidgetTester, Camera) act, {double ratio = 2.5}) => testWidgets(name, (t) => act(t, Camera(t, name, ratio)), timeout: const Timeout(Duration(minutes: 9)));
  final wheat = readyMarks['An ear of wheat']!;

  film('cut', (t, c) async {
    await start(t);
    await t.tap(find.text('Take a place'));
    await settle(t);
    await c.roll();
    await c.shoot(20);
    c.marks['cut'] = c.n;
    await cut(t, wheat, each: (p) async {
      c.finger = p;
      await c.shoot(1);
    });
    c.finger = null;
    c.marks['done'] = c.n;
    await c.shoot(26);
    await c.tap(find.text('Put it in the oven'), 'put');
    await c.shoot(90);
    await c.done();
  });
  film('sees', (t, c) async {
    final s = await start(t, baker: true);
    await c.roll();
    await c.shoot(60);
    final id = newId(Random(3));
    c.marks['lands'] = c.n;
    await (s.backend as DemoBackend).put('2027-06-15', id, Kind.country, wheat);
    await s.refresh();
    await c.shoot(120);
    await c.done();
  });
  film('shut', (t, c) async {
    final s = await start(t, baker: true);
    await (s.backend as DemoBackend).put('2027-06-15', newId(Random(3)), Kind.country, wheat);
    await s.refresh();
    await settle(t);
    await c.roll();
    await c.shoot(30);
    await c.tap(find.text('Shut the door'), 'shut');
    await c.shoot(230);
    await c.tap(find.text('They’re baked'), 'baked');
    await c.shoot(210);
    await c.done();
  }, ratio: 3);
  film('hand', (t, c) async {
    await start(t, baker: true, now: DateTime(2027, 6, 14, 8));
    await t.tap(find.text('Today'));
    await settle(t);
    await c.roll();
    await c.shoot(40);
    await c.tap(find.bySemanticsLabel('Ada, country'), 'mark');
    await c.shoot(56);
    await c.tap(find.text('Hand it over'), 'hand');
    await c.shoot(100);
    await c.done();
  });
  film('show', (t, c) async {
    await start(t, now: DateTime(2027, 6, 14, 8));
    await t.tap(find.text('Today'));
    await settle(t);
    await c.roll();
    await c.shoot(16);
    await c.tap(find.text('Show your loaf'), 'show');
    await c.shoot(100);
    await c.done();
  });
  film('full', (t, c) async {
    final s = await start(t);
    await c.roll();
    await c.shoot(30);
    final b = s.backend as DemoBackend, id = newId(Random(5));
    for (final (i, m) in ['A house', 'A leaf', 'A star', 'Two cuts', 'A sun'].indexed) {
      c.marks['in$i'] = c.n;
      await b.put('2027-06-15', '$id$i', Kind.values[i % 3], readyMarks[m]!, who: 'Guest $i');
      await s.refresh();
      await c.shoot(15);
    }
    await c.shoot(90);
    await c.done();
  });

  testWidgets('icon', (t) async {
    await start(t, size: const Size(512, 512));
    for (final (name, w) in const [('front', 330.0), ('whole', 470.0)]) {
      await t.pumpWidget(RepaintBoundary(key: whole, child: Center(child: SizedBox.square(dimension: w, child: const MediaQuery(data: MediaQueryData(), child: LoafView(mark: [[Offset(0, .5), Offset(0, -.5)], [Offset(0, -.24), Offset(-.3, -.46)], [Offset(0, -.24), Offset(.3, -.46)], [Offset(0, .1), Offset(-.34, -.14)], [Offset(0, .1), Offset(.34, -.14)], [Offset(0, .42), Offset(-.3, .2)], [Offset(0, .42), Offset(.3, .2)]], bake: 1, seed: 3.1))))));
      await save(t, '${_env['FOOTAGE']}/icon-$name.png', ratio: 2);
    }
  });
}
