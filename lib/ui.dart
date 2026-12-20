import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF150A0F);
  static const card = Color(0xFF22121A);
  static const card2 = Color(0xFF2C1722);
  static const line = Color(0xFF43222F);
  static const ink = Color(0xFFF8ECE7);
  static const mute = Color(0xFFC9A6AD);
  static const hot = Color(0xFFFF6A3D);
  static const wine = Color(0xFF9A2748);
  static const gold = Color(0xFFFFB86E);
  static const dark = Color(0xFF1D0A10);
  static const field = Color(0xFF1A0C13);
}

ThemeData fuseTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true, scaffoldBackgroundColor: C.bg);
  return base.copyWith(
    colorScheme: const ColorScheme.dark(primary: C.hot, secondary: C.gold, surface: C.card),
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      hintStyle: const TextStyle(color: C.mute),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.gold, width: 2)),
    ),
  );
}

const tTitle = TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -0.5);
const tHead = TextStyle(fontSize: 19, fontWeight: FontWeight.w800);
const tBody = TextStyle(fontSize: 16, height: 1.4);
const tMute = TextStyle(fontSize: 14, color: C.mute, height: 1.35);
const tLabel = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

enum K { normal, hot, wine, ghost, on }

class Btn extends StatelessWidget {
  const Btn(this.label, this.onTap, {super.key, this.kind = K.normal, this.big = false, this.small = false});
  final String label;
  final VoidCallback? onTap;
  final K kind;
  final bool big;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final bg = switch (kind) {
      K.hot => C.hot,
      K.wine => C.wine,
      K.on => C.gold,
      K.ghost => Colors.transparent,
      _ => C.card,
    };
    final fg = kind == K.hot || kind == K.on ? C.dark : C.ink;
    final border = switch (kind) {
      K.hot => C.hot,
      K.wine => C.wine,
      K.on => C.gold,
      _ => C.line,
    };
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(small ? 12 : 14), side: BorderSide(color: border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(small ? 12 : 14),
          onTap: onTap == null
              ? null
              : () {
                  onTap!();
                },
          child: Container(
            constraints: BoxConstraints(minHeight: big ? 54 : (small ? 42 : 46)),
            padding: EdgeInsets.symmetric(horizontal: small ? 6 : 14, vertical: 6),
            alignment: Alignment.center,
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg,
                  fontSize: big ? 18 : (small ? 13 : 15),
                  fontWeight: kind == K.hot || kind == K.on ? FontWeight.w700 : FontWeight.w500,
                )),
          ),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.hot = false});
  final String text;
  final bool hot;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(right: 6, bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: hot ? C.hot : C.card2,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: hot ? C.hot : C.line),
        ),
        child: Text(text, style: TextStyle(fontSize: 13, color: hot ? C.dark : C.ink, fontWeight: hot ? FontWeight.w700 : FontWeight.w400)),
      );
}

class Box extends StatelessWidget {
  const Box({super.key, required this.child, this.glow = false, this.pad = 16});
  final Widget child;
  final bool glow;
  final double pad;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          gradient: glow ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A1526), C.card]) : null,
          color: glow ? null : C.card,
          borderRadius: BorderRadius.circular(glow ? 24 : 18),
          border: Border.all(color: glow ? const Color(0xFF6A2A40) : C.line),
          boxShadow: glow ? [BoxShadow(color: C.hot.withValues(alpha: 0.12), blurRadius: 40, offset: const Offset(0, 10))] : null,
        ),
        child: child,
      );
}

/// Fixed one-screen layout: header, flexible middle, footer.
class Frame extends StatelessWidget {
  const Frame({super.key, required this.head, required this.body, this.foot, this.center = true});
  final Widget head;
  final Widget body;
  final Widget? foot;
  final bool center;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(0, -1.3), radius: 1.4, colors: [Color(0xFF47142A), C.bg], stops: [0, 0.62]),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(children: [
            SizedBox(height: 48, child: head),
            const SizedBox(height: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: center ? Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [body]) : body,
                  ),
                ),
              ),
            ),
            if (foot != null) ...[const SizedBox(height: 10), foot!],
          ]),
        ),
      ),
    );
  }
}

/// Header row: left, centered title, right.
Widget headRow({Widget? left, String title = '', Widget? sub, Widget? right}) => Row(children: [
      SizedBox(width: 76, child: Align(alignment: Alignment.centerLeft, child: left)),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(title, style: tHead, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (sub != null) sub,
        ]),
      ),
      SizedBox(width: 76, child: Align(alignment: Alignment.centerRight, child: right)),
    ]);

class Dots extends StatelessWidget {
  const Dots(this.n, this.i, {super.key});
  final int n, i;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: List.generate(
            n,
            (k) => Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(color: k == i ? C.hot : C.line, borderRadius: BorderRadius.circular(9)),
                )),
      );
}

class Meter extends StatelessWidget {
  const Meter(this.value, this.gates, {super.key});
  final int value;
  final List<int> gates;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => Container(
          height: 14,
          decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.line)),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              width: c.maxWidth * value / 100,
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [C.wine, C.hot, C.gold])),
            ),
            for (final gt in gates) Positioned(left: c.maxWidth * gt / 100, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white38)),
          ]),
        ),
      );
}

class Seg extends StatelessWidget {
  const Seg({super.key, required this.options, required this.value, required this.onPick});
  final List<List<String>> options; // [value, label]
  final String value;
  final void Function(String) onPick;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: SizedBox(width: o[1].length > 4 ? 62 : 46, child: Btn(o[1], () => onPick(o[0]), kind: value == o[0] ? K.on : K.normal, small: true)),
          ),
      ]);
}

class Tabs extends StatelessWidget {
  const Tabs({super.key, required this.tabs, required this.value, required this.onPick});
  final List<List<String>> tabs;
  final String value;
  final void Function(String) onPick;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Row(children: [
          for (final t in tabs)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Btn(t[1], () => onPick(t[0]), kind: value == t[0] ? K.on : K.ghost, small: true),
              ),
            ),
        ]),
      );
}

Widget gap([double h = 12]) => SizedBox(height: h);

Widget row(List<Widget> kids, {double gap = 8}) => Row(children: [
      for (var i = 0; i < kids.length; i++) ...[if (i > 0) SizedBox(width: gap), Expanded(child: kids[i])],
    ]);

Widget fuseLogo() => Column(children: [
      ShaderMask(
        shaderCallback: (r) => const LinearGradient(colors: [C.gold, C.hot, Color(0xFFFF3D6E)]).createShader(r),
        child: const Text('Fuse', style: TextStyle(fontSize: 84, fontWeight: FontWeight.w900, color: Colors.white, height: 1, letterSpacing: -2)),
      ),
      gap(10),
      const Text('A slow burn for two. Five rounds of teasing before anyone gets what they want.', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: C.mute, height: 1.35)),
      gap(26),
      Container(
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 30),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          gradient: const LinearGradient(colors: [C.wine, C.hot, C.gold]),
          boxShadow: [BoxShadow(color: C.hot.withValues(alpha: 0.7), blurRadius: 22)],
        ),
      ),
    ]);

String fmt(double s) {
  final t = s.ceil();
  return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
}
