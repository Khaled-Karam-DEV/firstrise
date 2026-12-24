import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'bakery.dart';
import 'store.dart';

class SupabaseBackend implements Backend {
  SupabaseBackend(this._db) {
    _db.auth.onAuthStateChange.listen((_) => _listen());
  }
  static Future<SupabaseBackend> open(String url, String key) async {
    await Supabase.initialize(url: url, publishableKey: key);
    return SupabaseBackend(Supabase.instance.client);
  }
  final SupabaseClient _db;
  final _changes = StreamController<void>.broadcast();
  RealtimeChannel? _channel;
  void _listen() {
    if (_channel != null || _db.auth.currentSession == null) return;
    // Only the fact that an oven changed travels to everyone. Each phone then asks for what it may see.
    _channel = _db.channel('ovens')..onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'ovens', callback: (_) => _changes.add(null))..subscribe();
  }
  @override
  bool get demo => false;
  @override
  Stream<void> get changes => _changes.stream;

  static Refused _why(Object e) {
    if (e is! PostgrestException) return const Refused(Why.offline);
    for (final w in Why.values) {
      if (e.message == w.name) return Refused(w);
    }
    return Refused(const {'42501', 'PGRST301', 'PGRST303'}.contains(e.code) ? Why.notYours : e.code?.length == 3 && e.code!.startsWith('5') ? Why.offline : Why.unknown);
  }
  Future<Object?> _ask(String f, [Map<String, Object?>? a]) async {
    try {
      return await _db.rpc(f, params: a).timeout(const Duration(seconds: 12));
    } catch (e) {
      throw _why(e);
    }
  }

  @override
  Future<Bakery?> load() async {
    if (_db.auth.currentSession == null) return null;
    final j = await _ask('my_bakery');
    return j == null ? null : Bakery.from(j as Map);
  }
  @override
  Future<void> put(String day, String id, Kind kind, Mark mark) => _ask('put_loaf', {'on_day': day, 'loaf': id, 'kind': kind.name, 'mark': markJson(mark)});
  @override
  Future<void> takeOut(String day, String id) => _ask('take_out', {'loaf': id});
  @override
  Future<void> remove(String day, String id) => _ask('remove_loaf', {'loaf': id});
  @override
  Future<void> move(String day, Stage stage) => _ask('move_oven', {'on_day': day, 'to_stage': stage.name});
  @override
  Future<void> hand(String day, String id) => _ask('hand_over', {'loaf': id});
  @override
  Future<void> places(String day, int n) => _ask('set_places', {'on_day': day, 'n': n});
  @override
  Future<void> join(String name, String code) async {
    try {
      if (_db.auth.currentSession == null) await _db.auth.signInAnonymously();
    } catch (_) {
      throw const Refused(Why.offline);
    }
    final no = await _ask('join_bakery', {'called': name, 'code': code});
    if (no != null) throw Refused(Why.values.asNameMap()[no] ?? Why.unknown);
  }
}
