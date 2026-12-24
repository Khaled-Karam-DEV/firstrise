import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/demo.dart';
import 'data/store.dart';
import 'data/supabase.dart';
import 'ui/home.dart';
import 'ui/loaf.dart';
import 'ui/look.dart';

const _url = String.fromEnvironment('SUPABASE_URL'), _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: wall, systemNavigationBarIconBrightness: Brightness.light));
  final (p, _) = await (SharedPreferences.getInstance(), LoafShader.load()).wait;
  final Backend b = _url.isEmpty || _key.isEmpty ? DemoBackend(p) : await SupabaseBackend.open(_url, _key);
  runApp(Firstrise(store: Store(b, p)));
}

class Firstrise extends StatelessWidget {
  const Firstrise({super.key, required this.store, this.now = DateTime.now});
  final Store store;
  final DateTime Function() now;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Firstrise',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, fontFamily: 'Aleo', scaffoldBackgroundColor: wall, colorScheme: ColorScheme.fromSeed(seedColor: wall, brightness: Brightness.dark, primary: cream, surface: wall, onSurface: cream), splashColor: cream.withValues(alpha: .08), highlightColor: cream.withValues(alpha: .06)),
    home: Home(store: store, now: now),
  );
}
