import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'bakery.dart';
import 'store.dart';

/// Marrow Lane is invented, and so is everyone who buys bread there.
Bakery demoBakery(DateTime now) {
  final marks = readyMarks.values.toList();
  Oven oven(int ahead, Stage stage, List<(String, int, Kind)> who) {
    final d = DateTime(now.year, now.month, now.day + ahead);
    return Oven(day: dayOf(d), places: 12, shuts: DateTime(d.year, d.month, d.day - 1, 21), stage: stage, loaves: [
      for (final (i, w) in who.indexed) Loaf(id: 'demo-$ahead-$i', place: i, name: w.$1, mark: marks[w.$2], kind: w.$3),
    ]);
  }
  const c = Kind.country, r = Kind.rye, s = Kind.seeded;
  return Bakery(name: 'Marrow Lane', ready: '7:30', baker: false, me: 'Ada', ovens: [
    oven(0, Stage.out, [('Kit', 10, c), ('Ada', 0, c), ('Rosa', 1, r), ('Omar', 2, s), ('Bea', 3, c), ('Tom', 5, c), ('Finn', 4, r), ('Lena', 7, c), ('Ivy', 8, s), ('Noor', 9, c)]),
    oven(1, Stage.open, [('Rosa', 1, c), ('Tom', 5, r), ('Bea', 3, c), ('Finn', 4, s), ('Kit', 10, c), ('Omar', 11, c), ('Lena', 7, r)]),
    oven(2, Stage.open, [('Finn', 4, c), ('Ivy', 8, c)]),
  ]);
}

class DemoBackend implements Backend {
  DemoBackend(this._p, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final SharedPreferences _p;
  final DateTime Function() _now;
  @override
  bool get demo => true;
  @override
  Stream<void> get changes => const Stream.empty();

  Bakery _read() {
    final s = _p.getString('demo');
    if (s != null) {
      try {
        final b = Bakery.from(jsonDecode(s));
        if (b.ovens.first.day == dayOf(_now())) return b;
      } catch (_) {} // written by an older version: start again
    }
    return demoBakery(_now());
  }
  Future<void> _change(Bakery Function(Bakery) f) async => _p.setString('demo', jsonEncode(f(_read()).toJson()));
  Future<void> _oven(String day, Oven Function(Oven) f) => _change((b) => _with(b, [for (final o in b.ovens) o.day == day ? f(o) : o]));
  static Bakery _with(Bakery b, List<Oven> ovens, {bool? baker}) => Bakery(name: b.name, ready: b.ready, baker: baker ?? b.baker, me: b.me, ovens: ovens);

  /// Hands out what this person may see, as the database would.
  @override
  Future<Bakery?> load() async {
    final b = _read();
    return _with(b, [for (final o in b.ovens) o.copy(loaves: [for (final l in o.loaves) l.copy(mine: !b.baker && l.name == b.me, hide: !b.baker)])]);
  }
  @override
  Future<void> put(String day, String id, Kind kind, Mark mark, {String? who}) => _oven(day, (o) => o.put(id, kind, mark, who ?? _read().me!, _now()));
  @override
  Future<void> takeOut(String day, String id) => _oven(day, (o) => o.takeOut(id, _now()));
  @override
  Future<void> move(String day, Stage stage) => _oven(day, (o) {
    final was = o.at(_now()); // past the hour it's shut already, and the baker may still say so
    return stage.index == was.index + 1 || (stage == Stage.shut && was == Stage.shut) ? o.copy(stage: stage) : throw const Refused(Why.shut);
  });
  @override
  Future<void> remove(String day, String id) => _oven(day, (o) => o.loaves.every((l) => l.id != id) ? throw const Refused(Why.gone) : o.takeOut(id, _now()));
  @override
  Future<void> hand(String day, String id) => _oven(day, (o) => o.hand(id));
  @override
  Future<void> places(String day, int n) => _oven(day, (o) => o.at(_now()) != Stage.open ? throw const Refused(Why.shut) : n < 1 || n > 24 || o.loaves.any((l) => l.place >= n) ? throw const Refused(Why.full) : o.copy(places: n));
  @override
  Future<void> join(String name, String code) async {}
  Future<void> beBaker(bool yes) => _change((b) => _with(b, b.ovens, baker: yes));
  Future<void> reset() => _p.remove('demo');
}
