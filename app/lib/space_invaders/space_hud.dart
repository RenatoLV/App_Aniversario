import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../audio_settings_panel.dart';
import '../coin_badge.dart';
import 'space_invaders_game.dart';

const _panel = Color(0xff101940);
const _cyan = Color(0xff7deaff);
const _pink = Color(0xffff8fd2);
const _gold = Color(0xffffd34d);
const _night = Color(0xff141c38);

/// The bars stay compact so the arena keeps its room. Their text still grows
/// with the system setting, up to this much.
const _maxTextScale = 1.4;

/// What the bars around the arena show: two equal states need no rebuild.
@immutable
class SpaceHudState {
  SpaceHudState(SpaceInvadersGame game)
    : _values = [
        game.score,
        game.coinsCollected,
        game.lives,
        game.shield,
        game.level,
        game.waveInLevel,
        game.duoTimer.ceil(),
        game.weapon,
        game.weaponLevel,
        game.weaponTimer.ceil(),
        game.readyToEvolve,
        game.combo,
        (game.miauCharge * 50).floor(),
        game.activeBoss?.hp,
        (game.bossArrival * 40).round(),
        game.bossIntro > 0,
      ];
  final List<Object?> _values;

  @override
  bool operator ==(Object other) {
    if (other is! SpaceHudState) return false;
    for (var i = 0; i < _values.length; i++) {
      if (_values[i] != other._values[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_values);
}

/// 1234567 as 1.234.567.
String spaceNumber(int value) => chileanNumber(value);

/// Score, lives and level come first; record and coins, smaller, below.
class SpaceHudBar extends StatelessWidget {
  const SpaceHudBar({
    super.key,
    required this.game,
    required this.best,
    required this.coins,
    required this.started,
    required this.paused,
    required this.reduceMotion,
    required this.onPause,
    required this.onHelp,
    this.onAudioOpen,
    this.onAudioClose,
  });

  final SpaceInvadersGame game;
  final int best;

  /// Everything the run has paid so far, prizes included.
  final int coins;
  final bool started, paused, reduceMotion;
  final VoidCallback? onPause;
  final VoidCallback onHelp;
  final VoidCallback? onAudioOpen, onAudioClose;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _maxTextScale,
    child: IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
        ),
      ),
      child: Container(
        color: _panel,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            if (Navigator.canPop(context))
              const BackButton(color: Colors.white)
            else
              const SizedBox(width: 12),
            Expanded(child: started ? _stats() : _title()),
            if (onPause != null)
              IconButton(
                tooltip: paused ? 'Reanudar' : 'Pausar',
                icon: Icon(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
                onPressed: onPause,
              ),
            // On a narrow phone the pause has it, so the score keeps its room.
            if (!started || MediaQuery.sizeOf(context).width >= 380)
              AudioSettingsButton(
                color: Colors.white,
                onOpen: onAudioOpen,
                onClose: onAudioClose,
              ),
            IconButton(
              tooltip: 'Cómo jugar',
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: onHelp,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _title() => const Text(
    'Miau Invaders',
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: 'Fredoka',
      color: Colors.white,
      fontSize: 22,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _stats() => Column(
    children: [
      _line(
        Text(
          spaceNumber(game.score),
          semanticsLabel: '${game.score} puntos',
          style: const TextStyle(
            fontFamily: 'Fredoka',
            color: Colors.white,
            fontSize: 22,
            height: 1.15,
            fontWeight: FontWeight.w600,
          ),
        ),
        Semantics(
          label: '${game.lives} vidas',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < math.max(3, game.lives); i++)
                Icon(
                  i < game.lives
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 19,
                  color: i < game.lives ? _pink : Colors.white38,
                ),
            ],
          ),
        ),
      ),
      _line(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Nv ${game.level}-${game.waveInLevel}',
              style: const TextStyle(
                color: _cyan,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Récord ${spaceNumber(best)}',
              style: const TextStyle(color: Color(0xffb9c4ee), fontSize: 12),
            ),
          ],
        ),
        Semantics(
          label: '$coins monedas ganadas en esta partida',
          excludeSemantics: true,
          child: _Pop(
            value: coins,
            still: reduceMotion,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CoinIcon(size: 16),
                const SizedBox(width: 3),
                Text(
                  spaceNumber(coins),
                  key: const ValueKey('space-coins'),
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  /// Long numbers shrink instead of pushing their neighbor out.
  Widget _line(Widget start, Widget end) => Row(
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: start,
        ),
      ),
      const SizedBox(width: 6),
      end,
    ],
  );
}

/// Grows for a moment each time [value] changes.
class _Pop extends StatelessWidget {
  const _Pop({required this.value, required this.still, required this.child});
  final int value;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => still || value == 0
      ? child
      : TweenAnimationBuilder<double>(
          key: ValueKey(value),
          tween: Tween(begin: 1.3, end: 1),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          builder: (_, scale, child) => Transform.scale(
            scale: scale,
            alignment: Alignment.centerRight,
            child: child,
          ),
          child: child,
        );
}

/// Only what matters right now: the boss, and powers about to run out. It
/// floats over the sky so the arena never changes size.
class SpaceContextBar extends StatelessWidget {
  const SpaceContextBar({
    super.key,
    required this.game,
    required this.reduceMotion,
  });
  final SpaceInvadersGame game;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final boss = game.activeBoss;
    final showBoss =
        boss != null && (game.bossIntro <= 0 || game.bossArrival > 0);
    final strong = game.weaponLevel >= 2;
    final weapon = switch (game.weaponTimer > 0
        ? game.weapon
        : SpaceWeapon.normal) {
      SpaceWeapon.spread => (strong ? 'Plumas ×5' : 'Plumas ×3'),
      SpaceWeapon.laser => (strong ? 'Láser +' : 'Láser'),
      SpaceWeapon.rapid => (strong ? 'Garras +' : 'Garras'),
      SpaceWeapon.normal => null,
    };
    final next = switch (game.weaponTimer > 0 ? null : game.readyToEvolve) {
      SpaceWeapon.spread => 'Plumas',
      SpaceWeapon.laser => 'Láser',
      SpaceWeapon.rapid => 'Garras',
      _ => null,
    };
    return IgnorePointer(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showBoss)
                    _BossBar(
                      boss: boss,
                      name: game.levelDef.bossName,
                      filled: game.bossIntro > 0 ? game.bossArrival : 1,
                    ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    alignment: WrapAlignment.center,
                    children: [
                      if (game.shield)
                        const _Chip(Icons.shield_rounded, 'Escudo', _cyan),
                      if (game.duoActive)
                        _Chip(
                          Icons.pets_rounded,
                          'Dúo ${game.duoTimer.ceil()} s',
                          _pink,
                        ),
                      if (weapon != null)
                        _Chip(
                          Icons.keyboard_double_arrow_up_rounded,
                          '$weapon ${game.weaponTimer.ceil()} s',
                          const Color(0xff72e3c0),
                        ),
                      if (next != null)
                        _Chip(
                          Icons.upgrade_rounded,
                          '$next: otra lata y sube',
                          const Color(0xffc9b6ff),
                        ),
                      if (game.combo >= 3)
                        _Chip(
                          Icons.local_fire_department_rounded,
                          'Racha ×${game.combo}',
                          _gold,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BossBar extends StatelessWidget {
  const _BossBar({
    required this.boss,
    required this.name,
    required this.filled,
  });
  final SpaceEnemy boss;
  final String name;

  /// The bar fills up while the boss arrives.
  final double filled;

  @override
  Widget build(BuildContext context) {
    final angry = boss.hp <= boss.maxHp * .5;
    final color = angry ? const Color(0xffff9f43) : const Color(0xffff638b);
    return Semantics(
      label:
          'Jefe $name, ${(boss.hp * 100 / boss.maxHp).ceil()} % de vida'
          '${angry ? ', en furia' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 3, 10, 6),
        decoration: BoxDecoration(
          color: const Color(0xb3101940),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                angry ? '$name · ¡Furia!' : name,
                style: TextStyle(
                  color: angry ? const Color(0xffffc38a) : _gold,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 8,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LinearProgressIndicator(
                    value: (boss.hp / boss.maxHp).clamp(0.0, 1.0) * filled,
                    borderRadius: BorderRadius.circular(4),
                    backgroundColor: const Color(0xff3c2463),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                  // Here is where it loses its temper.
                  const Center(
                    child: SizedBox(
                      width: 2,
                      height: 8,
                      child: ColoredBox(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label, this.color);
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _night),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(
            color: _night,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

/// Movement under the left thumb, attack under the right one.
class SpaceControlsBar extends StatelessWidget {
  const SpaceControlsBar({
    super.key,
    required this.enabled,
    required this.miauCharge,
    required this.onMiau,
    required this.autoFire,
    required this.onLeftChanged,
    required this.onRightChanged,
    required this.onFireChanged,
    required this.onToggleAutoFire,
  });

  final bool enabled;
  final double miauCharge;
  final VoidCallback onMiau;
  final bool autoFire;
  final ValueChanged<bool> onLeftChanged;
  final ValueChanged<bool> onRightChanged;
  final ValueChanged<bool> onFireChanged;
  final VoidCallback onToggleAutoFire;

  @override
  Widget build(BuildContext context) => Container(
    color: _panel,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    alignment: Alignment.center,
    // On a tablet both thumbs still reach every button.
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = (constraints.maxWidth / 6.2).clamp(50.0, 80.0);
          return Row(
            children: [
              _HoldButton(
                size: size,
                label: 'Mover a la izquierda',
                icon: Icons.chevron_left_rounded,
                enabled: enabled,
                onHoldChanged: onLeftChanged,
              ),
              const SizedBox(width: 6),
              _HoldButton(
                size: size,
                label: 'Mover a la derecha',
                icon: Icons.chevron_right_rounded,
                enabled: enabled,
                onHoldChanged: onRightChanged,
              ),
              const Spacer(),
              _MiauButton(
                size: size,
                charge: miauCharge,
                onPressed: enabled && miauCharge >= 1 ? onMiau : null,
              ),
              const SizedBox(width: 6),
              _AutoButton(
                size: size,
                on: autoFire,
                onPressed: onToggleAutoFire,
              ),
              const SizedBox(width: 6),
              _HoldButton(
                size: size,
                label: 'Disparar',
                icon: Icons.keyboard_double_arrow_up_rounded,
                enabled: enabled,
                color: _pink,
                ink: _night,
                onHoldChanged: onFireChanged,
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Same shape for every button: lighter while pressed, faded when disabled.
ButtonStyle _padStyle(double size, Color color, Color ink) => ButtonStyle(
  fixedSize: WidgetStatePropertyAll(Size.square(size)),
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(size * .32)),
  ),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.disabled)
        ? color.withValues(alpha: .35)
        : states.contains(WidgetState.pressed)
        ? Color.lerp(color, Colors.white, .35)
        : color,
  ),
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.disabled) ? ink.withValues(alpha: .5) : ink,
  ),
);

class _AutoButton extends StatelessWidget {
  const _AutoButton({
    required this.size,
    required this.on,
    required this.onPressed,
  });
  final double size;
  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: on
        ? 'Disparo automático activado'
        : 'Disparo automático desactivado',
    style:
        _padStyle(
          size,
          const Color(0xff24316b),
          on ? _cyan : const Color(0xffc3cbea),
        ).copyWith(
          side: WidgetStatePropertyAll(
            BorderSide(color: on ? _cyan : Colors.white30, width: on ? 2 : 1),
          ),
        ),
    onPressed: onPressed,
    icon: SizedBox.square(
      dimension: size * .74,
      child: FittedBox(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              on ? Icons.autorenew_rounded : Icons.touch_app_rounded,
              size: 22,
            ),
            Text(
              on ? 'Auto' : 'Manual',
              style: TextStyle(
                color: on ? _cyan : const Color(0xffc3cbea),
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The cosmic paw: its ring fills up and it lights when ready.
class _MiauButton extends StatelessWidget {
  const _MiauButton({
    required this.size,
    required this.charge,
    required this.onPressed,
  });
  final double size, charge;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ready = charge >= 1;
    return Tooltip(
      message: ready
          ? 'Zarpazo cósmico listo'
          : 'Zarpazo cósmico, carga ${(charge * 10).floor() * 10} %',
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IconButton(
              iconSize: size * .5,
              style: IconButton.styleFrom(
                backgroundColor: _gold,
                disabledBackgroundColor: ready
                    ? _gold
                    : const Color(0xff24316b),
                foregroundColor: const Color(0xff2b1d3f),
                disabledForegroundColor: ready
                    ? const Color(0xff2b1d3f)
                    : const Color(0xffa9b8ec),
              ),
              onPressed: onPressed,
              icon: const Icon(Icons.pets_rounded),
            ),
            IgnorePointer(
              child: ExcludeSemantics(
                child: CircularProgressIndicator(
                  value: charge,
                  strokeWidth: 4,
                  color: const Color(0xffffe28a),
                  backgroundColor: Colors.white12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({
    required this.size,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onHoldChanged,
    this.color = const Color(0xff33458f),
    this.ink = Colors.white,
  });
  final Color color, ink;

  final double size;
  final String label;
  final IconData icon;
  final bool enabled;
  final ValueChanged<bool> onHoldChanged;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: enabled ? (_) => onHoldChanged(true) : null,
    onPointerUp: (_) => onHoldChanged(false),
    onPointerCancel: (_) => onHoldChanged(false),
    child: IconButton(
      tooltip: label,
      style: _padStyle(size, color, ink),
      iconSize: size * .66,
      onPressed: enabled ? () => onHoldChanged(false) : null,
      icon: Icon(icon),
    ),
  );
}
