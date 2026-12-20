import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'content.dart';

typedef J = Map<String, dynamic>;

final rng = Random();
int nowMs() => DateTime.now().millisecondsSinceEpoch;
J asMap(dynamic x) => (x as Map).cast<String, dynamic>();
List<dynamic> asList(dynamic x) => x == null ? <dynamic>[] : (x as List);
int asInt(dynamic x, [int d = 0]) => x == null ? d : (x as num).toInt();
J deep(J x) => jsonDecode(jsonEncode(x)) as J;
String uid() => '${nowMs().toRadixString(36)}${rng.nextInt(1 << 30).toRadixString(36)}';

List<dynamic> get kRN => asList(content['RN']);
List<dynamic> get kRL => asList(content['RL']);
List<dynamic> get kTH => asList(content['TH']);
List<dynamic> get kLENS => asList(content['LENS']);
J get kPTS => asMap(content['PTS']);
List<dynamic> get kMOODS => asList(content['MOODS']);
List<dynamic> get kPREFS => asList(content['PREFS']);
List<dynamic> get kRULES => asList(content['RULES']);
List<dynamic> get kQS => asList(content['QS']);
List<dynamic> get kBASE => asList(content['BASE']);

J newPlayer(String name, String sex) => {'name': name, 'sex': sex, 'prefs': <String, dynamic>{}, 'ans': <String, dynamic>{}, 'mood': <dynamic>[]};

J defaultState() => {
      'players': [newPlayer('Player 1', 'm'), newPlayer('Player 2', 'w')],
      'safe': '',
      'lens': [5, 6, 8, 10],
      'secretClock': false,
      'slips': <dynamic>[],
      'game': null,
    };

/// Pure game rules. Every function works on a copy of the shared state.
class Rules {
  static String nm(J s, int i) {
    final n = (asMap(asList(s['players'])[i])['name'] ?? '').toString().trim();
    return n.isEmpty ? 'Player ${i + 1}' : n;
  }

  static J player(J s, int i) => asMap(asList(s['players'])[i]);
  static int lenOf(J s, int r) {
    final l = asList(s['lens']);
    return r < l.length ? asInt(l[r], 8) : asInt(kLENS[r.clamp(0, 3)], 8);
  }

  static String combo(J s, String k) {
    final a = asMap(player(s, 0)['prefs'])[k] ?? 'maybe';
    final b = asMap(player(s, 1)['prefs'])[k] ?? 'maybe';
    if (a == 'no' || b == 'no') return 'no';
    if (a == 'yes' && b == 'yes') return 'yes';
    return 'maybe';
  }

  static double rem(J g) {
    if (g['running'] == true) return max(0, (asInt(g['endsAt']) - nowMs()) / 1000);
    return (g['left'] as num).toDouble();
  }

  static int host(J g) => (asInt(g['host']) + asInt(g['round'])) % 2;
  static int drawer(J g) => asInt(g['turn']) % 2;

  static List<J> pool(J s) {
    final g = asMap(s['game']);
    final r = asInt(g['round']), d = drawer(g), o = 1 - d;
    final out = <J>[];
    for (var n = 0; n < kBASE.length; n++) {
      final c = asMap(kBASE[n]);
      if (asInt(c['r']) != r) continue;
      if (c['s'] != null && player(s, d)['sex'] != c['s']) continue;
      var ask = false;
      if (c['k'] != null) {
        final v = combo(s, c['k'] as String);
        if (v == 'no') continue;
        if (v == 'maybe') {
          if (r < 3) continue;
          ask = true;
        }
      }
      out.add({'id': 'b$n', 't': c['t'], 'x': c['x'], 'm': c['m'] ?? '', 'pts': asInt(kPTS[c['t']], 5), 'tags': ask ? ['Ask first'] : <String>[]});
    }
    final ans = asMap(player(s, o)['ans']);
    for (final q0 in kQS) {
      final q = asMap(q0);
      final a = (ans[q['k']] ?? '').toString().trim();
      if (a.isEmpty || asInt(q['r']) != r) continue;
      out.add({'id': 'q$o${q['k']}', 't': q['t'], 'x': (q['x'] as String).replaceAll('{a}', a), 'm': '', 'pts': 10, 'tags': ['Personal'], 'w': 3});
    }
    for (final s0 in asList(s['slips'])) {
      final sl = asMap(s0);
      if (asInt(sl['round']) != r) continue;
      if (sl['secret'] == true && asInt(sl['author']) == d) continue;
      out.add({'id': sl['id'], 't': sl['type'], 'x': sl['text'], 'm': '', 'pts': 10, 'tags': [sl['secret'] == true ? 'Secret slip' : 'Slip'], 'w': 3, 'slip': true});
    }
    return out;
  }

  static void draw(J s) {
    final g = asMap(s['game']);
    final used = asList(g['used']);
    final p = pool(s);
    var left = p.where((c) => !used.contains(c['id'])).toList();
    if (left.isEmpty && p.isNotEmpty) {
      final ids = p.map((c) => c['id']).toSet();
      g['used'] = used.where((x) => !ids.contains(x)).toList();
      left = p;
    }
    if (left.isEmpty) {
      g['card'] = {'id': 'none', 't': 'tell', 'x': 'No dares left for this round. Add slips, or improvise until the timer runs out.', 'pts': 0, 'tags': <String>[], 'drawer': drawer(g)};
      return;
    }
    final m0 = asList(player(s, 0)['mood']).cast<String>(), m1 = asList(player(s, 1)['mood']).cast<String>();
    final both = m0.where(m1.contains).toSet(), either = {...m0, ...m1};
    final w = left.map((c) {
      if (c['w'] != null) return asInt(c['w']);
      final ms = (c['m'] as String).split('');
      if (ms.any(both.contains)) return 4;
      if (ms.any(either.contains)) return 2;
      return 1;
    }).toList();
    var x = rng.nextDouble() * w.fold<int>(0, (a, b) => a + b);
    var k = 0;
    while (k < w.length - 1 && x > w[k]) {
      x -= w[k];
      k++;
    }
    g['card'] = {...left[k], 'drawer': drawer(g)};
    final sec = dareSeconds(left[k]['x'] as String);
    g['dare'] = sec == null ? null : {'sec': sec, 'end': 0};
  }

  /// Seconds a dare should run, read from its text ("45 seconds", "one minute").
  static int? dareSeconds(String text) {
    final m = RegExp(r'(\d+)\s*seconds?').firstMatch(text);
    if (m != null) return int.parse(m.group(1)!);
    if (RegExp(r'\b(one|1)\s+minute\b').hasMatch(text)) return 60;
    return null;
  }

  static void newGame(J s) {
    final a = rng.nextInt(kRULES.length);
    var b = a;
    while (b == a) {
      b = rng.nextInt(kRULES.length);
    }
    for (final p in asList(s['players'])) {
      asMap(p)['mood'] = <dynamic>[];
    }
    s['game'] = {
      'id': uid(),
      'round': 0,
      'heat': 0,
      'turn': rng.nextInt(2),
      'host': rng.nextInt(2),
      'left': lenOf(s, 0) * 60,
      'running': false,
      'started': false,
      'endsAt': 0,
      'card': null,
      'used': <dynamic>[],
      'veto': [1, 1],
      'wild': false,
      'rules': [a, b],
      'guessed': [false, false],
      'ready': [false, false],
      'ops': [false, false],
      'sparks': 0,
      'slipsUsed': <dynamic>[],
      'ov': null,
      'ev': null,
      'guess': null,
      'ended': false,
    };
  }

  static void addHeat(J g, int n) => g['heat'] = (asInt(g['heat']) + n).clamp(0, 100);

  static void pause(J g) {
    if (g['running'] == true) {
      g['left'] = rem(g);
      g['running'] = false;
    }
  }

  static void toggleClock(J g) {
    if (g['running'] == true) {
      pause(g);
    } else {
      g['started'] = true;
      g['running'] = true;
      g['endsAt'] = nowMs() + ((g['left'] as num) * 1000).round();
    }
  }

  static void countdown(J g, String label, int sec) {
    g['ov'] = {'id': uid(), 'k': 'cd', 'label': label, 'end': nowMs() + sec * 1000};
  }

  static void event(J g, String text) {
    g['ev'] = {'id': uid(), 'text': text, 'at': nowMs()};
  }

  /// Shift the round clock by [delta] seconds, never below 30 seconds left.
  static void shiftClock(J g, int delta) {
    if (g['running'] == true) {
      g['endsAt'] = max(asInt(g['endsAt']) + delta * 1000, nowMs() + 30000);
    } else {
      g['left'] = max(30.0, (g['left'] as num).toDouble() + delta);
    }
  }

  static void advance(J s) {
    final g = asMap(s['game']);
    g['round'] = asInt(g['round']) + 1;
    g['left'] = lenOf(s, asInt(g['round'])) * 60;
    g['running'] = false;
    g['started'] = false;
    g['card'] = null;
    g['wild'] = false;
    g['ops'] = [false, false];
    g['guess'] = null;
  }

  static void replay(J s) {
    final g = asMap(s['game']);
    g['left'] = lenOf(s, asInt(g['round'])) * 60;
    g['running'] = false;
    g['started'] = false;
    g['card'] = null;
    g['ops'] = [false, false];
  }
}

/// Holds the room connection, the shared state and local-only UI state.
class Store extends ChangeNotifier {
  late SharedPreferences sp;
  SupabaseClient get db => Supabase.instance.client;

  String? code;
  String? token;
  int seat = 0;
  J st = defaultState();
  int ver = 0;
  bool paired = false;
  bool ready = false;
  String? error;
  bool busy = false;
  bool locked = false;

  // Local UI state
  String view = 'home';
  String tab = '';
  int step = 0;
  int pg = 0;
  String? local; // local overlay
  bool peekCard = false;

  RealtimeChannel? _ch;
  Timer? _poll;
  Timer? _tick;
  String? _lastOv;
  String? _lastEv;
  String? _lastCard;
  bool _lastUp = false;
  bool _lastDare = false;

  String get pin => sp.getString('pin') ?? '';
  J? get game => st['game'] == null ? null : asMap(st['game']);
  String me() => Rules.nm(st, seat);
  String them() => Rules.nm(st, 1 - seat);

  Future<void> init() async {
    sp = await SharedPreferences.getInstance();
    code = sp.getString('code');
    token = sp.getString('token');
    seat = sp.getInt('seat') ?? 0;
    locked = pin.isNotEmpty;
    if (code != null && token != null) {
      await connect();
    }
    ready = true;
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => _onTick());
    notifyListeners();
  }

  void _onTick() {
    final g = game;
    if (g == null) return;
    final up = g['started'] == true && Rules.rem(g) <= 0;
    if (up && !_lastUp) HapticFeedback.heavyImpact();
    _lastUp = up;
    final dr = g['dare'] == null ? null : asMap(g['dare']);
    final dareDone = dr != null && asInt(dr['end']) > 0 && asInt(dr['end']) <= nowMs();
    if (dareDone && !_lastDare) HapticFeedback.heavyImpact();
    _lastDare = dareDone;
    if (dr != null && asInt(dr['end']) > 0 && !dareDone) notifyListeners();
    if (g['running'] == true || g['ov'] != null || g['ev'] != null) notifyListeners();
  }

  Future<void> _saveRoom(J r) async {
    code = r['code'] as String;
    token = r['token'] as String;
    seat = asInt(r['seat']);
    await sp.setString('code', code!);
    await sp.setString('token', token!);
    await sp.setInt('seat', seat);
  }

  Future<void> createRoom(String name, String sex) async {
    await _guard(() async {
      final s = defaultState();
      asMap(asList(s['players'])[0])
        ..['name'] = name
        ..['sex'] = sex;
      asMap(asList(s['players'])[1])['sex'] = sex == 'm' ? 'w' : 'm';
      final r = asMap(await db.rpc('fuse_create_room', params: {'initial': s}));
      await _saveRoom(r);
      _apply(asMap(r['state']), asInt(r['version']), false);
      await connect();
    });
  }

  Future<void> joinRoom(String c, String name, String sex) async {
    await _guard(() async {
      final r = asMap(await db.rpc('fuse_join_room', params: {'room_code': c.trim().toUpperCase()}));
      await _saveRoom(r);
      _apply(asMap(r['state']), asInt(r['version']), true);
      await connect();
      await mutate((s) {
        Rules.player(s, 1)
          ..['name'] = name
          ..['sex'] = sex;
      });
      _broadcast('joined', {});
    });
  }

  Future<void> _guard(Future<void> Function() f) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await f();
    } catch (e) {
      final m = e.toString();
      error = m.contains('Room not found')
          ? 'No room with that code.'
          : m.contains('Room is full')
              ? 'That room already has two players.'
              : 'Could not reach the server. Check your connection.';
    }
    busy = false;
    notifyListeners();
  }

  Future<void> connect() async {
    await fetch();
    _ch?.unsubscribe();
    _ch = db.channel('fuse-$code');
    _ch!
      ..onBroadcast(event: 'sync', callback: (p) => fetch())
      ..onBroadcast(event: 'joined', callback: (p) => fetch())
      ..onBroadcast(event: 'buzz', callback: (p) => HapticFeedback.vibrate())
      ..subscribe();
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => fetch());
  }

  void _broadcast(String event, J payload) {
    try {
      _ch?.sendBroadcastMessage(event: event, payload: payload);
    } catch (_) {}
  }

  Future<void> fetch() async {
    if (code == null || token == null) return;
    try {
      final r = asMap(await db.rpc('fuse_get_room', params: {'room_code': code, 'tok': token}));
      _apply(asMap(r['state']), asInt(r['version']), r['paired'] == true);
    } catch (e) {
      if (e.toString().contains('Not allowed')) {
        await _forget();
      }
    }
  }

  void _apply(J s, int v, bool p) {
    if (v < ver) return;
    final changed = v != ver || p != paired;
    st = s.isEmpty ? defaultState() : s;
    ver = v;
    paired = p;
    final g = game;
    final ov = g == null || g['ov'] == null ? null : asMap(g['ov'])['id'] as String?;
    final ev = g == null || g['ev'] == null ? null : asMap(g['ev'])['id'] as String?;
    if (ov != null && ov != _lastOv && _lastOv != null) HapticFeedback.heavyImpact();
    if (ev != null && ev != _lastEv && _lastEv != null) HapticFeedback.mediumImpact();
    final cardId = g == null || g['card'] == null ? null : asMap(g['card'])['id'] as String?;
    if (cardId != _lastCard) peekCard = false;
    _lastCard = cardId;
    _lastOv = ov ?? '';
    _lastEv = ev ?? '';
    if (changed) notifyListeners();
  }

  /// Apply a change to the shared state, retrying if the other phone changed it first.
  Future<void> mutate(void Function(J s) fn) async {
    if (code == null) return;
    for (var i = 0; i < 5; i++) {
      final copy = deep(st);
      fn(copy);
      try {
        final r = asMap(await db.rpc('fuse_put_room', params: {'room_code': code, 'tok': token, 'new_state': copy, 'base_version': ver}));
        _apply(asMap(r['state']), asInt(r['version']), r['paired'] == true);
        if (r['ok'] == true) {
          _broadcast('sync', {'v': ver});
          return;
        }
      } catch (e) {
        error = 'Could not sync. Check your connection.';
        notifyListeners();
        return;
      }
    }
  }

  void buzz() => _broadcast('buzz', {});

  Future<void> leaveRoom() async {
    try {
      await db.rpc('fuse_leave_room', params: {'room_code': code, 'tok': token});
    } catch (_) {}
    await _forget();
  }

  Future<void> _forget() async {
    _poll?.cancel();
    _ch?.unsubscribe();
    _ch = null;
    code = null;
    token = null;
    st = defaultState();
    ver = 0;
    paired = false;
    view = 'home';
    await sp.remove('code');
    await sp.remove('token');
    await sp.remove('seat');
    notifyListeners();
  }

  void go(String v, {String tab = ''}) {
    view = v;
    this.tab = tab;
    step = 0;
    pg = 0;
    local = null;
    error = null;
    notifyListeners();
  }

  void ui(void Function() f) {
    f();
    notifyListeners();
  }

  Future<void> setPin(String p) async {
    if (p.isEmpty) {
      await sp.remove('pin');
    } else {
      await sp.setString('pin', p);
    }
    notifyListeners();
  }

  bool unlock(String p) {
    if (p == pin) {
      locked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  void lock() {
    if (pin.isNotEmpty) {
      locked = true;
      notifyListeners();
    }
  }

  void onResume() => fetch();

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    _ch?.unsubscribe();
    super.dispose();
  }
}
