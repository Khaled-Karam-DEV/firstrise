import 'dart:async';
import 'package:firstrise/data/bakery.dart';
import 'package:firstrise/data/demo.dart';
import 'package:firstrise/ui/loaf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../film/kit.dart';

class Slow extends DemoBackend {
  Slow(super.p, {super.now, this.demo = true});
  @override
  final bool demo;
  int puts = 0, moves = 0;
  Why? fail;
  bool down = false;
  Bakery Function(Bakery)? change;
  @override
  Future<Bakery?> load() async {
    if (down) throw const Refused(Why.offline);
    final b = await super.load();
    return b == null ? null : change?.call(b) ?? b;
  }
  Future<void> _wait() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (fail != null) throw Refused(fail!);
  }
  @override
  Future<void> put(String day, String id, Kind kind, Mark mark, {String? who}) async { puts++; await _wait(); await super.put(day, id, kind, mark, who: who); }
  @override
  Future<void> move(String day, Stage stage) async { moves++; await _wait(); await super.move(day, stage); }
}
final cross = readyMarks['A cross']!;
Future<void> tap(WidgetTester t, String s, [int ms = 900]) async {
  await t.ensureVisible(find.text(s));
  await t.pump();
  await t.tap(find.text(s));
  await settle(t, ms);
}
Finder has(String s) => find.textContaining(s);
void main() {
  testWidgets('a customer’s whole round', (t) async {
    await start(t);
    expect(has('5 places left'), findsOneWidget);
    await tap(t, 'Take a place');
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await cut(t, cross);
    await tap(t, 'Rye');
    await t.tap(find.text('Put it in the oven'));
    for (var i = 0; i < 60; i++) {
      await t.pump(frame);
      expect(find.text('Save the change'), findsNothing, reason: 'nothing to save on the way out');
    }
    expect(has('4 places left'), findsOneWidget);
    expect(find.bySemanticsLabel('Your loaf, rye'), findsOneWidget);
    await tap(t, 'See your loaf');
    expect(find.text('It’s in the oven'), findsOneWidget);
    await tap(t, 'Rub it out');
    await tap(t, 'Cut one for me');
    await tap(t, 'Save the change');
    await tap(t, 'See your loaf');
    await tap(t, 'Take it out');
    expect(has('5 places left'), findsOneWidget);
  });
  testWidgets('the baker shuts the door, bakes and hands over', (t) async {
    await start(t, baker: true);
    await tap(t, 'Shut the door', 3500);
    expect(has('The door is shut on 7 loaves'), findsOneWidget);
    expect(find.text('Tomorrow’s oven'), findsOneWidget, reason: 'it stays on this day');
    await tap(t, 'They’re baked', 3500);
    await t.ensureVisible(find.bySemanticsLabel('Rosa, country'));
    await t.tap(find.bySemanticsLabel('Rosa, country'));
    await settle(t);
    await tap(t, 'Hand it over');
    expect(find.text('1 of 7 collected'), findsOneWidget);
    expect(find.bySemanticsLabel('Rosa, country'), findsNothing);
  });
  testWidgets('half an hour after the door shut, the demo’s baker bakes', (t) async {
    await start(t, baker: true, now: DateTime(2027, 6, 14, 21, 30));
    await tap(t, 'Tomorrow');
    await tap(t, 'They’re baked', 3500);
    expect(has('Baked. Ready from 7:30'), findsOneWidget);
  });
  Bakery at(Bakery x, DateTime now) => Bakery(name: x.name, ready: x.ready, baker: x.baker, me: x.me, ovens: x.ovens, now: now);
  testWidgets('a phone that’s hours ahead can’t bake an open oven', (t) async {
    late Slow b;
    await start(t, baker: true, now: DateTime(2027, 6, 14, 21, 30), backend: (p) => b = Slow(p, now: () => monday, demo: false)..change = (x) => at(x, monday));
    await tap(t, 'Tomorrow');
    expect((find.text('Shut the door').evaluate().length, find.text('They’re baked').evaluate().length, b.moves), (1, 0, 0));
  });
  testWidgets('a phone that’s hours behind knows the door has shut', (t) async {
    final nine = DateTime(2027, 6, 14, 21, 5);
    late Slow b;
    await start(t, baker: true, backend: (p) => b = Slow(p, now: () => nine, demo: false)..change = (x) => at(x, nine));
    await tap(t, 'Tomorrow');
    expect(find.text('Shut the door'), findsNothing);
    await tap(t, 'They’re baked', 3500);
    expect((b.moves, has('Baked. Ready').evaluate().length), (1, 1));
  });
  testWidgets('the baker takes a loaf out while the door is open', (t) async {
    await start(t, baker: true);
    await t.ensureVisible(find.bySemanticsLabel('Rosa, country'));
    await t.tap(find.bySemanticsLabel('Rosa, country'));
    await settle(t);
    expect(has('Rosa can put another in'), findsOneWidget);
    await tap(t, 'Take it out');
    expect(find.text('Yes, take it out'), findsOneWidget);
    await tap(t, 'Keep it in');
    expect(find.text('Take it out'), findsOneWidget);
    await tap(t, 'Take it out');
    await tap(t, 'Yes, take it out');
    expect(find.bySemanticsLabel('Rosa, country'), findsNothing);
    expect(has('6 places left'), findsOneWidget);
  });
  testWidgets('a quick double tap on Take it out does not remove the loaf', (t) async {
    await start(t, baker: true);
    await t.ensureVisible(find.bySemanticsLabel('Rosa, country'));
    await t.tap(find.bySemanticsLabel('Rosa, country'));
    await settle(t);
    await t.ensureVisible(find.text('Take it out'));
    await t.pump();
    final pos = t.getCenter(find.text('Take it out'));
    await t.tapAt(pos);
    await settle(t);
    await t.tapAt(pos);
    await settle(t);
    expect(find.text('Take it out'), findsOneWidget);
    await tap(t, 'Take it out');
    await tap(t, 'Yes, take it out');
    expect(find.bySemanticsLabel('Rosa, country'), findsNothing);
    expect(has('6 places left'), findsOneWidget);
  });
  testWidgets('fast taps do things once', (t) async {
    late Slow b;
    await start(t, backend: (p) => b = Slow(p, now: () => monday));
    await tap(t, 'Take a place');
    await cut(t, cross);
    for (var i = 0; i < 4; i++) {
      await t.tap(find.text('Put it in the oven'), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 20));
    }
    await settle(t);
    expect(b.puts, 1);
    await b.beBaker(true);
    await tap(t, 'Today');
    await tap(t, 'Tomorrow');
    await t.tap(find.text('See your loaf').evaluate().isEmpty ? find.text('Shut the door') : find.text('See your loaf'), warnIfMissed: false);
    await settle(t, 3500);
    expect(t.takeException(), isNull);
  });
  testWidgets('a mark isn’t lost when it’s refused', (t) async {
    late Slow b;
    await start(t, backend: (p) => b = Slow(p, now: () => monday));
    await tap(t, 'Take a place');
    await cut(t, cross);
    b.fail = Why.full;
    await tap(t, 'Put it in the oven');
    expect(find.text('The oven is full.'), findsOneWidget);
    expect(anyCut(t.widget<LoafView>(find.byType(LoafView).last).mark), isTrue);
    b.fail = null;
    await tap(t, 'Put it in the oven');
    expect(find.bySemanticsLabel('Your loaf, country'), findsOneWidget);
  });
  testWidgets('a touch, a second finger and Back', (t) async {
    await start(t);
    await tap(t, 'Take a place');
    final r = t.getRect(find.byType(LoafView).last);
    await t.tapAt(r.center);
    await settle(t, 100);
    expect(find.text('Cut your mark first'), findsOneWidget);
    final a = await t.startGesture(r.center), c = await t.startGesture(r.center + const Offset(40, 40), pointer: 9);
    await a.moveBy(const Offset(60, 0));
    await c.moveBy(const Offset(0, 40));
    await a.up();
    await c.up();
    await t.pump();
    expect(t.widget<LoafView>(find.byType(LoafView).last).mark.length, 1);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(has('5 places left'), findsOneWidget);
  });
  testWidgets('drawing doesn’t scroll the page', (t) async {
    await start(t, size: const Size(360, 560));
    await tap(t, 'Take a place');
    final top = t.getTopLeft(find.byType(LoafView).last);
    final kinds = t.getTopLeft(find.text('Rye'));
    await t.timedDragFrom(t.getCenter(find.byType(LoafView).last), const Offset(0, -80), const Duration(milliseconds: 300));
    await settle(t, 200);
    expect(t.getTopLeft(find.byType(LoafView).last), top);
    expect(t.getTopLeft(find.text('Rye')), kinds, reason: 'and nothing jumps');
    expect(find.text('Put it in the oven'), findsOneWidget);
  });
  testWidgets('no connection shows the last copy, then recovers', (t) async {
    late Slow b;
    final s = await start(t, backend: (p) => b = Slow(p, now: () => monday, demo: false));
    b.down = true;
    unawaited(s.refresh());
    await settle(t, 200);
    expect(has('No connection'), findsOneWidget);
    expect(find.text('Tomorrow’s oven'), findsOneWidget);
    b.down = false;
    await settle(t, 6500);
    expect(has('No connection'), findsNothing);
  });
  testWidgets('a full oven and a late visit', (t) async {
    late Slow b;
    await start(t, backend: (p) => b = Slow(p, now: () => monday)..change = (x) => Bakery(name: x.name, ready: x.ready, baker: false, me: 'Ada', ovens: [for (final o in x.ovens) o.copy(places: o.loaves.length)]));
    expect(find.text('The oven is full'), findsOneWidget);
    expect(b.puts, 0);
  });
  testWidgets('after 21:00 tomorrow’s oven is shut', (t) async {
    await start(t, now: DateTime(2027, 6, 14, 21, 1));
    await tap(t, 'Tomorrow');
    expect(has('The door is shut'), findsOneWidget);
    expect(find.text('Take a place'), findsNothing);
  });
  for (final (name, size, text) in const [('small phone, largest text', Size(320, 568), 2.0), ('normal', Size(393, 852), 1.0), ('tablet', Size(1024, 768), 1.3), ('phone on its side', Size(852, 393), 1.0)]) {
    testWidgets('nothing overflows: $name', (t) async {
      for (final baker in [false, true]) {
        await start(t, size: size, text: text, still: true, top: 24, baker: baker, backend: (p) => Slow(p, now: () => monday)..change = (x) => Bakery(name: 'The Very Long Named Bakery at the End of Marrow Lane', ready: x.ready, baker: baker, me: x.me, ovens: [for (final o in x.ovens) o.copy(places: 24, loaves: [for (final l in o.loaves) l.copy(name: baker ? 'Maximiliana-Alexandra' : null)])]));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        for (final d in ['Today', 'Tomorrow']) {
          await tap(t, d);
          expect(t.takeException(), isNull);
        }
        await t.ensureVisible(find.byType(LoafView).first);
        await t.pump();
        await t.tap(find.byType(LoafView).first);
        await settle(t);
        expect(t.takeException(), isNull);
        await tap(t, 'Back to the oven');
      }
    });
  }
  testWidgets('text has enough contrast', (t) async {
    await start(t);
    await expectLater(t, meetsGuideline(textContrastGuideline));
    await tap(t, 'Take a place');
    await expectLater(t, meetsGuideline(textContrastGuideline));
  });
  testWidgets('reduced motion: the door is simply shut', (t) async {
    await start(t, baker: true, still: true);
    await t.tap(find.text('Shut the door'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 20));
    await t.pump();
    expect(find.text('They’re baked'), findsOneWidget);
    expect(t.widget<LoafView>(find.byType(LoafView).first).bake, greaterThan(.4), reason: 'no waiting for the bake either');
  });
}
