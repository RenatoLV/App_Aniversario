import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class BlocDrawingDialog extends StatefulWidget {
  final Uint8List? initialImage;
  const BlocDrawingDialog({super.key, this.initialImage});
  @override
  State<BlocDrawingDialog> createState() => _BlocDrawingDialogState();
}

class _BlocDrawingDialogState extends State<BlocDrawingDialog> {
  final key = GlobalKey();
  final strokes = <BlocStroke>[], redo = <BlocStroke>[];

  /// The one under the finger: another may undo meanwhile.
  BlocStroke? _line;
  ui.Image? initial;
  Color color = const Color(0xff36534b);
  double width = 5;
  String tool = 'Lápiz';
  bool saving = false;
  int? _pen;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initialImage == null) return;
    final codec = await ui.instantiateImageCodec(widget.initialImage!);
    final frame = await codec.getNextFrame();
    codec.dispose();
    if (mounted) {
      setState(() => initial = frame.image);
    } else {
      frame.image.dispose();
    }
  }

  @override
  void dispose() {
    initial?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No se pudo guardar el dibujo.'),
          action: SnackBarAction(label: 'Reintentar', onPressed: _save),
        ),
      );
    }
  }

  static const _tools = [
    ('Lápiz', Icons.edit_outlined),
    ('Marcador', Icons.brush_outlined),
    ('Goma', Icons.auto_fix_normal_outlined),
  ];
  static const _inks = [
    ('Verde bosque', Color(0xff36534b)),
    ('Rosado', Color(0xffd67186)),
    ('Celeste', Color(0xff568ac7)),
    ('Verde menta', Color(0xff7aad8e)),
    ('Amarillo', Color(0xffe7b956)),
    ('Lila', Color(0xffa38bc8)),
    ('Negro', Colors.black),
    ('Blanco', Colors.white),
  ];

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Descartar el dibujo?'),
        content: const Text('Los trazos nuevos no se han guardado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descartar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Seguir dibujando'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: strokes.isEmpty,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !saving) _confirmDiscard();
    },
    child: _dialog(context),
  );

  Widget _dialog(BuildContext context) => Dialog.fullscreen(
    child: Scaffold(
      backgroundColor: const Color(0xfffaf6ee),
      appBar: AppBar(
        title: const Text('Nuestro dibujo'),
        leading: IconButton(
          tooltip: 'Cancelar dibujo',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.close),
        ),
        actions: [
          TextButton(
            onPressed: saving || strokes.isEmpty ? null : _save,
            child: Text(saving ? 'Guardando…' : 'Guardar'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                // Square on every screen, so a drawing keeps its proportions
                // when it is edited on another one.
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          Offset point(Offset p) => Offset(
                            (p.dx / c.maxWidth).clamp(0, 1),
                            (p.dy / c.maxHeight).clamp(0, 1),
                          );
                          return RepaintBoundary(
                            key: key,
                            // Raw pointer: the line begins under the finger instead of
                            // after the distance a gesture needs to be recognized.
                            child: Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (d) => setState(() {
                                if (_pen != null || saving) return;
                                _pen = d.pointer;
                                redo.clear();
                                final line = BlocStroke(
                                  color,
                                  width,
                                  [point(d.localPosition)],
                                  erase: tool == 'Goma',
                                  marker: tool == 'Marcador',
                                );
                                strokes.add(_line = line);
                              }),
                              onPointerMove: (d) {
                                // A second finger or the palm draws nothing.
                                if (d.pointer != _pen) return;
                                setState(
                                  () =>
                                      _line?.points.add(point(d.localPosition)),
                                );
                              },
                              onPointerUp: (d) {
                                if (d.pointer == _pen) _pen = null;
                              },
                              onPointerCancel: (d) {
                                if (d.pointer == _pen) _pen = null;
                              },
                              child: CustomPaint(
                                painter: BlocDrawingPainter(
                                  strokes,
                                  initial: initial,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              // Large text needs more than one row to stay easy to touch.
              child: MediaQuery.textScalerOf(context).scale(1) > 1.3
                  ? Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (name, _) in _tools)
                          ChoiceChip(
                            label: Text(name),
                            selected: tool == name,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => setState(() => tool = name),
                          ),
                      ],
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        segments: [
                          for (final (name, icon) in _tools)
                            ButtonSegment(
                              value: name,
                              label: Text(name),
                              icon: Icon(icon),
                            ),
                        ],
                        selected: {tool},
                        onSelectionChanged: (v) =>
                            setState(() => tool = v.first),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Wrap(
                children: [
                  for (final (name, ink) in _inks)
                    Semantics(
                      label: 'Color $name',
                      button: true,
                      selected: color == ink,
                      child: InkWell(
                        key: ValueKey('ink-$name'),
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() {
                          color = ink;
                          // Choosing an ink means drawing, not erasing.
                          if (tool == 'Goma') tool = 'Lápiz';
                        }),
                        child: SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: ink,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: color == ink
                                      ? const Color(0xff24483f)
                                      : const Color(0xffc9c9c9),
                                  width: color == ink ? 3 : 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 16),
                const Text('Trazo'),
                Expanded(
                  child: Slider(
                    value: width,
                    min: 2,
                    max: 20,
                    onChanged: (v) => setState(() => width = v),
                  ),
                ),
                IconButton(
                  tooltip: 'Deshacer trazo',
                  onPressed: strokes.isEmpty
                      ? null
                      : () => setState(() => redo.add(strokes.removeLast())),
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Rehacer trazo',
                  onPressed: redo.isEmpty
                      ? null
                      : () => setState(() => strokes.add(redo.removeLast())),
                  icon: const Icon(Icons.redo),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class BlocStroke {
  final Color color;
  final double width;
  final List<Offset> points;
  final bool erase, marker;
  BlocStroke(
    this.color,
    this.width,
    this.points, {
    this.erase = false,
    this.marker = false,
  });
}

class BlocDrawingPainter extends CustomPainter {
  final List<BlocStroke> strokes;
  final ui.Image? initial;
  BlocDrawingPainter(this.strokes, {this.initial});
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xfffffcf5));
    c.saveLayer(Offset.zero & s, Paint());
    if (initial != null) {
      paintImage(
        canvas: c,
        rect: Offset.zero & s,
        image: initial!,
        fit: BoxFit.contain,
      );
    }
    for (final stroke in strokes) {
      final p = Paint()
        ..color = stroke.color.withValues(alpha: stroke.marker ? 0.4 : 1.0)
        ..strokeWidth = stroke.erase ? stroke.width * 2 : stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..blendMode = stroke.erase ? BlendMode.clear : BlendMode.srcOver;
      Offset at(Offset v) => Offset(v.dx * s.width, v.dy * s.height);
      if (stroke.points.every((v) => v == stroke.points.first)) {
        c.drawCircle(
          at(stroke.points.first),
          p.strokeWidth / 2,
          p..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()
        ..moveTo(at(stroke.points.first).dx, at(stroke.points.first).dy);
      for (var i = 1; i < stroke.points.length; i++) {
        final prev = at(stroke.points[i - 1]), next = at(stroke.points[i]);
        final middle = (prev + next) / 2;
        path.quadraticBezierTo(prev.dx, prev.dy, middle.dx, middle.dy);
      }
      final last = at(stroke.points.last);
      path.lineTo(last.dx, last.dy);
      c.drawPath(path, p);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(BlocDrawingPainter old) => true;
}
