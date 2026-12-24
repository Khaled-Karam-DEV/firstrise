import 'package:flutter/material.dart';
import '../data/bakery.dart';

const wall = Color(0xff5c1a22), deep = Color(0xff2b0b10), iron = Color(0xff1f1413), cream = Color(0xfffbeedd), soft = Color(0xffe8c3b4), gold = Color(0xfff0a93b), dark = Color(0xff3a0d13), line = Color(0xff8f4b52);

TextStyle type(double size, {double weight = 500, Color color = cream, double height = 1.3}) => TextStyle(fontFamily: 'Aleo', fontSize: size, height: height, color: color, fontVariations: [FontVariation('wght', weight)], fontWeight: FontWeight.values[(weight / 100).round().clamp(1, 9) - 1], letterSpacing: size > 26 ? -.4 : 0);
/// Headings are already large, so they grow less than the rest.
TextScaler calm(BuildContext c) => MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.35);

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dayWord(DateTime d, DateTime now) {
  final n = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return n == 0 ? 'Today' : n == 1 ? 'Tomorrow' : _days[d.weekday - 1];
}
String ovenTitle(DateTime d, DateTime now) => '${dayWord(d, now)}’s oven';
String clock(DateTime t) => '${t.hour}:${'${t.minute}'.padLeft(2, '0')}';
String loaves(int n) => n == 1 ? '1 loaf' : '$n loaves';
String said(Why w) => switch (w) {
  Why.full => 'The oven is full.',
  Why.shut => 'The door has shut, so nothing inside can change.',
  Why.twice => 'You already have a loaf in this oven.',
  Why.gone => 'That isn’t there any more.',
  Why.notYours => 'That isn’t yours to change.',
  Why.wait => 'Too many wrong codes. Try again in 15 minutes.',
  Why.offline => 'No connection. Nothing was changed. Try again in a moment.',
  Why.unknown => 'That didn’t work. Nothing was changed.',
};

class Big extends StatelessWidget {
  const Big(this.text, {super.key, required this.onTap, this.color = cream});
  final String text;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58), backgroundColor: color, foregroundColor: dark, disabledBackgroundColor: const Color(0xff7a3a41), disabledForegroundColor: const Color(0xfff3dccf), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), textStyle: type(19, weight: 700)),
    child: Text(text, textAlign: TextAlign.center),
  );
}
class Quiet extends StatelessWidget {
  const Quiet(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: cream, disabledForegroundColor: soft.withValues(alpha: .55), minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 6), textStyle: type(17.5, weight: 600).copyWith(decoration: TextDecoration.underline, decorationColor: line, decorationThickness: 1.4)),
    child: Text(text),
  );
}
