import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'bakery.dart';
import 'demo.dart';

/// Where the bakery is kept. The demo and Supabase both answer to this.
abstract class Backend {
  bool get demo;
  Stream<void> get changes;
  Future<Bakery?> load();
  Future<void> put(String day, String id, Kind kind, Mark mark);
  Future<void> takeOut(String day, String id);
  Future<void> move(String day, Stage stage);
  Future<void> hand(String day, String id);
  Future<void> places(String day, int n);
  Future<void> join(String name, String code);
}

class Store extends ChangeNotifier {
  Store(this.backend, this._p) {
    _sub = backend.changes.listen((_) => refresh());
    final c = _p.getString('copy');
    try {
      if (c != null && !backend.demo) bakery = Bakery.from(jsonDecode(c));
    } catch (_) {} // written by an older version
    refresh();
  }
  final Backend backend;
  final SharedPreferences _p;
  late final StreamSubscription<void> _sub;
  Timer? _again;
  Bakery? bakery;
  bool offline = false, loaded = false, busy = false, _closed = false;

  int _asked = 0;
  Future<void> refresh() async {
    final n = ++_asked;
    try {
      final b = await backend.load();
      if (n != _asked || _closed) return; // a later answer is on its way
      bakery = b;
      offline = false;
      if (!backend.demo && b != null) _p.setString('copy', jsonEncode(b.toJson()));
    } catch (_) {
      if (n != _asked || _closed) return;
      offline = true;
    }
    _again?.cancel();
    if (offline) _again = Timer(const Duration(seconds: 6), refresh);
    loaded = true;
    notifyListeners();
  }

  /// One thing at a time, so a second tap does nothing. Says why not, or null when it worked.
  Future<Why?> run(Future<void> Function(Backend) f) async {
    if (busy) return null;
    busy = true;
    notifyListeners();
    Why? why;
    try {
      await f(backend);
    } on Refused catch (e) {
      why = e.why;
    } catch (_) {
      why = Why.unknown;
    }
    await refresh();
    busy = false;
    if (!_closed) notifyListeners();
    return why;
  }

  Future<void> beBaker(bool yes) async {
    final b = backend;
    if (b is DemoBackend) await run((_) => b.beBaker(yes));
  }
  Future<void> startAgain() async {
    final b = backend;
    if (b is DemoBackend) await run((_) => b.reset());
  }

  @override
  void dispose() {
    _closed = true;
    _sub.cancel();
    _again?.cancel();
    super.dispose();
  }
}
