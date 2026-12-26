import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game_audio.dart';
import 'bloc_stickers.dart';
import 'cat_character.dart';
import 'store.dart';
import 'paw_background.dart';
import 'motion_accents.dart';

class BlocBoard extends StatefulWidget {
  final GameStore store;
  final VoidCallback onAdd, onDraw, onPhoto, onShare;
  final ValueChanged<PocketNote> onEdit;
  final String? status;
  final VoidCallback? onSticker;

  /// Who is connected now, in words; empty hides the badge.
  final ValueListenable<String>? presence;

  /// Nicknames by account and the account of this phone, to sign the notes.
  final Map<String, String> people;
  final String? me;
  const BlocBoard({
    super.key,
    required this.store,
    required this.onAdd,
    required this.onDraw,
    required this.onPhoto,
    required this.onShare,
    required this.onEdit,
    this.status,
    this.onSticker,
    this.presence,
    this.people = const {},
    this.me,
  });
  @override
  State<BlocBoard> createState() => BlocBoardState();
}

class BlocBoardState extends State<BlocBoard> {
  static const world = Size(1100, 1400);
  final view = TransformationController();
  PocketNote? selected;
  int _selectionEvent = 0;
  bool moving = false;
  bool framedNotes = false;
  Size viewport = Size.zero;
  double lastGestureScale = 1;
  int gesturePointers = 0;
  double get zoom => view.value.getMaxScaleOnAxis();
  @override
  void dispose() {
    _tapWindow?.cancel();
    view.dispose();
    super.dispose();
  }

  void focus(PocketNote n) {
    if (!mounted || viewport.isEmpty) return;
    framedNotes = true;
    _select(n);
    final at = Offset(
      n.x * (world.width - 180 * n.scale) + 90 * n.scale,
      n.y * (world.height - 170 * n.scale) + 85 * n.scale,
    );
    view.value = Matrix4.identity()
      ..translateByDouble(
        viewport.width / 2 - at.dx,
        viewport.height / 2 - at.dy,
        0,
        1,
      );
  }

  PocketNote? _tapped;
  Timer? _tapWindow;

  /// Selects at once; a quick second tap edits. `onDoubleTap` would delay
  /// every selection by 300 ms.
  void _tap(PocketNote note) {
    final again = _tapped == note && (_tapWindow?.isActive ?? false);
    _tapWindow?.cancel();
    _select(note);
    if (again) {
      widget.onEdit(note);
      return;
    }
    if (!moving && _isLong(note)) {
      _read(note);
      return;
    }
    _tapped = note;
    _tapWindow = Timer(const Duration(milliseconds: 300), () {});
  }

  static const papers = [
    Color(0xffffe4a7),
    Color(0xffd2eadc),
    Color(0xffffd8df),
  ];

  static bool _hasMedia(PocketNote n) =>
      n.imageBase64 != null || n.mediaPath != null || n.sticker != null;

  TextStyle _ink(double scale) => TextStyle(
    fontSize: 14 * scale,
    height: 1.4,
    color: const Color(0xff33493f),
  );

  /// Whether the card cuts its text.
  bool _isLong(PocketNote n) {
    final painter = TextPainter(
      text: TextSpan(
        text: n.text,
        style: DefaultTextStyle.of(context).style.merge(_ink(n.scale)),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: _hasMedia(n) ? 1 : 6,
    )..layout(maxWidth: 160 * n.scale - 2);
    final cut =
        painter.didExceedMaxLines ||
        !_hasMedia(n) && painter.height > 118 * n.scale;
    painter.dispose();
    return cut;
  }

  /// "Tú · 21/12": the last person who changed the note, and when.
  String? _signature(PocketNote n) {
    final editor = n.editor, at = n.updatedAt;
    final who = editor == null
        ? null
        : editor == widget.me
        ? 'Tú'
        : widget.people[editor];
    final day = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
    final parts = [?who, if (day != null) '${day.day}/${day.month}'];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  void _read(PocketNote n) {
    final signature = _signature(n);
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const ValueKey('bloc-reader'),
        backgroundColor: _hasMedia(n)
            ? const Color(0xfffffcf6)
            : papers[n.colorIndex],
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              n.text,
              style: const TextStyle(
                fontSize: 17,
                height: 1.5,
                color: Color(0xff33493f),
              ),
            ),
            if (signature != null) ...[
              const SizedBox(height: 14),
              Text(
                'Último cambio: $signature',
                style: const TextStyle(fontSize: 12, color: Color(0xff4f5f55)),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              widget.onEdit(n);
            },
            child: const Text('Editar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  /// Only the cats and the number, for the smallest screens.
  Widget _presenceCount() => ValueListenableBuilder(
    valueListenable: widget.presence!,
    builder: (context, status, _) {
      final count = RegExp(r'^\d+').stringMatch(status);
      return count == null
          ? const SizedBox.shrink()
          : Tooltip(
              key: const ValueKey('bloc-presence'),
              message: status,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [..._couple(context), Text(count)],
              ),
            );
    },
  );

  List<Widget> _couple(BuildContext context) => [
    for (final cat in CatKind.values)
      CustomPaint(
        size: const Size.square(26),
        painter: cat == CatKind.maru
            ? MaruPainter(outfit: CatCareScope.outfitOf(context, cat))
            : LadyPainter(outfit: CatCareScope.outfitOf(context, cat)),
      ),
  ];

  Widget _presenceBadge() => ValueListenableBuilder(
    valueListenable: widget.presence!,
    builder: (context, status, _) => status.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: const ValueKey('bloc-presence'),
                padding: const EdgeInsets.fromLTRB(6, 3, 12, 3),
                decoration: BoxDecoration(
                  // Green says somebody is there; without connection, amber.
                  color: RegExp(r'^\d').hasMatch(status)
                      ? const Color(0xffe3f1e6)
                      : const Color(0xfffbeecb),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ..._couple(context),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: RegExp(r'^\d').hasMatch(status)
                              ? const Color(0xff2b5a40)
                              : const Color(0xff6b4a08),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );

  void _select(PocketNote note) {
    setState(() {
      selected = note;
      _selectionEvent++;
    });
  }

  void _zoom(double factor) {
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final at = view.toScene(center), scale = (zoom * factor).clamp(.3, 2.5);
    view.value = Matrix4.identity()
      ..translateByDouble(
        center.dx - at.dx * scale,
        center.dy - at.dy * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _fit() {
    final visible = widget.store.notes.where((n) => !n.deleted).toList();
    if (visible.isEmpty) {
      view.value = Matrix4.identity();
      return;
    }
    var left = double.infinity,
        top = double.infinity,
        right = 0.0,
        bottom = 0.0;
    for (final n in visible) {
      final x = n.x * (world.width - 180 * n.scale),
          y = n.y * (world.height - 170 * n.scale);
      left = math.min(left, x);
      top = math.min(top, y);
      right = math.max(right, x + 180 * n.scale);
      bottom = math.max(bottom, y + 170 * n.scale);
    }
    final scale = math
        .min(
          (viewport.width - 40) / (right - left + 30),
          (viewport.height - 40) / (bottom - top + 30),
        )
        .clamp(.3, 1.3);
    view.value = Matrix4.identity()
      ..translateByDouble(
        viewport.width / 2 - (left + right) / 2 * scale,
        viewport.height / 2 - (top + bottom) / 2 * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Future<void> _delete() async {
    final n = selected;
    if (n == null) return;
    GameAudio.instance.play(GameSfx.paper);
    unawaited(HapticFeedback.lightImpact());
    widget.store.beginNoteEdit(n);
    await widget.store.deleteNote(n);
    if (!mounted) return;
    setState(() => selected = null);
    if (widget.store.notes.every((note) => note.deleted)) {
      view.value = Matrix4.identity();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Elemento retirado del mural'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            await widget.store.restoreNote(n);
            if (mounted) focus(n);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final notes = widget.store.notes.where((n) => !n.deleted).toList();
      if (selected != null && !notes.contains(selected)) selected = null;
      final board = Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: LayoutBuilder(
              builder: (context, c) {
                viewport = Size(c.maxWidth, c.maxHeight);
                if (!framedNotes && notes.isNotEmpty) {
                  framedNotes = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _fit();
                  });
                }
                return Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Color(0xfff6efdc),
                        child: CustomPaint(
                          painter: PawPatternPainter(
                            spacing: 110,
                            opacity: .17,
                          ),
                        ),
                      ),
                    ),
                    InteractiveViewer(
                      key: const ValueKey('bloc-viewer'),
                      transformationController: view,
                      constrained: false,
                      minScale: .3,
                      maxScale: 2.5,
                      boundaryMargin: const EdgeInsets.all(180),
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: world.width,
                        height: world.height,
                        child: Stack(
                          children: [
                            const Positioned.fill(
                              child: CustomPaint(painter: BlocPaperPainter()),
                            ),
                            if (notes.isEmpty)
                              Positioned(
                                left: 25,
                                top: 28,
                                child: Container(
                                  width: 270,
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .85),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.favorite_outline,
                                        color: Color(0xffcd7d82),
                                        size: 32,
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Aquí empiezan nuestros recuerdos',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Pega una nota, una foto o un dibujo. Pellizca para acercarte y arrastra el fondo para explorar.',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            for (var i = 0; i < notes.length; i++)
                              _card(notes[i], i),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Material(
                        color: const Color(0xfffffcf5),
                        borderRadius: BorderRadius.circular(18),
                        elevation: 2,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Alejar mural',
                              onPressed: () => _zoom(.8),
                              icon: const Icon(Icons.remove),
                            ),
                            IconButton(
                              tooltip: 'Encuadrar notas',
                              onPressed: _fit,
                              icon: const Icon(Icons.center_focus_strong),
                            ),
                            IconButton(
                              tooltip: 'Acercar mural',
                              onPressed: () => _zoom(1.25),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      final size = MediaQuery.sizeOf(context);
      final landscapeRail = size.height < 500 && size.width > 520;
      final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final compactPortrait =
          size.width / textScale < 300 && size.height / textScale < 500;
      if (landscapeRail || compactPortrait) {
        final actions = <Widget>[
          PopupMenuButton<VoidCallback>(
            tooltip: 'Crear en el mural',
            icon: landscapeRail ? const Icon(Icons.add_box_outlined) : null,
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: widget.onAdd,
                child: const Text('Una notita'),
              ),
              PopupMenuItem(value: widget.onDraw, child: const Text('Pintar')),
              PopupMenuItem(value: widget.onPhoto, child: const Text('Foto')),
              if (widget.onSticker != null)
                PopupMenuItem(
                  value: widget.onSticker,
                  child: const Text('Carta'),
                ),
            ],
            child: landscapeRail
                ? null
                : ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 48,
                      minWidth: 48,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Align(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text('Crear'),
                      ),
                    ),
                  ),
          ),
          IconButton(
            tooltip: moving ? 'Explorar' : 'Mover notas',
            isSelected: moving,
            icon: const Icon(Icons.open_with),
            onPressed: () => setState(() => moving = !moving),
          ),
          if (selected case final PocketNote note)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Opciones del elemento',
              onSelected: (action) => action(),
              icon: const Icon(Icons.more_horiz),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => widget.onEdit(note),
                  child: const Text('Editar'),
                ),
                if (note.imageBytes != null)
                  PopupMenuItem(
                    value: () => _open(note),
                    child: const Text('Ver en grande'),
                  ),
                PopupMenuItem(
                  value: () => _resize(.9),
                  child: const Text('Reducir elemento'),
                ),
                PopupMenuItem(
                  value: () => _resize(1.1),
                  child: const Text('Agrandar elemento'),
                ),
                PopupMenuItem(
                  value: _delete,
                  child: const Text('Borrar elemento'),
                ),
                PopupMenuItem(
                  value: () => setState(() => selected = null),
                  child: const Text('Quitar selección'),
                ),
              ],
            ),
          IconButton(
            tooltip: [
              'Compartir / unirme al bloc',
              if (widget.status != null) widget.status!,
              if (widget.presence?.value case final String now
                  when now.isNotEmpty)
                now,
            ].join(' · '),
            icon: const Icon(Icons.people_alt_outlined),
            onPressed: widget.onShare,
          ),
          if (widget.presence != null) _presenceCount(),
        ];
        if (landscapeRail) {
          return Row(
            children: [
              SizedBox(
                width: 72,
                child: SingleChildScrollView(child: Column(children: actions)),
              ),
              board,
            ],
          );
        }
        return Column(
          children: [
            Wrap(alignment: WrapAlignment.center, children: actions),
            board,
          ],
        );
      }
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nuestro bloc',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Un rincón para guardar lo que compartimos',
                        style: TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Compartir / unirme al bloc',
                  onPressed: widget.onShare,
                  icon: const Icon(Icons.people_alt_outlined),
                ),
              ],
            ),
          ),
          if (widget.status != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                widget.status!,
                maxLines: 2,
                style: const TextStyle(fontSize: 11),
              ),
            ),
          if (widget.presence != null) _presenceBadge(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Una notita'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onDraw,
                  icon: const Icon(Icons.draw_outlined, size: 18),
                  label: const Text('Pintar'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onPhoto,
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                  ),
                  label: const Text('Foto'),
                ),
                if (widget.onSticker != null)
                  OutlinedButton.icon(
                    key: const ValueKey('bloc-sticker'),
                    onPressed: widget.onSticker,
                    icon: const Icon(Icons.style_outlined, size: 18),
                    label: const Text('Carta'),
                  ),
              ],
            ),
          ),
          board,
          if (selected case final note? when !note.deleted)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => widget.onEdit(note),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                  if (note.imageBytes != null)
                    IconButton(
                      key: const ValueKey('bloc-open-photo'),
                      tooltip: 'Ver en grande',
                      onPressed: () => _open(note),
                      icon: const Icon(Icons.fullscreen_rounded),
                    ),
                  IconButton(
                    tooltip: 'Reducir elemento',
                    onPressed: () => _resize(.9),
                    icon: const Icon(Icons.zoom_out),
                  ),
                  IconButton(
                    tooltip: 'Agrandar elemento',
                    onPressed: () => _resize(1.1),
                    icon: const Icon(Icons.zoom_in),
                  ),
                  IconButton(
                    tooltip: 'Borrar elemento',
                    onPressed: _delete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Color(0xffb45665),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar selección',
                    onPressed: () => setState(() => selected = null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilterChip(
                  label: Text(moving ? 'Mover notas' : 'Explorar'),
                  avatar: Icon(
                    moving ? Icons.open_with : Icons.pan_tool_alt_outlined,
                    size: 16,
                  ),
                  selected: moving,
                  onSelected: (v) => setState(() => moving = v),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Toca para seleccionar · pellizca para zoom',
                    style: TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
  void _resize(double factor) {
    final n = selected;
    if (n == null) return;
    setState(() => n.scale = (n.scale * factor).clamp(.46, 2.4));
    widget.store.saveNote(n, waitForSync: false, fields: {'scale'});
  }

  Widget _card(PocketNote n, int index) {
    final w = 180 * n.scale, h = 170 * n.scale;
    final hasMedia = _hasMedia(n);
    final sticker = n.sticker, signature = _signature(n);
    return Positioned(
      left: n.x * (world.width - w),
      top: n.y * (world.height - h),
      child: GestureDetector(
        key: ValueKey('bloc-note-${n.cloudId ?? identityHashCode(n)}'),
        onTap: () => _tap(n),
        onScaleStart: moving
            ? (d) {
                selected = n;
                // The one being moved goes over the others.
                if (widget.store.notes.lastOrNull != n &&
                    widget.store.notes.remove(n)) {
                  widget.store.notes.add(n);
                }
                lastGestureScale = 1;
                gesturePointers = d.pointerCount;
                widget.store.beginNoteEdit(n);
              }
            : null,
        onScaleUpdate: moving
            ? (d) {
                setState(() {
                  if (d.pointerCount > 1) {
                    if (gesturePointers == d.pointerCount &&
                        lastGestureScale > 0) {
                      n.scale = (n.scale * d.scale / lastGestureScale).clamp(
                        .46,
                        2.4,
                      );
                    }
                  }
                  gesturePointers = d.pointerCount;
                  lastGestureScale = d.scale;
                  n.x = (n.x + d.focalPointDelta.dx / zoom / (world.width - w))
                      .clamp(0, 1);
                  n.y = (n.y + d.focalPointDelta.dy / zoom / (world.height - h))
                      .clamp(0, 1);
                });
              }
            : null,
        onScaleEnd: moving
            ? (d) {
                _select(n);
                widget.store.saveNote(
                  n,
                  waitForSync: false,
                  fields: {'x', 'y', 'scale'},
                );
              }
            : null,
        child: Container(
          width: w,
          height: h,
          padding: EdgeInsets.all(10 * n.scale),
          decoration: BoxDecoration(
            color: hasMedia ? const Color(0xfffffcf6) : papers[n.colorIndex],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected == n
                  ? const Color(0xff278d75)
                  : const Color(0xffdccba9),
              width: selected == n ? 2.5 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 7,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40 * n.scale,
                      height: 5 * n.scale,
                      decoration: BoxDecoration(
                        color: const Color(0xffbbad97).withValues(alpha: .35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  SizedBox(height: 8 * n.scale),
                  if (hasMedia)
                    Expanded(
                      flex: 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: sticker == null
                            ? _image(n)
                            : CardSticker(
                                cardId: sticker.id,
                                finish: sticker.finish,
                              ),
                      ),
                    ),
                  if (hasMedia) SizedBox(height: 6 * n.scale),
                  Expanded(
                    flex: hasMedia ? 1 : 5,
                    child: Text(
                      n.text,
                      maxLines: hasMedia ? 1 : 6,
                      overflow: TextOverflow.ellipsis,
                      style: _ink(n.scale),
                    ),
                  ),
                  if (signature != null)
                    Text(
                      signature,
                      key: ValueKey('signature-${n.cloudId}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 9.5 * n.scale,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xff4f5f55),
                      ),
                    ),
                ],
              ),
              if (selected == n && _selectionEvent > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  width: math.min(64, w - 20 * n.scale),
                  height: math.min(42, h - 20 * n.scale),
                  child: MotionPulse(
                    event: _selectionEvent,
                    motif: n.mediaKind == 'photo'
                        ? MotionMotif.glint
                        : n.mediaKind == 'drawing'
                        ? MotionMotif.ribbon
                        : MotionMotif.paw,
                    color: const Color(0xff47906b),
                    variant: index + _selectionEvent,
                    origin: const Alignment(.2, .5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(PocketNote n) {
    final bytes = n.imageBytes;
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 720,
        gaplessPlayback: true,
        semanticLabel: n.mediaKind == 'drawing' ? 'Dibujo' : 'Foto',
        errorBuilder: (context, error, stack) =>
            const Icon(Icons.broken_image_outlined),
      );
    }
    if (n.imageBase64 != null) return const Icon(Icons.broken_image_outlined);
    final failed = widget.store.photoFailed(n);
    final what = n.mediaKind == 'drawing' ? 'dibujo' : 'foto';
    return ColoredBox(
      color: const Color(0xfff1e8d6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed ? Icons.cloud_off_rounded : Icons.cloud_download_rounded,
                color: const Color(0xff6d6250),
              ),
              Text(
                failed ? 'No cargó ${_article(what)}' : 'Cargando $what…',
                style: const TextStyle(fontSize: 12, color: Color(0xff4f4637)),
              ),
              if (failed)
                TextButton(
                  onPressed: widget.store.retryPhotos,
                  child: const Text('Reintentar'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _article(String what) =>
      what == 'dibujo' ? 'el dibujo' : 'la foto';

  void _open(PocketNote n) {
    final bytes = n.imageBytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: const Color(0xff1f1b18),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    semanticLabel: n.text,
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton.filled(
                  tooltip: 'Cerrar',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BlocPaperPainter extends CustomPainter {
  const BlocPaperPainter();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xfff6efdc), Color(0xffeee2c9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & s),
    );
    const PawPatternPainter(
      spacing: 140,
      opacity: .23,
      pawScale: 1.35,
    ).paint(c, s);
    final dots = Paint()
      ..color = const Color(0xffb5a78c).withValues(alpha: .14);
    for (var y = 20.0; y < s.height; y += 24) {
      for (var x = 20.0; x < s.width; x += 24) {
        c.drawCircle(Offset(x, y), .8, dots);
      }
    }
    c.drawLine(
      const Offset(18, 0),
      Offset(18, s.height),
      Paint()
        ..color = const Color(0xffc98588).withValues(alpha: .25)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(BlocPaperPainter old) => false;
}
