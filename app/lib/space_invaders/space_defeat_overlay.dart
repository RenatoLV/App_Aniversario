import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cat_character.dart';
import 'art/space_foes_art.dart';
import 'art/space_ship_art.dart';
import 'space_hud.dart';
import 'space_invaders_game.dart';

const _cyan = Color(0xffa9f4ff), _gold = Color(0xffffd34d);
const _soft = Color(0xffd7e6ff), _navy = Color(0xff141c38);

/// End of a lost run: who won, how close it was and what to try next. It only
/// shows what was already paid.
class SpaceDefeatOverlay extends StatefulWidget {
  const SpaceDefeatOverlay({
    super.key,
    required this.game,
    required this.coins,
    required this.previousBest,
    required this.retryLevel,
    required this.outfit,
    required this.onAgain,
    required this.onChangeLevel,
    required this.onHome,
  });

  final SpaceInvadersGame game;

  /// Everything the run paid, and the record there was before it.
  final int coins, previousBest;
  final int retryLevel;
  final CatOutfit outfit;
  final VoidCallback onAgain, onChangeLevel, onHome;

  @override
  State<SpaceDefeatOverlay> createState() => _SpaceDefeatOverlayState();
}

class _SpaceDefeatOverlayState extends State<SpaceDefeatOverlay>
    with SingleTickerProviderStateMixin {
  // Plays once and stays still.
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _show.value = 1;
    } else if (!_started) {
      _show.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  SpaceInvadersGame get _game => widget.game;
  SpaceEnemy? get _boss => _game.activeBoss;
  bool get _record => _game.score > widget.previousBest;

  /// Never 0 %: the boss is still standing.
  int get _bossLeft =>
      math.max(1, (_boss!.hp / _boss!.maxHp * 100).round()).toInt();

  String get _title {
    if (_record && widget.previousBest > 0) return '¡Nuevo récord!';
    if (_boss != null && _bossLeft <= 25) return '¡Estuviste a nada!';
    return _game.defeat == SpaceDefeat.landed
        ? '¡Aterrizaron!'
        : '¡Nave averiada!';
  }

  String get _reason {
    if (_boss != null) {
      final left = '$_bossLeft % de vida';
      return _bossLeft <= 50
          ? '${_game.levelDef.bossName} te ganó, pero solo le quedaba $left.'
          : '${_game.levelDef.bossName} te ganó con $left.';
    }
    return switch (_game.defeat) {
      SpaceDefeat.landed =>
        'La formación llegó abajo. Cuando eso pasa, la misión termina aunque '
            'te queden corazones.',
      SpaceDefeat.crash => 'Un enemigo chocó con tu nave.',
      _ => 'Un disparo enemigo te quitó el último corazón.',
    };
  }

  String get _tip {
    if (_game.miauReady) {
      return 'Te quedó el Zarpazo cargado: úsalo con la huella amarilla.';
    }
    if (_boss != null) {
      return _bossLeft > 50
          ? 'Guarda el Zarpazo para el jefe y atrapa el corazón que cae al empezar.'
          : 'Cuando el jefe se enoja suelta un arma: atrápala antes de atacar.';
    }
    return switch (_game.defeat) {
      SpaceDefeat.landed => 'Derriba primero a los de más abajo.',
      SpaceDefeat.crash =>
        'Los que caen en picada hacen zigzag: muévete antes.',
      _ =>
        'Los refugios se gastan: cambia de refugio en vez de quedarte quieto.',
    };
  }

  String get _recordLine {
    if (widget.previousBest == 0) return 'Tu primer récord';
    final gap = _game.score - widget.previousBest;
    if (gap > 0) return '${spaceNumber(gap)} más que tu récord anterior';
    if (gap == 0) return 'Igualaste tu récord';
    return 'Te faltaron ${spaceNumber(-gap)} para tu récord';
  }

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xd90d1533),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(12),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: const Color(0xff1c2859),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: _record ? _gold : _cyan, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: SingleChildScrollView(child: _summary())),
            // Always in sight, however long the text above gets.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: _actions(),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _summary() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: SizedBox(
          height: 124,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _WreckPainter(
                _show,
                cat: _game.leadCat,
                outfit: widget.outfit,
                boss: _boss?.kind,
                sky: _game.levelDef,
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              header: true,
              child: Text(
                _title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _record ? _gold : Colors.white,
                  fontFamily: 'Fredoka',
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _reason,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _soft),
            ),
            if (_boss != null) ...[
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedBuilder(
                    animation: _show,
                    builder: (_, _) => LinearProgressIndicator(
                      // Empties from full life to what was left.
                      value:
                          1 -
                          (1 - _bossLeft / 100) *
                              Curves.easeOut.transform(_show.value),
                      minHeight: 9,
                      color: const Color(0xffff6b88),
                      backgroundColor: const Color(0xff10183c),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Semantics(
              label: '${spaceNumber(_game.score)} puntos',
              excludeSemantics: true,
              child: AnimatedBuilder(
                animation: _show,
                builder: (_, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    spaceNumber(
                      (_game.score *
                              Curves.easeOutCubic.transform(
                                (_show.value * 1.8).clamp(0.0, 1.0),
                              ))
                          .round(),
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'Fredoka',
                      fontSize: 40,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              _recordLine,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _record ? _gold : _soft,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _Stat('+${spaceNumber(widget.coins)}', 'Monedas', _gold),
                _Stat('${_game.kills}', 'Derribados', _cyan),
                _Stat('×${_game.bestCombo}', 'Mejor racha', _pink),
              ],
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xff283875),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_rounded, color: _gold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _tip,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  static const _pink = Color(0xffff9fd6);

  Widget _actions() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 50),
          backgroundColor: _cyan,
          foregroundColor: _navy,
          textStyle: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
        onPressed: widget.onAgain,
        icon: const Icon(Icons.replay_rounded),
        label: Text('Reintentar nivel ${widget.retryLevel}'),
      ),
      const SizedBox(height: 4),
      Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: [
          for (final (label, action) in [
            ('Elegir nivel', widget.onChangeLevel),
            ('Volver', widget.onHome),
          ])
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: Colors.white,
              ),
              onPressed: action,
              child: Text(label),
            ),
        ],
      ),
    ],
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, this.color);
  final String value, label;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      constraints: const BoxConstraints(minWidth: 94),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xff141d47),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(label, style: const TextStyle(color: _soft, fontSize: 12)),
        ],
      ),
    ),
  );
}

/// The battered ship drifts with its smoke while the winner looks down on it.
class _WreckPainter extends CustomPainter {
  _WreckPainter(
    this.show, {
    required this.cat,
    required this.outfit,
    required this.boss,
    required this.sky,
  }) : super(repaint: show);

  final Animation<double> show;
  final SpaceCat cat;
  final CatOutfit outfit;
  final SpaceEnemyKind? boss;
  final SpaceLevelDef sky;

  @override
  void paint(Canvas canvas, Size size) {
    final t = show.value;
    final settle = Curves.easeOutBack.transform((t * 2).clamp(0.0, 1.0));
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(sky.skyTop), Color(sky.skyMid)],
          ).createShader(area),
      );
    final star = Paint();
    for (var i = 0; i < 26; i++) {
      star.color = Colors.white.withValues(alpha: .25 + (i % 4) * .15);
      canvas.drawCircle(
        Offset(i * 61.0 % size.width, i * 37.0 % size.height),
        .8 + i % 3 * .5,
        star,
      );
    }
    final mid = size.width / 2;
    if (boss != null) {
      canvas
        ..save()
        ..translate(mid + 76, 52 + math.sin(t * math.pi * 4) * 3 * (1 - t))
        ..scale(.85);
      SpaceFoesArt.boss(canvas, boss!, t: t * 2.6, angry: true);
      canvas.restore();
    }
    final x = boss == null ? mid : mid - 68;
    final y = 78 - 40 * (1 - settle);
    for (var i = 0; i < 6; i++) {
      final life = (t * 3 + i / 6) % 1;
      canvas.drawCircle(
        Offset(x + 16 + life * 20 + math.sin(i * 2.0) * 4, y - 4 - life * 58),
        4 + life * 9,
        Paint()
          ..color = const Color(0xffb9c4e6).withValues(alpha: .42 * (1 - life)),
      );
    }
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(-.2 + math.sin(t * math.pi * 5) * .16 * (1 - t))
      ..scale(1.35);
    SpaceShipArt.paint(
      canvas,
      cat,
      outfit,
      t: t * 2.6,
      worried: true,
      damaged: true,
    );
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_WreckPainter old) =>
      old.cat != cat || old.outfit != outfit || old.boss != boss;
}
