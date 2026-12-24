import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/bakery.dart';
import '../data/store.dart';
import 'loaf.dart';
import 'look.dart';

/// One loaf, large. Yours to cut while the door is open, and to hold up at the counter after.
class LoafPage extends StatefulWidget {
  const LoafPage({super.key, required this.store, required this.day, this.loaf});
  final Store store;
  final String day;
  final Loaf? loaf;
  @override
  State<LoafPage> createState() => _LoafPageState();
}

class _LoafPageState extends State<LoafPage> {
  late final String _id = widget.loaf?.id ?? newId();
  late Kind _kind = widget.loaf?.kind ?? Kind.country;
  late Mark _mark = [for (final s in widget.loaf?.mark ?? const <List<Offset>>[]) [...s]];
  int _cuts = 0;
  Why? _why;
  bool _changed = false, _sure = false;

  Loaf? get _live => widget.store.bakery?.on(widget.day)?.loaves.where((l) => l.id == _id).firstOrNull;
  void _cut(VoidCallback f) => setState(() {
    f();
    _cuts++;
    _changed = true;
    _why = null;
  });

  Future<void> _do(Future<void> Function(Backend) f, {bool leave = true}) async {
    final changed = _changed;
    _changed = false; // so the button doesn't offer to save again on its way out
    final why = await widget.store.run(f);
    if (!mounted) return;
    if (why != null) _changed = changed;
    if (why == null) {
      HapticFeedback.mediumImpact();
      if (leave) Navigator.of(context).pop();
    } else {
      setState(() => _why = why);
    }
  }

  void _surprise() {
    final o = widget.store.bakery?.on(widget.day), used = {for (final l in o?.loaves ?? const <Loaf>[]) markJson(l.mark).toString()};
    final free = readyMarks.values.where((m) => !used.contains(markJson(m).toString()) && markJson(m).toString() != markJson(_mark).toString()).toList();
    _cut(() => _mark = [for (final s in (free.isEmpty ? readyMarks.values.toList() : free)[Random().nextInt(free.isEmpty ? readyMarks.length : free.length)]) [...s]]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final b = widget.store.bakery, o = b?.on(widget.day), now = widget.store.now(), stage = o?.at(now) ?? Stage.shut, baker = b?.baker ?? false, live = _live;
        final mine = !baker && (widget.loaf == null || widget.loaf!.mine), can = mine && stage == Stage.open, busy = widget.store.busy, cut = anyCut(_mark);
        final word = o == null ? '' : dayWord(o.date, now).toLowerCase(), done = live?.collected ?? false;
        final title = baker ? widget.loaf?.name ?? '' : !mine ? 'Someone’s loaf' : stage == Stage.out ? (done ? 'Enjoy it' : 'It’s baked') : stage == Stage.shut ? 'In the oven' : 'Your loaf';
        final sub = stage == Stage.out ? (done ? '${_kind.label}, collected' : '${_kind.label}. Ready from ${b?.ready}, ${b?.name}') : can ? '${_kind.label}, ${word == 'today' || word == 'tomorrow' ? 'for $word' : 'for ${dayWord(o!.date, now)}'}. ${_kind.price} at the till.' : _kind.label;
        final bake = switch (stage) { Stage.open => 0.0, Stage.shut => .42, Stage.out => 1.0 };
        return SafeArea(
          child: LayoutBuilder(builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 24),
              child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Transform.translate(offset: const Offset(-6, 0), child: Quiet('Back to the oven', onTap: () => Navigator.of(context).pop())),
                const SizedBox(height: 4),
                Text(title, textScaler: calm(context), maxLines: 2, overflow: TextOverflow.ellipsis, style: type(38, weight: 800, height: 1.12)),
                const SizedBox(height: 6),
                Text(sub, style: type(18, color: soft)),
                const SizedBox(height: 10),
                Center(child: SizedBox(width: min(box.maxWidth, 460), child: AspectRatio(aspectRatio: 1, child: _dough(can, bake)))),
                const SizedBox(height: 8),
                if (can) ...[
                  Stack(children: [ // both take their room, so nothing below moves while you cut
                    for (final (on, text) in [(!cut, 'Cut your mark with a finger. It’s how you’ll know it’s yours.'), (cut, 'That’s your mark. Look for it on the shelf.')]) Visibility(visible: on, maintainSize: true, maintainState: true, maintainAnimation: true, child: Text(text, style: type(19))),
                  ]),
                  Wrap(spacing: 14, children: [Transform.translate(offset: const Offset(-6, 0), child: Quiet(cut ? 'Try another' : 'Cut one for me', onTap: _surprise)), if (cut) Quiet('Rub it out', onTap: () => _cut(() => _mark = []))]),
                  const SizedBox(height: 6),
                  _Kinds(kind: _kind, onKind: (k) => _cut(() => _kind = k)),
                ] else if (mine && stage != Stage.open)
                  Text(stage == Stage.shut ? 'The door is shut. Nothing changes now.' : done ? 'See you tomorrow.' : 'Show this at the counter, or look for your mark on the shelf.', style: type(19)),
                if (baker && stage == Stage.open && live != null) Text('If this shouldn’t be here, take it out. ${widget.loaf?.name} can put another in until the door shuts.', style: type(19)),
                if (_why != null) Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(said(_why!), style: type(18, weight: 650, color: const Color(0xffffd29a))))),
                const SizedBox(height: 18),
                if (can) Big(live == null ? (cut ? 'Put it in the oven' : 'Cut your mark first') : (_changed ? 'Save the change' : 'It’s in the oven'), onTap: busy || !cut || (live != null && !_changed) ? null : () => _do((s) => s.put(widget.day, _id, _kind, [for (final s in _mark) if (s.length > 1) s]))),
                if (can && live != null) Center(child: Quiet('Take it out', onTap: busy ? null : () => _do((s) => s.takeOut(widget.day, _id)))),
                if (baker && stage == Stage.open && live != null && !_sure) Big('Take it out', onTap: busy ? null : () => setState(() => _sure = true)),
                if (baker && stage == Stage.open && live != null && _sure) ...[
                  Big('Yes, take it out', onTap: busy ? null : () => _do((s) => s.remove(widget.day, _id))),
                  Center(child: Quiet('Keep it in', onTap: busy ? null : () => setState(() => _sure = false))),
                ],
                if (baker && stage == Stage.out && !done) Big('Hand it over', color: gold, onTap: busy ? null : () => _do((s) => s.hand(widget.day, _id))),
              ]))),
            ),
          )),
        );
      },
    ),
  );

  Widget _dough(bool can, double bake) => LayoutBuilder(builder: (context, box) {
    final s = box.maxWidth;
    Offset at(Offset p) => p / (s / 2) - const Offset(1, 1);
    final loaf = Hero(tag: 'loaf-$_id', child: LoafView(mark: _mark, cuts: _cuts, kind: _kind, seed: Loaf(id: _id, place: 0, kind: _kind, mark: const []).seed, bake: bake));
    return Semantics(
      label: can ? 'Raw dough. Draw on it with a finger, or use Cut one for me.' : '${_kind.label} loaf',
      image: true,
      child: !can ? loaf : RawGestureDetector(
        gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})}, // the page mustn't scroll away from under the finger
        child: Listener(
          onPointerDown: (e) {
            if (at(e.localPosition).distance > .82 || _mark.length >= mostStrokes || _finger != null) return;
            _finger = e.pointer;
            HapticFeedback.selectionClick();
            _cut(() => addPoint(_mark..add([]), at(e.localPosition)));
          },
          onPointerMove: (e) {
            if (e.pointer == _finger && _mark.isNotEmpty && addPoint(_mark, at(e.localPosition))) _cut(() {});
          },
          onPointerUp: (e) => _lift(e.pointer),
          onPointerCancel: (e) => _lift(e.pointer),
          child: loaf,
        ),
      ),
    );
  });
  int? _finger;
  void _lift(int p) {
    if (p != _finger) return;
    _finger = null;
    if (_mark.isNotEmpty && _mark.last.length < 2) _cut(() => _mark.removeLast()); // a touch isn't a cut
  }
}

class _Kinds extends StatelessWidget {
  const _Kinds({required this.kind, required this.onKind});
  final Kind kind;
  final ValueChanged<Kind> onKind;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
    for (final k in Kind.values)
      Semantics(
        selected: k == kind,
        button: true,
        child: InkWell(
          onTap: k == kind ? null : () => onKind(k),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
            decoration: BoxDecoration(color: k == kind ? cream : null, borderRadius: BorderRadius.circular(10), border: Border.all(color: k == kind ? cream : line, width: 1.5)),
            child: Text(k.label, style: type(18, weight: 650, color: k == kind ? dark : cream)),
          ),
        ),
      ),
  ]);
}
