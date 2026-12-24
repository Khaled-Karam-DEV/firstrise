import 'dart:convert';
import 'dart:io';
import 'package:firstrise/data/bakery.dart';
import 'package:firstrise/ui/loaf.dart';
import 'package:firstrise/data/demo.dart';
import 'package:firstrise/ui/look.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2027, 6, 14, 16), late = DateTime(2027, 6, 14, 21), x = readyMarks['A cross']!;
Matcher no(Why w) => throwsA(isA<Refused>().having((e) => e.why, 'why', w));
void main() {
  final o = demoBakery(now).ovens[1];
  test('a loaf takes the first free place', () => expect(o.put('a', Kind.rye, x, 'Ada', now).loaves.last.place, 7));
  test('one each, and never more than fit', () {
    var f = o.put('a', Kind.rye, x, 'Ada', now);
    expect(() => f.put('b', Kind.rye, x, 'Ada', now), no(Why.twice));
    for (var i = 0; i < 4; i++) {
      f = f.put('n$i', Kind.country, x, 'N$i', now);
    }
    expect(f.left, 0);
    expect(() => f.put('z', Kind.country, x, 'Z', now), no(Why.full));
    expect(f.put('a', Kind.seeded, x, 'Ada', now).loaves.length, 12, reason: 'changing one still works');
  });
  test('the door shuts on the hour, by itself', () {
    expect(o.at(late.subtract(const Duration(milliseconds: 1))), Stage.open);
    expect(o.at(late), Stage.shut);
    expect(() => o.put('a', Kind.rye, x, 'Ada', late), no(Why.shut));
    expect(() => o.takeOut(o.loaves.first.id, late), no(Why.shut));
  });
  test('only baked loaves are handed over', () { expect(() => o.hand(o.loaves.first.id), no(Why.shut)); expect(demoBakery(now).ovens[0].hand('demo-0-1').mine, isNull); });
  test('a finger stays on the loaf and leaves few points', () {
    final Mark m = [[]];
    for (var i = 0; i < 5000; i++) {
      addPoint(m, Offset(i / 1000 - 2.5, .1));
    }
    expect(m.single.length, lessThan(70));
    expect(m.single.every((p) => p.distance <= rim + 1e-6), isTrue);
    for (var i = 0; i < 5000; i++) {
      addPoint(m, Offset(i.isEven ? .3 : -.3, .1));
    }
    expect(m.single.length, mostPoints);
    expect(jsonEncode(markJson(m)).length, lessThan(9000), reason: 'the database takes no more');
  });
  test('marks and bakeries come back as they went', () {
    for (final m in readyMarks.values) {
      expect(m.expand((s) => s).every((p) => p.distance <= rim), isTrue);
      expect(markJson(markFrom(jsonDecode(jsonEncode(markJson(m))))), markJson(m));
    }
    final b = demoBakery(now);
    expect(jsonEncode(Bakery.from(jsonDecode(jsonEncode(b.toJson()))).toJson()), jsonEncode(b.toJson()));
  });
  test('ids are proper ones', () { final ids = {for (var i = 0; i < 200; i++) newId()}; expect(ids.length, 200); expect(ids.every(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch), isTrue); });
  test('days are named across a clock change', () { expect(dayWord(DateTime(2027, 3, 29), DateTime(2027, 3, 28, 23)), 'Tomorrow'); expect(ovenTitle(DateTime(2027, 6, 16), now), 'Wednesday’s oven'); });
  test('the demo hides names from customers and survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance(), d = DemoBackend(p, now: () => now);
    await d.put('2027-06-15', 'a', Kind.rye, x);
    final b = (await DemoBackend(p, now: () => now).load())!;
    expect(b.ovens[1].mine!.id, 'a');
    expect(b.ovens[1].loaves.every((l) => l.name == null), isTrue);
    await d.beBaker(true);
    expect((await d.load())!.ovens[1].loaves.every((l) => l.name != null && !l.mine), isTrue);
    expect((await DemoBackend(p, now: () => now.add(const Duration(days: 1))).load())!.ovens[1].mine, isNull, reason: 'a new day is a new demo');
  });
  test('past the hour the demo’s baker can still shut and bake, as in the database', () async {
    SharedPreferences.setMockInitialValues({});
    final d = DemoBackend(await SharedPreferences.getInstance(), now: () => late.add(const Duration(minutes: 30)));
    const day = '2027-06-15';
    await d.move(day, Stage.shut);
    await d.move(day, Stage.shut);
    await d.move(day, Stage.out);
    await expectLater(d.move(day, Stage.shut), no(Why.shut));
    expect((await d.load())!.on(day)!.stage, Stage.out);
  });
  test('Android keeps the sign-in out of backups', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), r = File('android/app/src/main/res/xml/no_backup.xml').readAsStringSync();
    expect(m, allOf(contains('android:allowBackup="false"'), contains('android:dataExtractionRules="@xml/no_backup"')));
    expect('domain="sharedpref"'.allMatches(r).length, 2);
  });
  test('one dead straight cut still has a box, so a phone draws it', () {
    for (final end in const [Offset(0, .5), Offset(.5, 0)]) {
      expect(strokes([[Offset.zero, end]], 384).getBounds().isEmpty, isFalse);
    }
  });
}
