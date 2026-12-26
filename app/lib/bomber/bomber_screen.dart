import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../pc_controls.dart';
import '../audio_settings_panel.dart';
import '../backend.dart';
import '../bloc_people.dart';
import '../cat_care.dart';
import '../store.dart';
import 'bomber_ai.dart';
import 'bomber_art.dart';
import 'bomber_cats.dart';
import 'bomber_config.dart';
import 'bomber_controls.dart';
import 'bomber_match.dart';
import 'bomber_network.dart';
import 'bomber_painter.dart';
import 'bomber_simulation.dart';

export 'bomber_controls.dart' show BomberJoystick;
export 'bomber_match.dart' show BomberGameScreen;

class BomberScreen extends StatefulWidget {
  const BomberScreen({super.key, required this.store});
  final GameStore store;
  @override
  State<BomberScreen> createState() => _BomberScreenState();
}

class _BomberScreenState extends State<BomberScreen> {
  late final settings = BomberSettings(widget.store.prefs);
  final _uid = Backend.uid;
  // Kept here: a stream made inside build would reconnect on every tap.
  late final Stream<DatabaseEvent>? _invites = _uid == null
      ? null
      : FirebaseDatabase.instance.ref('bomberInvites/$_uid').onValue;
  bool busy = false, online = false;
  String error = '', search = '';

  /// Takes an invitation away when its time ends, not at the next tap.
  Timer? _expire;

  @override
  void dispose() {
    _expire?.cancel();
    super.dispose();
  }

  CatOutfit _outfit(BomberCat cat) => switch (cat) {
    BomberCat.maru => widget.store.catCare.outfit(CatKind.maru),
    BomberCat.lady => widget.store.catCare.outfit(CatKind.lady),
    _ => const CatOutfit(),
  };

  void _choose(void Function() change) {
    setState(change);
    unawaited(settings.save());
  }

  Future<BomberNext?> _open(BomberSimulation sim, [String? room]) =>
      Navigator.push<BomberNext>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BomberGameScreen(store: widget.store, sim: sim, room: room),
        ),
      );

  Future<void> _train() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      BomberNext? next;
      do {
        next = await _open(
          BomberSimulation.training(
            mapId: settings.mapId,
            cat: settings.cat,
            outfit: _outfit(settings.cat).toJson(),
            rivalOutfit: _outfit(
              settings.cat == BomberCat.lady ? BomberCat.maru : BomberCat.lady,
            ).toJson(),
            level: settings.level,
            seed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
          ),
        );
        if (next == BomberNext.harder) {
          settings.level = BomberLevel.values[settings.level.index + 1];
          unawaited(settings.save());
        }
      } while (mounted && next != null);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _connect(String action, {String? target, String? room}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    BomberNext? next;
    var played = '';
    try {
      // The server reads the saved wardrobe; finish any recent outfit change
      // before asking it to create the room's immutable character appearance.
      await widget.store.save();
      await widget.store.cloud.sync();
      if (!mounted) return;
      final result = await BomberNetwork.request(
        action,
        room: room,
        extra: {
          'cat': settings.cat.name,
          'mapId': settings.mapId,
          'target': ?target,
        },
      );
      final id = result['room'] as String;
      if (!mounted) {
        unawaited(BomberNetwork.request('leave', room: id));
        return;
      }
      next = await _open(BomberSimulation.network(Backend.uid!), id);
      played = id;
    } catch (e) {
      if (mounted) setState(() => error = bomberMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!mounted) return;
    if (next == BomberNext.again) unawaited(_connect('find'));
    if (next == BomberNext.rematch) {
      unawaited(_connect('rematch', room: played));
    }
  }

  Future<void> _decline(String room) async {
    try {
      await BomberNetwork.request('decline', room: room);
    } catch (e) {
      if (mounted) setState(() => error = bomberMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final arena = bomberArenas[settings.mapId];
    return EscapeToLeave(
      child: Scaffold(
        backgroundColor: arena.background,
        appBar: AppBar(
          backgroundColor: arena.background,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.white,
          title: const Text('Bomber Miau'),
          actions: [
            const AudioSettingsButton(color: Colors.white),
            IconButton(
              tooltip: 'Opciones y cómo jugar',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => BomberOptionsSheet(settings: settings),
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding:
                  MediaQuery.paddingOf(context).copyWith(top: 0) +
                  const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (_invites != null) _inviteList(),
                _Preview(
                  key: ValueKey('${settings.mapId} ${settings.cat}'),
                  mapId: settings.mapId,
                  cat: settings.cat,
                  outfit: _outfit(settings.cat),
                ),
                const SizedBox(height: 10),
                Text(
                  arena.name,
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    color: arena.accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  arena.subtitle,
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 10),
                _arenas(arena),
                const SizedBox(height: 18),
                _cats(arena),
                const SizedBox(height: 18),
                _modes(arena),
                const SizedBox(height: 12),
                if (online) ...[
                  const Text(
                    'Si tu rival eligió otra arena, se sortea entre las dos.',
                    style: TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  ..._people(arena),
                ] else
                  _levels(arena),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _start(arena),
      ),
    );
  }

  Widget _tile({
    required bool selected,
    required BomberArena arena,
    required VoidCallback onTap,
    required String label,
    required Widget child,
  }) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    onTap: busy ? null : onTap,
    child: MouseRegion(
      cursor: busy ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: busy ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: selected ? .2 : .06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? arena.accent : Colors.white24,
              width: selected ? 3 : 1,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );

  Widget _arenas(BomberArena arena) => Row(
    children: [
      for (var i = 0; i < bomberArenas.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: _tile(
            selected: settings.mapId == i,
            arena: arena,
            label: 'Arena ${bomberArenas[i].name}',
            onTap: () => _choose(() => settings.mapId = i),
            child: AspectRatio(
              aspectRatio: 1.15,
              child: CustomPaint(painter: _ArenaSample(i)),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _cats(BomberArena arena) => Row(
    children: [
      for (final cat in BomberCat.values) ...[
        if (cat.index > 0) const SizedBox(width: 8),
        Expanded(
          child: _tile(
            selected: settings.cat == cat,
            arena: arena,
            label: cat.label,
            onTap: () => _choose(() => settings.cat = cat),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: BomberKittenPainter(
                      cat,
                      outfit: _outfit(cat),
                      mood: settings.cat == cat ? CatMood.happy : CatMood.calm,
                    ),
                  ),
                ),
                FittedBox(
                  child: Text(
                    cat.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ],
  );

  Widget _modes(BomberArena arena) => Row(
    children: [
      for (final (value, label, icon) in [
        (false, 'Contra la IA', Icons.pets_rounded),
        (true, 'En línea', Icons.wifi_rounded),
      ]) ...[
        if (value) const SizedBox(width: 8),
        Expanded(
          child: _tile(
            selected: online == value,
            arena: arena,
            label: label,
            onTap: () => setState(() => online = value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 22),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _levels(BomberArena arena) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final level in BomberLevel.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _tile(
            selected: settings.level == level,
            arena: arena,
            label: '${level.label}. ${level.detail}',
            onTap: () => _choose(() => settings.level = level),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  for (var i = 0; i < 3; i++)
                    SizedBox.square(
                      dimension: 24,
                      child: Opacity(
                        opacity: i <= level.index ? 1 : .25,
                        child: CustomPaint(
                          painter: BomberBombSymbol(collar: arena.accent),
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: level.label,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                        children: [
                          TextSpan(
                            text: '\n${level.detail}',
                            style: const TextStyle(fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  Widget _start(BomberArena arena) {
    final offline = online && _uid == null;
    return Material(
      color: Color.lerp(arena.background, Colors.black, .25),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 528),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (offline || error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          offline
                              ? 'Para jugar en línea, inicia sesión con Google desde Inicio.'
                              : error,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xffffd9cf)),
                        ),
                      ),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: arena.accent,
                      foregroundColor: const Color(0xff2a2430),
                      disabledBackgroundColor: Colors.white24,
                      disabledForegroundColor: Colors.white70,
                      minimumSize: const Size(48, 56),
                      textStyle: const TextStyle(
                        fontFamily: 'Fredoka',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: busy || offline
                        ? null
                        : online
                        ? () => _connect('find')
                        : _train,
                    child: Text(
                      busy
                          ? 'Conectando…'
                          : online
                          ? (error.isEmpty ? 'Buscar rival' : 'Reintentar')
                          : 'Jugar',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inviteList() => StreamBuilder<DatabaseEvent>(
    stream: _invites,
    builder: (context, s) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final invites = objectMap(s.data?.snapshot.value).entries
          .where((e) => valueNum(objectMap(e.value)['until']) > now)
          .toList();
      _expire?.cancel();
      if (invites.isNotEmpty) {
        final next = invites
            .map((e) => valueNum(objectMap(e.value)['until']).toInt())
            .reduce(math.min);
        _expire = Timer(Duration(milliseconds: next - now + 50), () {
          if (mounted) setState(() {});
        });
      }
      if (s.hasError) {
        return const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(
            'No se pudieron cargar tus invitaciones. Vuelve a entrar para reintentar.',
            style: TextStyle(color: Color(0xffffd9cf)),
          ),
        );
      }
      return Column(
        children: [
          for (final e in invites)
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${objectMap(e.value)['name']} te invita a jugar',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      bomberArenas[valueNum(
                            objectMap(e.value)['mapId'],
                          ).toInt().clamp(0, 3)]
                          .name,
                    ),
                    const SizedBox(height: 6),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: busy ? null : () => _decline(e.key),
                          child: const Text('Rechazar'),
                        ),
                        FilledButton(
                          onPressed: busy
                              ? null
                              : () => _connect('accept', room: e.key),
                          child: const Text('Jugar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  List<Widget> _people(BomberArena arena) => [
    if (_uid != null) ...[
      TextField(
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: 'Invitar por nombre',
          labelStyle: const TextStyle(color: Colors.white),
          prefixIcon: const Icon(Icons.person_search, color: Colors.white),
          filled: true,
          fillColor: Colors.white.withValues(alpha: .08),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onChanged: (v) => setState(() => search = v),
      ),
      const SizedBox(height: 8),
      PeopleSearch(
        query: search,
        builder: (context, s) {
          if (s.hasError) {
            return const Text(
              'No se pudo consultar la lista de jugadores. Escribe de nuevo para reintentar.',
              style: TextStyle(color: Colors.white),
            );
          }
          if (!s.hasData) return const LinearProgressIndicator();
          final users = s.data!.docs.where((d) => d.id != _uid).toList();
          if (users.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'No hay jugadores con ese nombre.',
                style: TextStyle(color: Colors.white),
              ),
            );
          }
          return Column(
            children: [
              for (final u in users)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: arena.accent,
                    child: const Icon(Icons.pets, color: Color(0xff2a2430)),
                  ),
                  title: Text(
                    u.data()['name'] as String? ?? 'Gatito',
                    style: const TextStyle(color: Colors.white),
                  ),
                  trailing: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: arena.accent,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: busy
                        ? null
                        : () => _connect('invite', target: u.id),
                    child: const Text('Invitar'),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  ];
}

/// The chosen cat playing the chosen arena by itself.
class _Preview extends StatefulWidget {
  const _Preview({
    super.key,
    required this.mapId,
    required this.cat,
    required this.outfit,
  });
  final int mapId;
  final BomberCat cat;
  final CatOutfit outfit;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview>
    with SingleTickerProviderStateMixin {
  static const _rows = 7;
  late BomberSimulation _sim = _create(1);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _clock = 2200;
  int get _time => _clock.floor();
  int _round = 1, _endedAt = 0;

  BomberSimulation _create(int round) {
    final seed = widget.mapId * 31 + widget.cat.index * 7 + round;
    return BomberSimulation.training(
      now: 0,
      seed: seed,
      mapId: widget.mapId,
      rows: _rows,
      cat: widget.cat,
      outfit: widget.outfit.toJson(),
      bots: [
        BomberAi('maru', BomberLevel.normal, seed: seed),
        BomberAi('lady', BomberLevel.facil, seed: seed + 9),
      ],
    )..now = 2200;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final passed = (elapsed - _last).inMicroseconds / 1000000;
    // A sample does not need two cats thinking 120 times a second.
    if (passed < 1 / 70 && passed >= 0) return;
    final dt = passed.clamp(0.0, .05);
    _last = elapsed;
    _clock += dt * 1000;
    _sim.tick(dt, _time);
    if (!_sim.finished) {
      _endedAt = _time;
    } else if (_time - _endedAt > 2200) {
      final old = _sim;
      setState(() {
        _clock = 2200;
        _sim = _create(++_round);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        BomberBoardPainter.release(old);
        old.dispose();
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    BomberBoardPainter.release(_sim);
    _sim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(
            200,
            MediaQuery.sizeOf(context).height * .36 * 11 / _rows,
          ),
        ),
        child: AspectRatio(
          aspectRatio: BomberConfig.columns / _rows,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: RepaintBoundary(
              child: CustomPaint(
                painter: BomberBoardPainter(
                  _sim,
                  reducedMotion: MediaQuery.disableAnimationsOf(context),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ArenaSample extends CustomPainter {
  const _ArenaSample(this.mapId);
  final int mapId;
  @override
  void paint(Canvas c, Size size) {
    final cell = size.width / 2;
    c.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
    );
    void tile(double x, double y, void Function() draw) {
      c.save();
      c.translate(x * cell, y * cell);
      c.scale(cell / 100);
      draw();
      c.restore();
    }

    for (var y = 0; y < 2; y++) {
      for (var x = 0; x < 2; x++) {
        tile(x + .0, y + .0, () => paintFloor(c, mapId, x, y, 42 + x));
      }
    }
    tile(.04, .5, () => paintWall(c, mapId, 2, border: false));
    tile(.96, .56, () => paintCrate(c, mapId, 3));
  }

  @override
  bool shouldRepaint(_ArenaSample old) => mapId != old.mapId;
}
