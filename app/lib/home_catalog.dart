import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'juice.dart';
import 'app_theme.dart';
import 'christmas_decor.dart';

enum HomeGameArtKind {
  blocks,
  wordle,
  candy,
  leap,
  spaceInvaders,
  bomber,
  luckyPalace,
  scratch,
  golf,
  zombies,
  football,
}

class HomeGameEntry {
  const HomeGameEntry({
    required this.id,
    required this.route,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.colors,
    required this.accent,
    required this.art,
    this.showLeaderboard = false,
  });

  final String id;
  final String route;
  final String eyebrow;
  final String title;
  final String description;
  final List<Color> colors;
  final Color accent;
  final HomeGameArtKind art;
  final bool showLeaderboard;
}

/// Complete game catalog shown on Inicio, including patio favorites so every
/// playable mode is discoverable from the main screen.
/// All gradient stops are tuned to maintain >= 4.5:1 contrast with white text.
const homeGameCatalog = <HomeGameEntry>[
  HomeGameEntry(
    id: 'blocks-v1',
    route: '/blocks',
    eyebrow: 'CLÁSICO DE BLOQUES',
    title: 'Block Blaster Maru Editions',
    description: 'Completa líneas, encadena combos y gana moneditas.',
    colors: [Color(0xff1f4a3c), Color(0xff2f6856)],
    accent: Color(0xffedd8a6),
    art: HomeGameArtKind.blocks,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'wordlady',
    route: '/wordle',
    eyebrow: 'PALABRAS',
    title: 'Wordlady',
    description: 'Cinco letras, seis intentos y Lady como compañera.',
    colors: [Color(0xff4a2d78), Color(0xff6d48a1)],
    accent: Color(0xffffe29a),
    art: HomeGameArtKind.wordle,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'candy-churu-cat',
    route: '/sweet',
    eyebrow: 'DULCE DESAFÍO',
    title: 'Candy Churu Cat',
    description: 'Combina premios, crea especiales y limpia gelatinas.',
    colors: [Color(0xff84274d), Color(0xffa4305f)],
    accent: Color(0xffffe7a0),
    art: HomeGameArtKind.candy,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'ascenso-maruzon',
    route: '/leap',
    eyebrow: 'AVENTURA VERTICAL',
    title: 'Ascenso Maruzon',
    description: 'Sube hasta el espacio, recoge monedas y domina los cielos.',
    colors: [Color(0xff1b3d69), Color(0xff2d5e99)],
    accent: Color(0xffb8f0ff),
    art: HomeGameArtKind.leap,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'miau-invaders',
    route: '/space-invaders',
    eyebrow: 'ESPACIO GATUNO',
    title: 'Miau Invaders',
    description:
        'Pilotea con Maru o Lady, mejora disparos y activa refuerzo dúo.',
    colors: [Color(0xff18224a), Color(0xff2b3872)],
    accent: Color(0xffa9f4ff),
    art: HomeGameArtKind.spaceInvaders,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'marus-zombies',
    route: '/marus-zombies',
    eyebrow: 'DEFENSA DEL PATIO',
    title: 'Marus vs Zombies',
    description: 'Defiende el jardín en campaña de mundos junto a Maru y Lady.',
    colors: [Color(0xff29422e), Color(0xff44613b)],
    accent: Color(0xffdff5a2),
    art: HomeGameArtKind.zombies,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'football',
    route: '/goal',
    eyebrow: 'PATIO · PENALES',
    title: 'Fútbol de patitas',
    description:
        'Patea al arco bajo el clima del patio y suma rachas de goles.',
    colors: [Color(0xff1a4b37), Color(0xff2b6e4a)],
    accent: Color(0xffe9f7b5),
    art: HomeGameArtKind.football,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'bomber-miau',
    route: '/bomber',
    eyebrow: 'DUELO DE PATITAS',
    title: 'Bomber Miau',
    description: 'Cuatro arenas, seis poderes y cuatro gatos contra la IA.',
    colors: [Color(0xff234754), Color(0xff3e5b7a)],
    accent: Color(0xffffe2a0),
    art: HomeGameArtKind.bomber,
    showLeaderboard: true,
  ),
  HomeGameEntry(
    id: 'lucky-palace',
    route: '/lucky-palace',
    eyebrow: 'CASINO GATUNO',
    title: 'Lucky Palace',
    description: 'Gira los rodillos y canjea fichas por monedas y ropa.',
    colors: [Color(0xff451d47), Color(0xff752248)],
    accent: Color(0xffffe9ad),
    art: HomeGameArtKind.luckyPalace,
  ),
  HomeGameEntry(
    id: 'lucky-palace-scratch',
    route: '/lucky-palace/scratch',
    eyebrow: 'RASPES Y PREMIOS',
    title: 'Patita de la Suerte',
    description: 'Raspa tu boleto, junta fichas y desbloquea premios únicos.',
    colors: [Color(0xff4f2459), Color(0xff823260)],
    accent: Color(0xffffe9ad),
    art: HomeGameArtKind.scratch,
  ),
  HomeGameEntry(
    id: 'uncanny-cat-golf',
    route: '/uncanny-golf',
    eyebrow: 'GOLF ARCADE',
    title: 'Uncanny Cat Golf',
    description: kIsWeb
        ? 'Solo en la app de Android: el navegador no puede abrirlo.'
        : 'Mapas originales en horizontal con controles táctiles.',
    colors: [Color(0xff183940), Color(0xff255e52)],
    accent: Color(0xffa8ffea),
    art: HomeGameArtKind.golf,
  ),
];

HomeGameEntry? homeGameById(String? id) {
  if (id == null) return null;
  for (final game in homeGameCatalog) {
    if (game.id == id) return game;
  }
  return null;
}

/// Compact "Seguir jugando" hero banner placed right below the cat room.
class HomeContinueCard extends StatelessWidget {
  const HomeContinueCard({
    super.key,
    required this.game,
    required this.hasHistory,
    required this.subtitle,
    required this.actionLabel,
    required this.onPlay,
    this.onLeaderboard,
  });

  final HomeGameEntry game;
  final bool hasHistory;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onPlay;
  final VoidCallback? onLeaderboard;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('home-continue-card'),
          onTap: onPlay,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: game.colors,
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: [
                BoxShadow(
                  color: game.colors.first.withValues(alpha: .22),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: ChristmasGameCornerPainter(
                          accentColor: game.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ExcludeSemantics(
                        child: HomeGameArt(kind: game.art, size: 60),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hasHistory ? 'SEGUIR JUGANDO' : 'RECOMENDADO HOY',
                              style: TextStyle(
                                color: game.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              hasHistory
                                  ? 'Última partida: ${game.title}'
                                  : 'Tu partida de hoy',
                              style: AppTheme.heading(17, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: Color(0xfff4f7f5),
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: AppSpace.sm),
                            Wrap(
                              spacing: AppSpace.sm,
                              runSpacing: AppSpace.sm,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: game.accent,
                                    foregroundColor: AppColors.ink,
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: onPlay,
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 20,
                                  ),
                                  label: Text(
                                    actionLabel,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (onLeaderboard != null)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      backgroundColor: AppColors.scrimDark,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(48, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.md,
                                        ),
                                      ),
                                    ),
                                    onPressed: onLeaderboard,
                                    icon: const Icon(
                                      Icons.leaderboard_outlined,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      'Ver clasificación',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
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
}

/// Adaptive 1 / 2 / 3 column grid using IntrinsicHeight rows so cards grow
/// cleanly with 200% text scaling instead of clipping against fixed aspect ratios.
class HomeGameGrid extends StatelessWidget {
  const HomeGameGrid({
    super.key,
    required this.games,
    required this.recordOf,
    required this.blockInProgress,
    required this.onPlay,
    required this.onLeaderboard,
  });

  final List<HomeGameEntry> games;
  final String? Function(String id) recordOf;
  final bool blockInProgress;
  final void Function(HomeGameEntry game) onPlay;
  final void Function(HomeGameEntry game) onLeaderboard;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = constraints.maxWidth >= 560 && textScale < 1.35
            ? 3
            : constraints.maxWidth >= 350 && textScale < 1.35
            ? 2
            : 1;
        final rows = <Widget>[];
        for (var i = 0; i < games.length; i += columns) {
          final slice = games.sublist(i, (i + columns).clamp(0, games.length));
          if (columns == 1) {
            rows.add(
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: _HomeGameTile(
                  game: slice.first,
                  extraSubtitle: recordOf(slice.first.id),
                  ctaLabel: slice.first.id == 'blocks-v1' && blockInProgress
                      ? 'Retomar'
                      : 'Jugar',
                  onPlay: () => onPlay(slice.first),
                  onLeaderboard: slice.first.showLeaderboard
                      ? () => onLeaderboard(slice.first)
                      : null,
                ),
              ),
            );
          } else {
            rows.add(
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var col = 0; col < columns; col++) ...[
                        if (col > 0) const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: col < slice.length
                              ? _HomeGameTile(
                                  game: slice[col],
                                  extraSubtitle: recordOf(slice[col].id),
                                  ctaLabel:
                                      slice[col].id == 'blocks-v1' &&
                                          blockInProgress
                                      ? 'Retomar'
                                      : 'Jugar',
                                  onPlay: () => onPlay(slice[col]),
                                  onLeaderboard: slice[col].showLeaderboard
                                      ? () => onLeaderboard(slice[col])
                                      : null,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _HomeGameTile extends StatelessWidget {
  const _HomeGameTile({
    required this.game,
    required this.ctaLabel,
    required this.onPlay,
    this.extraSubtitle,
    this.onLeaderboard,
  });

  final HomeGameEntry game;
  final String ctaLabel;
  final String? extraSubtitle;
  final VoidCallback onPlay;
  final VoidCallback? onLeaderboard;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('game-card-${game.id}'),
          onTap: onPlay,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: game.colors,
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: [
                BoxShadow(
                  color: game.colors.first.withValues(alpha: .22),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: ChristmasGameCornerPainter(
                          accentColor: game.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              ExcludeSemantics(
                                child: HomeGameArt(kind: game.art, size: 48),
                              ),
                              if (onLeaderboard != null)
                                IconButton(
                                  tooltip: 'Clasificación · ${game.title}',
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.scrimDark,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(48, 48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.md,
                                      ),
                                    ),
                                  ),
                                  onPressed: onLeaderboard,
                                  icon: const Icon(
                                    Icons.leaderboard_outlined,
                                    size: 20,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(
                            game.eyebrow,
                            style: TextStyle(
                              color: game.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .8,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            game.title,
                            style: AppTheme.heading(
                              18,
                              color: Colors.white,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            extraSubtitle == null
                                ? game.description
                                : '${game.description}\n$extraSubtitle',
                            style: const TextStyle(
                              color: Color(0xfff4f7f5),
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.md),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: game.accent,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_arrow_rounded,
                                color: AppColors.ink,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                ctaLabel,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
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
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom artwork emblem for each game card, combining bundled game illustrations
/// with lightweight vector painters instead of faint generic Material icons.
class HomeGameArt extends StatelessWidget {
  const HomeGameArt({super.key, required this.kind, this.size = 52});

  final HomeGameArtKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final decodePx = (size * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(48, 256);
    Widget frame(Widget child) => Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withValues(alpha: .28)),
      ),
      child: child,
    );

    return switch (kind) {
      HomeGameArtKind.candy => frame(
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/churu_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
            Positioned(
              right: -4,
              bottom: -4,
              width: size * .46,
              height: size * .46,
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/candy_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
      HomeGameArtKind.leap => frame(
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/gato_cohete.png',
            cacheWidth: decodePx,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ),
      HomeGameArtKind.luckyPalace => frame(
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/seven_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
            Positioned(
              right: -4,
              top: -4,
              width: size * .44,
              height: size * .44,
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/crown_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
      HomeGameArtKind.scratch => frame(
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/scratch_ticket_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
            Positioned(
              right: -3,
              bottom: -3,
              width: size * .42,
              height: size * .42,
              child: Image.asset(
                'assets/lucky_palace/scratch/symbols/png/paw_128.png',
                cacheWidth: decodePx,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
      _ => frame(CustomPaint(painter: _HomeArtPainter(kind))),
    };
  }
}

class _HomeArtPainter extends CustomPainter {
  const _HomeArtPainter(this.kind);
  final HomeGameArtKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (kind) {
      case HomeGameArtKind.blocks:
        final cell = w / 3.4;
        final cells = <(int, int, Color)>[
          (0, 0, const Color(0xffff7b36)),
          (1, 0, const Color(0xffffbd3c)),
          (1, 1, const Color(0xff38df8b)),
          (2, 1, const Color(0xff32c8ff)),
          (0, 2, const Color(0xffff6482)),
          (1, 2, const Color(0xffbd7cff)),
          (2, 2, const Color(0xfff5e94f)),
        ];
        final ox = (w - cell * 3) / 2;
        final oy = (h - cell * 3) / 2;
        for (final (gx, gy, color) in cells) {
          final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              ox + gx * cell + 1,
              oy + gy * cell + 1,
              cell - 2,
              cell - 2,
            ),
            const Radius.circular(3.5),
          );
          canvas.drawRRect(rect, Paint()..color = color);
          canvas.drawRRect(
            rect,
            Paint()
              ..color = Colors.white.withValues(alpha: .35)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
      case HomeGameArtKind.wordle:
        final tile = w / 3.4;
        final ox = (w - tile * 3) / 2;
        final oy = (h - tile * 2.2) / 2;
        const rows = [
          [Color(0xff52b788), Color(0xffe9c46a), Color(0xff7f6a9e)],
          [Color(0xff52b788), Color(0xff52b788), Color(0xff52b788)],
        ];
        for (var r = 0; r < rows.length; r++) {
          for (var c = 0; c < 3; c++) {
            final rect = RRect.fromRectAndRadius(
              Rect.fromLTWH(
                ox + c * tile + 1,
                oy + r * (tile + 2),
                tile - 2,
                tile - 2,
              ),
              const Radius.circular(3.5),
            );
            canvas.drawRRect(rect, Paint()..color = rows[r][c]);
          }
        }
      case HomeGameArtKind.bomber:
        final center = Offset(w * .48, h * .58);
        final r = w * .31;
        canvas.drawCircle(center, r, Paint()..color = const Color(0xff1e293b));
        canvas.drawCircle(
          Offset(center.dx - r * .3, center.dy - r * .25),
          r * .22,
          Paint()..color = Colors.white.withValues(alpha: .35),
        );
        final fuse = Path()
          ..moveTo(center.dx + r * .35, center.dy - r * .82)
          ..quadraticBezierTo(w * .74, h * .14, w * .84, h * .24);
        canvas.drawPath(
          fuse,
          Paint()
            ..color = const Color(0xffffe2a0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          Offset(w * .85, h * .24),
          w * .11,
          Paint()..color = const Color(0xffff7b36),
        );
        canvas.drawCircle(
          Offset(w * .85, h * .24),
          w * .055,
          Paint()..color = const Color(0xfffff3b0),
        );
      case HomeGameArtKind.golf:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * .5, h * .78),
            width: w * .82,
            height: h * .28,
          ),
          Paint()..color = const Color(0xff4cd499),
        );
        canvas.drawLine(
          Offset(w * .58, h * .76),
          Offset(w * .58, h * .18),
          Paint()
            ..color = Colors.white
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
        final flag = Path()
          ..moveTo(w * .58, h * .18)
          ..lineTo(w * .88, h * .30)
          ..lineTo(w * .58, h * .42)
          ..close();
        canvas.drawPath(flag, Paint()..color = const Color(0xffff6b6b));
        canvas.drawCircle(
          Offset(w * .32, h * .74),
          w * .11,
          Paint()..color = Colors.white,
        );
      case HomeGameArtKind.zombies:
        final shield = Path()
          ..moveTo(w * .5, h * .10)
          ..lineTo(w * .84, h * .24)
          ..lineTo(w * .78, h * .64)
          ..quadraticBezierTo(w * .5, h * .92, w * .5, h * .92)
          ..quadraticBezierTo(w * .5, h * .92, w * .22, h * .64)
          ..lineTo(w * .16, h * .24)
          ..close();
        canvas.drawPath(shield, Paint()..color = const Color(0xff9ad96e));
        canvas.drawPath(
          shield,
          Paint()
            ..color = const Color(0xff233d20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawCircle(
          Offset(w * .5, h * .56),
          w * .14,
          Paint()..color = const Color(0xff233d20),
        );
        for (final toe in [
          Offset(w * .35, h * .38),
          Offset(w * .5, h * .32),
          Offset(w * .65, h * .38),
        ]) {
          canvas.drawCircle(
            toe,
            w * .06,
            Paint()..color = const Color(0xff233d20),
          );
        }
      case HomeGameArtKind.football:
        final c = Offset(w * .5, h * .5);
        final r = w * .38;
        canvas.drawCircle(c, r, Paint()..color = Colors.white);
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = const Color(0xff1e3c33)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final patch = Path()
          ..moveTo(c.dx, c.dy - r * .36)
          ..lineTo(c.dx + r * .34, c.dy - r * .10)
          ..lineTo(c.dx + r * .21, c.dy + r * .30)
          ..lineTo(c.dx - r * .21, c.dy + r * .30)
          ..lineTo(c.dx - r * .34, c.dy - r * .10)
          ..close();
        canvas.drawPath(patch, Paint()..color = const Color(0xff1e3c33));
      case HomeGameArtKind.spaceInvaders:
        // Retro saucer invader + cat fighter emblem
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w * .5, h * .34),
            width: w * .68,
            height: h * .24,
          ),
          Paint()..color = const Color(0xff67d964),
        );
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(w * .5, h * .29),
            width: w * .42,
            height: h * .28,
          ),
          3.1416,
          3.1416,
          true,
          Paint()..color = const Color(0xffa9f4ff),
        );
        final ship = Path()
          ..moveTo(w * .5, h * .52)
          ..lineTo(w * .78, h * .82)
          ..lineTo(w * .22, h * .82)
          ..close();
        canvas.drawPath(ship, Paint()..color = const Color(0xffff84c6));
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * .5, h * .46),
            width: w * .09,
            height: h * .14,
          ),
          Paint()..color = const Color(0xffffe67d),
        );
      case HomeGameArtKind.candy:
      case HomeGameArtKind.leap:
      case HomeGameArtKind.luckyPalace:
      case HomeGameArtKind.scratch:
        break;
    }
  }

  @override
  bool shouldRepaint(_HomeArtPainter oldDelegate) => oldDelegate.kind != kind;
}
