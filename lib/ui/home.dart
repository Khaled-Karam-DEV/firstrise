import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/bakery.dart';
import '../data/store.dart';
import 'loaf_page.dart';
import 'look.dart';
import 'oven.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.store, this.now = DateTime.now});
  final Store store;
  final DateTime Function() now;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  String? _day;
  Why? _why;
  Timer? _tick;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {})); // the door shuts on the hour
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) widget.store.refresh();
  }

  Future<void> _do(Future<void> Function(Backend) f) async {
    setState(() => _why = null);
    final why = await widget.store.run(f);
    if (why == null) HapticFeedback.heavyImpact();
    if (mounted) setState(() => _why = why);
  }
  void _open(String day, [Loaf? l]) {
    setState(() => _why = null);
    final still = MediaQuery.disableAnimationsOf(context), d = still ? Duration.zero : const Duration(milliseconds: 520);
    Navigator.of(context).push(PageRouteBuilder<void>(transitionDuration: d, reverseTransitionDuration: d, pageBuilder: (_, _, _) => LoafPage(store: widget.store, day: day, loaf: l, now: widget.now), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(listenable: widget.store, builder: (context, _) {
      final s = widget.store, b = s.bakery;
      if (b == null) return !s.loaded ? const Center(child: CircularProgressIndicator(color: soft, semanticsLabel: 'Opening the bakery')) : _Join(store: s);
      final now = widget.now(), days = b.ovens;
      final o = b.on(_day ?? '') ?? days.where((o) => o.at(now) == Stage.open).firstOrNull ?? days.first;
      _day = o.day; // stay on it when its door shuts
      final stage = o.at(now), mine = o.mine;
      final status = switch (stage) {
        Stage.open => 'The door shuts at ${clock(o.shuts)}${dayWord(o.shuts, now) == 'Today' ? '' : ' ${dayWord(o.shuts, now).toLowerCase() == 'tomorrow' ? 'tomorrow' : 'on ${dayWord(o.shuts, now)}'}'}. ${o.left == 0 ? 'No places left.' : o.left == 1 ? '1 place left.' : '${o.left} places left.'}',
        Stage.shut => 'The door is shut on ${loaves(o.loaves.length)}.',
        Stage.out => 'Baked. Ready from ${b.ready}.',
      };
      final main = <Widget>[
        if (_why != null) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 10), child: Semantics(liveRegion: true, child: Text(said(_why!), style: type(18, weight: 650, color: const Color(0xffffd29a))))),
        if (b.baker && stage == Stage.open) Big('Shut the door', onTap: s.busy ? null : () => _do((s) => s.move(o.day, Stage.shut)))
        else if (b.baker && stage == Stage.shut) Big('They’re baked', color: gold, onTap: s.busy ? null : () => _do((s) async { if (o.stage == Stage.open) await s.move(o.day, Stage.shut); await s.move(o.day, Stage.out); }))
        else if (!b.baker && mine != null) Big(stage == Stage.open ? 'See your loaf' : stage == Stage.shut ? 'Look at your loaf' : mine.collected ? 'You’ve got it' : 'Show your loaf', color: stage == Stage.out && !mine.collected ? gold : cream, onTap: () => _open(o.day, mine))
        else if (!b.baker && stage == Stage.open) Big(o.left == 0 ? 'The oven is full' : 'Take a place', onTap: o.left == 0 ? null : () => _open(o.day)),
      ];
      return SafeArea(
        child: Column(children: [Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(17, weight: 600, color: soft)),
              const SizedBox(height: 2),
              Text(ovenTitle(o.date, now), textScaler: calm(context), style: type(36, weight: 800, height: 1.12)),
              const SizedBox(height: 6),
              Text(status, style: type(18, color: soft)),
              if (s.offline) Padding(padding: const EdgeInsets.only(top: 8), child: Text('No connection. This is how it looked last time.', style: type(17, weight: 650, color: const Color(0xffffd29a)))),
              const SizedBox(height: 8),
              Transform.translate(offset: const Offset(-10, 0), child: Wrap(children: [for (final d in days) _Day(dayWord(d.date, now), d.day == o.day, () => setState(() { _day = d.day; _why = null; }))])),
            ])),
            const SizedBox(height: 8),
            OvenView(oven: o, stage: stage, baker: b.baker, onLoaf: (l) => _open(o.day, l), onFree: b.baker || mine != null || s.busy ? null : () => _open(o.day)),
            const SizedBox(height: 16),
            if (b.baker) ..._baker(o, stage, s.busy)
            else if (mine == null && stage != Stage.open) Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('You don’t have a loaf in this one.', style: type(18, color: soft))),
            if (s.backend.demo) Padding(padding: const EdgeInsets.fromLTRB(2, 10, 8, 0), child: Wrap(spacing: 12, children: [Quiet(b.baker ? 'Be Ada, a customer' : 'Be the baker', onTap: () => s.beBaker(!b.baker)), Quiet('Start again', onTap: () { setState(() => _day = null); s.startAgain(); })])),
          ]))),
        )),
        if (main.isNotEmpty) Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 752), child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: main)))),
        ]),
      );
    }),
  );

  List<Widget> _baker(Oven o, Stage stage, bool busy) => [
    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(
      stage == Stage.out ? '${o.loaves.where((l) => l.collected).length} of ${o.loaves.length} collected' : [for (final k in Kind.values) if (o.count(k) > 0) '${o.count(k)} ${k.label.toLowerCase()}'].join(', ').replaceFirst(RegExp(r'^$'), 'Nothing to bake yet'),
      style: type(21, weight: 700))),
    const SizedBox(height: 12),
    if (stage == Stage.open) ...[
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Step('One place fewer', '−', busy ? null : () => _do((s) => s.places(o.day, o.places - 1))),
        Flexible(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('${o.places} places', style: type(18, weight: 600)))),
        _Step('One place more', '+', busy ? null : () => _do((s) => s.places(o.day, o.places + 1))),
      ]),
    ],
    if (stage == Stage.out) Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('Tap the mark someone shows you.', style: type(18, color: soft))),
  ];
}

class _Day extends StatelessWidget {
  const _Day(this.text, this.on, this.onTap);
  final String text;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(selected: on, button: true, child: InkWell(onTap: on ? null : onTap, borderRadius: BorderRadius.circular(8), child: Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    child: IntrinsicWidth(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(text, style: type(18, weight: on ? 750 : 550, color: on ? cream : soft)), const SizedBox(height: 2), Container(height: 3, color: on ? gold : Colors.transparent)])),
  )));
}
class _Step extends StatelessWidget {
  const _Step(this.label, this.sign, this.onTap);
  final String label, sign;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(label: label, button: true, excludeSemantics: true, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: Container(width: 52, height: 48, alignment: Alignment.center, decoration: BoxDecoration(border: Border.all(color: line, width: 1.5), borderRadius: BorderRadius.circular(10)), child: Text(sign, textScaler: TextScaler.noScaling, style: type(24, weight: 700, height: 1)))));
}

class _Join extends StatefulWidget {
  const _Join({required this.store});
  final Store store;
  @override
  State<_Join> createState() => _JoinState();
}
class _JoinState extends State<_Join> {
  final _name = TextEditingController(), _code = TextEditingController();
  String? _bad;
  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }
  Future<void> _go() async {
    if (_name.text.trim().isEmpty || _code.text.trim().isEmpty) return setState(() => _bad = 'It needs both.');
    final why = await widget.store.run((b) => b.join(_name.text.trim(), _code.text.trim()));
    if (mounted) setState(() => _bad = why == null ? null : why == Why.gone ? 'That isn’t the word.' : said(why));
  }
  Widget _field(TextEditingController c, String label, [int? max]) => Padding(padding: const EdgeInsets.only(top: 16), child: TextField(controller: c, maxLength: max, cursorColor: cream, style: type(20), onSubmitted: (_) => _go(), decoration: InputDecoration(labelText: label, counterText: '', labelStyle: type(18, color: soft), enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: line, width: 1.5), borderRadius: BorderRadius.circular(10)), focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: cream, width: 2), borderRadius: BorderRadius.circular(10)))));
  @override
  Widget build(BuildContext context) => SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(28), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(widget.store.offline ? 'No connection' : 'Firstrise', textScaler: calm(context), style: type(38, weight: 800, height: 1.12)),
    const SizedBox(height: 8),
    Text(widget.store.offline ? 'We’ll keep trying.' : 'Your name, and the word on the card by the till.', style: type(19, color: soft)),
    if (!widget.store.offline) ...[
      _field(_name, 'First name', 30), _field(_code, 'The word'),
      if (_bad != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_bad!, style: type(18, weight: 650, color: const Color(0xffffd29a)))),
      const SizedBox(height: 20),
      Big('Come in', onTap: widget.store.busy ? null : _go),
    ],
  ])))));
}
