import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'paw_art.dart';
import 'bloc_stickers.dart';
import 'cat_character.dart';
import 'motion_accents.dart';

enum ResultTheme { blocks, sweet, wordle, leap, football }

int _computeResultVariant({
  required ResultTheme game,
  required bool victory,
  required String title,
  required String detail,
  required String stat,
  String? word,
}) {
  var hash = 2166136261 ^ game.index;
  hash = (hash * 16777619) ^ (victory ? 131 : 257);
  for (final codeUnit in '$title|$detail|$stat|${word ?? ''}'.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash & 0x7fffffff;
}

/// Game-specific end card, also usable inside the leap game's paused overlay.
class GameResultCard extends StatelessWidget {
  final ResultTheme game;
  final bool victory;
  final String title, detail, stat, caption, again;
  final String? word;
  final Widget? objective;
  final VoidCallback onAgain, onHome;

  /// A second way on, between playing again and leaving.
  final String? other;
  final VoidCallback? onOther;
  final int? variant;

  /// Sticks a win or a record on Nuestro bloc.
  final Future<void> Function()? onKeep;
  const GameResultCard({
    this.onKeep,
    super.key,
    required this.game,
    this.victory = false,
    required this.title,
    required this.detail,
    required this.stat,
    required this.caption,
    required this.again,
    required this.onAgain,
    required this.onHome,
    this.word,
    this.objective,
    this.variant,
    this.other,
    this.onOther,
  });

  int get _resolvedVariant =>
      (variant ??
              _computeResultVariant(
                game: game,
                victory: victory,
                title: title,
                detail: detail,
                stat: stat,
                word: word,
              ))
          .abs();

  @override
  Widget build(BuildContext context) {
    final v = _resolvedVariant % 4;
    final baseColor = switch (game) {
      ResultTheme.blocks => const Color(0xff6141a8),
      ResultTheme.sweet => const Color(0xffad5183),
      ResultTheme.wordle => const Color(0xff258066),
      ResultTheme.leap => const Color(0xff365f99),
      ResultTheme.football => const Color(0xff2f7a4f),
    };
    final accentTint = switch (v) {
      0 => const Color(0xff1f2246),
      1 => const Color(0xff3c234d),
      2 => const Color(0xff193c46),
      _ => const Color(0xff422d26),
    };
    final color = Color.lerp(baseColor, accentTint, v == 0 ? 0.0 : .12)!;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final motif = switch ((game, v % 3)) {
      (ResultTheme.blocks, 0) => MotionMotif.glint,
      (ResultTheme.blocks, 1) => MotionMotif.paw,
      (ResultTheme.blocks, _) => MotionMotif.ribbon,
      (ResultTheme.sweet, 0) => MotionMotif.bubble,
      (ResultTheme.sweet, 1) => MotionMotif.glint,
      (ResultTheme.sweet, _) => MotionMotif.ribbon,
      (ResultTheme.wordle, 0) => MotionMotif.ribbon,
      (ResultTheme.wordle, 1) => MotionMotif.glint,
      (ResultTheme.wordle, _) => MotionMotif.leaf,
      (ResultTheme.leap, 0) => MotionMotif.paw,
      (ResultTheme.leap, 1) => MotionMotif.glint,
      (ResultTheme.leap, _) => MotionMotif.bubble,
      (ResultTheme.football, _) => MotionMotif.leaf,
    };
    final revealDuration = switch ((game, victory)) {
      (_, false) => 240,
      (ResultTheme.blocks, true) => 350,
      (ResultTheme.sweet, true) => 460,
      (ResultTheme.wordle, true) => 380,
      (ResultTheme.leap, true) => 430,
      (ResultTheme.football, true) => 400,
    };
    final maruAction = switch ((game, v)) {
      (ResultTheme.sweet, _) =>
        v.isEven ? CatAction.blocks : CatAction.collection,
      (ResultTheme.wordle, _) => v.isEven ? CatAction.notes : CatAction.pack,
      (ResultTheme.leap || ResultTheme.football, _) =>
        v.isEven ? CatAction.blocks : CatAction.idle,
      (ResultTheme.blocks, _) => v.isEven ? CatAction.blocks : CatAction.pack,
    };
    final ladyAction = switch ((game, v)) {
      (ResultTheme.sweet, _) => v.isEven ? CatAction.pack : CatAction.blocks,
      (ResultTheme.wordle, _) =>
        v.isEven ? CatAction.collection : CatAction.notes,
      (ResultTheme.leap || ResultTheme.football, _) =>
        v.isEven ? CatAction.collection : CatAction.pack,
      (ResultTheme.blocks, _) => v.isEven ? CatAction.notes : CatAction.blocks,
    };
    final maruTurn = switch (v) {
      0 => 0.0,
      1 => 0.22,
      2 => -0.18,
      _ => 0.14,
    };
    final ladyTurn = switch (v) {
      0 => 0.0,
      1 => -0.22,
      2 => 0.18,
      _ => -0.14,
    };
    final moodLabel = victory
        ? const [
            '¡Patitas brillantes!',
            '¡Súper dúo!',
            '¡Estrella del rincón!',
            '¡Pura energía felina!',
          ][v]
        : const [
            '¡Un intento más!',
            '¡Maru y Lady confían!',
            '¡Casi casi!',
            '¡A recargar bigotes!',
          ][v];
    final moodIcon = victory
        ? const [
            Icons.auto_awesome_rounded,
            Icons.pets_rounded,
            Icons.workspace_premium_rounded,
            Icons.celebration_rounded,
          ][v]
        : const [
            Icons.favorite_border_rounded,
            Icons.pets_rounded,
            Icons.bolt_rounded,
            Icons.coffee_rounded,
          ][v];
    final beginAlign = switch (v) {
      0 => Alignment.topLeft,
      1 => Alignment.topRight,
      2 => Alignment.topCenter,
      _ => Alignment.centerLeft,
    };
    final endAlign = switch (v) {
      0 => Alignment.bottomRight,
      1 => Alignment.bottomLeft,
      2 => Alignment.bottomCenter,
      _ => Alignment.bottomRight,
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Material(
          color: const Color(0xfffffaf1),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: beginAlign,
                      end: endAlign,
                      colors: [color, Color.lerp(color, accentTint, .48)!],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ResultBackdropPainter(
                            variant: v,
                            victory: victory,
                            accent: baseColor,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: .28),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    moodIcon,
                                    size: 14,
                                    color: const Color(0xffffe6a3),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      moodLabel,
                                      style: const TextStyle(
                                        color: Color(0xfffff2cf),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              detail,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xfff2e8ff)),
                            ),
                            const SizedBox(height: 15),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                CatActor(
                                  cat: CatKind.maru,
                                  size: 76,
                                  action: maruAction,
                                  showLabel: false,
                                  active: victory,
                                  munching: victory && v == 2,
                                  crying: !victory,
                                  turn: maruTurn,
                                ),
                                Flexible(
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: 1),
                                    duration: reducedMotion
                                        ? Duration.zero
                                        : Duration(
                                            milliseconds: revealDuration,
                                          ),
                                    builder: (_, t, child) => Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        _reveal(reducedMotion ? 1 : t, child!),
                                        if (!reducedMotion)
                                          Positioned.fill(
                                            child: MotionAccent(
                                              progress: t,
                                              motif: victory
                                                  ? motif
                                                  : MotionMotif.ring,
                                              color: victory
                                                  ? const Color(0xffffe2a0)
                                                  : const Color(0x88f1dcf4),
                                              origin: const Alignment(.16, .56),
                                              variant: _resolvedVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                    child: _ResultEmblem(
                                      game: game,
                                      word: word,
                                      victory: victory,
                                      color: color,
                                      variant: v,
                                    ),
                                  ),
                                ),
                                CatActor(
                                  cat: CatKind.lady,
                                  size: 76,
                                  action: ladyAction,
                                  showLabel: false,
                                  active: victory || v == 3,
                                  munching: victory && v == 1,
                                  crying: !victory && v != 3,
                                  turn: ladyTurn,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      if (v.isOdd)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: color.withValues(alpha: .22),
                            ),
                          ),
                          child: Text(
                            stat,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: color,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else
                        Text(
                          stat,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: color,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      const SizedBox(height: 9),
                      if (objective != null) ...[
                        objective!,
                        const SizedBox(height: 12),
                      ],
                      Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xff5d6c63),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: color,
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: onAgain,
                          icon: Icon(
                            victory
                                ? Icons.arrow_forward_rounded
                                : Icons.replay_rounded,
                          ),
                          label: Text(again),
                        ),
                      ),
                      if (onKeep case final keep?)
                        KeepMemoryButton(onKeep: keep),
                      if (other case final String label)
                        TextButton(
                          key: const ValueKey('result-other'),
                          onPressed: onOther,
                          child: Text(label, textAlign: TextAlign.center),
                        ),
                      TextButton.icon(
                        onPressed: onHome,
                        icon: const Icon(Icons.home_rounded, size: 20),
                        label: const Text('Volver al rincón'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _reveal(double t, Widget emblem) {
    final remaining = 1 - Curves.easeOutCubic.transform(t);
    if (!victory) {
      return Opacity(opacity: 1 - remaining * .35, child: emblem);
    }
    return switch (game) {
      ResultTheme.blocks => Transform.translate(
        offset: Offset(0, -12 * remaining),
        child: Transform.scale(scale: 1 - .16 * remaining, child: emblem),
      ),
      ResultTheme.sweet => Transform.rotate(
        angle: -.2 * remaining,
        child: Transform.scale(
          scale: .68 + .32 * Curves.easeOutBack.transform(t),
          child: emblem,
        ),
      ),
      ResultTheme.wordle => Transform.translate(
        offset: Offset(-12 * remaining, 0),
        child: Opacity(opacity: 1 - .7 * remaining, child: emblem),
      ),
      ResultTheme.leap || ResultTheme.football => Transform.translate(
        offset: Offset(0, 20 * (1 - Curves.easeOutBack.transform(t))),
        child: emblem,
      ),
    };
  }
}

class _ResultEmblem extends StatelessWidget {
  final ResultTheme game;
  final String? word;
  final Color color;
  final bool victory;
  final int variant;
  const _ResultEmblem({
    required this.game,
    required this.word,
    required this.color,
    required this.victory,
    required this.variant,
  });
  @override
  Widget build(BuildContext context) {
    if (game == ResultTheme.wordle) {
      final answer = word ?? 'GATOS';
      final roundRadius = variant == 1 ? 10.0 : (variant == 3 ? 4.0 : 6.0);
      final tileBg = victory
          ? switch (variant) {
              1 => const Color(0xff2d8267),
              2 => const Color(0xff357359),
              3 => const Color(0xff226d5c),
              _ => const Color(0xff327659),
            }
          : switch (variant) {
              1 => const Color(0xff5b4a70),
              2 => const Color(0xff6b4d63),
              _ => const Color(0xff62506c),
            };
      return Semantics(
        label: 'Palabra: $answer',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < answer.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Transform.rotate(
                    angle: variant == 2 ? (i.isEven ? -.045 : .045) : 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tileBg,
                        borderRadius: BorderRadius.circular(roundRadius),
                        border: Border.all(
                          color: victory
                              ? const Color(0xff9ee2bc)
                              : const Color(0xffead9ef),
                        ),
                        boxShadow: variant == 3
                            ? const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 6,
                        ),
                        child: Text(
                          answer[i],
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 19,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    if (game == ResultTheme.blocks) {
      final darkCells = switch (variant) {
        1 => const {0, 2, 6, 8},
        2 => const {1, 3, 5, 7},
        3 => const {0, 4, 8},
        _ => const {2, 5},
      };
      final centerIcon = switch (variant) {
        1 => Icons.star_rounded,
        2 => Icons.auto_awesome_rounded,
        3 => Icons.favorite_rounded,
        _ => Icons.pets,
      };
      return SizedBox(
        width: 80,
        height: 80,
        child: GridView.count(
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
          children: [
            for (var i = 0; i < 9; i++)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(variant == 1 ? 8 : 5),
                  gradient: LinearGradient(
                    colors: darkCells.contains(i)
                        ? [const Color(0xff756090), const Color(0xff44355b)]
                        : variant == 2
                        ? [const Color(0xff9cf2d6), const Color(0xff4fc4a6)]
                        : [const Color(0xffffdc7f), const Color(0xffefa457)],
                  ),
                ),
                child: i == 4
                    ? Icon(centerIcon, size: 19, color: Colors.white)
                    : null,
              ),
          ],
        ),
      );
    }
    if (game == ResultTheme.sweet) {
      return SizedBox(
        width: 80,
        height: 90,
        child: CustomPaint(painter: _SweetEmblem(variant: variant)),
      );
    }
    final leapIcon = game == ResultTheme.football
        ? Icons.sports_soccer_rounded
        : victory
        ? switch (variant) {
            1 => Icons.stars_rounded,
            2 => Icons.cloud_done_rounded,
            3 => Icons.workspace_premium_rounded,
            _ => Icons.rocket_launch_rounded,
          }
        : switch (variant) {
            1 => Icons.cloud_queue_rounded,
            2 => Icons.terrain_rounded,
            3 => Icons.auto_awesome_rounded,
            _ => Icons.rocket_launch_rounded,
          };
    final badgeShape = variant == 1 ? BoxShape.circle : BoxShape.rectangle;
    return Transform.rotate(
      angle: variant == 3 ? -.08 : 0,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          shape: badgeShape,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: .22),
              Colors.white.withValues(alpha: .09),
            ],
          ),
          borderRadius: badgeShape == BoxShape.circle
              ? null
              : BorderRadius.circular(variant == 2 ? 16 : 25),
          border: Border.all(
            color: const Color(0xffffe29e).withValues(alpha: .42),
            width: 1.5,
          ),
        ),
        child: Icon(
          leapIcon,
          size: 46,
          color: variant == 2
              ? const Color(0xffbdeeff)
              : const Color(0xffffdd8c),
        ),
      ),
    );
  }
}

Future<bool?> showGameResult(
  BuildContext context, {
  required ResultTheme game,
  bool victory = false,
  required String title,
  required String detail,
  required String stat,
  required String caption,
  required String again,
  String? word,
  Widget? objective,
  int? variant,
  Future<void> Function()? onKeep,

  /// A second way on, such as going back to playing freely.
  String? other,
  VoidCallback? onOther,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (context) => PopScope(
    canPop: false,
    child: Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: GameResultCard(
        game: game,
        victory: victory,
        title: title,
        detail: detail,
        stat: stat,
        caption: caption,
        again: again,
        word: word,
        objective: objective,
        variant: variant,
        onKeep: onKeep,
        onAgain: () => Navigator.pop(context, true),
        onHome: () => Navigator.pop(context, false),
        other: other,
        onOther: () {
          onOther?.call();
          Navigator.pop(context, false);
        },
      ),
    ),
  ),
);

class _ResultBackdropPainter extends CustomPainter {
  final int variant;
  final bool victory;
  final Color accent;
  const _ResultBackdropPainter({
    required this.variant,
    required this.victory,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final softWhite = Paint()..color = Colors.white.withValues(alpha: .09);
    final sparkleGold = Paint()
      ..color = (victory ? const Color(0xffffe599) : const Color(0xffdce9ff))
          .withValues(alpha: .24);
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: .11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Soft radial highlight shifted per variant.
    final center = switch (variant) {
      1 => Offset(size.width * .18, size.height * .26),
      2 => Offset(size.width * .82, size.height * .22),
      3 => Offset(size.width * .5, size.height * .15),
      _ => Offset(size.width * .5, size.height * .55),
    };
    canvas.drawCircle(
      center,
      size.width * .36,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                Colors.white.withValues(alpha: .14),
                accent.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: size.width * .36),
            ),
    );

    if (variant == 0) {
      // Constelacion estelar
      final stars = [
        Offset(size.width * .12, size.height * .24),
        Offset(size.width * .88, size.height * .26),
        Offset(size.width * .16, size.height * .78),
        Offset(size.width * .84, size.height * .76),
        Offset(size.width * .5, size.height * .12),
      ];
      for (var i = 0; i < stars.length; i++) {
        _drawStar(canvas, stars[i], 4.0 + (i % 2) * 2.5, sparkleGold);
      }
      canvas.drawCircle(
        Offset(size.width * .5, size.height * .56),
        54,
        ringPaint,
      );
    } else if (variant == 1) {
      // Huellitas de patitas diagonales
      final paws = [
        Offset(size.width * .13, size.height * .28),
        Offset(size.width * .86, size.height * .22),
        Offset(size.width * .18, size.height * .78),
        Offset(size.width * .82, size.height * .78),
      ];
      for (var i = 0; i < paws.length; i++) {
        paintPawMark(
          canvas,
          paws[i],
          18,
          softWhite.color,
          angle: i.isEven ? -.32 : .32,
        );
      }
    } else if (variant == 2) {
      // Serpentinas / gotitas suaves
      final ribbonPaint = Paint()
        ..color = Colors.white.withValues(alpha: .13)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(size.width * .06, size.height * .22)
          ..quadraticBezierTo(
            size.width * .18,
            size.height * .12,
            size.width * .28,
            size.height * .26,
          ),
        ribbonPaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(size.width * .72, size.height * .24)
          ..quadraticBezierTo(
            size.width * .84,
            size.height * .11,
            size.width * .94,
            size.height * .25,
          ),
        ribbonPaint,
      );
      for (var i = 0; i < 6; i++) {
        final angle = i * math.pi / 3;
        canvas.drawCircle(
          Offset(
            size.width * .5 + math.cos(angle) * (size.width * .36),
            size.height * .55 + math.sin(angle) * (size.height * .28),
          ),
          3 + (i % 2) * 1.5,
          sparkleGold,
        );
      }
    } else {
      // Aura prismatica y rombos
      for (var r = 34.0; r <= 78.0; r += 22.0) {
        canvas.drawCircle(
          Offset(size.width * .5, size.height * .58),
          r,
          ringPaint,
        );
      }
      final diamonds = [
        Offset(size.width * .14, size.height * .32),
        Offset(size.width * .86, size.height * .32),
        Offset(size.width * .22, size.height * .76),
        Offset(size.width * .78, size.height * .76),
      ];
      for (final d in diamonds) {
        canvas.drawPath(
          Path()
            ..moveTo(d.dx, d.dy - 6)
            ..lineTo(d.dx + 5, d.dy)
            ..lineTo(d.dx, d.dy + 6)
            ..lineTo(d.dx - 5, d.dy)
            ..close(),
          sparkleGold,
        );
      }
    }
  }

  void _drawStar(Canvas canvas, Offset at, double r, Paint paint) {
    final p = Path()
      ..moveTo(at.dx, at.dy - r)
      ..lineTo(at.dx + r * .35, at.dy - r * .35)
      ..lineTo(at.dx + r, at.dy)
      ..lineTo(at.dx + r * .35, at.dy + r * .35)
      ..lineTo(at.dx, at.dy + r)
      ..lineTo(at.dx - r * .35, at.dy + r * .35)
      ..lineTo(at.dx - r, at.dy)
      ..lineTo(at.dx - r * .35, at.dy - r * .35)
      ..close();
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(_ResultBackdropPainter old) =>
      old.variant != variant || old.victory != victory || old.accent != accent;
}

class _SweetEmblem extends CustomPainter {
  final int variant;
  const _SweetEmblem({this.variant = 0});
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 80, size.height / 90);
    final ink = Paint();
    final bagColor = switch (variant) {
      1 => const Color(0xff9dd2ee),
      2 => const Color(0xfff1a4c6),
      3 => const Color(0xffa7d9b0),
      _ => const Color(0xffce90d9),
    };
    final bagInner = Color.lerp(bagColor, Colors.white, .45)!;
    final bagDark = Color.lerp(bagColor, const Color(0xff422959), .32)!;
    c.drawOval(
      const Rect.fromLTWH(2, 7, 30, 22),
      ink
        ..color = variant == 2
            ? const Color(0xffff9a76)
            : const Color(0xffffb764),
    );
    c.drawPath(
      Path()
        ..moveTo(27, 18)
        ..lineTo(39, 7)
        ..lineTo(39, 28)
        ..close(),
      ink,
    );
    c.drawCircle(const Offset(10, 14), 2, ink..color = Colors.white);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(15, 40, 46, 43),
        const Radius.circular(13),
      ),
      ink..color = bagColor,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 44, 35, 27),
        const Radius.circular(9),
      ),
      ink..color = bagInner,
    );
    c.drawPath(
      Path()
        ..moveTo(36, 46)
        ..quadraticBezierTo(26, 59, 31, 65)
        ..quadraticBezierTo(38, 71, 45, 65)
        ..quadraticBezierTo(50, 59, 40, 46)
        ..close(),
      ink..color = bagDark,
    );
    for (final at in [
      const Offset(28, 51),
      const Offset(33, 47),
      const Offset(43, 47),
      const Offset(48, 51),
    ]) {
      c.drawCircle(at, 2.5, ink);
    }
    c.translate(59, 18);
    c.rotate(variant.isEven ? .3 : -.25);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-6, -13, 12, 39),
        const Radius.circular(4),
      ),
      ink
        ..color = variant == 1
            ? const Color(0xff84d8d8)
            : const Color(0xffff94b4),
    );
    c.drawRect(
      const Rect.fromLTWH(-5, 5, 10, 6),
      ink..color = const Color(0xffffe4c8),
    );
    c.drawLine(
      const Offset(-4, -8),
      const Offset(4, -8),
      ink
        ..color = Colors.white
        ..strokeWidth = 2,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_SweetEmblem oldDelegate) =>
      oldDelegate.variant != variant;
}
