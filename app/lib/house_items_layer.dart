import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'cat_care.dart';
import 'house_items.dart';
import 'house_items_art.dart';

/// Reads and saves the loose objects of a room, whoever keeps them: the
/// bedroom belongs to each cat and the other rooms to both.
class HouseArranger {
  final CatCare care;
  final HouseRoom room;
  final CatKind cat;
  const HouseArranger(this.care, this.room, this.cat);

  bool get _bedroom => room == HouseRoom.bedroom;
  List<HouseItem> get items =>
      _bedroom ? care.bedroom(cat).items : care.decor(room).items;
  HouseShift get moved =>
      _bedroom ? care.bedroom(cat).moved : care.decor(room).moved;

  /// While a finger drags, the scene follows it but nothing is written.
  Future<void> _set(
    List<HouseItem>? items,
    HouseShift? moved, {
    bool save = true,
  }) => _bedroom
      ? care.decorateBedroom(
          cat,
          care.bedroom(cat).copyWith(items: items, moved: moved),
          save: save,
        )
      : care.decorate(
          room,
          care.decor(room).arranged(items: items, moved: moved),
          save: save,
        );

  void put(int index, HouseItem item, {bool save = true}) =>
      _set([...items]..[index] = item.inside(room), null, save: save);
  void shift(DecorSlot slot, Offset by, {bool save = true}) =>
      _set(null, {...moved, slot: by}, save: save);
  void home(DecorSlot slot) => _set(null, {...moved}..remove(slot));

  bool get full => items.length >= HouseItem.perRoom;
  int count(String id) => items.where((i) => i.id == id).length;
  bool allowed(String id) =>
      !houseItemById(id)!.exclusive || care.ownsDecor(id) && count(id) == 0;

  /// Its index, or null if there is no room for more.
  int? add(String id) {
    if (full || !allowed(id)) return null;
    _set([...items, HouseItem.fresh(id, room, items.length)], null);
    return items.length - 1;
  }

  void remove(int index) => _set([...items]..removeAt(index), null);
  void clear() => _set(const [], null);

  /// The last one is drawn over the others.
  int front(int index) {
    final next = [...items];
    next.add(next.removeAt(index));
    _set(next, null);
    return next.length - 1;
  }

  void save() => _set(null, null);
}

/// What is being arranged: one of the loose objects, the picture or the
/// corner of the room.
@immutable
class HousePick {
  final int? item;
  final DecorSlot? slot;
  const HousePick.item(int this.item) : slot = null;
  const HousePick.slot(DecorSlot this.slot) : item = null;
  @override
  bool operator ==(Object other) =>
      other is HousePick && other.item == item && other.slot == slot;
  @override
  int get hashCode => Object.hash(item, slot);
}

/// The objects of the room, behind the cats.
class HouseItemsView extends StatelessWidget {
  final List<HouseItem> items;
  final Color? accent;
  final double night;
  const HouseItemsView(this.items, {super.key, this.accent, this.night = 0});
  @override
  Widget build(BuildContext context) => items.isEmpty
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: HouseItemsPainter(items, accent: accent, night: night),
              ),
            ),
          ),
        );
}

/// Over the scene while arranging: a frame per object that follows the finger.
/// [fixed] are the picture and the corner, where they are right now.
class HouseItemsEditor extends StatefulWidget {
  final HouseArranger arranger;
  final ValueNotifier<HousePick?> pick;
  final Map<DecorSlot, Rect> fixed;
  const HouseItemsEditor({
    super.key,
    required this.arranger,
    required this.pick,
    this.fixed = const {},
  });
  @override
  State<HouseItemsEditor> createState() => _HouseItemsEditorState();
}

class _HouseItemsEditorState extends State<HouseItemsEditor> {
  static const _touch = 48.0;
  Offset _from = Offset.zero, _travel = Offset.zero;
  Rect _was = Rect.zero;
  final _chosen = GlobalKey();
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    widget.pick.addListener(_show);
  }

  @override
  void dispose() {
    widget.pick.removeListener(_show);
    super.dispose();
  }

  /// On a short screen, a piece picked from the shelf may land behind it.
  void _show() {
    if (_touched || widget.pick.value == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        final at = _chosen.currentContext;
        if (at == null || !at.mounted) return;
        await Scrollable.ensureVisible(
          at,
          alignmentPolicy: policy,
          duration: MediaQuery.disableAnimationsOf(at)
              ? Duration.zero
              : const Duration(milliseconds: 160),
        );
      }
    });
  }

  HouseArranger get _a => widget.arranger;

  void _start(HousePick pick) {
    _touched = true;
    widget.pick.value = pick;
    _touched = false;
    _travel = Offset.zero;
    if (pick.item case final int i) {
      final item = _a.items[i];
      _from = Offset(item.x, item.y);
    } else {
      _from = _a.moved[pick.slot] ?? Offset.zero;
      _was = widget.fixed[pick.slot] ?? Rect.zero;
    }
  }

  void _drag(HousePick pick, Offset by, Size scene) {
    _travel += Offset(by.dx / scene.width, by.dy / scene.height);
    if (pick.item case final int i) {
      if (i >= _a.items.length) return;
      final to = _from + _travel;
      _a.put(i, _a.items[i].copyWith(x: to.dx, y: to.dy), save: false);
    } else {
      // Stops at the edge, so it answers at once when it comes back.
      final at = shifted(_was, _travel, scene), by = at.topLeft - _was.topLeft;
      _a.shift(
        pick.slot!,
        _from + Offset(by.dx / scene.width, by.dy / scene.height),
        save: false,
      );
    }
  }

  Widget _handle(HousePick pick, Rect at, String label, Size scene) {
    final touch = Rect.fromCenter(
      center: at.center,
      width: at.width < _touch ? _touch : at.width,
      height: at.height < _touch ? _touch : at.height,
    );
    final on = widget.pick.value == pick;
    return Positioned.fromRect(
      key: ValueKey(
        pick.item == null
            ? 'move-${pick.slot!.name}'
            : 'move-item-${pick.item}',
      ),
      rect: touch,
      child: Semantics(
        button: true,
        selected: on,
        label: '$label. Toca para elegir o arrastra para mover',
        onTap: () => _start(pick),
        excludeSemantics: true,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _DragAtOnce: GestureRecognizerFactoryWithHandlers<_DragAtOnce>(
              _DragAtOnce.new,
              (g) => g
                ..onDown = ((_) => _start(pick))
                ..onUpdate = ((d) => _drag(pick, d.delta, scene))
                ..onEnd = ((_) => _a.save())
                ..onCancel = _a.save,
            ),
          },
          child: Center(
            key: on ? _chosen : null,
            child: SizedBox.fromSize(
              size: at.size,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: on ? const Color(0x22ffffff) : null,
                  border: Border.all(
                    color: on ? AppColors.green : const Color(0x9931594c),
                    width: on ? 2.6 : 1.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => ListenableBuilder(
      listenable: widget.pick,
      builder: (context, _) {
        final scene = bounds.biggest, items = _a.items;
        final pick = widget.pick.value;
        final handles = <(HousePick, Rect, String)>[
          for (final e in widget.fixed.entries)
            (
              HousePick.slot(e.key),
              e.value,
              e.key == DecorSlot.wall ? 'Cuadro' : 'Rincón',
            ),
          for (final (i, item) in items.indexed)
            (HousePick.item(i), item.rect(scene), item.kind.label),
        ];
        // The chosen one stays on top, or a neighbour would take its touches.
        final chosen = handles.indexWhere((h) => h.$1 == pick);
        if (chosen >= 0) handles.add(handles.removeAt(chosen));
        final top = pick?.item;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Seen over the cats while it is being placed.
            if (top != null && top < items.length)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: .75,
                    child: CustomPaint(
                      painter: HouseItemsPainter([items[top]]),
                    ),
                  ),
                ),
              ),
            for (final (p, at, label) in handles) _handle(p, at, label, scene),
          ],
        );
      },
    ),
  );
}

/// Takes the finger on touch, so the page does not scroll under the object.
class _DragAtOnce extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
