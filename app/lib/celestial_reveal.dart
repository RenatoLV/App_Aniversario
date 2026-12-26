import 'bloc_stickers.dart';
import 'pack_destination.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cat_character.dart';
import 'card_foil.dart';
import 'card_media.dart';
import 'card_reveal_art.dart' show CopySeal;
import 'store.dart';
import 'game_audio.dart';
import 'celestial_scenes.dart';
import 'pack_styles.dart';

class CelestialRevealDialog extends StatefulWidget {
  final int cardId, copies;
  final bool? fresh;
  final int? queuePosition, queueCount;
  final String collectionId;
  final CardFinish finish;

  /// Which arrival to play; without one, the next that hasn't been seen.
  final CelestialScene? scene;

  /// Sticks the card on the bloc.
  final Future<void> Function()? onKeep;
  const CelestialRevealDialog({
    super.key,
    required this.cardId,
    this.queuePosition,
    this.queueCount,
    required this.copies,
    this.fresh,
    required this.collectionId,
    this.finish = CardFinish.normal,
    this.scene,
    this.onKeep,
  });
  @override
  State<CelestialRevealDialog> createState() => _CelestialRevealDialogState();
}

class _CelestialRevealDialogState extends State<CelestialRevealDialog>
    with TickerProviderStateMixin {
  static final _scenes = OpeningBag(CelestialScene.values);
  static const _length = Duration(milliseconds: 5200);
  late final CelestialScene _scene = widget.scene ?? _scenes.next();
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: _length,
  );

  /// The foil keeps shining for as long as the card is in sight.
  late final AnimationController _foil = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
    value: .35,
  );
  bool _started = false, _skipped = false;
  int _played = 0;

  @override
  void initState() {
    super.initState();
    _reveal.addListener(_tick);
  }

  /// Sound and vibration follow the picture: heartbeat, then the hit.
  void _tick() {
    if (_skipped) return;
    final seconds = _reveal.value * _length.inMilliseconds / 1000;
    final hit = celestialImpact * _length.inMilliseconds / 1000;
    final cues = <(double, VoidCallback)>[
      (0, () => GameAudio.instance.play(GameSfx.celestialRise)),
      for (final beat in [.9, 1.7, 2.35, 2.85])
        (beat, HapticFeedback.lightImpact),
      (hit - _scene.soundLead, () => GameAudio.instance.play(_scene.sound)),
      (
        hit,
        () {
          GameAudio.instance.stopEffect(GameSfx.celestialRise);
          HapticFeedback.heavyImpact();
        },
      ),
      (hit + .18, HapticFeedback.heavyImpact),
      (hit + .8, () => GameAudio.instance.play(GameSfx.kitten)),
    ];
    for (final (i, cue) in cues.indexed) {
      if (seconds >= cue.$1 && _played & (1 << i) == 0) {
        _played |= 1 << i;
        cue.$2();
      }
    }
  }

  void _skip() {
    _skipped = true;
    GameAudio.instance
      ..stopEffect(GameSfx.celestialRise)
      ..stopEffect(_scene.sound)
      ..play(GameSfx.reveal);
    HapticFeedback.heavyImpact();
    _reveal.value = 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _skipped = true;
      _reveal.value = 1;
      _foil
        ..stop()
        ..value = .35;
    } else if (!_started) {
      _started = true;
      _reveal.forward();
      if (widget.finish != CardFinish.normal) _foil.repeat();
    }
  }

  @override
  void dispose() {
    GameAudio.instance.stopEffect(GameSfx.celestialRise);
    // Left halfway; when it ends by itself the last notes ring over the card.
    if (_reveal.value < 1) GameAudio.instance.stopEffect(_scene.sound);
    _reveal.dispose();
    _foil.dispose();
    super.dispose();
  }

  /// How the card itself comes in, different for each scene.
  Matrix4 _arrival(double k) {
    final pop = backOut(k);
    final m = Matrix4.identity();
    switch (_scene) {
      case CelestialScene.eclipse:
        m.scaleByDouble(mix(.25, 1, pop), mix(.25, 1, pop), 1, 1);
      case CelestialScene.comet:
        m
          ..translateByDouble(0, -46 * math.sin(k * math.pi), 0, 1)
          ..rotateZ(-.35 * (1 - pop))
          ..scaleByDouble(mix(.5, 1, pop), mix(.5, 1, pop), 1, 1);
      case CelestialScene.constellation:
        // Turns over once like a flipped card.
        m.scaleByDouble(
          math.max(.03, math.cos(math.pi * 2 * (1 - easeOut(k))).abs()) *
              mix(.5, 1, k),
          mix(.5, 1, pop),
          1,
          1,
        );
      case CelestialScene.portal:
        m
          ..rotateZ(-math.pi * 2 * (1 - easeOut(k)))
          ..scaleByDouble(mix(.02, 1, pop), mix(.02, 1, pop), 1, 1);
      case CelestialScene.gate:
        m
          ..translateByDouble(0, 90 * (1 - easeOut(k)), 0, 1)
          ..scaleByDouble(mix(.6, 1, easeOut(k)), mix(.6, 1, easeOut(k)), 1, 1);
      case CelestialScene.aurora:
        // Floats down with the light.
        m
          ..translateByDouble(
            math.sin(k * math.pi * 2) * 14 * (1 - k),
            -150 * (1 - easeOut(k)),
            0,
            1,
          )
          ..rotateZ(math.sin(k * math.pi * 2) * .08 * (1 - k));
      case CelestialScene.clock:
        // Turns backwards like the hands.
        m
          ..rotateZ(-math.pi * (1 - easeOut(k)))
          ..scaleByDouble(mix(.3, 1, pop), mix(.3, 1, pop), 1, 1);
    }
    return m;
  }

  Widget _card(
    CelestialCardDefinition card,
    Widget artwork,
    Size size,
    double k,
  ) {
    final light = _scene.palette[0];
    return Opacity(
      opacity: math.min(1, k * 4),
      child: Transform(
        alignment: Alignment.center,
        transform: _arrival(k),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const ValueKey('celestial-revealed'),
              width: size.width,
              height: size.height,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [light, _scene.palette[2], _scene.palette[1]],
                ),
                border: Border.all(color: const Color(0xffffe29b), width: 3),
                boxShadow: [
                  BoxShadow(
                    color: light.withValues(alpha: .65),
                    blurRadius: 34,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ColoredBox(
                        color: const Color(0xff171a36),
                        child: widget.finish == CardFinish.normal
                            ? artwork
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  artwork,
                                  IgnorePointer(
                                    child: CustomPaint(
                                      painter: FoilPainter(
                                        widget.finish,
                                        _foil,
                                        radius: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    card.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      shadows: [
                        Shadow(color: Color(0xcc000000), blurRadius: 5),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.finish == CardFinish.normal
                          ? '✦ CELESTIAL ✦'
                          : '✦ CELESTIAL · ${widget.finish.label.toUpperCase()} ✦',
                      style: TextStyle(
                        color:
                            foilColor(widget.finish) ?? const Color(0xffffedbd),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        shadows: const [
                          Shadow(color: Color(0xcc000000), blurRadius: 5),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: -13,
              top: -13,
              child: CopySeal(widget.copies, fresh: widget.fresh),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: _scene.palette[3],
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, screen) => SingleChildScrollView(
          clipBehavior: Clip.none,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: screen.maxHeight),
            child: AnimatedBuilder(
              animation: _reveal,
              child: CardMedia(cardId: widget.cardId),
              builder: (context, artwork) =>
                  _scenery(context, screen.biggest, artwork!),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _scenery(BuildContext context, Size screen, Widget artwork) {
    final t = _reveal.value;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final revealed = t >= celestialImpact;
    final arrival = part(t, celestialImpact, celestialImpact + .13);
    final card = celestialCard(widget.cardId)!;
    final light = _scene.palette[0];
    // The title gets its own room, with more of it for larger text.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final titleRoom = 66 * textScale.clamp(1.0, 2.2) + 22;
    final stage = titleRoom + (screen.height * .52).clamp(300.0, 460.0);
    final center = Offset(
      screen.width / 2,
      titleRoom + (stage - titleRoom) / 2,
    );
    // The ground trembles before the hit and shakes with it.
    final quake = reduced
        ? 0.0
        : revealed
        ? 11 * math.pow(1 - part(t, celestialImpact, .8), 2).toDouble()
        : 2.6 * easeIn(part(t, .3, celestialImpact));
    final shake = Offset(math.sin(t * 310), math.cos(t * 270)) * quake;
    final fear = revealed ? 0.0 : math.sin(t * 240) * 1.6 * part(t, .3, .6);
    final cheer = math.sin(part(t, .7, .8) * math.pi) * 24;
    TextStyle titleStyle(double size, double spacing) => TextStyle(
      color: light,
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: spacing,
      shadows: const [Shadow(color: Color(0xe6000000), blurRadius: 10)],
    );
    final tall = (stage - titleRoom - 34).clamp(254.0, 310.0);
    final cardWidth = math.min(tall * .8, screen.width * .62);
    // On narrow phones the cats fit in the margin instead of over the card.
    final catSize = ((screen.width - cardWidth) / 2 - 8).clamp(44.0, 74.0);
    return Column(
      children: [
        SizedBox(
          height: stage,
          width: double.infinity,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: Transform.translate(
                    offset: shake,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: revealed
                            ? null
                            : const ValueKey('celestial-mystery'),
                        painter: CelestialScenePainter(
                          _scene,
                          t,
                          screen,
                          center,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 14,
                child: Column(
                  children: [
                    if (revealed)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('¡CELESTIAL!', style: titleStyle(26, 2)),
                      )
                    else
                      Text(
                        t < .38 ? _scene.omen : _scene.climax,
                        textAlign: TextAlign.center,
                        style: titleStyle(19, .4),
                      ),
                    const SizedBox(height: 4),
                    if (widget.queuePosition != null || textScale < 1.3)
                      Text(
                        widget.queuePosition == null
                            ? 'Una carta entre las estrellas'
                            : 'Carta ${widget.queuePosition} de ${widget.queueCount}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xfffff0c9),
                          fontSize: 12,
                          shadows: [
                            Shadow(color: Color(0xe6000000), blurRadius: 8),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (revealed)
                Positioned.fill(
                  top: titleRoom,
                  child: Center(
                    child: _card(
                      card,
                      artwork,
                      Size(cardWidth, tall),
                      reduced ? 1 : arrival,
                    ),
                  ),
                ),
              for (final (cat, left) in [
                (CatKind.maru, true),
                (CatKind.lady, false),
              ])
                Positioned(
                  bottom: cheer + 2,
                  left: left ? 4 + fear : null,
                  right: left ? null : 4 + fear,
                  child: CatActor(
                    key: ValueKey('celestial-${cat.name}'),
                    cat: cat,
                    size: catSize,
                    action: CatAction.pack,
                    active: revealed,
                    showLabel: false,
                  ),
                ),
            ],
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  if (revealed) ...[
                    _Reaction(name: 'Maru', text: card.maru),
                    const SizedBox(height: 5),
                    _Reaction(name: 'Lady', text: card.lady),
                    const SizedBox(height: 10),
                    Text(
                      'VOL. ${card.volume} · ×${widget.copies} · Guardada en tu colección',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xffe6ecf8),
                        fontSize: 11,
                      ),
                    ),
                  ] else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Maru y Lady sienten una energía especial…',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xffe6ecf8),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    // A new button for each state: its colours must not blend.
                    child: KeyedSubtree(
                      key: ValueKey(revealed),
                      child: FilledButton.icon(
                        key: const ValueKey('celestial-continue'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: revealed
                              ? light
                              : const Color(0xd91a1630),
                          side: revealed
                              ? null
                              : const BorderSide(color: Color(0xb3ffffff)),
                          foregroundColor: revealed
                              ? const Color(0xff1a1630)
                              : Colors.white,
                        ),
                        onPressed: revealed
                            ? () => Navigator.pop(
                                context,
                                widget.queuePosition == null
                                    ? PackDestination.album
                                    : PackDestination.next,
                              )
                            : _skip,
                        icon: Icon(
                          revealed
                              ? Icons.collections_bookmark_rounded
                              : Icons.auto_awesome_rounded,
                        ),
                        label: Text(
                          revealed
                              ? (widget.queuePosition == null
                                    ? 'Ver en el álbum'
                                    : 'Siguiente')
                              : 'Revelar ahora',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (revealed && widget.onKeep != null) ...[
                    KeepMemoryButton(onKeep: widget.onKeep!, dark: true),
                    const SizedBox(height: 8),
                  ],
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      backgroundColor: const Color(0xb81a1630),
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      widget.queuePosition == null
                          ? PackDestination.stay
                          : PackDestination.summary,
                    ),
                    child: Text(
                      widget.queuePosition == null
                          ? 'Seguir abriendo'
                          : 'Ver las ${widget.queueCount}',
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
  }
}

class _Reaction extends StatelessWidget {
  final String name, text;
  const _Reaction({required this.name, required this.text});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xff29314f),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '$name: $text',
      style: const TextStyle(color: Color(0xffffecc5), fontSize: 12),
      textAlign: TextAlign.center,
    ),
  );
}
