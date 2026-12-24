// Pictures of the real app, one frame at a time, out of a widget test.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:firstrise/data/bakery.dart';
import 'package:firstrise/data/demo.dart';
import 'package:firstrise/data/store.dart';
import 'package:firstrise/main.dart';
import 'package:firstrise/ui/loaf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const frame = Duration(microseconds: 16667);
final whole = GlobalKey(), monday = DateTime(2027, 6, 14, 16);

Future<Store> start(WidgetTester t, {Size size = const Size(393, 852), double text = 1, bool still = false, double top = 54, double bottom = 24, bool baker = false, DateTime? now, Backend Function(SharedPreferences)? backend, Bakery Function(Bakery)? change}) async {
  await t.runAsync(() async {
    await LoafShader.load();
    await (FontLoader('Aleo')..addFont(Future.value(ByteData.sublistView(File('assets/Aleo.ttf').readAsBytesSync())))).load();
  });
  t.view.devicePixelRatio = 3;
  t.view.physicalSize = size * 3;
  t.view.padding = t.view.viewPadding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
  t.platformDispatcher.textScaleFactorTestValue = text;
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final p = await SharedPreferences.getInstance(), at = now ?? monday, b = backend?.call(p) ?? DemoBackend(p, now: () => at);
  if (baker && b is DemoBackend) await b.beBaker(true);
  final store = Store(b, p, now: () => at);
  addTearDown(store.dispose);
  await t.pumpWidget(const SizedBox()); // forget the last one
  await t.pumpWidget(RepaintBoundary(key: whole, child: Firstrise(store: store)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
  return store;
}
Future<void> save(WidgetTester t, String path, {double ratio = 1}) async {
  final b = whole.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final i = await b.toImage(pixelRatio: ratio), d = await i.toByteData(format: ui.ImageByteFormat.png);
    i.dispose();
    File(path)..parent.createSync(recursive: true)..writeAsBytesSync(d!.buffer.asUint8List());
  });
}
Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}
/// Draws a mark on the big loaf, as a finger would.
Future<void> cut(WidgetTester t, Mark m, {Future<void> Function(Offset)? each}) async {
  final r = t.getRect(find.byType(LoafView).last);
  Offset at(Offset p) => r.center + p * (r.width / 2);
  for (final s in m) {
    final g = await t.startGesture(at(s.first));
    for (var i = 1; i < s.length; i++) {
      final n = ((s[i] - s[i - 1]).distance / .045).ceil();
      for (var k = 1; k <= n; k++) {
        final p = at(Offset.lerp(s[i - 1], s[i], k / n)!);
        await g.moveTo(p);
        await each?.call(p);
      }
    }
    await g.up();
  }
  await t.pump();
}
