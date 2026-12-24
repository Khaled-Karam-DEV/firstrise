import 'package:firstrise/data/bakery.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'kit.dart';

const out = '../firstrise-studio/shots';
void main() {
  Future<void> tap(WidgetTester t, String s, [int ms = 900]) async {
    await t.ensureVisible(find.text(s));
    await t.tap(find.text(s));
    await settle(t, ms);
  }
  testWidgets('pages', (t) async {
    await start(t);
    await save(t, '$out/1.png', ratio: 1.5);
    await tap(t, 'Take a place');
    await save(t, '$out/2.png', ratio: 1.5);
    await cut(t, readyMarks['An ear of wheat']!);
    await tap(t, 'Seeded');
    await save(t, '$out/3.png', ratio: 1.5);
    await tap(t, 'Put it in the oven', 1500);
    await save(t, '$out/4.png', ratio: 1.5);
    await tap(t, 'Be the baker');
    await save(t, '$out/5.png', ratio: 1.5);
    await tap(t, 'Shut the door', 600);
    await save(t, '$out/6.png', ratio: 1.5);
    await settle(t, 2600);
    await save(t, '$out/7.png', ratio: 1.5);
    await tap(t, 'They’re baked', 2200);
    await save(t, '$out/8.png', ratio: 1.5);
    await settle(t, 2000);
    await save(t, '$out/9.png', ratio: 1.5);
    await tap(t, 'Be Ada, a customer');
    await tap(t, 'Show your loaf');
    await save(t, '$out/10.png', ratio: 1.5);
  });
  testWidgets('sizes', (t) async {
    await start(t, baker: true);
    await save(t, '$out/11.png', ratio: 1.5);
    await start(t, size: const Size(320, 568), text: 2, top: 24, bottom: 0);
    await save(t, '$out/12.png', ratio: 1.5);
    await tap(t, 'Take a place');
    await save(t, '$out/13.png', ratio: 1.5);
    await start(t, size: const Size(1024, 768), top: 24, bottom: 0);
    await save(t, '$out/14.png', ratio: 1.5);
    await start(t, now: DateTime(2027, 6, 14, 9));
    await tap(t, 'Today');
    await save(t, '$out/15.png', ratio: 1.5);
  });
}
