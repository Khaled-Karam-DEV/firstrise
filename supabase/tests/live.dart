// The app's own store and client against a real Supabase, with five phones.
//   flutter test supabase/tests/live.dart --dart-define SUPABASE_URL=... --dart-define SUPABASE_PUBLISHABLE_KEY=... --dart-define CUSTOMER=... --dart-define BAKER=...
import 'dart:io';
import 'package:firstrise/data/bakery.dart';
import 'package:firstrise/data/store.dart';
import 'package:firstrise/data/supabase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const url = String.fromEnvironment('SUPABASE_URL'), key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'), customer = String.fromEnvironment('CUSTOMER'), first = String.fromEnvironment('BAKER');
SupabaseBackend phone() => SupabaseBackend(SupabaseClient(url, key, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit)));
Matcher refused(Why w) => throwsA(isA<Refused>().having((e) => e.why, 'why', w));

void main() {
  test('five phones, one oven', () async {
    HttpOverrides.global = null;
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final baker = phone(), guests = List.generate(4, (_) => phone()), x = readyMarks['An ear of wheat']!, ids = List.generate(4, (_) => newId());
    expect(await baker.load(), null);
    await expectLater(baker.join('Jo', 'not the code'), refused(Why.gone));
    await baker.join('Jo', first);
    await expectLater(guests[0].join('Zed', first), refused(Why.gone));
    for (final (i, g) in guests.indexed) {
      await g.join('Guest $i', customer);
    }
    final day = (await baker.load())!.ovens[2].day;
    Future<Oven> oven(Backend b) async => (await b.load())!.on(day)!;

    // Three places, and four people at once.
    await baker.places(day, 3);
    await Future<void>.delayed(const Duration(seconds: 3));
    final heard = baker.changes.first.timeout(const Duration(seconds: 15));
    final got = await Future.wait([for (final (i, g) in guests.indexed) g.put(day, ids[i], Kind.values[i % 3], x).then((_) => Why.unknown, onError: (Object e) => (e as Refused).why)]);
    expect(got.where((w) => w == Why.full).length, 1);
    await heard;
    final seen = await oven(baker);
    expect((seen.loaves.length, seen.loaves.every((l) => l.name != null && markJson(l.mark).toString() == markJson(x).toString())), (3, true));
    final i = got.indexWhere((w) => w == Why.unknown), g = guests[i], other = guests[(i + 1) % 4];
    expect((await oven(g)).mine!.id, ids[i]);
    expect((await oven(g)).loaves.every((l) => l.name == null), isTrue);
    await expectLater(g.put(day, newId(), Kind.rye, x), refused(Why.twice));
    await expectLater(other.put(day, ids[i], Kind.rye, x), refused(Why.notYours));
    await expectLater(g.move(day, Stage.shut), refused(Why.notYours));

    // The whole store on top. The door shuts while someone is still cutting.
    final store = Store(g, await SharedPreferences.getInstance());
    await Future<void>.delayed(const Duration(seconds: 2));
    await baker.move(day, Stage.shut);
    expect(await store.run((s) => s.put(day, ids[i], Kind.rye, x)), Why.shut);
    expect(await store.run((s) => s.takeOut(day, ids[i])), Why.shut);
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(store.bakery!.on(day)!.stage, Stage.shut);
    await expectLater(baker.hand(day, ids[i]), refused(Why.shut));
    await baker.move(day, Stage.out);
    await baker.hand(day, ids[i]);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(store.bakery!.on(day)!.mine!.collected, isTrue, reason: 'told without asking');
    store.dispose();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
