import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../game_audio.dart';
import 'scratch_mask.dart';

/// Seconds a fleck of foil takes to fall and fade.
const fleckLife = .42;

class ScratchSurface extends StatefulWidget {
  const ScratchSurface({
    super.key,
    required this.foil,
    required this.mask,
    required this.revealed,
    required this.onChanged,
    required this.onGestureEnd,
    this.enabled = true,
    this.onStart,
  });

  /// Part of the ticket, not of the screen: the same strokes open a small and
  /// a large ticket.
  static const brush = 34.0;
  final ui.Image foil;
  final ScratchMask mask;
  final bool revealed, enabled;
  final VoidCallback onChanged, onGestureEnd;
  final VoidCallback? onStart;
  @override
  State<ScratchSurface> createState() => _ScratchSurfaceState();
}

class _ScratchSurfaceState extends State<ScratchSurface>
    with TickerProviderStateMixin {
  /// What is left of the foil slides away when the ticket is revealed.
  late final _wipe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
    value: 1,
  );
  final pointers = <int, Offset>{};
  final revision = ValueNotifier<int>(0);

  /// Seconds since the scratching began. Each fleck falls from its own birth,
  /// so they also move while the finger does not lift.
  final dust = ValueNotifier<double>(0);
  late final Ticker _fall;

  void _drop(Duration elapsed) {
    dust.value = elapsed.inMicroseconds / 1e6;
    flecks.removeWhere((f) => dust.value - f.$2 > fleckLife);
    if (flecks.isEmpty) _fall.stop();
  }

  final holes = ScratchHoles();
  final flecks = <(Offset, double)>[];
  bool dragging = false;
  @override
  void initState() {
    super.initState();
    _fall = createTicker(_drop);
    _rebuildPath();
  }

  @override
  void didUpdateWidget(ScratchSurface old) {
    super.didUpdateWidget(old);
    if (widget.revealed &&
        !old.revealed &&
        old.foil == widget.foil &&
        !MediaQuery.disableAnimationsOf(context)) {
      _wipe.forward(from: 0);
    } else if (!widget.revealed) {
      _wipe.value = 1;
    }
    if (old.mask != widget.mask) {
      _rebuildPath();
    }
  }

  void _rebuildPath({bool all = true}) {
    if (all) {
      holes.update(widget.mask);
    } else {
      holes.update(
        widget.mask,
        top: widget.mask.touchedTop,
        bottom: widget.mask.touchedBottom,
      );
    }
    revision.value++;
  }

  void _point(PointerEvent e, {bool first = false}) {
    if (!widget.enabled || widget.revealed) return;
    final box = context.findRenderObject() as RenderBox;
    if (box.size.isEmpty) return;
    final local = box.globalToLocal(e.position);
    final point = Offset(
      local.dx / box.size.width * ScratchMask.width,
      local.dy / box.size.height * ScratchMask.height,
    );
    final previous = pointers[e.pointer];
    if (first && !(Offset.zero & box.size).contains(local)) return;
    pointers[e.pointer] = point;
    dragging = true;
    if (widget.mask.segment(
      previous?.dx ?? point.dx,
      previous?.dy ?? point.dy,
      point.dx,
      point.dy,
      ScratchSurface.brush,
    )) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        if (!_fall.isActive) {
          dust.value = 0;
          _fall.start();
        }
        flecks.add((point, dust.value));
        if (flecks.length > 24) flecks.removeAt(0);
      }
      GameAudio.instance.play(GameSfx.scratch);
      _rebuildPath(all: false);
      widget.onChanged();
    }
    if (first) widget.onStart?.call();
  }

  void _end(PointerEvent e) {
    pointers.remove(e.pointer);
    dragging = pointers.isNotEmpty;
    if (!dragging) {
      widget.onGestureEnd();
    }
  }

  @override
  void dispose() {
    pointers.clear();
    _wipe.dispose();
    revision.dispose();
    _fall.dispose();
    dust.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.revealed
        ? 'Boleto revelado'
        : 'Superficie plateada. Rasca con el dedo o utiliza Revelar todo.',
    child: Listener(
      key: const ValueKey('scratch-surface'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _point(e, first: true),
      onPointerMove: (e) {
        if (pointers.containsKey(e.pointer)) _point(e);
      },
      onPointerUp: _end,
      onPointerCancel: _end,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _FoilPainter(
            widget.foil,
            () => holes.path,
            widget.revealed,
            wipe: _wipe,
            flecks: flecks,
            dust: dust,
            reduced: MediaQuery.disableAnimationsOf(context),
            repaint: Listenable.merge([revision, dust, _wipe]),
          ),
        ),
      ),
    ),
  );
}

class _FoilPainter extends CustomPainter {
  _FoilPainter(
    this.foil,
    this.holes,
    this.revealed, {
    required this.wipe,
    required this.flecks,
    required this.dust,
    required this.reduced,
    required Listenable repaint,
  }) : super(repaint: repaint);
  final Animation<double> wipe;
  final ui.Image foil;
  final Path Function() holes;
  final bool revealed, reduced;
  final List<(Offset, double)> flecks;
  final ValueNotifier<double> dust;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || (revealed && wipe.value >= 1)) return;
    final rect = Offset.zero & size;
    canvas.save();
    if (revealed) {
      final edge = size.width * 1.2 * Curves.easeInOut.transform(wipe.value);
      final slant = size.width * .2;
      canvas.clipPath(
        Path()
          ..moveTo(edge, 0)
          ..lineTo(size.width * 1.4, 0)
          ..lineTo(size.width * 1.4, size.height)
          ..lineTo(edge - slant, size.height)
          ..close(),
      );
    }
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(ScratchMask.corner * size.width / ScratchMask.width),
      ),
    );
    // Only the foil is composed into this bounded layer. Board/symbols stay below.
    canvas.saveLayer(rect, Paint());
    canvas.drawImageRect(
      foil,
      Offset.zero & Size(foil.width.toDouble(), foil.height.toDouble()),
      rect,
      Paint(),
    );
    canvas.save();
    canvas.scale(
      size.width / ScratchMask.width,
      size.height / ScratchMask.height,
    );
    canvas.drawPath(
      holes(),
      Paint()
        ..blendMode = BlendMode.clear
        ..isAntiAlias = false,
    );
    canvas.restore();
    canvas.restore();
    if (!reduced) {
      for (var i = 0; i < flecks.length; i++) {
        final (origin, born) = flecks[i];
        final drift = ((dust.value - born) / fleckLife).clamp(0.0, 1.0);
        final alpha = 1 - drift;
        final p = Offset(
          origin.dx * size.width / ScratchMask.width + (i % 3 - 1) * drift * 12,
          origin.dy * size.height / ScratchMask.height +
              drift * (8 + i % 4 * 3),
        );
        canvas.drawCircle(
          p,
          1.2 + (i % 2) * .5,
          Paint()
            ..color = Color.lerp(
              const Color(0xffeae8ff),
              const Color(0xffa3a0b6),
              i / 16,
            )!.withValues(alpha: alpha * .7),
        );
        // Glitter and curled foil follow the finger, never the hidden outcome.
        final shimmer = Paint()
          ..color =
              (i.isEven ? const Color(0xffffdc85) : const Color(0xffefb7d9))
                  .withValues(alpha: alpha * .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        if (i % 3 == 0) {
          final r = 2.5 + drift * 2;
          canvas.drawLine(p + Offset(-r, 0), p + Offset(r, 0), shimmer);
          canvas.drawLine(p + Offset(0, -r), p + Offset(0, r), shimmer);
        } else {
          canvas.drawArc(
            Rect.fromCenter(
              center: p + const Offset(3, -3),
              width: 5,
              height: 3,
            ),
            drift * 4,
            2.5,
            false,
            shimmer,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoilPainter old) =>
      old.foil != foil || old.revealed != revealed || old.reduced != reduced;
}
