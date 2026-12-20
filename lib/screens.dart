import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';
import 'ui.dart';

class Root extends StatelessWidget {
  const Root({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final s = store;
    Widget page;
    if (!s.ready) {
      page = const Center(child: CircularProgressIndicator(color: C.hot));
    } else if (s.locked) {
      page = LockScreen(s);
    } else if (s.code == null) {
      page = RoomScreen(s);
    } else if (!s.paired) {
      page = WaitScreen(s);
    } else {
      final g = s.game;
      if (s.view == 'setup') {
        page = SetupScreen(s);
      } else if (s.view == 'slips') {
        page = SlipsScreen(s);
      } else if (s.view == 'settings') {
        page = SettingsScreen(s);
      } else if (s.view == 'how') {
        page = HowScreen(s);
      } else if (g != null && s.view == 'home' && g['ended'] == true) {
        page = EndScreen(s);
      } else if (g != null && s.view == 'home' && asList(g['ready'])[s.seat] != true) {
        page = PrepScreen(s);
      } else if (g != null && s.view == 'home' && asList(g['ready']).contains(false)) {
        page = Frame(
          head: headRow(title: 'Almost ready'),
          body: Column(children: [
            const Text('Waiting for your partner', style: tTitle, textAlign: TextAlign.center),
            gap(),
            Text('${s.them()} is picking a mood and reading their hidden rule.', style: tMute, textAlign: TextAlign.center),
          ]),
        );
      } else if (g != null && s.view == 'home') {
        page = PlayScreen(s);
      } else {
        page = HomeScreen(s);
      }
    }
    return Scaffold(body: page);
  }
}

// ---------------------------------------------------------------- pairing

class RoomScreen extends StatefulWidget {
  const RoomScreen(this.s, {super.key});
  final Store s;
  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  final name = TextEditingController();
  final code = TextEditingController();
  String sex = 'm';
  bool joining = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final ok = name.text.trim().isNotEmpty;
    return Frame(
      head: headRow(),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        fuseLogo(),
        gap(28),
        const Text('Your name', style: tLabel),
        gap(6),
        Row(children: [
          Expanded(child: TextField(controller: name, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.words)),
          Seg(options: const [['m', 'He'], ['w', 'She']], value: sex, onPick: (v) => setState(() => sex = v)),
        ]),
        if (joining) ...[
          gap(),
          const Text('Room code from your partner', style: tLabel),
          gap(6),
          TextField(
            controller: code,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(counterText: '', hintText: 'ABC123'),
          ),
        ],
        if (s.error != null) ...[gap(), Text(s.error!, style: const TextStyle(color: C.hot), textAlign: TextAlign.center)],
      ]),
      foot: s.busy
          ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: C.hot))
          : joining
              ? Column(children: [
                  Btn('Join room', ok && code.text.trim().length == 6 ? () => s.joinRoom(code.text, name.text.trim(), sex) : null, kind: K.hot, big: true),
                  gap(8),
                  Btn('Back', () => setState(() => joining = false), kind: K.ghost),
                ])
              : Column(children: [
                  Btn('Start a room', ok ? () => s.createRoom(name.text.trim(), sex) : null, kind: K.hot, big: true),
                  gap(8),
                  Btn('Join with a code', () => setState(() => joining = true), big: true),
                ]),
    );
  }
}

class WaitScreen extends StatelessWidget {
  const WaitScreen(this.s, {super.key});
  final Store s;
  @override
  Widget build(BuildContext context) => Frame(
        head: headRow(title: 'Your room'),
        body: Column(children: [
          const Text('Share this code', style: tMute),
          gap(10),
          GestureDetector(
            onTap: () => Clipboard.setData(ClipboardData(text: s.code ?? '')),
            child: Text(s.code ?? '', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, letterSpacing: 8, color: C.gold)),
          ),
          gap(16),
          const Text('Have your partner install Fuse, tap Join with a code and type this in. This screen moves on by itself once they join.', style: tMute, textAlign: TextAlign.center),
          gap(24),
          const CircularProgressIndicator(color: C.hot),
        ]),
        foot: Btn('Cancel room', () => s.leaveRoom(), kind: K.ghost),
      );
}

class LockScreen extends StatefulWidget {
  const LockScreen(this.s, {super.key});
  final Store s;
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final c = TextEditingController();
  String msg = '';
  @override
  Widget build(BuildContext context) => Frame(
        head: headRow(),
        body: Column(children: [
          const Text('Locked', style: tTitle),
          gap(20),
          TextField(controller: c, obscureText: true, keyboardType: TextInputType.number, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, letterSpacing: 8), decoration: const InputDecoration(hintText: 'PIN')),
          gap(8),
          Text(msg, style: const TextStyle(color: C.hot)),
        ]),
        foot: Btn('Unlock', () {
          if (!widget.s.unlock(c.text)) setState(() => msg = 'Wrong PIN');
        }, kind: K.hot, big: true),
      );
}

// ---------------------------------------------------------------- home

class HomeScreen extends StatelessWidget {
  const HomeScreen(this.s, {super.key});
  final Store s;
  @override
  Widget build(BuildContext context) {
    final g = s.game;
    return Frame(
      head: headRow(right: s.pin.isNotEmpty ? Btn('Lock', s.lock, kind: K.ghost, small: true) : null),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        fuseLogo(),
        gap(28),
        Text('${s.me()} and ${s.them()}, connected', style: tMute, textAlign: TextAlign.center),
        gap(14),
        if (g != null) ...[
          Btn('Back to the game', () => s.go('home'), kind: K.hot, big: true),
          gap(8),
          Btn('End this game', () async {
            await s.mutate((x) {
              final gg = asMap(x['game']);
              Rules.pause(gg);
              gg['ended'] = true;
            });
            s.go('home');
          }, kind: K.ghost),
        ] else
          Btn('New game', () => s.mutate(Rules.newGame), kind: K.hot, big: true),
      ]),
      foot: Column(children: [
        row([Btn('My setup', () => s.go('setup')), Btn('Slips (${asList(s.st['slips']).length})', () => s.go('slips', tab: 'write'))]),
        gap(8),
        row([Btn('Settings', () => s.go('settings', tab: 'players')), Btn('How it works', () => s.go('how'))]),
      ]),
    );
  }
}

class HowScreen extends StatelessWidget {
  const HowScreen(this.s, {super.key});
  final Store s;
  static const items = [
    ['Two phones, one game', 'Each of you plays on your own phone. Dares, rules and setups stay on the phone they belong to.'],
    ['Beat the clock', 'Every round is timed and every dare raises the Heat. The next round unlocks only when time is up and you are hot enough.'],
    ['Bend time', 'Whoever is not drawing holds the clock, runs the dare timer and can spend Heat to Stall (+2 min), Rush (-1 min) or secretly Steal time. Once per round each.'],
    ['Keep your hands in line', 'Break a round\'s limits and you spark: lose Heat and freeze for a minute.'],
    ['The safe word wins', 'Hit Stop or say it, and everything stops on both phones.'],
  ];
  @override
  Widget build(BuildContext context) => Frame(
        head: headRow(left: Btn('Back', () => s.go('home'), kind: K.ghost, small: true), title: 'How it works'),
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final i in items) ...[
            Text(i[0], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.gold)),
            gap(3),
            Text(i[1], style: tBody),
            gap(16),
          ],
        ]),
        foot: Btn('Got it', () => s.go('home'), kind: K.hot, big: true),
      );
}

// ---------------------------------------------------------------- setup

class SetupScreen extends StatefulWidget {
  const SetupScreen(this.s, {super.key});
  final Store s;
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const qp = [
    [0, 1],
    [2, 3],
    [4, 5],
    [6]
  ];
  final ctrl = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    final ans = asMap(Rules.player(widget.s.st, widget.s.seat)['ans']);
    for (final q in kQS) {
      final k = asMap(q)['k'] as String;
      ctrl[k] = TextEditingController(text: (ans[k] ?? '').toString());
    }
  }

  Future<void> saveAns() async {
    final s = widget.s;
    await s.mutate((st) {
      final a = asMap(Rules.player(st, s.seat)['ans']);
      ctrl.forEach((k, c) => a[k] = c.text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final st = s.step;
    final n = qp.length + 2;
    final prefs = asMap(Rules.player(s.st, s.seat)['prefs']);
    Widget body;
    if (st < 2) {
      final items = kPREFS.skip(st * 8).take(8).toList();
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(st == 0 ? 'Yes, maybe or no' : 'Turn it up', style: tTitle),
        gap(6),
        Text(st == 0 ? 'Only shows up if you both say yes. A maybe waits until Round 4 and gets asked first.' : 'Be honest. ${s.them()} never sees your answers.', style: tMute),
        gap(14),
        for (final p in items)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 3),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(child: Text((p as List)[1] as String, style: const TextStyle(fontSize: 15))),
              Seg(
                options: const [['yes', 'yes'], ['maybe', 'maybe'], ['no', 'no']],
                value: (prefs[p[0]] ?? 'maybe') as String,
                onPick: (v) => s.mutate((x) => asMap(Rules.player(x, s.seat)['prefs'])[p[0] as String] = v),
              ),
            ]),
          ),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Your secrets', style: tTitle),
        gap(6),
        Text('Only ${s.them()} will ever draw these. Skip any you want.', style: tMute),
        gap(18),
        for (final i in qp[st - 2]) ...[
          Text(asMap(kQS[i])['q'] as String, style: tLabel),
          gap(6),
          TextField(controller: ctrl[asMap(kQS[i])['k']], minLines: 3, maxLines: 3),
          gap(16),
        ],
      ]);
    }
    return Frame(
      head: headRow(title: '${s.me()}\'s setup', right: Dots(n, st)),
      body: body,
      foot: row([
        st == 0 ? Btn('Done', () async {
          await saveAns();
          s.go('home');
        }, kind: K.ghost) : Btn('Back', () async {
          if (st >= 2) await saveAns();
          s.ui(() => s.step--);
        }),
        st < n - 1
            ? Btn('Next', () async {
                if (st >= 2) await saveAns();
                s.ui(() => s.step++);
              }, kind: K.hot)
            : Btn('Save and hide', () async {
                await saveAns();
                s.go('home');
              }, kind: K.hot),
      ]),
    );
  }
}

class PrepScreen extends StatefulWidget {
  const PrepScreen(this.s, {super.key});
  final Store s;
  @override
  State<PrepScreen> createState() => _PrepScreenState();
}

class _PrepScreenState extends State<PrepScreen> {
  int step = 0;
  final moods = <String>{};
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final g = s.game!;
    if (step == 0) {
      return Frame(
        head: headRow(title: s.me(), right: const Dots(2, 0)),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('How do you want it tonight?', style: tTitle, textAlign: TextAlign.center),
          gap(8),
          const Text('Pick as many as you like. Where you two overlap, the game leans in.', style: tMute, textAlign: TextAlign.center),
          gap(20),
          for (var i = 0; i < kMOODS.length; i += 2) ...[
            row([
              for (final m in kMOODS.skip(i).take(2))
                SizedBox(
                  height: 64,
                  child: Btn((m as List)[1] as String, () => setState(() => moods.contains(m[0]) ? moods.remove(m[0]) : moods.add(m[0] as String)), kind: moods.contains(m[0]) ? K.on : K.normal),
                ),
            ]),
            gap(8),
          ],
        ]),
        foot: Btn('Next: my hidden rule', () => setState(() => step = 1), kind: K.hot, big: true),
      );
    }
    final rule = kRULES[asInt(asList(g['rules'])[s.seat])] as String;
    return Frame(
      head: headRow(title: s.me(), right: const Dots(2, 1)),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Your hidden rule', style: tTitle, textAlign: TextAlign.center),
        gap(8),
        Text('Do this all night and never admit it. ${s.them()} has until the end of Round 3 to catch you. It still plays by each round\'s limits. Only your phone shows it.', style: tMute, textAlign: TextAlign.center),
        gap(20),
        Box(glow: true, pad: 24, child: Text(rule, style: const TextStyle(fontSize: 22, height: 1.35), textAlign: TextAlign.center)),
      ]),
      foot: Btn('I\'m ready', () => s.mutate((x) {
        asMap(asList(x['players'])[s.seat])['mood'] = moods.toList();
        asList(asMap(x['game'])['ready'])[s.seat] = true;
      }), kind: K.hot, big: true),
    );
  }
}

// ---------------------------------------------------------------- play

class PlayScreen extends StatelessWidget {
  const PlayScreen(this.s, {super.key});
  final Store s;

  void act(void Function(J s, J g) f) => s.mutate((x) => f(x, asMap(x['game'])));

  @override
  Widget build(BuildContext context) {
    final g = s.game!;
    final r = asInt(g['round']);
    final d = Rules.drawer(g);
    final host = 1 - d; // whoever is not drawing holds the clock
    final iHost = host == s.seat;
    final t = Rules.rem(g);
    final started = g['started'] == true;
    final up = started && t <= 0;
    final heat = asInt(g['heat']);
    final secret = s.st['secretClock'] == true && !iHost;
    final safe = (s.st['safe'] ?? '').toString();
    final gates = kTH.map((e) => asInt(e)).toList();

    final head = headRow(
      left: Btn('Menu', () => s.go('menu'), kind: K.ghost, small: true),
      title: 'Round ${r + 1} · ${kRN[r]}',
      sub: safe.isEmpty ? null : Text('Safe word: $safe', style: const TextStyle(fontSize: 12, color: C.mute)),
      right: Btn('Stop', () => act((x, g) {
        Rules.pause(g);
        g['ov'] = {'id': uid(), 'k': 'stop', 'by': s.seat};
      }), kind: K.wine, small: true),
    );

    final strip = Box(
      pad: 12,
      child: Row(children: [
        if (r < 4)
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Text(secret && !up ? '?:??' : fmt(t), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()])),
          ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text('Heat $heat', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (r < 4) Text('gate ${gates[r]}', style: tMute),
            ]),
            gap(6),
            Meter(heat, gates),
            gap(4),
            if (r < 4) Text(iHost ? 'You hold the clock' : '${Rules.nm(s.st, host)} holds the clock', style: const TextStyle(fontSize: 12, color: C.mute)),
          ]),
        ),
        if (r < 4 && started && !up && iHost)
          Padding(padding: const EdgeInsets.only(left: 10), child: SizedBox(width: 82, child: Btn(g['running'] == true ? 'Pause' : 'Resume', () => act((x, g) => Rules.toggleClock(g)), small: true))),
      ]),
    );

    Widget card;
    Widget foot;
    if (r == 4) {
      final pick = Rules.nm(s.st, heat >= 90 ? d : 1 - d);
      card = Box(
        glow: true,
        pad: 22,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Tag('Final round', hot: true),
          gap(6),
          Text('No more cards. No more rules. $pick decides how this ends:', style: tBody),
          gap(12),
          for (final o in [
            ['Director', 'You call every move, every position, every speed. They obey.'],
            ['Request', 'Your partner gives you exactly what you asked for in Round 4. No holding back.'],
            ['Surprise', 'Hand over full control and let them have you however they want.'],
          ]) ...[
            Text(o[0], style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 17)),
            Text(o[1], style: tBody),
            gap(10),
          ],
          const Text('Any saved whisper dares get cashed in now.', style: tMute),
        ]),
      );
      foot = Btn('End game', () => act((x, g) {
        Rules.pause(g);
        g['ended'] = true;
      }), kind: K.hot, big: true);
    } else if (up) {
      final ok = heat >= gates[r];
      card = _centerCard(ok ? 'You two are hot enough. The next round is yours.' : 'Not hot enough yet. Heat $heat, you need ${gates[r]}. Do it again, better.', title: 'Time');
      foot = ok ? Btn('Go to Round ${r + 2}: ${kRN[r + 1]}', () => s.mutate(Rules.advance), kind: K.hot, big: true) : Btn('Run it back', () => s.mutate(Rules.replay), kind: K.wine, big: true);
    } else if (!started) {
      card = _centerCard(iHost ? 'You hold the clock while ${Rules.nm(s.st, d)} draws. Light the fuse when you are ready.' : '${Rules.nm(s.st, host)} holds the clock while you draw, and will light the fuse.', sub: 'The clock switches to whoever is not drawing each turn.');
      foot = iHost ? Btn('Light it', () => act((x, g) => Rules.toggleClock(g)), kind: K.hot, big: true) : Btn('Waiting for ${Rules.nm(s.st, host)}', null, big: true);
    } else if (g['card'] != null) {
      final c = asMap(g['card']);
      final dn = asInt(c['drawer']);
      final type = c['t'] as String;
      final actor = type == 'receive' ? 1 - dn : dn;
      final dName = Rules.nm(s.st, dn), oName = Rules.nm(s.st, 1 - dn);
      final iSee = actor == s.seat || s.peekCard;
      final text = (c['x'] as String).replaceAll('{p}', oName);
      String lab;
      if (type == 'give') {
        lab = '$dName makes the move on $oName';
      } else if (type == 'receive') {
        lab = actor == s.seat ? 'Your move. $dName\'s card says:' : '$oName makes the move. $dName holds still and enjoys it';
      } else {
        lab = '$dName says this to $oName';
      }
      String tease;
      if (type == 'give') {
        tease = '$dName has a move for you. Relax and let it happen.';
      } else if (type == 'receive') {
        tease = '$oName has your card. Hold still and enjoy it.';
      } else {
        tease = '$dName has something to tell you. Listen closely.';
      }
      card = Box(
        glow: true,
        pad: 22,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Wrap(children: [
            Tag('$dName drew this'),
            if (iSee) for (final t in asList(c['tags'])) Tag(t as String, hot: t == 'Ask first'),
          ]),
          gap(6),
          if (iSee) ...[
            Text(lab, style: const TextStyle(color: C.gold, fontSize: 15, fontWeight: FontWeight.w600)),
            gap(8),
            Text(type == 'receive' && actor == s.seat ? '\u201C$text\u201D' : text, style: const TextStyle(fontSize: 22, height: 1.35)),
          ] else ...[
            Text(tease, style: const TextStyle(fontSize: 22, height: 1.35)),
            if (dn == s.seat) ...[gap(14), Btn('Peek at the card', () => s.ui(() => s.peekCard = true), kind: K.ghost, small: true)],
          ],
        ]),
      );
      final vetoLeft = asInt(asList(g['veto'])[dn]);
      foot = row([
        Btn('Done +${asInt(c['pts'])}', () {
          s.peekCard = false;
          act((x, g) {
            final cc = asMap(g['card']);
            Rules.addHeat(g, asInt(cc['pts']));
            if (cc['id'] != 'none') asList(g['used']).add(cc['id']);
            if (cc['slip'] == true && !asList(g['slipsUsed']).contains(cc['id'])) asList(g['slipsUsed']).add(cc['id']);
            g['card'] = null;
            g['dare'] = null;
            g['turn'] = asInt(g['turn']) + 1;
          });
        }, kind: K.hot, big: true),
        if (dn == s.seat)
          Btn('Veto ($vetoLeft)', vetoLeft > 0
              ? () {
                  s.peekCard = false;
                  s.mutate((x) {
                    final g = asMap(x['game']);
                    final v = asList(g['veto']);
                    v[dn] = asInt(v[dn]) - 1;
                    asList(g['used']).add(asMap(g['card'])['id']);
                    Rules.event(g, '$dName vetoed a card');
                    Rules.draw(x);
                  });
                }
              : null, big: true),
      ]);
    } else {
      final mine = d == s.seat;
      card = _centerCard(mine ? '${s.me()}, you\'re up.' : '${Rules.nm(s.st, d)} is up. Get ready.');
      foot = mine ? Btn('Tempt me', () => s.mutate(Rules.draw), kind: K.hot, big: true) : Btn('Waiting for ${Rules.nm(s.st, d)} to draw', null, big: true);
    }

    final dock = r < 4
        ? Column(children: [
            gap(8),
            row([
              Btn('Spark', () => s.ui(() => s.local = 'spark'), small: true),
              Btn('Wild', g['wild'] == true ? null : () => s.ui(() => s.local = 'wild'), small: true),
              Btn('Rules', () => s.ui(() => s.local = 'rule'), small: true),
              Btn('Buzz', () {
                s.buzz();
                act((x, g) => Rules.countdown(
                    g,
                    rng.nextBool() ? 'Buzz from ${s.me()}! Freeze. Eyes locked. Nobody moves.' : 'Buzz from ${s.me()}! Hover: lips a breath apart. First to close the gap sparks.',
                    20));
              }, small: true),
              Btn('Idea', () => s.ui(() => s.local = 'idea'), small: true),
            ], gap: 5),
          ])
        : const SizedBox.shrink();

    return Stack(children: [
      Frame(
        head: head,
        center: false,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          strip,
          gap(8),
          Text(kRL[r] as String, style: tMute, textAlign: TextAlign.center),
          gap(12),
          card,
          if (r < 4 && started && !up) _dareBox(g, iHost),
          if (r < 4 && started && !up && iHost) _timeRow(g, t, heat),
        ]),
        foot: Column(children: [foot, dock]),
      ),
      ..._eventBanner(context, g),
      ..._overlays(context, g),
    ]);
  }

  Widget _dareBox(J g, bool ctl) {
    final dr = g['dare'] == null ? null : asMap(g['dare']);
    if (dr == null) return const SizedBox.shrink();
    final sec = asInt(dr['sec']);
    final end = asInt(dr['end']);
    final running = end > 0;
    final left = running ? max(0.0, (end - nowMs()) / 1000) : sec.toDouble();
    final done = running && left <= 0;
    if (!ctl && !running) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Box(
        pad: 10,
        child: Row(children: [
          const Text('Dare timer', style: tMute),
          const SizedBox(width: 12),
          Text(done ? 'Time!' : fmt(left), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: done ? C.hot : C.ink, fontFeatures: const [FontFeature.tabularFigures()])),
          const Spacer(),
          if (ctl)
            SizedBox(
              width: 120,
              child: Btn(running ? 'Restart' : 'Start ${sec}s', () => act((x, g) {
                if (g['dare'] != null) asMap(g['dare'])['end'] = nowMs() + sec * 1000;
              }), kind: running ? K.normal : K.hot, small: true),
            ),
        ]),
      ),
    );
  }

  Widget _timeRow(J g, double t, int heat) {
    final used = asList(g['ops'])[s.seat] == true;
    final can = t > 30 && !used;
    void op(int delta, int cost, bool secret) => act((x, g) {
          if (asList(g['ops'])[s.seat] == true || asInt(g['heat']) < cost) return;
          asList(g['ops'])[s.seat] = true;
          Rules.addHeat(g, -cost);
          Rules.shiftClock(g, delta);
          if (!secret) Rules.event(g, delta > 0 ? '${s.me()} stalled: +2:00 on the clock' : '${s.me()} rushed: -1:00 on the clock');
        });
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: used
          ? const Text('You bent time this round. Next chance next round.', style: tMute, textAlign: TextAlign.center)
          : row([
              Btn('Stall +2:00\n10 Heat', can && heat >= 10 ? () => op(120, 10, false) : null, small: true),
              Btn('Rush -1:00\n10 Heat', can && heat >= 10 ? () => op(-60, 10, false) : null, small: true),
              Btn('Steal +2:00\n15 Heat', can && heat >= 15 ? () => op(120, 15, true) : null, small: true),
              Btn('Steal -1:00\n15 Heat', can && heat >= 15 ? () => op(-60, 15, true) : null, small: true),
            ], gap: 5),
    );
  }

  Widget _centerCard(String text, {String? title, String? sub}) => Box(
        glow: true,
        pad: 26,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (title != null) ...[Text(title, style: tTitle), gap(10)],
          Text(text, style: const TextStyle(fontSize: 24, height: 1.35), textAlign: TextAlign.center),
          if (sub != null) ...[gap(10), Text(sub, style: tMute)],
        ]),
      );

  List<Widget> _eventBanner(BuildContext context, J g) {
    final ev = g['ev'] == null ? null : asMap(g['ev']);
    if (ev == null || nowMs() - asInt(ev['at']) > 4500) return [];
    return [
      Positioned(
        top: MediaQuery.paddingOf(context).top + 64,
        left: 24,
        right: 24,
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(14)),
            child: Text(ev['text'] as String, textAlign: TextAlign.center, style: const TextStyle(color: C.dark, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    ];
  }

  List<Widget> _overlays(BuildContext context, J g) {
    final out = <Widget>[];
    final ov = g['ov'] == null ? null : asMap(g['ov']);
    final guess = g['guess'] == null ? null : asMap(g['guess']);
    if (ov != null && ov['k'] == 'cd' && asInt(ov['end']) > nowMs()) {
      final left = ((asInt(ov['end']) - nowMs()) / 1000).ceil();
      out.add(Sheet(children: [
        Text(ov['label'] as String, style: tHead, textAlign: TextAlign.center),
        gap(10),
        Text('$left', style: const TextStyle(fontSize: 96, fontWeight: FontWeight.w900, color: C.hot, height: 1)),
        gap(10),
        Btn('Done early', () => act((x, g) => g['ov'] = null)),
      ]));
    } else if (ov != null && ov['k'] == 'stop') {
      final safe = (s.st['safe'] ?? '').toString();
      out.add(Sheet(children: [
        const Text('Stopped', style: tTitle),
        gap(10),
        Text('${safe.isEmpty ? '' : 'Safe word: $safe. '}Everything is paused on both phones. Check in with each other, no pressure.', style: tBody, textAlign: TextAlign.center),
        gap(16),
        row([
          Btn('Resume', () => act((x, g) => g['ov'] = null), kind: K.hot),
          Btn('End game', () => act((x, g) {
            g['ov'] = null;
            g['ended'] = true;
          })),
        ]),
      ]));
    } else if (guess != null) {
      final gs = asInt(guess['g']);
      if (gs == s.seat) {
        out.add(Sheet(children: [
          Text('Say your guess out loud', style: tHead, textAlign: TextAlign.center),
          gap(8),
          Text('${s.them()}\'s phone will ask them whether you got it.', style: tMute, textAlign: TextAlign.center),
          gap(14),
          Btn('Never mind', () => act((x, g) => g['guess'] = null), kind: K.ghost),
        ]));
      } else {
        out.add(Sheet(children: [
          Text('${s.them()} is guessing your hidden rule', style: tHead, textAlign: TextAlign.center),
          gap(10),
          Box(glow: true, child: Text(kRULES[asInt(asList(g['rules'])[s.seat])] as String, style: const TextStyle(fontSize: 19), textAlign: TextAlign.center)),
          gap(10),
          const Text('Was their guess right?', style: tBody),
          gap(10),
          row([
            Btn('Correct +15', () => act((x, g) {
              asList(g['guessed'])[gs] = true;
              Rules.addHeat(g, 15);
              Rules.event(g, '${Rules.nm(x, gs)} caught the hidden rule. +15 Heat');
              g['guess'] = null;
            }), kind: K.hot),
            Btn('Wrong', () => act((x, g) {
              asList(g['guessed'])[gs] = true;
              Rules.event(g, '${Rules.nm(x, gs)} guessed wrong');
              g['guess'] = null;
            })),
          ]),
        ]));
      }
    }
    final l = s.local;
    void close() => s.ui(() => s.local = null);
    if (l == 'spark') {
      out.add(Sheet(onClose: close, children: [
        const Text('Who couldn\'t wait?', style: tHead),
        gap(6),
        const Text('-10 Heat and a 60 second freeze.', style: tMute),
        gap(14),
        row([
          for (var i = 0; i < 2; i++)
            Btn(Rules.nm(s.st, i), () {
              close();
              act((x, g) {
                Rules.addHeat(g, -10);
                g['sparks'] = asInt(g['sparks']) + 1;
                Rules.countdown(g, '${Rules.nm(x, i)} got greedy. Hands down, eyes on them, no moving.', 60);
              });
            }, kind: K.hot),
        ]),
        gap(8),
        Btn('Cancel', close, kind: K.ghost),
      ]));
    } else if (l == 'wild') {
      final r = asInt(g['round']);
      final turnName = Rules.nm(s.st, Rules.drawer(g));
      void wild(String label, int sec) {
        close();
        act((x, g) {
          g['wild'] = true;
          Rules.countdown(g, label, sec);
        });
      }

      out.add(Sheet(onClose: close, children: [
        const Text('Wildcard', style: tHead),
        gap(4),
        const Text('One per round.', style: tMute),
        gap(12),
        if (r > 0) ...[Btn('Rewind: tease by Round $r rules for 2 minutes', () => wild('Back to Round $r rules. Make it hurt.', 120)), gap(8)],
        Btn('Command: $turnName is in charge for 1 minute', () => wild('$turnName is in charge. Do as you are told.', 60)),
        gap(8),
        Btn('Pause: freeze, eyes locked, no touching for 30 seconds', () => wild('Freeze. Eyes locked. Do not touch.', 30)),
        gap(8),
        Btn('Cancel', close, kind: K.ghost),
      ]));
    } else if (l == 'time') {
      final used = asList(g['ops'])[s.seat] == true;
      final heat = asInt(g['heat']);
      final t = Rules.rem(g);
      final can = g['started'] == true && t > 30 && !used;
      void op(int delta, int cost, bool secret) {
        close();
        act((x, g) {
          if (asList(g['ops'])[s.seat] == true || asInt(g['heat']) < cost) return;
          asList(g['ops'])[s.seat] = true;
          Rules.addHeat(g, -cost);
          Rules.shiftClock(g, delta);
          if (!secret) Rules.event(g, delta > 0 ? '${s.me()} stalled: +2:00 on the clock' : '${s.me()} rushed: -1:00 on the clock');
        });
      }

      out.add(Sheet(onClose: close, children: [
        const Text('Bend time', style: tHead),
        gap(4),
        Text(used ? 'You already bent time this round.' : !can ? 'Only while the clock has more than 30 seconds left.' : 'Once per round. Costs Heat.', style: tMute, textAlign: TextAlign.center),
        gap(12),
        Btn('Stall: +2 minutes (-10 Heat)', can && heat >= 10 ? () => op(120, 10, false) : null),
        gap(8),
        Btn('Rush: -1 minute (-10 Heat)', can && heat >= 10 ? () => op(-60, 10, false) : null),
        gap(8),
        const Text('Steal in secret. They only see the clock change.', style: tMute),
        gap(6),
        row([
          Btn('Steal +2 min (-15)', can && heat >= 15 ? () => op(120, 15, true) : null, small: true),
          Btn('Steal -1 min (-15)', can && heat >= 15 ? () => op(-60, 15, true) : null, small: true),
        ]),
        gap(8),
        Btn('Cancel', close, kind: K.ghost),
      ]));
    } else if (l == 'rule') {
      final r = asInt(g['round']);
      final guessed = asList(g['guessed'])[s.seat] == true;
      out.add(Sheet(onClose: close, children: [
        const Text('Your hidden rule', style: tHead),
        gap(10),
        Box(glow: true, child: Text(kRULES[asInt(asList(g['rules'])[s.seat])] as String, style: const TextStyle(fontSize: 19), textAlign: TextAlign.center)),
        gap(14),
        Btn(guessed ? 'You already used your guess' : r > 2 ? 'Guessing closed after Round 3' : 'Guess ${s.them()}\'s rule', !guessed && r <= 2
            ? () {
                close();
                act((x, g) => g['guess'] = {'g': s.seat});
              }
            : null, kind: K.hot),
        gap(8),
        Btn('Hide', close, kind: K.ghost),
      ]));
    } else if (l == 'idea') {
      out.add(Sheet(onClose: close, children: [
        const Text('Save that thought', style: tHead),
        gap(4),
        const Text('It goes into your slips for next time.', style: tMute),
        gap(10),
        SlipForm(s: s, onDone: close),
      ]));
    }
    return out;
  }
}

class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.children, this.onClose});
  final List<Widget> children;
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: GestureDetector(
          onTap: onClose,
          child: Container(
            color: const Color(0xF00A0407),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(16),
            child: GestureDetector(
              onTap: () {},
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.line)),
                child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
              ),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- slips

class SlipForm extends StatefulWidget {
  const SlipForm({super.key, required this.s, required this.onDone, this.edit});
  final Store s;
  final VoidCallback onDone;
  final J? edit;
  @override
  State<SlipForm> createState() => _SlipFormState();
}

class _SlipFormState extends State<SlipForm> {
  late final TextEditingController text;
  late int round;
  late String type;
  late bool secret;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    text = TextEditingController(text: (e?['text'] ?? '').toString());
    round = asInt(e?['round']);
    type = (e?['type'] ?? 'give') as String;
    secret = e == null ? true : e['secret'] == true;
  }

  Widget pick<T>(String label, T value, List<List<dynamic>> opts, void Function(T) on) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: tLabel),
        gap(6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              dropdownColor: C.card,
              items: [for (final o in opts) DropdownMenuItem<T>(value: o[0] as T, child: Text(o[1] as String))],
              onChanged: (v) => setState(() => on(v as T)),
            ),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const Text('Your dare', style: tLabel),
      gap(6),
      TextField(controller: text, minLines: 3, maxLines: 3, decoration: const InputDecoration(hintText: 'Use {p} for your partner\'s name')),
      gap(12),
      row([
        pick<int>('Round', round, [for (var i = 0; i < 4; i++) [i, '${i + 1}. ${kRN[i]}']], (v) => round = v),
        pick<String>('Type', type, [['give', 'My move'], ['receive', 'Their move'], ['tell', 'Say it']], (v) => type = v),
      ]),
      gap(12),
      pick<bool>('Visibility', secret, [[true, 'Secret until ${s.them()} draws it'], [false, 'Shared']], (v) => secret = v),
      gap(16),
      row([
        Btn('Cancel', widget.onDone, kind: K.ghost),
        Btn(widget.edit == null ? 'Add slip' : 'Save changes', () {
          final t = text.text.trim();
          if (t.isEmpty) return;
          final e = widget.edit;
          s.mutate((x) {
            final slips = asList(x['slips']);
            if (e == null) {
              slips.add({'id': uid(), 'text': t, 'round': round, 'type': type, 'author': s.seat, 'secret': secret});
            } else {
              for (final sl in slips) {
                final m = asMap(sl);
                if (m['id'] == e['id']) {
                  m['text'] = t;
                  m['round'] = round;
                  m['type'] = type;
                  m['secret'] = secret;
                  m['tweak'] = false;
                }
              }
            }
          });
          widget.onDone();
        }, kind: K.hot),
      ]),
    ]);
  }
}

class SlipsScreen extends StatefulWidget {
  const SlipsScreen(this.s, {super.key});
  final Store s;
  @override
  State<SlipsScreen> createState() => _SlipsScreenState();
}

class _SlipsScreenState extends State<SlipsScreen> {
  J? editing;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final slips = asList(s.st['slips']).map(asMap).toList();
    final tab = s.tab == 'saved' ? 'saved' : 'write';
    final tabs = Tabs(tabs: [['write', editing == null ? 'Write' : 'Edit'], ['saved', 'Saved (${slips.length})']], value: tab, onPick: (v) => s.ui(() {
          s.tab = v;
          s.pg = 0;
          if (v == 'saved') editing = null;
        }));
    final head = headRow(left: Btn('Back', () => s.go('home'), kind: K.ghost, small: true), title: 'Slips');
    if (tab == 'write') {
      return Frame(
        head: head,
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tabs,
          gap(14),
          const Text('Drop your own dares into any round. Secret ones stay hidden until your partner draws them.', style: tMute),
          gap(14),
          SlipForm(
            key: ValueKey(editing?['id'] ?? 'new'),
            s: s,
            edit: editing,
            onDone: () => s.ui(() {
              editing = null;
              s.tab = 'saved';
            }),
          ),
        ]),
      );
    }
    const per = 3;
    final pages = (slips.length / per).ceil().clamp(1, 999);
    final pg = s.pg.clamp(0, pages - 1);
    final list = slips.skip(pg * per).take(per).toList();
    return Frame(
      head: head,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tabs,
        gap(14),
        if (list.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Text('No slips yet. Write your first one.', style: tMute, textAlign: TextAlign.center)),
        for (final sl in list) ...[
          Box(
            pad: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(children: [
                Tag('R${asInt(sl['round']) + 1}'),
                Tag(Rules.nm(s.st, asInt(sl['author']))),
                if (sl['secret'] == true) const Tag('Secret'),
                if (sl['tweak'] == true) const Tag('Tweak', hot: true),
              ]),
              Text(
                sl['secret'] == true && asInt(sl['author']) != s.seat ? 'Hidden. ${s.them()} wrote this one for you.' : sl['text'] as String,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: sl['secret'] == true && asInt(sl['author']) != s.seat ? tMute : tBody,
              ),
              if (asInt(sl['author']) == s.seat) ...[
                gap(8),
                row([
                  Btn('Edit', () => s.ui(() {
                    editing = sl;
                    s.tab = 'write';
                  }), kind: K.ghost, small: true),
                  Btn('Delete', () => s.mutate((x) => x['slips'] = asList(x['slips']).where((e) => asMap(e)['id'] != sl['id']).toList()), kind: K.ghost, small: true),
                ]),
              ],
            ]),
          ),
          gap(8),
        ],
      ]),
      foot: pages > 1
          ? Row(children: [
              Expanded(child: Btn('Previous', pg > 0 ? () => s.ui(() => s.pg = pg - 1) : null)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${pg + 1} / $pages', style: tMute)),
              Expanded(child: Btn('Next', pg < pages - 1 ? () => s.ui(() => s.pg = pg + 1) : null)),
            ])
          : null,
    );
  }
}

// ---------------------------------------------------------------- settings

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.s, {super.key});
  final Store s;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController name;
  late final TextEditingController safe;
  final pin = TextEditingController();
  String msg = '';
  bool leaveArm = false;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: Rules.player(widget.s.st, widget.s.seat)['name'] as String? ?? '');
    safe = TextEditingController(text: (widget.s.st['safe'] ?? '').toString());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final tab = s.tab.isEmpty ? 'players' : s.tab;
    Widget body;
    if (tab == 'players') {
      final me = Rules.player(s.st, s.seat);
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Your name', style: tLabel),
        gap(6),
        Row(children: [
          Expanded(child: TextField(controller: name, textCapitalization: TextCapitalization.words, onSubmitted: (v) => s.mutate((x) => Rules.player(x, s.seat)['name'] = v.trim()))),
          Seg(options: const [['m', 'He'], ['w', 'She']], value: (me['sex'] ?? 'm') as String, onPick: (v) => s.mutate((x) => Rules.player(x, s.seat)['sex'] = v)),
        ]),
        gap(6),
        Text('Playing with ${s.them()}. He or She picks which cards you can draw.', style: tMute),
        gap(20),
        const Text('Safe word', style: tLabel),
        gap(6),
        TextField(controller: safe, decoration: const InputDecoration(hintText: 'Pick one together'), onSubmitted: (v) => s.mutate((x) => x['safe'] = v.trim())),
        gap(6),
        const Text('Shared by both phones. Say it and the game stops.', style: tMute),
      ]);
    } else if (tab == 'rounds') {
      final lens = asList(s.st['lens']);
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Short and teasing early, more time once things heat up.', style: tMute),
        gap(14),
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(child: Text('${i + 1}. ${kRN[i]}', style: tLabel)),
              SizedBox(width: 44, child: Btn('-', asInt(lens[i]) > 3 ? () => s.mutate((x) => asList(x['lens'])[i] = asInt(asList(x['lens'])[i]) - 1) : null, small: true)),
              SizedBox(width: 72, child: Text('${lens[i]} min', textAlign: TextAlign.center, style: tLabel)),
              SizedBox(width: 44, child: Btn('+', asInt(lens[i]) < 20 ? () => s.mutate((x) => asList(x['lens'])[i] = asInt(asList(x['lens'])[i]) + 1) : null, small: true)),
            ]),
          ),
        gap(10),
        Row(children: [
          const Expanded(child: Text('Secret clock: hide the round time from whoever is drawing', style: tBody)),
          Switch(value: s.st['secretClock'] == true, activeTrackColor: C.hot, onChanged: (v) => s.mutate((x) => x['secretClock'] = v)),
        ]),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('With a PIN, Fuse locks on this phone whenever you leave the app.', style: tMute),
        gap(10),
        TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: InputDecoration(hintText: s.pin.isEmpty ? 'Set a 4 to 8 digit PIN' : 'Change PIN', counterText: '')),
        gap(8),
        row([
          Btn('Save PIN', () {
            final p = pin.text.trim();
            if (RegExp(r'^\d{4,8}$').hasMatch(p)) {
              s.setPin(p);
              pin.clear();
              setState(() => msg = 'PIN saved.');
            } else {
              setState(() => msg = 'Use 4 to 8 digits.');
            }
          }),
          if (s.pin.isNotEmpty)
            Btn('Remove PIN', () {
              s.setPin('');
              setState(() => msg = 'PIN removed.');
            }, kind: K.ghost),
        ]),
        gap(6),
        Text(msg, style: const TextStyle(color: C.gold), textAlign: TextAlign.center),
        gap(20),
        Text('Room ${s.code}', style: tLabel),
        gap(6),
        const Text('Leaving deletes the room, your setups and slips for both of you.', style: tMute),
        gap(8),
        Btn(leaveArm ? 'Tap again to leave and delete' : 'Leave room', () {
          if (!leaveArm) {
            setState(() => leaveArm = true);
          } else {
            s.leaveRoom();
          }
        }, kind: K.ghost),
      ]);
    }
    return Frame(
      head: headRow(left: Btn('Back', () => s.go('home'), kind: K.ghost, small: true), title: 'Settings'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Tabs(tabs: const [['players', 'Players'], ['rounds', 'Rounds'], ['privacy', 'Privacy']], value: tab, onPick: (v) => s.ui(() => s.tab = v)),
        gap(20),
        body,
      ]),
      foot: Btn('Done', () async {
        if (tab == 'players') {
          await s.mutate((x) {
            Rules.player(x, s.seat)['name'] = name.text.trim();
            x['safe'] = safe.text.trim();
          });
        }
        s.go('home');
      }, kind: K.hot, big: true),
    );
  }
}

// ---------------------------------------------------------------- end

class EndScreen extends StatelessWidget {
  const EndScreen(this.s, {super.key});
  final Store s;
  @override
  Widget build(BuildContext context) {
    final g = s.game!;
    final used = asList(g['slipsUsed']);
    final slips = asList(s.st['slips']).map(asMap).where((e) => used.contains(e['id'])).toList();
    const per = 2;
    final pages = (slips.length / per).ceil().clamp(1, 999);
    final pg = s.pg.clamp(0, pages - 1);
    Widget stat(String v, String l) => Column(children: [Text(v, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900)), Text(l, style: tMute)]);
    return Frame(
      head: headRow(title: 'Well, that happened'),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Box(child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [stat('${g['heat']}', 'final heat'), stat('${g['sparks']}', 'sparks')])),
        gap(18),
        if (slips.isEmpty)
          const Text('No slips came up this game. Write a few for next time.', style: tMute, textAlign: TextAlign.center)
        else ...[
          const Text('Rate tonight\'s slips', style: tHead, textAlign: TextAlign.center),
          gap(10),
          for (final sl in slips.skip(pg * per).take(per)) ...[
            Box(
              pad: 12,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(sl['text'] as String, maxLines: 3, overflow: TextOverflow.ellipsis, style: tBody),
                gap(8),
                row([
                  for (final r in ['keep', 'tweak', 'toss'])
                    Btn(r, () => s.mutate((x) {
                      for (final e in asList(x['slips'])) {
                        final m = asMap(e);
                        if (m['id'] == sl['id']) {
                          m['rate'] = r;
                          m['tweak'] = r == 'tweak';
                        }
                      }
                    }), kind: sl['rate'] == r ? K.on : K.normal, small: true),
                ]),
              ]),
            ),
            gap(8),
          ],
        ],
      ]),
      foot: Column(children: [
        if (pages > 1) ...[
          Row(children: [
            Expanded(child: Btn('Previous', pg > 0 ? () => s.ui(() => s.pg = pg - 1) : null)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${pg + 1} / $pages', style: tMute)),
            Expanded(child: Btn('Next', pg < pages - 1 ? () => s.ui(() => s.pg = pg + 1) : null)),
          ]),
          gap(8),
        ],
        Btn('Done', () => s.mutate((x) {
          x['slips'] = asList(x['slips']).where((e) => !(used.contains(asMap(e)['id']) && asMap(e)['rate'] == 'toss')).toList();
          for (final e in asList(x['slips'])) {
            asMap(e).remove('rate');
          }
          x['game'] = null;
        }), kind: K.hot, big: true),
      ]),
    );
  }
}
