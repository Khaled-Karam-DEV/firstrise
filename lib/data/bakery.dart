import 'dart:math';
import 'dart:ui';

/// A mark is a few strokes on a loaf whose middle is 0,0 and whose rim is about 0.8 away.
typedef Mark = List<List<Offset>>;
enum Kind {
  country('Country', 520), rye('Rye', 560), seeded('Seeded', 590);
  const Kind(this.label, this.pence);
  final String label;
  final int pence;
  String get price => '£${(pence / 100).toStringAsFixed(2)}';
}
enum Stage { open, shut, out }
enum Why { full, shut, twice, gone, notYours, wait, offline, unknown }

class Refused implements Exception {
  const Refused(this.why);
  final Why why;
  @override
  String toString() => 'Refused(${why.name})';
}

class Loaf {
  const Loaf({required this.id, required this.place, required this.kind, required this.mark, this.mine = false, this.name, this.collected = false});
  final String id;
  final int place;
  final Kind kind;
  final Mark mark;
  final bool mine, collected;
  final String? name; // only the baker is told
  double get seed => (id.codeUnits.fold(7, (a, b) => (a * 31 + b) % 9973) % 100) / 7;
  Loaf copy({Kind? kind, Mark? mark, bool? mine, String? name, bool hide = false, bool? collected}) => Loaf(id: id, place: place, kind: kind ?? this.kind, mark: mark ?? this.mark, mine: mine ?? this.mine, name: hide ? null : name ?? this.name, collected: collected ?? this.collected);
  static Loaf from(Map j) => Loaf(id: j['id'], place: j['place'], kind: Kind.values.byName(j['kind']), mark: markFrom(j['mark']), mine: j['mine'] ?? false, name: j['name'], collected: j['collected'] ?? false);
  Map<String, Object?> toJson() => {'id': id, 'place': place, 'kind': kind.name, 'mark': markJson(mark), 'mine': mine, 'name': name, 'collected': collected};
}

class Oven {
  const Oven({required this.day, required this.places, required this.shuts, required this.stage, required this.loaves});
  final String day; // 2027-06-14
  final int places;
  final DateTime shuts;
  final Stage stage;
  final List<Loaf> loaves;
  DateTime get date => DateTime.parse(day);
  int get left => places - loaves.length;
  Loaf? get mine => loaves.where((l) => l.mine).firstOrNull;
  /// The door shuts by itself at the hour, even if nobody touches it.
  Stage at(DateTime now) => stage == Stage.open && !now.isBefore(shuts) ? Stage.shut : stage;
  int count(Kind k) => loaves.where((l) => l.kind == k).length;
  Oven copy({int? places, Stage? stage, List<Loaf>? loaves}) => Oven(day: day, places: places ?? this.places, shuts: shuts, stage: stage ?? this.stage, loaves: loaves ?? this.loaves);
  static Oven from(Map j) => Oven(day: j['day'], places: j['places'], shuts: DateTime.parse(j['shuts']).toLocal(), stage: Stage.values.byName(j['stage']), loaves: [for (final l in j['loaves']) Loaf.from(l)]);
  Map<String, Object?> toJson() => {'day': day, 'places': places, 'shuts': shuts.toUtc().toIso8601String(), 'stage': stage.name, 'loaves': [for (final l in loaves) l.toJson()]};

  Oven put(String id, Kind kind, Mark mark, String who, DateTime now) {
    if (at(now) != Stage.open) throw const Refused(Why.shut);
    if (mark.isEmpty) throw const Refused(Why.unknown);
    final had = loaves.where((l) => l.id == id).firstOrNull;
    if (had != null) return copy(loaves: [for (final l in loaves) l.id == id ? l.copy(kind: kind, mark: mark) : l]);
    if (loaves.any((l) => l.name == who)) throw const Refused(Why.twice);
    if (left <= 0) throw const Refused(Why.full);
    final free = [for (var i = 0; i < places; i++) i].firstWhere((i) => loaves.every((l) => l.place != i));
    return copy(loaves: [...loaves, Loaf(id: id, place: free, kind: kind, mark: mark, name: who)]);
  }
  Oven takeOut(String id, DateTime now) {
    if (at(now) != Stage.open) throw const Refused(Why.shut);
    return copy(loaves: [for (final l in loaves) if (l.id != id) l]);
  }
  Oven hand(String id) {
    if (stage != Stage.out) throw const Refused(Why.shut);
    if (loaves.every((l) => l.id != id)) throw const Refused(Why.gone);
    return copy(loaves: [for (final l in loaves) l.id == id ? l.copy(collected: true) : l]);
  }
}

class Bakery {
  const Bakery({required this.name, required this.ready, required this.baker, required this.ovens, this.me, this.now});
  final String name, ready;
  final bool baker;
  final String? me;
  final List<Oven> ovens;
  final DateTime? now; // the bakery's own clock, when this was sent
  Oven? on(String day) => ovens.where((o) => o.day == day).firstOrNull;
  static Bakery from(Map j) => Bakery(name: j['name'], ready: j['ready'], baker: j['baker'], me: j['me'], now: DateTime.tryParse(j['now'] ?? '')?.toLocal(), ovens: [for (final o in j['ovens']) Oven.from(o)]);
  Map<String, Object?> toJson() => {'name': name, 'ready': ready, 'baker': baker, 'me': me, 'ovens': [for (final o in ovens) o.toJson()]};
}

String dayOf(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
String newId([Random? r]) {
  r ??= Random.secure();
  final h = [for (var i = 0; i < 16; i++) (i == 6 ? 0x40 | r.nextInt(16) : i == 8 ? 0x80 | r.nextInt(64) : r.nextInt(256)).toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

const _k = 1000.0; // kept as whole thousandths, so a mark stays small
List markJson(Mark m) => [for (final s in m) [for (final p in s) ...[(p.dx * _k).round(), (p.dy * _k).round()]]];
Mark markFrom(List j) => [for (final s in j) [for (var i = 0; i + 1 < (s as List).length; i += 2) Offset(s[i] / _k, s[i + 1] / _k)]];
const mostPoints = 400, mostStrokes = 24, rim = .66;
/// Keeps a finger's path on the loaf and drops points too close to matter.
bool addPoint(Mark m, Offset p) {
  final o = p.distance > rim ? p / p.distance * rim : p, s = m.last;
  if (s.isNotEmpty && (s.last - o).distance < .022) return false;
  if (m.fold(0, (n, s) => n + s.length) >= mostPoints) return false;
  s.add(o);
  return true;
}
bool anyCut(Mark m) => m.any((s) => s.length > 1);

Offset _o(double r, double a) => Offset(r * cos(a), r * sin(a));
/// For anyone who'd rather not draw.
final Map<String, Mark> readyMarks = {
  'An ear of wheat': [const [Offset(0, .5), Offset(0, -.5)], for (final y in [-.3, -.08, .14, .36]) ...[[Offset(0, y), Offset(-.26, y - .2)], [Offset(0, y), Offset(.26, y - .2)]]],
  'A sun': [for (var i = 0; i < 8; i++) [_o(.18, i * pi / 4), _o(.52, i * pi / 4)]],
  'A leaf': const [[Offset(-.42, .38), Offset(-.1, .05), Offset(.4, -.42)], [Offset(-.22, .18), Offset(-.36, -.12)], [Offset(-.02, -.04), Offset(-.14, -.36)], [Offset(-.12, .08), Offset(.18, .26)], [Offset(.1, -.14), Offset(.42, -.02)]],
  'Waves': [for (final y in [-.26, 0.0, .26]) [for (var i = 0; i < 20; i++) Offset(-.5 + i / 19, y + .08 * sin(i * .8))]],
  'A fish': [[for (var i = 0; i < 30; i++) Offset(.08 + .36 * cos((i / 29 * pi * 2 - .35) * .93), .2 * sin((i / 29 * pi * 2 - .35) * .93))], const [Offset(-.25, -.05), Offset(-.48, -.2), Offset(-.48, .2), Offset(-.25, .05)]],
  'A cross': const [[Offset(-.45, 0), Offset(.45, 0)], [Offset(0, -.45), Offset(0, .45)]],
  'Two cuts': const [[Offset(-.38, .3), Offset(.3, -.38)], [Offset(-.22, .44), Offset(.44, -.22)]],
  'A spiral': [[for (var i = 0; i < 40; i++) _o(.06 + i * .0115, i * .36)]],
  'A star': [[for (var i = 0; i <= 5; i++) _o(.5, -pi / 2 + i * pi * 4 / 5)]],
  'A house': const [[Offset(-.32, .4), Offset(-.32, -.08), Offset(0, -.42), Offset(.32, -.08), Offset(.32, .4), Offset(-.32, .4)]],
  'A letter K': const [[Offset(-.25, -.42), Offset(-.25, .42)], [Offset(.28, -.4), Offset(-.22, .02), Offset(.3, .42)]],
  'A tree': const [[Offset(0, .5), Offset(0, -.44)], [Offset(-.3, .2), Offset(0, -.06), Offset(.3, .2)], [Offset(-.22, -.08), Offset(0, -.3), Offset(.22, -.08)]],
};
